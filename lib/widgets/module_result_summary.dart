import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Résumé visuel commun affiché à la fin de chaque entraînement.
class ModuleResultSummary extends StatelessWidget {
  final String moduleTitle;
  final int correct;
  final int total;
  final Duration duration;
  final int xpEarned;
  final bool passed;
  final int passThreshold;

  const ModuleResultSummary({
    super.key,
    required this.moduleTitle,
    required this.correct,
    required this.total,
    required this.duration,
    required this.xpEarned,
    required this.passed,
    this.passThreshold = 70,
  });

  int get percentage => total <= 0 ? 0 : (correct * 100 / total).round();

  String get formattedDuration {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return minutes > 0
        ? '$minutes min ${seconds.toString().padLeft(2, '0')} s'
        : '$seconds s';
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = passed ? AppColors.success : AppColors.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            passed ? Icons.emoji_events_rounded : Icons.refresh_rounded,
            color: statusColor,
            size: 58,
          ),
          const SizedBox(height: 12),
          Text(
            moduleTitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.h2,
          ),
          const SizedBox(height: 6),
          Text(
            passed ? 'Leçon validée !' : 'Continue à t’entraîner',
            textAlign: TextAlign.center,
            style: AppTextStyles.label.copyWith(color: statusColor),
          ),
          const SizedBox(height: 18),
          Text(
            '$percentage%',
            style: AppTextStyles.h1.copyWith(
              fontSize: 46,
              color: statusColor,
            ),
          ),
          Text(
            '$correct / $total bonnes réponses',
            textAlign: TextAlign.center,
            style: AppTextStyles.body,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _ResultStat(label: 'TEMPS', value: formattedDuration)),
              const SizedBox(width: 8),
              Expanded(child: _ResultStat(label: 'XP GAGNÉS', value: '+$xpEarned')),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            passed
                ? 'Ta progression a été enregistrée.'
                : 'Il faut obtenir au moins $passThreshold % pour valider ce module. Tu peux le refaire.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary,
          ),
        ],
      ),
    );
  }
}

class _ResultStat extends StatelessWidget {
  final String label;
  final String value;

  const _ResultStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(label, style: AppTextStyles.badge),
          const SizedBox(height: 5),
          Text(
            value,
            textAlign: TextAlign.center,
            style: AppTextStyles.label,
          ),
        ],
      ),
    );
  }
}


/// Une correction générique, partagée par tous les types de leçons.
class ModuleCorrection {
  final String question;
  final String userAnswer;
  final String correctAnswer;
  final String explanation;
  final bool isCorrect;

  const ModuleCorrection({
    required this.question,
    required this.userAnswer,
    required this.correctAnswer,
    this.explanation = '',
    required this.isCorrect,
  });
}

/// Écran de résultat commun : score, durée, XP, corrections et actions.
class ModuleResultScreen extends StatefulWidget {
  final String moduleTitle;
  final int correct;
  final int total;
  final Duration duration;
  final int xpEarned;
  final bool passed;
  final int passThreshold;
  final List<ModuleCorrection> corrections;
  final VoidCallback? onRetry;

  const ModuleResultScreen({
    super.key,
    required this.moduleTitle,
    required this.correct,
    required this.total,
    required this.duration,
    required this.xpEarned,
    required this.passed,
    this.passThreshold = 70,
    this.corrections = const [],
    this.onRetry,
  });

  @override
  State<ModuleResultScreen> createState() => _ModuleResultScreenState();
}

class _ModuleResultScreenState extends State<ModuleResultScreen> {
  bool _onlyMistakes = false;

  @override
  Widget build(BuildContext context) {
    final mistakes = widget.corrections.where((item) => !item.isCorrect).length;
    final visible = [
      for (var i = 0; i < widget.corrections.length; i++)
        if (!_onlyMistakes || !widget.corrections[i].isCorrect) i,
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  ModuleResultSummary(
                    moduleTitle: widget.moduleTitle,
                    correct: widget.correct,
                    total: widget.total,
                    duration: widget.duration,
                    xpEarned: widget.xpEarned,
                    passed: widget.passed,
                    passThreshold: widget.passThreshold,
                  ),
                  if (widget.corrections.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Corrections', style: AppTextStyles.h2.copyWith(fontSize: 20)),
                        Text(
                          mistakes == 0 ? 'Aucune erreur' : '$mistakes à revoir',
                          style: AppTextStyles.label.copyWith(
                            color: mistakes == 0 ? AppColors.success : AppColors.error,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _ResultFilterChip(
                          label: 'Toutes',
                          selected: !_onlyMistakes,
                          onTap: () => setState(() => _onlyMistakes = false),
                        ),
                        const SizedBox(width: 8),
                        _ResultFilterChip(
                          label: 'À revoir',
                          selected: _onlyMistakes,
                          onTap: () => setState(() => _onlyMistakes = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: Text('Parfait, rien à corriger !')),
                      ),
                    for (final index in visible)
                      _CorrectionCard(index: index, correction: widget.corrections[index]),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Retour aux modules'),
                    ),
                  ),
                  if (widget.onRetry != null)
                    TextButton(
                      onPressed: widget.onRetry,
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
}

class _ResultFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ResultFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.inputFill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: AppTextStyles.label.copyWith(
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _CorrectionCard extends StatelessWidget {
  final int index;
  final ModuleCorrection correction;

  const _CorrectionCard({required this.index, required this.correction});

  @override
  Widget build(BuildContext context) {
    final color = correction.isCorrect ? AppColors.success : AppColors.error;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                correction.isCorrect ? Icons.check_circle : Icons.cancel,
                color: color,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Question ${index + 1}',
                  style: AppTextStyles.label,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(correction.question, style: AppTextStyles.body),
          const SizedBox(height: 8),
          Text(
            'Ta réponse : ${correction.userAnswer.isEmpty ? 'Aucune réponse' : correction.userAnswer}',
            style: AppTextStyles.bodySecondary,
          ),
          if (!correction.isCorrect) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.inputFill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bonne réponse : ${correction.correctAnswer}',
                      style: AppTextStyles.label.copyWith(color: AppColors.success)),
                  if (correction.explanation.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(correction.explanation, style: AppTextStyles.bodySecondary),
                  ],
                ],
              ),
            ),
          ] else if (correction.explanation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(correction.explanation, style: AppTextStyles.bodySecondary),
          ],
        ],
      ),
    );
  }
}
