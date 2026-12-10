import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import '../services/firestore_service.dart';
import 'unit_details_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class DashboardScreen extends StatelessWidget {
  final UserProfile profile;
  final VoidCallback onViewPath;

  const DashboardScreen({
    super.key,
    required this.profile,
    required this.onViewPath,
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

              // HEADER — design conservé de la première version.
              Text(
                'BONJOUR 👋',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primary,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(userName, style: AppTextStyles.h1),
              const SizedBox(height: 8),
              const Text(
                'Prêt à progresser en anglais aujourd’hui ?',
                style: AppTextStyles.bodySecondary,
              ),
              const SizedBox(height: 28),

              // CARTE DU NIVEAU — conservée avec son fond orange.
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
                      style: TextStyle(color: Colors.white, fontSize: 13),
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

              // STATISTIQUES — XP, série et progression personnelle depuis Firestore.
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      icon: Icons.stars_rounded,
                      title: 'XP',
                      value: profile.xp.toString(),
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
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseAuth.instance.currentUser == null
                    ? null
                    : FirebaseFirestore.instance
                        .collection('users')
                        .doc(FirebaseAuth.instance.currentUser!.uid)
                        .snapshots(),
                builder: (context, snapshot) {
                  final data = snapshot.data?.data() ?? <String, dynamic>{};
                  final completedModules =
                      (data['completedModules'] as List?)?.length ?? 0;
                  final completedUnits =
                      (data['completedUnits'] as List?)?.length ?? 0;
                  final completedQuizzes =
                      (data['completedLevelQuizzes'] as List?)?.length ?? 0;
                  final todayMinutes =
                      (data['todayMinutes'] as num?)?.toInt() ??
                          profile.todayMinutes;

                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              icon: Icons.menu_book_rounded,
                              title: 'Modules validés',
                              value: completedModules.toString(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.check_circle_outline_rounded,
                              title: 'Unités terminées',
                              value: completedUnits.toString(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              icon: Icons.quiz_outlined,
                              title: 'Quiz de niveau',
                              value: completedQuizzes.toString(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              icon: Icons.access_time_rounded,
                              title: 'Aujourd’hui',
                              value: '$todayMinutes min',
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 30),

              // APPRENTISSAGE — carte de la V1, avec la prochaine unité de la V2.
              Text(
                'CONTINUE TON PARCOURS',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primary,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 14),
              FutureBuilder<Map<String, dynamic>?>(
                future: FirestoreService.instance.getNextIncompleteUnit(),
                builder: (context, snapshot) {
                  final next = snapshot.data;
                  final canContinue = next != null;

                  return Container(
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
                          'Continuer à apprendre',
                          style: AppTextStyles.h2,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          snapshot.connectionState == ConnectionState.waiting
                              ? 'Recherche de ta prochaine unité…'
                              : canContinue
                                  ? "${next['title']} • ${next['levelName']}"
                                  : 'Toutes les unités accessibles sont terminées.',
                          style: AppTextStyles.bodySecondary,
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: canContinue
                                ? () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => UnitDetailsScreen(
                                          unitTitle: next['title'].toString(),
                                          unitNumber: next['number'].toString(),
                                          unitId: next['unitId'].toString(),
                                          levelId: next['levelId'].toString(),
                                          levelName:
                                              next['levelName'].toString(),
                                        ),
                                      ),
                                    );
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor:
                                  AppColors.primary.withValues(alpha: 0.35),
                              disabledForegroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              snapshot.connectionState == ConnectionState.waiting
                                  ? 'Chargement...'
                                  : canContinue
                                      ? 'Continuer à apprendre'
                                      : 'Parcours terminé',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 30),

              // COMPÉTENCES — ajoutées depuis la deuxième version.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'TES COMPÉTENCES',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.primary,
                      letterSpacing: 1,
                    ),
                  ),
                  TextButton(
                    onPressed: onViewPath,
                    child: const Text('Voir le parcours'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FutureBuilder<Map<String, Map<String, int>>>(
                future: FirestoreService.instance.getSkillUnitStats(),
                builder: (context, snapshot) {
                  final skillStats =
                      snapshot.data ?? const <String, Map<String, int>>{};
                  return Column(
                    children: [
                      _SkillRow(
                        title: 'Grammaire',
                        stats: skillStats['grammar'],
                        icon: Icons.extension_rounded,
                        color: AppColors.warning,
                      ),
                      _SkillRow(
                        title: 'Vocabulaire',
                        stats: skillStats['vocabulary'],
                        icon: Icons.translate_rounded,
                        color: AppColors.pink,
                      ),
                      _SkillRow(
                        title: 'Écoute',
                        stats: skillStats['listening'],
                        icon: Icons.headphones_rounded,
                        color: AppColors.purple,
                      ),
                      _SkillRow(
                        title: 'Expression orale',
                        stats: skillStats['speaking'],
                        icon: Icons.record_voice_over_rounded,
                        color: AppColors.primary,
                      ),
                    ],
                  );
                },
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
          Icon(icon, color: AppColors.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.bodySecondary),
                const SizedBox(height: 5),
                Text(value, style: AppTextStyles.h2),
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
  final Map<String, int>? stats;
  final IconData icon;
  final Color color;

  const _SkillRow({
    required this.title,
    required this.stats,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final total = stats?['total'] ?? 0;
    final completed = stats?['completed'] ?? 0;
    final score = total == 0
        ? 0
        : ((completed * 100) / total).round().clamp(0, 100);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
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
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '$score%',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 7,
              backgroundColor: color.withValues(alpha: 0.13),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '$completed / $total unités terminées',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
