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

  const ModuleResultSummary({
    super.key,
    required this.moduleTitle,
    required this.correct,
    required this.total,
    required this.duration,
    required this.xpEarned,
    required this.passed,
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
                : 'Il faut obtenir au moins 60 % pour valider ce module. Tu peux le refaire.',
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


/// Page de résultat commune utilisée à la fin des entraînements.
class ModuleResultScreen extends StatelessWidget {
  final String moduleTitle;
  final int correct;
  final int total;
  final Duration duration;
  final int xpEarned;
  final bool passed;

  const ModuleResultScreen({
    super.key,
    required this.moduleTitle,
    required this.correct,
    required this.total,
    required this.duration,
    required this.xpEarned,
    required this.passed,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Résultat de la leçon'),
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ModuleResultSummary(
                moduleTitle: moduleTitle,
                correct: correct,
                total: total,
                duration: duration,
                xpEarned: xpEarned,
                passed: passed,
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Retour à l’unité'),
          ),
        ),
      ),
    );
  }
}
