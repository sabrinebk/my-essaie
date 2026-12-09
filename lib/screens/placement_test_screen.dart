import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../data/seed_content.dart';
import '../models/placement_result.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';
import 'placement_result_screen.dart';

/// Test de positionnement : 20 questions (4 par niveau A1→C1).
class PlacementTestScreen extends StatefulWidget {
  const PlacementTestScreen({super.key});

  @override
  State<PlacementTestScreen> createState() => _PlacementTestScreenState();
}

class _PlacementTestScreenState extends State<PlacementTestScreen> {
  int _index = 0;
  int? _selected;

  final Map<String, List<bool>> _results = {
    for (final level in kLevels) level: [],
  };

  final List<PlacementAnswer> _answers = [];

  String? _finalLevel;

  /// Niveau = plus haut palier réussi à ≥ 60 %.
  /// On s'arrête au premier échec.
  String _computeLevel() {
    var reached = 'A1';

    for (final level in kLevels) {
      final results = _results[level]!;

      if (results.isEmpty) break;

      final score =
          results.where((correct) => correct).length / results.length;

      if (score >= 0.6) {
        reached = level;
      } else {
        break;
      }
    }

    return reached;
  }

  Future<void> _next() async {
    if (_selected == null) return;

    final question = placementQuestions[_index];

    _results[question.level]!.add(
      _selected == question.answerIndex,
    );

    _answers.add(
      PlacementAnswer(question: question, selectedIndex: _selected!),
    );

    if (_index == placementQuestions.length - 1) {
      setState(() {
        _finalLevel = _computeLevel();
      });
    } else {
      setState(() {
        _index++;
        _selected = null;
      });
    }
  }

  /// Recommence le test depuis la première question.
  void _retake() {
    setState(() {
      _index = 0;
      _selected = null;
      _finalLevel = null;
      _answers.clear();

      for (final level in kLevels) {
        _results[level]!.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_finalLevel != null) {
      return PlacementResultView(
        level: _finalLevel!,
        answers: List<PlacementAnswer>.unmodifiable(_answers),
        onRetake: _retake,
      );
    }

    final c = AppPalette.of(context);
    final total = placementQuestions.length;
    final question = placementQuestions[_index];
    final progress = (_index + 1) / total;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppDimensions.spaceM),
              Text(
                'Test de niveau',
                style: AppTextStyles.h1.copyWith(
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: AppDimensions.spaceM),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  color: AppColors.primary,
                  backgroundColor: c.primaryLight,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: AppDimensions.spaceS),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Question ${_index + 1} sur $total',
                  style: AppTextStyles.bodySecondary.copyWith(
                    fontSize: 13,
                    color: c.textSecondary,
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '${(progress * 100).round()}%',
                  style: AppTextStyles.label.copyWith(
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: AppDimensions.spaceL),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppDimensions.spaceL),
                decoration: BoxDecoration(
                  color: c.primaryLight,
                  borderRadius: BorderRadius.circular(
                    AppDimensions.borderRadius,
                  ),
                  border: Border.all(color: AppColors.primary),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Complète la phrase',
                      style: AppTextStyles.badge.copyWith(
                        fontSize: 11,
                        letterSpacing: 0,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.spaceM),
                    Text(
                      question.prompt,
                      style: AppTextStyles.h2.copyWith(
                        fontSize: 20,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.spaceM),
              Expanded(
                child: ListView(
                  children: [
                    for (var i = 0; i < question.options.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppDimensions.spaceS,
                        ),
                        child: _OptionTile(
                          text: question.options[i],
                          selected: _selected == i,
                          onTap: () {
                            setState(() {
                              _selected = i;
                            });
                          },
                        ),
                      ),
                  ],
                ),
              ),
              AppButton(
                text: _index == total - 1 ? 'Voir mon niveau' : 'Suivant',
                trailingIcon: Icons.arrow_forward,
                onPressed: _selected == null ? null : _next,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _OptionTile({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppDimensions.spaceM),
        decoration: BoxDecoration(
          color: selected ? c.primaryLight : c.surface,
          border: Border.all(
            color: selected ? AppColors.primary : c.border,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(
            AppDimensions.borderRadius,
          ),
        ),
        child: Text(
          text,
          style: AppTextStyles.body.copyWith(color: c.textPrimary),
        ),
      ),
    );
  }
}
