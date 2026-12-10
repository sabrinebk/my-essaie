import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../data/learning_units.dart';
import '../models/learning.dart';
import '../models/user_profile.dart';
import '../services/firestore_service.dart';
import '../services/path_logic.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'unit_screen.dart';

const Map<String, String> kLevelNames = {
  'A1': 'Débutant',
  'A2': 'Élémentaire',
  'B1': 'Intermédiaire',
  'B2': 'Intermédiaire supérieur',
  'C1': 'Avancé',
};

/// Parcours personnalisé organisé par niveaux CEFR et par unités.
class LearningPathScreen extends StatelessWidget {
  const LearningPathScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile?>(
      stream: FirestoreService.instance.profileStream(),
      builder: (context, snap) {
        final p = snap.data;
        if (p == null) {
          return const Scaffold(body: Center(child: CircularProgressIndicator(color: AppColors.primary)));
        }
        return _PathView(profile: p);
      },
    );
  }
}

class _PathView extends StatelessWidget {
  final UserProfile profile;
  const _PathView({required this.profile});

  @override
  Widget build(BuildContext context) {
    final level = profile.level ?? 'A1';
    final rec = PathLogic.recommended(profile);
    return Scaffold(
      backgroundColor: AppColors.warmBackground,
      appBar: AppBar(title: const Text("Parcours d'apprentissage"), backgroundColor: AppColors.warmBackground),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        // Résumé personnalisé
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.peach.withValues(alpha: 0.6)),
          ),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.peach, borderRadius: BorderRadius.circular(14)),
              child: Text(level, style: AppTextStyles.h2.copyWith(color: AppColors.primary)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ton niveau : ${kLevelNames[level]}',
                    style: AppTextStyles.label.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('Prochaine unité conseillée : ${rec.number}. ${rec.title}',
                    style: AppTextStyles.bodySecondary.copyWith(fontSize: 12)),
              ]),
            ),
          ]),
        ),
        for (final lvl in kLevels) ...[
          const SizedBox(height: 22),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
              child: Text(lvl,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
            const SizedBox(width: 10),
            Text(kLevelNames[lvl]!, style: AppTextStyles.h2.copyWith(fontSize: 17, fontWeight: FontWeight.w800)),
            if (lvl == level) ...[
              const SizedBox(width: 8),
              Text('← toi', style: AppTextStyles.label.copyWith(color: AppColors.primary, fontSize: 12)),
            ],
          ]),
          const SizedBox(height: 10),
          for (final u in unitsForLevel(lvl))
            _UnitCard(
              unit: u,
              profile: profile,
              locked: !PathLogic.isUnlocked(profile, learningUnits.indexOf(u)),
              recommended: u.id == rec.id,
            ),
        ],
      ]),
    );
  }
}

class _UnitCard extends StatelessWidget {
  final LearningUnit unit;
  final UserProfile profile;
  final bool locked;
  final bool recommended;
  const _UnitCard({required this.unit, required this.profile, required this.locked, required this.recommended});

  @override
  Widget build(BuildContext context) {
    final prog = PathLogic.progress(profile, unit);
    final complete = PathLogic.isComplete(profile, unit);
    final comp = profile.comprehension(unit.id);
    final shadow = profile.shadowDone(unit.id).length;

    Widget chip(IconData i, String t, bool ok) => Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 15, color: ok ? AppColors.success : AppColors.textHint),
            const SizedBox(width: 3),
            Text(t, style: TextStyle(fontSize: 12, color: ok ? AppColors.success : AppColors.textHint)),
          ]),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: locked
            ? () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Termine l\'unité précédente pour débloquer celle-ci.')))
            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => UnitScreen(unitId: unit.id))),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: locked ? AppColors.lockedBg : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: recommended ? AppColors.primary : AppColors.border.withValues(alpha: 0.6),
                width: recommended ? 2 : 1),
          ),
          child: Column(children: [
            Row(children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: complete ? AppColors.successLight : AppColors.primaryLight,
                child: complete
                    ? const Icon(Icons.check, color: AppColors.success)
                    : Text('${unit.number}',
                        style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(unit.title,
                      style: AppTextStyles.label.copyWith(
                          fontSize: 16, fontWeight: FontWeight.w800,
                          color: locked ? AppColors.lockedText : null)),
                  Text(unit.subtitle, style: AppTextStyles.bodySecondary.copyWith(fontSize: 12)),
                ]),
              ),
              if (recommended && !locked)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
                  child: const Text('Conseillé',
                      style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              Icon(locked ? Icons.lock : Icons.chevron_right, color: AppColors.lockedText),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              chip(Icons.headphones, 'Écoute', profile.listeningDone(unit.id)),
              chip(Icons.quiz_outlined, comp > 0 ? '$comp%' : 'Quiz', comp >= 60),
              chip(Icons.mic_none, '$shadow/${unit.seeds.length}', shadow >= 3),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: prog,
                minHeight: 6,
                color: complete ? AppColors.success : AppColors.primary,
                backgroundColor: AppColors.barBg,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
