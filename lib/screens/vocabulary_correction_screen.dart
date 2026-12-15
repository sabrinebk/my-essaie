import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../models/vocabulary_lesson.dart';
import '../services/ai_feedback_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';
import '../widgets/module_result_summary.dart';
import 'vocabulary_screen.dart';
import '../theme/app_theme.dart';

/// Résultat d'un module de vocabulaire : score, XP et correction détaillée
/// de chaque exercice (réponse choisie, bonne réponse, explication, IA).
class VocabularyCorrectionScreen extends StatefulWidget {
  final String levelId;
  final String unitId;
  final String moduleId;
  final String moduleTitle;
  final VocabularyLesson lesson;
  final List<VocabAttempt> attempts;
  final int xpEarned;
  final bool passed;
  final Duration duration;

  const VocabularyCorrectionScreen({
    super.key,
    required this.levelId,
    required this.unitId,
    required this.moduleId,
    required this.moduleTitle,
    required this.lesson,
    required this.attempts,
    required this.xpEarned,
    required this.passed,
    required this.duration,
  });

  @override
  State<VocabularyCorrectionScreen> createState() =>
      _VocabularyCorrectionScreenState();
}

class _VocabularyCorrectionScreenState
    extends State<VocabularyCorrectionScreen> {
  bool _onlyMistakes = false;
  final Map<int, String> _aiTexts = {};
  final Set<int> _aiLoading = {};

  int get _correct =>
      widget.attempts.where((attempt) => attempt.isCorrect).length;

  int get _percentage => widget.attempts.isEmpty
      ? 0
      : (_correct * 100 / widget.attempts.length).round();

  Future<void> _askAi(int index) async {
    final attempt = widget.attempts[index];

    if (_aiLoading.contains(index)) return;

    setState(() => _aiLoading.add(index));

    try {
      final exercise = attempt.exercise;

      final text = await AiFeedbackService.instance.explain(
        level: widget.levelId,
        exerciseType: 'vocabulary',
        question: exercise.hint.isEmpty
            ? exercise.question
            : '${exercise.question} (${exercise.hint})',
        userAnswer: attempt.selected,
        correctAnswer: exercise.answer,
        topic: widget.moduleTitle,
      );

      if (!mounted) return;

      setState(() {
        _aiTexts[index] = text;
        _aiLoading.remove(index);
      });
    } catch (error) {
      if (!mounted) return;

      setState(() => _aiLoading.remove(index));

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Explication indisponible : $error')),
      );
    }
  }

  void _retry() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => VocabularyScreen(
          levelId: widget.levelId,
          unitId: widget.unitId,
          moduleId: widget.moduleId,
          moduleTitle: widget.moduleTitle,
          startInPractice: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);
    final mistakes = widget.attempts.length - _correct;

    final indexes = [
      for (var i = 0; i < widget.attempts.length; i++)
        if (!_onlyMistakes || !widget.attempts[i].isCorrect) i,
    ];

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppDimensions.padding),
                children: [
                  ModuleResultSummary(
                    moduleTitle: widget.moduleTitle,
                    correct: _correct,
                    total: widget.attempts.length,
                    duration: widget.duration,
                    xpEarned: widget.xpEarned,
                    passed: widget.passed,
                    passThreshold: 70,
                  ),
                  const SizedBox(height: AppDimensions.spaceL),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Corrections',
                        style: AppTextStyles.h2.copyWith(
                          fontSize: 20,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        mistakes == 0 ? 'Aucune erreur' : '$mistakes à revoir',
                        style: AppTextStyles.label.copyWith(
                          fontSize: 12,
                          color: mistakes == 0
                              ? AppColors.success
                              : AppColors.error,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.spaceS),
                  Row(
                    children: [
                      _FilterChip(
                        label: 'Toutes',
                        selected: !_onlyMistakes,
                        onTap: () => setState(() => _onlyMistakes = false),
                      ),
                      const SizedBox(width: AppDimensions.spaceS),
                      _FilterChip(
                        label: 'À revoir',
                        selected: _onlyMistakes,
                        onTap: () => setState(() => _onlyMistakes = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.spaceM),
                  if (indexes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppDimensions.padding),
                      child: Center(
                        child: Text(
                          'Parfait, rien à corriger !',
                          style: AppTextStyles.bodySecondary.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  for (final i in indexes) _buildAttemptCard(c, i),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.padding,
                AppDimensions.spaceS,
                AppDimensions.padding,
                AppDimensions.spaceM,
              ),
              child: Column(
                children: [
                  AppButton(
                    text: 'Retour aux modules',
                    trailingIcon: Icons.arrow_forward,
                    onPressed: () => Navigator.pop(context),
                  ),
                  TextButton(
                    onPressed: _retry,
                    child: const Text('Refaire les exercices'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppPalette c) {
    final passed = widget.passed;

    return Container(
      padding: const EdgeInsets.all(AppDimensions.padding),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: passed ? c.successLight : c.primaryLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              passed ? 'MODULE TERMINÉ !' : 'ENCORE UN EFFORT !',
              style: AppTextStyles.badge.copyWith(
                color: passed ? AppColors.success : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: AppDimensions.spaceM),
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            padding: const EdgeInsets.all(10),
            child: KeepColors(child: Image.asset(
              'assets/images/fox_logo_without_background.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.pets, color: Colors.white, size: 40),
            )),
          ),
          const SizedBox(height: AppDimensions.spaceM),
          Text(
            widget.moduleTitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.h2.copyWith(
              fontSize: 22,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: AppDimensions.spaceS),
          Text(
            passed
                ? 'Bravo ! Le module suivant est débloqué.'
                : 'Il faut au moins 70 % pour débloquer la suite. Relis les '
                'corrections puis réessaie.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary.copyWith(
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: AppDimensions.spaceM),
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  label: 'SCORE',
                  value: '$_percentage%',
                  detail: '($_correct/${widget.attempts.length})',
                ),
              ),
              const SizedBox(width: AppDimensions.spaceS),
              Expanded(
                child: _StatBox(
                  label: 'TEMPS',
                  value: _formatDuration(widget.duration),
                  detail: 'durée de la leçon',
                ),
              ),
              const SizedBox(width: AppDimensions.spaceS),
              Expanded(
                child: _StatBox(
                  label: 'XP GAGNÉS',
                  value: '+${widget.xpEarned}',
                  detail: widget.xpEarned == 0 && widget.attempts.isNotEmpty
                      ? '(déjà obtenus)'
                      : 'XP',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return minutes > 0 ? '${minutes}m ${seconds.toString().padLeft(2, '0')}s' : '${seconds}s';
  }

  Widget _buildAttemptCard(AppPalette c, int index) {
    final attempt = widget.attempts[index];
    final exercise = attempt.exercise;
    final ok = attempt.isCorrect;
    final color = ok ? AppColors.success : AppColors.error;

    final prompt = exercise.isFillBlank && exercise.hint.isNotEmpty
        ? '${exercise.question}\n${exercise.hint}'
        : exercise.question;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppDimensions.paddingSmall),
      padding: const EdgeInsets.all(AppDimensions.spaceM),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ok ? Icons.check_circle : Icons.cancel, color: color),
              const SizedBox(width: AppDimensions.spaceS),
              Expanded(
                child: Text(
                  'Question ${index + 1} · ${_typeName(exercise)}',
                  style: AppTextStyles.label.copyWith(
                    fontSize: 13,
                    color: c.textPrimary,
                  ),
                ),
              ),
              Text(
                ok ? '+$kXpPerCorrect XP' : 'À revoir',
                style: AppTextStyles.label.copyWith(
                  fontSize: 12,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.spaceS),
          Text(
            prompt,
            style: AppTextStyles.body.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppDimensions.spaceS),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppDimensions.spaceM),
            decoration: BoxDecoration(
              color: c.inputFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ok)
                  Text(
                    'Ta réponse : ${attempt.selected}',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.success,
                    ),
                  )
                else ...[
                  Text.rich(
                    TextSpan(
                      style: AppTextStyles.bodySecondary.copyWith(
                        color: c.textSecondary,
                      ),
                      children: [
                        const TextSpan(text: 'Choisi : '),
                        TextSpan(
                          text: attempt.selected,
                          style: const TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Correction : ${exercise.answer}',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.success,
                    ),
                  ),
                ],
                if (exercise.explanation.isNotEmpty) ...[
                  const SizedBox(height: AppDimensions.spaceS),
                  Text(
                    exercise.explanation,
                    style: AppTextStyles.bodySecondary.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                ],
                if (_aiTexts[index] != null) ...[
                  const SizedBox(height: AppDimensions.spaceS),
                  Text(
                    _aiTexts[index]!,
                    style: AppTextStyles.bodySecondary.copyWith(
                      color: c.textPrimary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!ok && kApiConfigured && _aiTexts[index] == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _aiLoading.contains(index)
                    ? null
                    : () => _askAi(index),
                icon: _aiLoading.contains(index)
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

  String _typeName(VocabExercise exercise) {
    switch (exercise.type) {
      case 'fill_blank':
        return 'Phrase à compléter';
      case 'translate':
        return 'Traduction en anglais';
      default:
        return 'Sens du mot';
    }
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final String detail;

  const _StatBox({
    required this.label,
    required this.value,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    return Container(
      padding: const EdgeInsets.all(AppDimensions.spaceM),
      decoration: BoxDecoration(
        color: c.primaryLight,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: AppTextStyles.badge.copyWith(
              fontSize: 11,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTextStyles.h2.copyWith(
              fontSize: 26,
              color: AppColors.primary,
            ),
          ),
          Text(
            detail,
            style: AppTextStyles.bodySecondary.copyWith(
              fontSize: 12,
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : c.inputFill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: AppTextStyles.label.copyWith(
            fontSize: 13,
            color: selected ? Colors.white : c.textPrimary,
          ),
        ),
      ),
    );
  }
}
