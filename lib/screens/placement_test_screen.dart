import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../data/seed_content.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';

/// Test de positionnement : 15 questions (3 par niveau A1→C1), niveau estimé à la fin.
class PlacementTestScreen extends StatefulWidget {
  const PlacementTestScreen({super.key});

  @override
  State<PlacementTestScreen> createState() => _PlacementTestScreenState();
}

class _PlacementTestScreenState extends State<PlacementTestScreen> {
  int _index = 0;
  int? _selected;
  final Map<String, List<bool>> _results = {for (final l in kLevels) l: []};
  String? _finalLevel;

  /// Niveau = plus haut palier réussi à ≥ 60 %, on s'arrête au premier échec.
  String _computeLevel() {
    var reached = 'A1';
    for (final lvl in kLevels) {
      final r = _results[lvl]!;
      if (r.isEmpty) break;
      if (r.where((e) => e).length / r.length >= 0.6) {
        reached = lvl;
      } else {
        break;
      }
    }
    return reached;
  }

  Future<void> _next() async {
    final q = placementQuestions[_index];
    _results[q.level]!.add(_selected == q.answerIndex);
    if (_index == placementQuestions.length - 1) {
      // Le niveau est enregistré seulement au clic sur « Commencer » :
      // AuthGate (qui écoute Firestore) bascule alors vers l'accueil.
      setState(() => _finalLevel = _computeLevel());
    } else {
      setState(() { _index++; _selected = null; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_finalLevel != null) return _ResultView(level: _finalLevel!);
    final q = placementQuestions[_index];
    return Scaffold(
      appBar: AppBar(title: Text('Test de niveau  ${_index + 1}/${placementQuestions.length}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.padding),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LinearProgressIndicator(
              value: (_index + 1) / placementQuestions.length,
              color: AppColors.primary,
              backgroundColor: AppColors.primaryLight,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: AppDimensions.spaceXL),
            Text(q.prompt, style: AppTextStyles.h2),
            const SizedBox(height: AppDimensions.spaceL),
            for (var i = 0; i < q.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.spaceS),
                child: _OptionTile(
                  text: q.options[i],
                  selected: _selected == i,
                  onTap: () => setState(() => _selected = i),
                ),
              ),
            const Spacer(),
            AppButton(
              text: _index == placementQuestions.length - 1 ? 'Voir mon niveau' : 'Suivant',
              onPressed: _selected == null ? null : _next,
            ),
          ]),
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  const _OptionTile({required this.text, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppDimensions.spaceM),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight : AppColors.surface,
            border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: 2),
            borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
          ),
          child: Text(text, style: AppTextStyles.body),
        ),
      );
}

class _ResultView extends StatelessWidget {
  final String level;
  const _ResultView({required this.level});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.padding),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.emoji_events, size: 90, color: AppColors.primary),
              const SizedBox(height: AppDimensions.spaceL),
              Text('Ton niveau estimé', style: AppTextStyles.bodySecondary),
              Text(level, style: AppTextStyles.h1.copyWith(fontSize: 72, color: AppColors.primary)),
              const SizedBox(height: AppDimensions.spaceM),
              Text('Ton parcours est maintenant personnalisé !',
                  textAlign: TextAlign.center, style: AppTextStyles.body),
              const SizedBox(height: AppDimensions.spaceXL),
              AppButton(
                text: 'Commencer',
                trailingIcon: Icons.arrow_forward,
                onPressed: () => FirestoreService.instance.saveLevel(level),
              ),
            ]),
          ),
        ),
      );
}
