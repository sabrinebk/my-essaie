
import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class DashboardScreen extends StatelessWidget {
  final UserProfile profile;
  final VoidCallback onLearnTap;

  const DashboardScreen({
    super.key,
    required this.profile,
    required this.onLearnTap,
  });

  @override
  Widget build(BuildContext context) {
    final String userName = profile.name.trim().isEmpty
        ? 'Apprenant'
        : profile.name.trim();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 15),

              // HEADER
              Text(
                'BONJOUR 👋',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primary,
                  letterSpacing: 1.2,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                userName,
                style: AppTextStyles.h1,
              ),

              const SizedBox(height: 8),

              const Text(
                'Prêt à progresser en anglais aujourd’hui ?',
                style: AppTextStyles.bodySecondary,
              ),

              const SizedBox(height: 28),

              // LEVEL CARD
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TON NIVEAU ACTUEL',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Text(
                         profile.level ?? 'Non défini',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 38,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const Spacer(),

                        const Icon(
                          Icons.school_rounded,
                          color: Colors.white,
                          size: 42,
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Continue à apprendre pour atteindre le niveau suivant !',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              Text(
                'TES STATISTIQUES',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primary,
                  letterSpacing: 1,
                ),
              ),

              const SizedBox(height: 14),

              // STATISTICS
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      icon: Icons.stars_rounded,
                      title: 'XP',
                      value: '${profile.xp}',
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: _StatCard(
                      icon: Icons.local_fire_department_rounded,
                      title: 'Série',
                      value: '${profile.streak} jours',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              _StatCard(
                icon: Icons.access_time_rounded,
                title: 'Temps étudié aujourd’hui',
                value: '${profile.todayMinutes} min',
                fullWidth: true,
              ),

              const SizedBox(height: 30),

              // LEARNING SECTION
              Text(
                'CONTINUE TON PARCOURS',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primary,
                  letterSpacing: 1,
                ),
              ),

              const SizedBox(height: 14),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.primary,
                      size: 34,
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Prêt pour ta prochaine leçon ?',
                      style: AppTextStyles.h2,
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Découvre tes unités et continue à améliorer ton anglais.',
                      style: AppTextStyles.bodySecondary,
                    ),

                    const SizedBox(height: 18),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: onLearnTap,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            vertical: 15,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Commencer à apprendre',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final bool fullWidth;

  const _StatCard({
    required this.icon,
    required this.title,
    required this.value,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AppColors.primary,
            size: 28,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodySecondary,
                ),

                const SizedBox(height: 5),

                Text(
                  value,
                  style: AppTextStyles.h2,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
