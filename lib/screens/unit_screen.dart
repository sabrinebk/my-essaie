import 'package:material_ui/material_ui.dart';

import '../data/learning_units.dart';
import '../models/learning.dart';
import '../models/user_profile.dart';
import '../services/firestore_service.dart';
import '../services/path_logic.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

import 'comprehension_screen.dart';
import 'listening_lesson_screen.dart';
import 'shadowing_screen.dart';
import '../theme/app_theme.dart';

/// Detail d'une unité.
///
/// Parcours:
/// 1. Leçon d'écoute
/// 2. Compréhension
/// 3. Voice Shadowing
class UnitScreen extends StatelessWidget {
  final String unitId;

  const UnitScreen({
    super.key,
    required this.unitId,
  });

  @override
  Widget build(BuildContext context) {
    final unit = learningUnits.firstWhere(
          (u) => u.id == unitId,
    );

    return StreamBuilder<UserProfile?>(
      stream: FirestoreService.instance.profileStream(),
      builder: (context, snap) {
        final profile = snap.data;

        if (profile == null) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                color: AppColors.primary,
              ),
            ),
          );
        }

        return _UnitView(
          unit: unit,
          profile: profile,
        );
      },
    );
  }
}

class _UnitView extends StatelessWidget {
  final LearningUnit unit;
  final UserProfile profile;

  const _UnitView({
    required this.unit,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    final comprehension = profile.comprehension(unit.id);
    final shadowDone = profile.shadowDone(unit.id);
    final progress = PathLogic.progress(profile, unit);

    void open(Widget screen) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => screen,
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.warmBackground,

      appBar: AppBar(
        title: Text('Unité ${unit.number}'),
        backgroundColor: AppColors.warmBackground,
        elevation: 0,
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          20,
          4,
          20,
          28,
        ),
        children: [
          // ==========================================================
          // HEADER
          // ==========================================================

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFB394),
                  Color(0xFFFF6A2B),
                  Color(0xFFFF5A14),
                ],
                stops: [
                  0,
                  0.35,
                  1,
                ],
              ),
            ),

            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Niveau ${unit.level} – Unité ${unit.number}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        unit.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        unit.subtitle,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),

                      const SizedBox(height: 14),

                      ClipRRect(
                        borderRadius:
                        BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          color: Colors.white,
                          backgroundColor:
                          Colors.white.withValues(
                            alpha: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                KeepColors(child: Image.asset(
                  'assets/images/welcome_page_2.webp',
                  width: 88,
                  height: 88,
                )),
              ],
            ),
          ),

          const SizedBox(height: 20),

          Text(
            'Étapes',
            style: AppTextStyles.h2.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 10),

          // ==========================================================
          // LISTENING
          // ==========================================================

          _Step(
            icon: Icons.headphones,
            color: AppColors.purple,
            light: AppColors.purpleLight,
            title: "Leçon d'écoute",
            subtitle:
            'Écoute « ${unit.passageTitle} », '
                'apprends le vocabulaire, '
                'remets les mots dans l\'ordre',
            done: profile.listeningDone(unit.id),
            badge: profile.listeningDone(unit.id)
                ? 'Fait'
                : null,

            onTap: () {
              open(
                ListeningLessonScreen(
                  unit: unit,
                ),
              );
            },
          ),

          // ==========================================================
          // COMPREHENSION
          // ==========================================================

          _Step(
            icon: Icons.quiz_outlined,
            color: AppColors.teal,
            light: AppColors.tealLight,
            title: 'Exercices de compréhension',
            subtitle:
            'Écoute le texte puis réponds à 3 questions',
            done: comprehension >= 60,
            badge: comprehension > 0
                ? 'Meilleur : $comprehension%'
                : null,

            onTap: () {
              open(
                ComprehensionScreen(
                  unit: unit,
                ),
              );
            },
          ),

          // ==========================================================
          // SHADOWING
          // ==========================================================

          _Step(
            icon: Icons.mic_none,
            color: AppColors.primary,
            light: AppColors.peach,
            title: 'Voice Shadowing',
            subtitle:
            '${unit.seeds.length} textes de séries à répéter '
                '· mots verts / rouges',
            done: shadowDone.length >= 3,
            badge:
            '${shadowDone.length}/${unit.seeds.length}',

            onTap: () {
              open(
                ShadowingScreen(
                  texts: unit.shadowing,
                  doneIds: shadowDone,
                  title: 'Unité ${unit.number}',
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color light;
  final String title;
  final String subtitle;
  final bool done;
  final String? badge;
  final VoidCallback onTap;

  const _Step({
    required this.icon,
    required this.color,
    required this.light,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 10,
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,

        child: Container(
          padding: const EdgeInsets.all(14),

          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),

            border: Border.all(
              color: done
                  ? AppColors.success
                  : AppColors.border.withValues(
                alpha: 0.6,
              ),
            ),
          ),

          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,

                decoration: BoxDecoration(
                  color: light,
                  borderRadius:
                  BorderRadius.circular(12),
                ),

                child: Icon(
                  icon,
                  color: color,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style:
                      AppTextStyles.label.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      subtitle,
                      style:
                      AppTextStyles.bodySecondary
                          .copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Column(
                children: [
                  Icon(
                    done
                        ? Icons.check_circle
                        : Icons.chevron_right,
                    color: done
                        ? AppColors.success
                        : AppColors.textHint,
                  ),

                  if (badge != null)
                    Text(
                      badge!,
                      style: TextStyle(
                        fontSize: 11,
                        color: done
                            ? AppColors.success
                            : AppColors.textHint,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}