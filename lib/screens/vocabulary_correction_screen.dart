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
