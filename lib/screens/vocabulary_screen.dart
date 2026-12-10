import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../models/vocabulary_lesson.dart';
import '../services/ai_feedback_service.dart';
import '../services/audio_service.dart';
import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../services/settings_controller.dart';
import '../services/vocabulary_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';
import 'vocabulary_correction_screen.dart';
import '../theme/app_theme.dart';

/// Module de type « vocabulary » :
/// 1. Leçon  : les mots un par un (audio, traduction, exemple)
/// 2. Exercices : phrases à compléter, sens, traduction
/// 3. Correction : écran VocabularyCorrectionScreen
class VocabularyScreen extends StatefulWidget {
  final String levelId;
  final String unitId;
  final String moduleId;
  final String moduleTitle;

  /// true : saute la leçon et commence directement par les exercices.
  final bool startInPractice;

  const VocabularyScreen({
    super.key,
    required this.levelId,
    required this.unitId,
    required this.moduleId,
    required this.moduleTitle,
    this.startInPractice = false,
  });

  @override
  State<VocabularyScreen> createState() => _VocabularyScreenState();
}

enum _Phase { learn, practice }

class _VocabularyScreenState extends State<VocabularyScreen> {
  final FirestoreService _firestore = FirestoreService.instance;
  final DateTime _startedAt = DateTime.now();

  VocabularyLesson? _lesson;
  String? _error;
  bool _loading = true;
  bool _finishing = false;

  _Phase _phase = _Phase.learn;
  int _wordIndex = 0;
  int _exerciseIndex = 0;

  String? _selected;
  bool _checked = false;

  String? _aiText;
  bool _aiLoading = false;

  final List<VocabAttempt> _attempts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    unawaited(AudioService.instance.stopPlayback());
    super.dispose();
  }

  // ── CHARGEMENT ──
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final lesson = await VocabularyService.instance.loadLesson(
        levelId: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        title: widget.moduleTitle,
      );

      if (!mounted) return;

      setState(() {
        _lesson = lesson;
        _phase = widget.startInPractice ? _Phase.practice : _Phase.learn;
        _loading = false;
      });

      if (_phase == _Phase.learn) _autoSpeak(lesson.words.first.en);
      if (_phase == _Phase.practice) _autoSpeakExercise();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  // ── AUDIO ──
  void _speak(String text, {bool slow = false}) {
    if (text.trim().isEmpty) return;

    unawaited(
      AudioService.instance.speakCached(text, slow: slow).catchError((_) {}),
    );
  }

  /// Lecture automatique : uniquement si « Son et prononciation » est activé.
  void _autoSpeak(String text) {
    if (SettingsController.instance.soundEnabled) _speak(text);
  }

  void _autoSpeakExercise() {
    final lesson = _lesson;

    if (lesson == null || _exerciseIndex >= lesson.exercises.length) return;

    _autoSpeak(lesson.exercises[_exerciseIndex].audio);
  }

  // ── NAVIGATION DANS LA LEÇON ──
  void _nextWord() {
    final lesson = _lesson!;

    if (_wordIndex < lesson.words.length - 1) {
      setState(() => _wordIndex++);
      _autoSpeak(lesson.words[_wordIndex].en);
    } else {
      setState(() {
        _phase = _Phase.practice;
        _exerciseIndex = 0;
        _selected = null;
        _checked = false;
        _aiText = null;
      });
      _autoSpeakExercise();
    }
  }

  void _previousWord() {
    if (_wordIndex == 0) return;

    setState(() => _wordIndex--);
    _autoSpeak(_lesson!.words[_wordIndex].en);
  }

  // ── EXERCICES ──
  void _check() {
    final lesson = _lesson!;
    final exercise = lesson.exercises[_exerciseIndex];

    if (_selected == null || _checked) return;

    _attempts.add(VocabAttempt(exercise: exercise, selected: _selected!));

    setState(() {
      _checked = true;
      _aiText = null;
    });
  }

  Future<void> _next() async {
    final lesson = _lesson!;

    if (_exerciseIndex < lesson.exercises.length - 1) {
      setState(() {
        _exerciseIndex++;
        _selected = null;
        _checked = false;
        _aiText = null;
        _aiLoading = false;
      });
      _autoSpeakExercise();
      return;
    }

    await _finish();
  }

  Future<void> _askAi() async {
    final lesson = _lesson!;
    final exercise = lesson.exercises[_exerciseIndex];

    if (_selected == null || _aiLoading) return;

    setState(() => _aiLoading = true);

    try {
      final text = await AiFeedbackService.instance.explain(
        level: widget.levelId,
        exerciseType: 'vocabulary',
        question: exercise.hint.isEmpty
            ? exercise.question
            : '${exercise.question} (${exercise.hint})',
        userAnswer: _selected!,
        correctAnswer: exercise.answer,
        topic: widget.moduleTitle,
      );

      if (!mounted) return;

      setState(() {
        _aiText = text;
        _aiLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() => _aiLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Explication indisponible : $error')),
      );
    }
  }

  // ── FIN : SAUVEGARDE PUIS ÉCRAN DE CORRECTION ──
  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stackTrace) {
      debugPrint('VOCABULAIRE – sauvegarde : $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;

    setState(() => _finishing = true);

    final lesson = _lesson!;
    final total = lesson.exercises.length;
    final correct = _attempts.where((attempt) => attempt.isCorrect).length;
    final percentage = total == 0 ? 0 : (correct * 100 / total).round();
    final alreadyCompleted = await VocabularyService.instance.isModuleCompleted(
      levelId: widget.levelId,
      unitId: widget.unitId,
      moduleId: widget.moduleId,
    );

    Map<String, dynamic> serverAttempt;
    try {
      serverAttempt = await ApiService.instance.recordModuleAttempt(
        level: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        score: correct,
        total: total,
        duration: DateTime.now().difference(_startedAt),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _finishing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible d’enregistrer ta tentative : $error')),
      );
      return;
    }
    final passed = serverAttempt['passed'] == true;

    // XP seulement la première fois que le serveur valide le module.
    final xpEarned = passed && !alreadyCompleted ? correct * kXpPerCorrect : 0;

    // Mots maîtrisés = mots des exercices réussis.
    final mastered = <String>{};

    for (final attempt in _attempts.where((item) => item.isCorrect)) {
      for (final word in lesson.words) {
        if (word.en == attempt.exercise.answer ||
            word.fr == attempt.exercise.answer) {
          mastered.add(word.en);
        }
      }
    }

    await _safe(() => _firestore.addXp(xpEarned));
    await _safe(() => _firestore.updateSkill('vocabulary', percentage));
    await _safe(() => _firestore.markWordsMastered(mastered.toList()));
    await _safe(_firestore.touchStreak);


    if (!mounted) return;

    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => VocabularyCorrectionScreen(
          levelId: widget.levelId,
          unitId: widget.unitId,
          moduleId: widget.moduleId,
          moduleTitle: widget.moduleTitle,
          lesson: lesson,
          attempts: List<VocabAttempt>.unmodifiable(_attempts),
          xpEarned: xpEarned,
          passed: passed,
          duration: DateTime.now().difference(_startedAt),
        ),
      ),
    );
  }

  // ── BUILD ──
  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    if (_loading) {
      return Scaffold(
        backgroundColor: c.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(height: AppDimensions.spaceM),
              Text(
                'Préparation de ta leçon...',
                style: AppTextStyles.bodySecondary.copyWith(
                  color: c.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null || _lesson == null) {
      return Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          title: Text(widget.moduleTitle),
          backgroundColor: c.background,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.padding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Erreur : ${_error ?? 'leçon introuvable'}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.error),
                ),
                const SizedBox(height: AppDimensions.spaceL),
                AppButton(text: 'Réessayer', onPressed: _load),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: _phase == _Phase.learn
            ? _buildLearn(c, _lesson!)
            : _buildPractice(c, _lesson!),
      ),
    );
  }

  // ───────────────────────────── PHASE 1 : LEÇON ─────────────────────────────
  Widget _buildLearn(AppPalette c, VocabularyLesson lesson) {
    final word = lesson.words[_wordIndex];
    final progress = (_wordIndex + 1) / lesson.words.length;

    return Column(
      children: [
        _buildTopBar(
          c,
          progress: progress,
          label: 'Mot ${_wordIndex + 1} sur ${lesson.words.length}',
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimensions.padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.moduleTitle,
                  style: AppTextStyles.h2.copyWith(
                    fontSize: 22,
                    color: c.textPrimary,
                  ),
                ),
                if (_wordIndex == 0 && lesson.introduction.isNotEmpty) ...[
                  const SizedBox(height: AppDimensions.spaceS),
                  Text(
                    lesson.introduction,
                    style: AppTextStyles.bodySecondary.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: AppDimensions.spaceL),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppDimensions.padding),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(
                      AppDimensions.borderRadius,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NOUVEAU MOT',
                        style: AppTextStyles.badge.copyWith(fontSize: 11),
                      ),
                      const SizedBox(height: AppDimensions.spaceM),
                      Text(
                        word.en,
                        style: AppTextStyles.h1.copyWith(
                          fontSize: 34,
                          color: AppColors.primary,
                        ),
                      ),
                      if (word.ipa.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          word.ipa,
                          style: AppTextStyles.bodySecondary.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppDimensions.spaceM),
                      Row(
                        children: [
                          _PillButton(
                            icon: Icons.volume_up_rounded,
                            label: 'Écouter',
                            onTap: () => _speak(word.en),
                          ),
                          const SizedBox(width: AppDimensions.spaceS),
                          _PillButton(
                            icon: Icons.slow_motion_video_rounded,
                            label: 'Lent',
                            onTap: () => _speak(word.en, slow: true),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.spaceL),
                      Text(
                        word.fr,
                        style: AppTextStyles.h2.copyWith(
                          fontSize: 24,
                          color: c.textPrimary,
                        ),
                      ),
                      if (word.example.isNotEmpty) ...[
                        const SizedBox(height: AppDimensions.spaceL),
                        InkWell(
                          borderRadius: BorderRadius.circular(
                            AppDimensions.borderRadius,
                          ),
                          onTap: () => _speak(word.example),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppDimensions.spaceM),
                            decoration: BoxDecoration(
                              color: c.primaryLight,
                              borderRadius: BorderRadius.circular(
                                AppDimensions.borderRadius,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        word.example,
                                        style: AppTextStyles.body.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      if (word.exampleFr.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          word.exampleFr,
                                          style:
                                          AppTextStyles.bodySecondary.copyWith(
                                            color: c.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppDimensions.spaceS),
                                const Icon(
                                  Icons.volume_up_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.padding,
            0,
            AppDimensions.padding,
            AppDimensions.spaceM,
          ),
          child: Column(
            children: [
              AppButton(
                text: _wordIndex == lesson.words.length - 1
                    ? 'Commencer les exercices'
                    : 'Mot suivant',
                trailingIcon: Icons.arrow_forward,
                onPressed: _nextWord,
              ),
              if (_wordIndex > 0)
                TextButton(
                  onPressed: _previousWord,
                  child: const Text('Mot précédent'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ─────────────────────────── PHASE 2 : EXERCICES ───────────────────────────
  Widget _buildPractice(AppPalette c, VocabularyLesson lesson) {
    final exercise = lesson.exercises[_exerciseIndex];
    final total = lesson.exercises.length;
    final isLast = _exerciseIndex == total - 1;
    final isCorrect = _checked && _selected == exercise.answer;

    return Column(
      children: [
        _buildTopBar(
          c,
          progress: (_exerciseIndex + 1) / total,
          label: 'Question ${_exerciseIndex + 1} sur $total',
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimensions.padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildFoxTip(c, exercise),
                if (exercise.audio.isNotEmpty) ...[
                  const SizedBox(height: AppDimensions.spaceM),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _PillButton(
                      icon: Icons.volume_up_rounded,
                      label: 'Écouter (touche pour rejouer)',
                      onTap: () => _speak(exercise.audio),
                    ),
                  ),
                ],
                const SizedBox(height: AppDimensions.spaceL),
                Text(
                  _typeLabel(exercise),
                  style: AppTextStyles.badge.copyWith(
                    color: c.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: AppDimensions.spaceS),
                if (exercise.isFillBlank && exercise.hint.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppDimensions.spaceM,
                    ),
                    child: Text(
                      exercise.hint,
                      style: AppTextStyles.h2.copyWith(
                        fontSize: 20,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                _buildQuestionCard(c, exercise),
                const SizedBox(height: AppDimensions.spaceL),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'MOTS DISPONIBLES',
                      style: AppTextStyles.badge.copyWith(
                        color: c.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      'Touche pour choisir',
                      style: AppTextStyles.bodySecondary.copyWith(
                        fontSize: 12,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.spaceS),
                _buildOptions(c, exercise),
                if (_checked) ...[
                  const SizedBox(height: AppDimensions.spaceL),
                  _buildFeedback(c, exercise, isCorrect),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.padding,
            0,
            AppDimensions.padding,
            AppDimensions.spaceM,
          ),
          child: AppButton(
            text: !_checked
                ? 'Vérifier'
                : (isLast ? 'Voir les corrections' : 'Continuer'),
            trailingIcon: Icons.arrow_forward,
            isLoading: _finishing,
            onPressed: _checked
                ? _next
                : (_selected == null ? null : _check),
          ),
        ),
      ],
    );
  }

  String _typeLabel(VocabExercise exercise) {
    switch (exercise.type) {
      case 'fill_blank':
        return 'COMPLÈTE LA PHRASE';
      case 'translate':
        return 'TRADUIS EN ANGLAIS';
      default:
        return 'TRADUIS EN FRANÇAIS';
    }
  }

  String _foxMessage(VocabExercise exercise) {
    switch (exercise.type) {
      case 'fill_blank':
        return 'Complète la phrase ! Choisis le mot qui convient le mieux.';
      case 'translate':
        return 'Trouve le bon mot en anglais !';
      default:
        return 'Quelle est la bonne traduction ?';
    }
  }

  Widget _buildFoxTip(AppPalette c, VocabExercise exercise) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.spaceM),
      decoration: BoxDecoration(
        color: c.primaryLight,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: c.surface,
              shape: BoxShape.circle,
            ),
            padding: const EdgeInsets.all(6),
            child: KeepColors(child: Image.asset(
              'assets/images/fox_logo_without_background.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.pets, color: AppColors.primary),
            )),
          ),
          const SizedBox(width: AppDimensions.spaceM),
          Expanded(
            child: Text(
              _foxMessage(exercise),
              style: AppTextStyles.body.copyWith(
                fontSize: 15,
                color: c.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(AppPalette c, VocabExercise exercise) {
    final textStyle = AppTextStyles.h2.copyWith(
      fontSize: 22,
      color: c.textPrimary,
    );

    Widget content;

    if (exercise.isFillBlank && exercise.question.contains('___')) {
      final index = exercise.question.indexOf('___');
      final before = exercise.question.substring(0, index);
      final after = exercise.question.substring(index + 3);

      Color pillBg = c.inputFill;
      Color pillText = c.textSecondary;

      if (_selected != null) {
        pillBg = c.primaryLight;
        pillText = AppColors.primary;
      }

      if (_checked) {
        final ok = _selected == exercise.answer;
        pillBg = ok ? c.successLight : AppColors.error.withValues(alpha: 0.12);
        pillText = ok ? AppColors.success : AppColors.error;
      }

      content = Text.rich(
        TextSpan(
          style: textStyle,
          children: [
            TextSpan(text: before),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _selected ?? '[ choisis ]',
                  style: textStyle.copyWith(
                    fontSize: 18,
                    color: pillText,
                  ),
                ),
              ),
            ),
            TextSpan(text: after),
          ],
        ),
        textAlign: TextAlign.center,
      );
    } else {
      content = Text(
        exercise.question,
        textAlign: TextAlign.center,
        style: textStyle,
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.padding),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        border: Border.all(color: c.border),
      ),
      child: Center(child: content),
    );
  }

  Widget _buildOptions(AppPalette c, VocabExercise exercise) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppDimensions.spaceS;
        final width = (constraints.maxWidth - gap) / 2;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final option in exercise.options)
              SizedBox(
                width: width,
                child: _OptionChip(
                  text: option,
                  selected: _selected == option,
                  showResult: _checked,
                  isAnswer: option == exercise.answer,
                  onTap: _checked
                      ? null
                      : () => setState(() => _selected = option),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildFeedback(
      AppPalette c,
      VocabExercise exercise,
      bool isCorrect,
      ) {
    final color = isCorrect ? AppColors.success : AppColors.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.spaceM),
      decoration: BoxDecoration(
        color: isCorrect ? c.successLight : AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isCorrect ? Icons.check_circle : Icons.cancel,
                color: color,
              ),
              const SizedBox(width: AppDimensions.spaceS),
              Expanded(
                child: Text(
                  isCorrect
                      ? 'Bien joué ! +$kXpPerCorrect XP'
                      : 'Bonne réponse : ${exercise.answer}',
                  style: AppTextStyles.label.copyWith(
                    fontSize: 15,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          if (exercise.explanation.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.spaceS),
            Text(
              exercise.explanation,
              style: AppTextStyles.bodySecondary.copyWith(
                color: c.textPrimary,
              ),
            ),
          ],
          if (_aiText != null) ...[
            const SizedBox(height: AppDimensions.spaceS),
            Text(
              _aiText!,
              style: AppTextStyles.bodySecondary.copyWith(
                color: c.textPrimary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          if (!isCorrect && kApiConfigured && _aiText == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _aiLoading ? null : _askAi,
                icon: _aiLoading
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Explication de l\'IA'),
              ),
            ),
        ],
      ),
    );
  }

  // ── BARRE DU HAUT (fermer + progression) ──
  Widget _buildTopBar(
      AppPalette c, {
        required double progress,
        required String label,
      }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.spaceM,
        AppDimensions.spaceS,
        AppDimensions.padding,
        0,
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.close, color: c.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: c.inputFill,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.bodySecondary.copyWith(
                        fontSize: 12,
                        color: c.textSecondary,
                      ),
                    ),
                    Text(
                      '${(progress.clamp(0.0, 1.0) * 100).round()}%',
                      style: AppTextStyles.label.copyWith(
                        fontSize: 12,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── PETIT BOUTON « PILULE » (écouter, lent…) ──
class _PillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppPalette.of(context).primaryLight,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.label.copyWith(
                fontSize: 13,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── OPTION DE RÉPONSE ──
class _OptionChip extends StatelessWidget {
  final String text;
  final bool selected;
  final bool showResult;
  final bool isAnswer;
  final VoidCallback? onTap;

  const _OptionChip({
    required this.text,
    required this.selected,
    required this.showResult,
    required this.isAnswer,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    Color bg = c.surface;
    Color border = c.border;

    if (selected) {
      bg = c.primaryLight;
      border = AppColors.primary;
    }

    if (showResult) {
      if (isAnswer) {
        bg = c.successLight;
        border = AppColors.success;
      } else if (selected) {
        bg = AppColors.error.withValues(alpha: 0.1);
        border = AppColors.error;
      }
    }

    return InkWell(
      borderRadius: BorderRadius.circular(AppDimensions.buttonBorderRadius),
      onTap: onTap,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppDimensions.buttonBorderRadius),
          border: Border.all(color: border, width: 2),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.label.copyWith(
            fontSize: 14,
            color: c.textPrimary,
          ),
        ),
      ),
    );
  }
}
