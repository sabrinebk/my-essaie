import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../models/learning.dart';
import '../services/api_service.dart';
import '../services/audio_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Exercices de compréhension orale : on écoute le texte (sans le lire), puis 3 questions.
class ComprehensionScreen extends StatefulWidget {
  final LearningUnit unit;
  const ComprehensionScreen({super.key, required this.unit});

  @override
  State<ComprehensionScreen> createState() => _ComprehensionScreenState();
}

class _ComprehensionScreenState extends State<ComprehensionScreen> {
  final DateTime _start = DateTime.now();
  bool _started = false;
  bool _finished = false;
  int _i = 0;
  int? _selected;
  bool _checked = false;
  int _correct = 0;
  String? _aiExplanation;
  bool _loadingAi = false;

  CompQuestion get _q => widget.unit.questions[_i];

  @override
  void dispose() {
    AudioService.instance.stopPlayback();
    FirestoreService.instance.addStudyTime(DateTime.now().difference(_start));
    super.dispose();
  }

  Future<void> _check() async {
    final ok = _selected == _q.answer;
    setState(() {
      _checked = true;
      if (ok) _correct++;
    });
    if (!ok && kApiConfigured) _askAi();
  }

  /// Explication personnalisée (LLM + RAG) si le backend est configuré.
  Future<void> _askAi() async {
    setState(() {
      _loadingAi = true;
      _aiExplanation = null;
    });
    try {
      final r = await ApiService.instance.exerciseFeedback(
        level: widget.unit.level,
        exerciseType: 'listening',
        question: _q.q,
        userAnswer: _q.options[_selected!],
        correctAnswer: _q.options[_q.answer],
        topic: widget.unit.passageTitle,
      );
      if (mounted) setState(() => _aiExplanation = r['explanation'] as String?);
    } catch (_) {
      // pas de réseau / IA indisponible : on garde la correction locale
    } finally {
      if (mounted) setState(() => _loadingAi = false);
    }
  }

  Future<void> _next() async {
    if (_i < widget.unit.questions.length - 1) {
      setState(() {
        _i++;
        _selected = null;
        _checked = false;
        _aiExplanation = null;
      });
      return;
    }
    final pct = (100 * _correct / widget.unit.questions.length).round();
    final fs = FirestoreService.instance;
    await fs.saveComprehension(widget.unit.id, pct);
    await fs.updateSkill('comprehension', pct);
    await fs.addXp(_correct * kXpPerCorrect);
    if (mounted) setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmBackground,
      appBar: AppBar(
        title: Text(_started && !_finished
            ? 'Question ${_i + 1}/${widget.unit.questions.length}'
            : 'Compréhension orale'),
        backgroundColor: AppColors.warmBackground,
        actions: [
          if (_started && !_finished)
            IconButton(
              tooltip: 'Réécouter',
              icon: const Icon(Icons.replay),
              onPressed: () => AudioService.instance.speakCached(widget.unit.passage),
            ),
        ],
      ),
      body: SafeArea(child: _finished ? _result() : (_started ? _question() : _intro())),
    );
  }

  Widget _intro() => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppColors.tealLight, borderRadius: BorderRadius.circular(20)),
            child: Column(children: [
              Image.asset('assets/images/welcome_page_2.webp', width: 96, height: 96),
              const SizedBox(height: 10),
              Text(widget.unit.passageTitle,
                  style: AppTextStyles.h2.copyWith(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Écoute attentivement : le texte est caché pendant les questions.',
                  textAlign: TextAlign.center, style: AppTextStyles.bodySecondary),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.teal, foregroundColor: Colors.white),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Écouter'),
                    onPressed: () => AudioService.instance.speakCached(widget.unit.passage),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.slow_motion_video),
                    label: const Text('Lent'),
                    onPressed: () => AudioService.instance.speakLocal(widget.unit.passage, slow: true),
                  ),
                ),
              ]),
            ]),
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: () => setState(() => _started = true),
            child: const Text('Commencer les questions'),
          ),
        ]),
      );

  Widget _question() => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_q.q, style: AppTextStyles.h2.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          for (var k = 0; k < _q.options.length; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _checked ? null : () => setState(() => _selected = k),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _checked && k == _q.answer
                        ? AppColors.successLight
                        : (_checked && k == _selected ? const Color(0xFFFFEBEE) : Colors.white),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      width: 2,
                      color: _checked && k == _q.answer
                          ? AppColors.success
                          : (_checked && k == _selected
                              ? AppColors.error
                              : (_selected == k ? AppColors.primary : AppColors.border)),
                    ),
                  ),
                  child: Text(_q.options[k], style: AppTextStyles.body),
                ),
              ),
            ),
          if (_checked) ...[
            Text(
              _selected == _q.answer ? 'Bravo ! +$kXpPerCorrect XP' : 'Réponse : ${_q.options[_q.answer]}',
              style: AppTextStyles.label.copyWith(
                  color: _selected == _q.answer ? AppColors.success : AppColors.error),
            ),
            if (_loadingAi)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (_aiExplanation != null)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: AppColors.secondaryPill, borderRadius: BorderRadius.circular(12)),
                child: Text('🦊 $_aiExplanation',
                    style: AppTextStyles.body.copyWith(color: AppColors.secondaryText)),
              ),
          ],
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: _selected == null ? null : (_checked ? _next : _check),
            child: Text(_checked
                ? (_i == widget.unit.questions.length - 1 ? 'Voir mon résultat' : 'Continuer')
                : 'Vérifier'),
          ),
        ]),
      );

  Widget _result() {
    final total = widget.unit.questions.length;
    final pct = (100 * _correct / total).round();
    final good = pct >= 60;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Image.asset(
              good ? 'assets/images/welcome_page_3.webp' : 'assets/images/fox_welcome_loop.webp',
              width: 110, height: 110),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text('$pct %',
              style: AppTextStyles.h1.copyWith(fontSize: 48, color: good ? AppColors.success : AppColors.primary)),
        ),
        Center(
          child: Text(good ? 'Bien joué ! $_correct/$total bonnes réponses' : 'Réécoute le texte et réessaie ($_correct/$total)',
              style: AppTextStyles.body),
        ),
        const SizedBox(height: 18),
        Text('Le texte', style: AppTextStyles.label.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Text(widget.unit.passage, style: AppTextStyles.body.copyWith(height: 1.55)),
        ),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => setState(() {
                _finished = false;
                _started = false;
                _i = 0;
                _selected = null;
                _checked = false;
                _correct = 0;
              }),
              child: const Text('Recommencer'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Terminer'))),
        ]),
      ]),
    );
  }
}
