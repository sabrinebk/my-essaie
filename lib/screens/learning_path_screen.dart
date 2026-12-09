
import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'unit_list_screen.dart';

const Map<String, String> kLevelNames = {
  'A1': 'Débutant',
  'A2': 'Élémentaire',
  'B1': 'Intermédiaire',
  'B2': 'Intermédiaire supérieur',
  'C1': 'Avancé',
  'C2': 'Maîtrise',
};

class LearningPathScreen extends StatefulWidget {
  const LearningPathScreen({super.key});

  @override
  State<LearningPathScreen> createState() =>
      _LearningPathScreenState();
}

class _LearningPathScreenState extends State<LearningPathScreen> {
  final FirestoreService _firestoreService =
      FirestoreService.instance;

  late Future<List<Map<String, dynamic>>> _levelsFuture;

  @override
  void initState() {
    super.initState();
    _loadLevels();
  }

  void _loadLevels() {
    _levelsFuture = _fetchLevels();
  }

  Future<List<Map<String, dynamic>>> _fetchLevels() async {
    final snapshot = await _firestoreService.getLevels();

    final levels = snapshot.docs.map((doc) {
      final data = doc.data();

      return <String, dynamic>{
        'id': doc.id,
        'name': data['name'] as String? ?? doc.id,
        'order': (data['order'] as num?)?.toInt() ?? 0,
        'isLocked': data['isLocked'] == true,
      };
    }).toList();

    levels.sort(
      (a, b) => (a['order'] as int).compareTo(b['order'] as int),
    );

    return levels;
  }

  Future<void> _refreshLevels() async {
    setState(_loadLevels);
    await _levelsFuture;
  }

  void _openLevel(
    BuildContext context,
    Map<String, dynamic> level,
  ) {
    final isLocked = level['isLocked'] == true;

    if (isLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ce niveau est verrouillé. Termine les niveaux précédents.',
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UnitListScreen(
          levelId: level['id'] as String,
          levelName: level['name'] as String,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile?>(
      stream: _firestoreService.profileStream(),
      builder: (context, profileSnapshot) {
        if (profileSnapshot.connectionState ==
            ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                color: AppColors.primary,
              ),
            ),
          );
        }

        final profile = profileSnapshot.data;

        if (profile == null) {
          return const Scaffold(
            body: Center(
              child: Text('Profil utilisateur introuvable.'),
            ),
          );
        }

        final currentLevel =
            (profile.level ?? 'A1').trim().toUpperCase();

        return Scaffold(
          backgroundColor: AppColors.warmBackground,
          appBar: AppBar(
            title: const Text("Parcours d'apprentissage"),
            backgroundColor: AppColors.warmBackground,
            elevation: 0,
          ),
          body: FutureBuilder<List<Map<String, dynamic>>>(
            future: _levelsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primary,
                  ),
                );
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Erreur lors du chargement des niveaux : '
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.error,
                      ),
                    ),
                  ),
                );
              }

              final levels = snapshot.data ?? [];

              if (levels.isEmpty) {
                return const Center(
                  child: Text('Aucun niveau trouvé dans Firestore.'),
                );
              }

              return RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _refreshLevels,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    28,
                  ),
                  children: [
                    // USER LEVEL SUMMARY
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.peach.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.peach,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              currentLevel,
                              style: AppTextStyles.h2.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ton niveau actuel',
                                  style: AppTextStyles.label.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  kLevelNames[currentLevel] ??
                                      currentLevel,
                                  style:
                                      AppTextStyles.bodySecondary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 26),

                    Text(
                      'Tous les niveaux',
                      style: AppTextStyles.h2.copyWith(
                        fontSize: 20,
                      ),
                    ),

                    const SizedBox(height: 14),

                    // FIRESTORE LEVELS
                    ...levels.map((level) {
                      final id = level['id'] as String;
                      final name = level['name'] as String;
                      final isLocked =
                          level['isLocked'] == true;
                      final isCurrent = id == currentLevel;

                      return Padding(
                        padding: const EdgeInsets.only(
                          bottom: 12,
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _openLevel(context, level),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isLocked
                                  ? AppColors.lockedBg
                                  : Colors.white,
                              borderRadius:
                                  BorderRadius.circular(16),
                              border: Border.all(
                                color: isCurrent
                                    ? AppColors.primary
                                    : AppColors.border.withValues(
                                        alpha: 0.6,
                                      ),
                                width: isCurrent ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isLocked
                                        ? AppColors.lockedBg
                                        : AppColors.primaryLight,
                                    borderRadius:
                                        BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    id,
                                    style: AppTextStyles.h2.copyWith(
                                      color: isLocked
                                          ? AppColors.lockedText
                                          : AppColors.primary,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),

                                const SizedBox(width: 14),

                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: AppTextStyles.label
                                            .copyWith(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: isLocked
                                              ? AppColors.lockedText
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        kLevelNames[id] ?? id,
                                        style: AppTextStyles
                                            .bodySecondary
                                            .copyWith(fontSize: 12),
                                      ),
                                      if (isCurrent)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(
                                            top: 5,
                                          ),
                                          child: Text(
                                            'Ton niveau de placement',
                                            style: AppTextStyles.label
                                                .copyWith(
                                              color: AppColors.primary,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),

                                Icon(
                                  isLocked
                                      ? Icons.lock_outline
                                      : Icons.arrow_forward_ios,
                                  size: 18,
                                  color: isLocked
                                      ? AppColors.lockedText
                                      : AppColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
