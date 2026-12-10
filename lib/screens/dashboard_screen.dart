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

  int _dailyGoal() {
    final value = profile.settings['dailyGoalMinutes'] ??
        profile.settings['dailyGoal'] ??
        20;
    if (value is num) return value.toInt().clamp(1, 240).toInt();
    return int.tryParse(value.toString())?.clamp(1, 240).toInt() ?? 20;
  }

  int _skillScore(String key) {
    final value = profile.skill(key);
    return value.clamp(0, 100).toInt();
  }

  @override
  Widget build(BuildContext context) {
    final userName = profile.name.trim().isEmpty
        ? 'Apprenant'
        : profile.name.trim();
    final goal = _dailyGoal();
    final goalRatio = (profile.todayMinutes / goal).clamp(0.0, 1.0).toDouble();
    final totalLessons = profile.completedLessons.length;
    final level = (profile.level ?? '').trim().isEmpty
        ? 'À définir'
        : profile.level!.trim();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          children: [
            Text(
              'BONJOUR 👋',
              style: AppTextStyles.label.copyWith(
                color: AppColors.primary,
                letterSpacing: 1.1,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              userName,
              style: AppTextStyles.h1.copyWith(
                fontSize: 28,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Prêt à faire de nouveaux progrès aujourd’hui ?',
              style: AppTextStyles.bodySecondary,
            ),
            const SizedBox(height: 22),

            // Objectif quotidien
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.flag_rounded,
                          color: AppColors.primary, size: 21),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('Objectif quotidien',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      Text(
                        '${(goalRatio * 100).round()}%',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Text(
                    '${profile.todayMinutes} min étudiées sur ${goal} min',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(
                      value: goalRatio,
                      minHeight: 9,
                      backgroundColor: AppColors.primaryLight,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Statistiques rapides
            Row(
              children: [
                Expanded(
                  child: _QuickStat(
                    icon: Icons.bolt_rounded,
                    title: 'Points XP',
                    value: '${profile.xp}',
                    color: AppColors.warning,
                    tint: AppColors.warningLight,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickStat(
                    icon: Icons.local_fire_department_rounded,
                    title: 'Série',
                    value: '${profile.streak} jours',
                    color: AppColors.error,
                    tint: AppColors.errorLight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  _IconTile(
                    icon: Icons.menu_book_rounded,
                    color: AppColors.teal,
                    background: AppColors.tealLight,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Leçons terminées',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            )),
                        SizedBox(height: 3),
                        Text('Ton parcours avance !',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  Text(
                    '$totalLessons',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Activité suivante
            _Panel(
              color: AppColors.surfaceSoft,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.auto_awesome_rounded,
                        color: AppColors.primary, size: 25),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('À poursuivre',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            )),
                        SizedBox(height: 4),
                        Text('Une nouvelle activité t’attend',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded,
                      color: AppColors.primary, size: 16),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Carte du niveau et accès au parcours
            Container(
              padding: const EdgeInsets.all(21),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryGlow, AppColors.primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.22),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TON NIVEAU ACTUEL',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          level,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Icon(Icons.school_rounded,
                          color: Colors.white, size: 38),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Continue ton parcours pour atteindre le niveau suivant.',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 17),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: onLearnTap,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryDark,
                        elevation: 0,
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Continuer à apprendre',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('TES COMPÉTENCES',
                    style: AppTextStyles.h2.copyWith(fontSize: 18)),
                TextButton(
                  onPressed: onLearnTap,
                  child: const Text('Voir le parcours'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _SkillRow(
              title: 'Compréhension',
              score: _skillScore('comprehension'),
              icon: Icons.menu_book_rounded,
              color: AppColors.teal,
            ),
            _SkillRow(
              title: 'Grammaire',
              score: _skillScore('grammar'),
              icon: Icons.extension_rounded,
              color: AppColors.warning,
            ),
            _SkillRow(
              title: 'Vocabulaire',
              score: _skillScore('vocabulary'),
              icon: Icons.translate_rounded,
              color: AppColors.pink,
            ),
            _SkillRow(
              title: 'Écoute',
              score: _skillScore('listening'),
              icon: Icons.headphones_rounded,
              color: AppColors.purple,
            ),
            _SkillRow(
              title: 'Expression orale',
              score: _skillScore('speaking'),
              icon: Icons.record_voice_over_rounded,
              color: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;

  const _Panel({
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(17),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3D281B).withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;

  const _IconTile({
    required this.icon,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 43,
      height: 43,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}

class _QuickStat extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;
  final Color tint;

  const _QuickStat({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
      child: Row(
        children: [
          _IconTile(icon: icon, color: color, background: tint),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    )),
                const SizedBox(height: 3),
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkillRow extends StatelessWidget {
  final String title;
  final int score;
  final IconData icon;
  final Color color;

  const _SkillRow({
    required this.title,
    required this.score,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text('$score%',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                  )),
            ],
          ),
          const SizedBox(height: 11),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 7,
              backgroundColor: color.withValues(alpha: 0.13),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
