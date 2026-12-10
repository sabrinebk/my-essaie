import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class GrammarScreen extends StatefulWidget {
  final String levelId, unitId, moduleId, moduleTitle, topic;

  const GrammarScreen({
    super.key,
    required this.levelId,
    required this.unitId,
    required this.moduleId,
    required this.moduleTitle,
    required this.topic,
  });

  @override
  State<GrammarScreen> createState() => _GrammarScreenState();
}

class _GrammarScreenState extends State<GrammarScreen> {
  final DateTime _startedAt = DateTime.now();
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _content;
  List<Map<String, dynamic>> _exercises = [];
  int _exerciseIndex = 0;
  String? _selected;
  bool _checked = false;
  bool _finished = false;
  int _lessonStep = 0; // 0: explanation, 1: examples, 2: practice
  int _correctCount = 0;
  int _percentage = 0;
  int _xpEarned = 0;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    Map<String, dynamic>? content;
    try {
      content = await ApiService.instance.generateLesson(
        level: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        moduleType: 'grammar',
        topic: widget.topic,
      );
    } catch (error) {
      debugPrint('GRAMMAR: API indisponible ($error), lecture du cache Firestore.');
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection('levels')
            .doc(widget.levelId)
            .collection('units')
            .doc(widget.unitId)
            .collection('modules')
            .doc(widget.moduleId)
            .get();
        final raw = snapshot.data()?['content'];
        if (raw is Map) content = Map<String, dynamic>.from(raw);
      } catch (cacheError) {
        debugPrint('GRAMMAR: Firestore indisponible ($cacheError)');
      }
    }

    if (content == null || content.isEmpty) {
      if (!mounted) return;
      setState(() {
        _error = 'La leçon n’est pas encore disponible. Réessaie dans quelques instants.';
        _isLoading = false;
      });
      return;
    }

    var exercises = ((content['exercises'] as List?) ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();

    // The personalized set is stored under users/{uid}, never in the shared module.
    try {
      final personalized = await ApiService.instance.generatePersonalizedExercises(
        level: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        moduleType: 'grammar',
        topic: widget.topic,
        lesson: content,
      );
      final raw = personalized?['exercises'];
      if (raw is List && raw.isNotEmpty) {
        exercises = raw
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (error) {
      debugPrint('GRAMMAR: exercices personnalisés indisponibles ($error)');
    }

    if (!mounted) return;
    setState(() {
      _content = content;
      _exercises = exercises;
      _isLoading = false;
    });
  }

  void _nextLessonStep() {
    if (_lessonStep < 2) {
      setState(() => _lessonStep++);
    }
  }

  void _checkAnswer() {
    if (_selected == null || _checked || _exercises.isEmpty) return;
    final correct = _selected == _exercises[_exerciseIndex]['answer'];
    if (correct) _correctCount++;
    setState(() => _checked = true);
  }

  Future<void> _nextExercise() async {
    if (_exerciseIndex < _exercises.length - 1) {
      setState(() {
        _exerciseIndex++;
        _selected = null;
        _checked = false;
      });
      return;
    }

    final percentage = _exercises.isEmpty
        ? 0
        : (_correctCount * 100 / _exercises.length).round();
    final duration = DateTime.now().difference(_startedAt);
    final passed = percentage >= 60;
    final alreadyCompleted = await FirestoreService.instance.isModuleCompleted(
      levelId: widget.levelId,
      unitId: widget.unitId,
      moduleId: widget.moduleId,
    );
    final xp = passed && !alreadyCompleted ? _correctCount * 5 : 0;
    _percentage = percentage;
    _elapsed = duration;
    _xpEarned = xp;
    try {
      await ApiService.instance.recordModuleAttempt(
        level: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        score: _correctCount,
        total: _exercises.length,
        duration: duration,
      );
      await FirestoreService.instance.updateSkill('grammar', percentage);
      await FirestoreService.instance.addXp(xp);
      await FirestoreService.instance.touchStreak();
    } catch (error) {
      debugPrint('GRAMMAR: sauvegarde de la progression impossible ($error)');
    }
    if (mounted) setState(() => _finished = true);
  }

  String _formatLessonDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return minutes > 0 ? '$minutes min ${seconds.toString().padLeft(2, '0')} s' : '$seconds s';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 20),
              Text('Chargement de la leçon commune...', style: AppTextStyles.bodySecondary),
              SizedBox(height: 8),
              Text('Les exercices sont adaptés à ton parcours.', style: AppTextStyles.bodySecondary),
            ],
          ),
        ),
      );
    }

    if (_error != null || _content == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.moduleTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? 'Leçon introuvable.', textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.error)),
                const SizedBox(height: 20),
                ElevatedButton(onPressed: _load, child: const Text('Réessayer')),
              ],
            ),
          ),
        ),
      );
    }

    final content = _content!;
    final examples = (content['examples'] as List?) ?? [];
    final current = _exercises.isNotEmpty && !_finished ? _exercises[_exerciseIndex] : null;
    final options = (current?['options'] as List?) ?? [];
    final isCorrect = current != null && _selected == current['answer'];

    Widget page;
    String stepTitle;
    if (_finished) {
      stepTitle = 'Résultat';
      page = Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.emoji_events_rounded, size: 72, color: AppColors.primary),
              const SizedBox(height: 16),
              Text('Leçon terminée', textAlign: TextAlign.center, style: AppTextStyles.h2),
              const SizedBox(height: 18),
              Text('$_percentage%', textAlign: TextAlign.center,
                  style: AppTextStyles.h1.copyWith(fontSize: 48, color: AppColors.primary)),
              Text('$_correctCount / ${_exercises.length} bonnes réponses',
                  textAlign: TextAlign.center, style: AppTextStyles.body),
              const SizedBox(height: 10),
              Text('Durée : ${_formatLessonDuration(_elapsed)} • +$_xpEarned XP',
                  textAlign: TextAlign.center, style: AppTextStyles.bodySecondary),
              const SizedBox(height: 28),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Retour à l’unité'),
              ),
            ],
          ),
        ),
      );
    } else if (_lessonStep == 0) {
      stepTitle = 'Explication';
      page = SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(content['rule_title']?.toString() ?? widget.moduleTitle, style: AppTextStyles.h2),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(16)),
            child: Text(content['explanation']?.toString() ?? '', style: AppTextStyles.body),
          ),
          const SizedBox(height: 24),
          ElevatedButton(onPressed: _nextLessonStep, child: const Text('Suivant')),
        ]),
      );
    } else if (_lessonStep == 1) {
      stepTitle = 'Exemples';
      page = SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Exemples', style: AppTextStyles.h2),
          const SizedBox(height: 14),
          if (examples.isEmpty)
            const Text('Aucun exemple supplémentaire pour cette leçon.')
          else
            for (final raw in examples)
              if (raw is Map)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(raw['sentence']?.toString() ?? '', style: AppTextStyles.label),
                    const SizedBox(height: 6),
                    Text(raw['translation']?.toString() ?? '', style: AppTextStyles.bodySecondary),
                    if ((raw['explanation']?.toString() ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(raw['explanation'].toString(), style: AppTextStyles.body),
                    ],
                  ]),
                ),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _nextLessonStep, child: const Text('Suivant')),
        ]),
      );
    } else {
      stepTitle = 'Entraînement';
      page = SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Entraînement personnalisé', style: AppTextStyles.h2),
          const SizedBox(height: 16),
          if (current == null)
            const Text('Aucun exercice disponible pour ce module.')
          else ...[
            Text('Question ${_exerciseIndex + 1} / ${_exercises.length}', style: AppTextStyles.bodySecondary),
            const SizedBox(height: 10),
            Text(current['question']?.toString() ?? '', style: AppTextStyles.label),
            const SizedBox(height: 12),
            RadioGroup<String>(
              groupValue: _selected,
              onChanged: (value) {
                if (!_checked) setState(() => _selected = value);
              },
              child: Column(children: [
                for (final rawOption in options)
                  RadioListTile<String>(
                    value: rawOption.toString(),
                    title: Text(rawOption.toString()),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  ),
              ]),
            ),
            if (_checked)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isCorrect ? AppColors.successLight : AppColors.inputFill,
                  borderRadius: BorderRadius.circular(10)),
                child: Text(
                  '${isCorrect ? 'Bonne réponse !' : 'La bonne réponse est : ${current['answer']}'}\n${current['explanation'] ?? ''}',
                  style: AppTextStyles.body),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: !_checked ? (_selected == null ? null : _checkAnswer) : _nextExercise,
                child: Text(_checked
                    ? (_exerciseIndex == _exercises.length - 1 ? 'Terminé' : 'Question suivante')
                    : 'Vérifier'),
              ),
            ),
          ],
        ]),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('${widget.moduleTitle} · $stepTitle'),
        backgroundColor: AppColors.background,
      ),
      body: SafeArea(child: page),
    );
  }
}
