import 'dart:math';
import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../models/learning.dart';
import '../services/audio_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Leçon d'écoute : 1) écouter le texte + vocabulaire  2) remettre les mots d'une phrase dans l'ordre.
class ListeningLessonScreen extends StatefulWidget {
  final LearningUnit unit;
  const ListeningLessonScreen({super.key, required this.unit});

  @override
  State<ListeningLessonScreen> createState() => _ListeningLessonScreenState();
}

class _ListeningLessonScreenState extends State<ListeningLessonScreen> {
  final DateTime _start = DateTime.now();
  bool _exercise = false;
  bool _showText = false;

  // exercice
  late final List<String> _sentences = widget.unit.reorderSentences;
  int _i = 0;
  int _correctCount = 0;
  List<String> _pool = [];
  List<String> _answer = [];
  bool? _correct;

  @override
  void dispose() {
    AudioService.instance.stopPlayback();
    FirestoreService.instance.addStudyTime(DateTime.now().difference(_start));
    super.dispose();
  }

  void _startExercise() {
    AudioService.instance.stopPlayback();
    setState(() => _exercise = true);
    _loadSentence();
  }

  void _loadSentence() {
    final words = _sentences[_i].split(' ');
    var shuffled = [...words]..shuffle(Random());
    for (var k = 0; k < 5 && shuffled.join(' ') == words.join(' '); k++) {
      shuffled = [...words]..shuffle(Random());
    }
    setState(() {
      _pool = shuffled;
      _answer = [];
      _correct = null;
    });
    AudioService.instance.speakCached(_sentences[_i]);
  }

  void _check() {
    final ok = _answer.join(' ') == _sentences[_i];
    setState(() {
      _correct = ok;
      if (ok) _correctCount++;
    });
  }

  Future<void> _next() async {
    if (_i < _sentences.length - 1) {
      _i++;
      _loadSentence();
      return;
    }
    final pct = (100 * _correctCount / _sentences.length).round();
    final xp = 15 + _correctCount * 5;
    final fs = FirestoreService.instance;
    await fs.markListeningDone(widget.unit.id);
    await fs.updateSkill('listening', pct);
    await fs.addXp(xp);
    if (!mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Leçon terminée 🎧'),
        content: Text('$_correctCount/${_sentences.length} phrases correctes\n+$xp XP'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmBackground,
      appBar: AppBar(
        title: Text(_exercise ? 'Remets dans l\'ordre ${_i + 1}/${_sentences.length}' : "Leçon d'écoute"),
        backgroundColor: AppColors.warmBackground,
      ),
      body: SafeArea(child: _exercise ? _exerciseView() : _lessonView()),
    );
  }

  Widget _lessonView() {
    final u = widget.unit;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.purpleLight,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Text(u.passageTitle,
                  style: AppTextStyles.h2.copyWith(fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            Image.asset('assets/images/welcome_page_2.webp', width: 64, height: 64),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.purple, foregroundColor: Colors.white),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Écouter'),
                onPressed: () => AudioService.instance.speakCached(u.passage),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.slow_motion_video),
                label: const Text('Lent'),
                onPressed: () => AudioService.instance.speakLocal(u.passage, slow: true),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.outlined(
              icon: const Icon(Icons.stop),
              onPressed: AudioService.instance.stopPlayback,
            ),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeColor: AppColors.primary,
        title: const Text('Afficher le texte'),
        value: _showText,
        onChanged: (v) => setState(() => _showText = v),
      ),
      if (_showText)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Text(u.passage, style: AppTextStyles.body.copyWith(height: 1.55)),
        ),
      const SizedBox(height: 18),
      Text('Vocabulaire clé', style: AppTextStyles.h2.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      for (final v in u.vocab)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Row(children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: v.en, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                TextSpan(text: '   ${v.fr}', style: const TextStyle(color: AppColors.textHint)),
              ])),
            ),
            IconButton(
              icon: const Icon(Icons.volume_up, color: AppColors.purple),
              onPressed: () => AudioService.instance.speakLocal(v.en, slow: true),
            ),
          ]),
        ),
      const SizedBox(height: 18),
      ElevatedButton.icon(
        icon: const Icon(Icons.arrow_forward),
        label: const Text("Passer à l'exercice"),
        onPressed: _startExercise,
      ),
    ]);
  }

  Widget _exerciseView() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text("Écoute la phrase et remets les mots dans l'ordre",
            style: AppTextStyles.h2.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        Center(
          child: Wrap(spacing: 12, children: [
            IconButton.filled(
              iconSize: 36,
              style: IconButton.styleFrom(backgroundColor: AppColors.purple),
              icon: const Icon(Icons.volume_up),
              onPressed: () => AudioService.instance.speakCached(_sentences[_i]),
            ),
            IconButton.outlined(
              iconSize: 36,
              icon: const Icon(Icons.slow_motion_video),
              onPressed: () => AudioService.instance.speakLocal(_sentences[_i], slow: true),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          constraints: const BoxConstraints(minHeight: 90),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _correct == null
                ? Colors.white
                : (_correct! ? AppColors.successLight : const Color(0xFFFFEBEE)),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          ),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (var k = 0; k < _answer.length; k++)
              ActionChip(
                label: Text(_answer[k]),
                onPressed: _correct != null
                    ? null
                    : () => setState(() => _pool.add(_answer.removeAt(k))),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var k = 0; k < _pool.length; k++)
            ActionChip(
              label: Text(_pool[k]),
              backgroundColor: AppColors.purpleLight,
              onPressed: _correct != null
                  ? null
                  : () => setState(() => _answer.add(_pool.removeAt(k))),
            ),
        ]),
        if (_correct == false)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text('Correction : ${_sentences[_i]}',
                style: AppTextStyles.label.copyWith(color: AppColors.error)),
          ),
        if (_correct == true)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text('Bravo !', style: AppTextStyles.label.copyWith(color: AppColors.success)),
          ),
        const Spacer(),
        ElevatedButton(
          onPressed: (_pool.isNotEmpty && _correct == null) ? null : (_correct == null ? _check : _next),
          child: Text(_correct == null
              ? 'Vérifier'
              : (_i == _sentences.length - 1 ? 'Terminer' : 'Continuer')),
        ),
      ]),
    );
  }
}
