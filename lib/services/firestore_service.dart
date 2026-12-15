import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/unit_model.dart';
import '../models/module_model.dart' as module;
import '../models/user_profile.dart';
import 'api_service.dart';

class FirestoreService {
  FirestoreService();

  static final FirestoreService instance = FirestoreService();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) {
    return _db.collection('users').doc(uid);
  }

  String? get _currentUid => FirebaseAuth.instance.currentUser?.uid;

  // ==========================================
  // CREATE PROFILE
  // ==========================================

  Future<void> createProfile({
    required String name,
    required String email,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Utilisateur non connecté.');
    }

    await _userDoc(user.uid).set({
      'name': name,
      'email': email,
      'avatar': '',
      'profileSetupCompleted': false,
      'placementCompleted': false,
      'level': null,
      'xp': 0,
      'streak': 0,
      'todayMinutes': 0,
      'badges': [],
      'skills': {},
      'comprehension': {},
      'shadowingDone': {},
      'completedModules': [],
      'completedUnits': [],
      'completedLevelQuizzes': [],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // WATCH PROFILE
  // ==========================================

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchUserProfile(
    String uid,
  ) {
    return _userDoc(uid).snapshots();
  }

  Stream<UserProfile?> profileStream() {
    final uid = _currentUid;

    if (uid == null) {
      return Stream<UserProfile?>.value(null);
    }

    return _userDoc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }

      return UserProfile.fromMap(uid, snapshot.data()!);
    });
  }

  // ==========================================
  // PROFILE SETUP
  // ==========================================

  Future<void> saveProfileSetup({
    required String nickname,
    required String avatar,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Utilisateur non connecté.');
    }

    await _userDoc(user.uid).set({
      'name': nickname,
      'email': user.email ?? '',
      'avatar': avatar,
      'profileSetupCompleted': true,
      'placementCompleted': false,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // SAVE PLACEMENT LEVEL (USER-SCOPED ACCESS)
  // ==========================================

  static const Map<String, int> _levelOrder = {
    'A1': 1, 'A2': 2, 'B1': 3, 'B2': 4, 'C1': 5, 'C2': 6,
  };

  String _unitKey(String levelId, String unitId) =>
      '${levelId.toUpperCase()}/$unitId';

  String _moduleKey(String levelId, String unitId, String moduleId) =>
      '${levelId.toUpperCase()}/$unitId/$moduleId';

  Future<Map<String, dynamic>> _currentProgress() async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Utilisateur non connecté.');
    final snapshot = await _userDoc(uid).get();
    final data = snapshot.data() ?? <String, dynamic>{};
    final rawModules = data['completedModules'];
    final rawUnits = data['completedUnits'];
    return {
      'level': (data['level'] as String? ?? 'A1').toUpperCase(),
      'completedModules': rawModules is List
          ? rawModules.map((e) => e.toString()).toSet()
          : <String>{},
      'completedUnits': rawUnits is List
          ? rawUnits.map((e) => e.toString()).toSet()
          : <String>{},
    };
  }

  Future<Set<String>> _completedUnitKeysFromModules(
    String levelId,
    Set<String> completedModules,
    Set<String> completedUnits,
  ) async {
    // The backend records completedUnits after validating every module.
    // Respect that authoritative progress as well as the module-derived
    // fallback, so a unit is not shown as locked when its server-side
    // completion has already been persisted.
    final completedKeys = completedUnits
        .where((key) => key.startsWith('${levelId.toUpperCase()}/'))
        .toSet();

    final snapshot = await _db.collection('levels')
        .doc(levelId).collection('units').get();
    for (final unit in snapshot.docs) {
      final modules = await unit.reference.collection('modules').get();
      final allModulesDone = modules.docs.isNotEmpty && modules.docs.every(
        (doc) => completedModules.contains(_moduleKey(levelId, unit.id, doc.id)),
      );
      if (allModulesDone) {
        completedKeys.add(_unitKey(levelId, unit.id));
      }
    }
    return completedKeys;
  }

  Future<bool> _isPreviousLevelCompleted(String levelId) async {
    final rank = _levelOrder[levelId.toUpperCase()];
    if (rank == null || rank <= 1) return false;
    final previousLevel = _levelOrder.entries
        .firstWhere((entry) => entry.value == rank - 1)
        .key;
    final progress = await _currentProgress();
    final completedModules = progress['completedModules'] as Set<String>;
    final completedUnitKeys =
        await _completedUnitKeysFromModules(\n          previousLevel,\n          completedModules,\n          progress['completedUnits'] as Set<String>,\n        );
    final snapshot = await _db.collection('levels')
        .doc(previousLevel).collection('units').get();
    if (snapshot.docs.isEmpty) return false;
    final allUnitsDone = snapshot.docs.every(
      (doc) => completedUnitKeys.contains(_unitKey(previousLevel, doc.id)),
    );
    if (!allUnitsDone) return false;
    final profile = await _userDoc(_currentUid!).get();
    final profileData = profile.data() ?? <String, dynamic>{};
    final completedQuizzes = (profileData['completedLevelQuizzes'] as List? ?? [])
        .map((value) => value.toString().toUpperCase()).toSet();
    final results = profileData['levelQuizResults'];
    final result = results is Map ? results[previousLevel] : null;
    final percentage = result is Map ? (result['percentage'] as num?)?.toDouble() : null;
    return completedQuizzes.contains(previousLevel) &&
        percentage != null && percentage >= 70;
  }

  Future<bool> _isLevelCompleted(String levelId) async {
    final progress = await _currentProgress();
    final completedModules = progress['completedModules'] as Set<String>;
    final completedUnitKeys =
        await _completedUnitKeysFromModules(\n          levelId,\n          completedModules,\n          progress['completedUnits'] as Set<String>,\n        );
    final snapshot = await _db.collection('levels')
        .doc(levelId).collection('units').get();
    final allUnitsDone = snapshot.docs.isNotEmpty &&
        snapshot.docs.every(
          (doc) => completedUnitKeys.contains(_unitKey(levelId, doc.id)),
        );
    return allUnitsDone && await hasCompletedLevelQuiz(levelId);
  }


  Future<void> saveLevel(String level) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Utilisateur non connecté.');
    final selectedLevel = level.trim().toUpperCase();
    if (!_levelOrder.containsKey(selectedLevel)) {
      throw Exception('Niveau invalide : $level');
    }

    // Les verrous sont calculés par apprenant à partir de son placement
    // et de sa progression. Ne jamais modifier les documents partagés
    // levels/* : cela affecterait tous les autres utilisateurs.
    await _userDoc(uid).set({
      'level': selectedLevel,
      'placementCompleted': true,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Niveaux accessibles pour l'utilisateur connecté.
  /// Les niveaux jusqu'au placement sont accessibles; les suivants
  /// s'ouvrent uniquement après validation complète du niveau précédent.
  Future<List<Map<String, dynamic>>> getLevelsWithAccess() async {
    final progress = await _currentProgress();
    final placement = progress['level'] as String;
    final placementRank = _levelOrder[placement] ?? 1;
    final snapshot = await _db.collection('levels').get();
    final levels = <Map<String, dynamic>>[];

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final id = doc.id.toUpperCase();
      final rank = _levelOrder[id];
      if (rank == null) continue;
      final unlocked = rank <= placementRank ||
          await _isPreviousLevelCompleted(id);
      levels.add({
        'id': doc.id,
        'name': data['name']?.toString() ?? doc.id,
        'order': (data['order'] as num?)?.toInt() ?? rank,
        'isLocked': !unlocked,
        'isCompleted': await _isLevelCompleted(id),
      });
    }
    levels.sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
    return levels;
  }

// STUDY TIME
  // ==========================================

  Future<bool> hasCompletedLevelQuiz(String levelId) async {
    final uid = _currentUid;
    if (uid == null) return false;
    final snapshot = await _userDoc(uid).get();
    final completed = (snapshot.data()?['completedLevelQuizzes'] as List? ?? [])
        .map((value) => value.toString().toUpperCase()).toSet();
    final results = snapshot.data()?['levelQuizResults'];
    final result = results is Map ? results[levelId.toUpperCase()] : null;
    final percentage = result is Map ? (result['percentage'] as num?)?.toDouble() : null;
    return completed.contains(levelId.toUpperCase()) &&
        percentage != null && percentage >= 70;
  }

  Future<void> completeLevelQuiz({
    required String levelId,
    required int score,
    required int total,
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Utilisateur non connecté.');
    if (total <= 0 || score < 0 || score > total || score / total < 0.7) {
      throw Exception('Il faut obtenir au moins 70 % pour valider le niveau.');
    }
    final normalizedLevel = levelId.toUpperCase();
    final ref = _userDoc(uid);
    final percentage = (score * 100 / total).round();
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data() ?? <String, dynamic>{};
      final rawResults = data['levelQuizResults'];
      final previous = rawResults is Map ? rawResults[normalizedLevel] : null;
      final previousPercentage = previous is Map
          ? (previous['percentage'] as num?)?.toDouble() ?? -1
          : -1.0;

      final update = <String, dynamic>{
        'completedLevelQuizzes': FieldValue.arrayUnion([normalizedLevel]),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (percentage > previousPercentage || previous == null) {
        update['levelQuizResults'] = {
          normalizedLevel: {
            'score': score,
            'total': total,
            'percentage': percentage,
            'completedAt': FieldValue.serverTimestamp(),
          },
        };
      }
      transaction.set(ref, update, SetOptions(merge: true));
    });
  }

  Future<void> addStudyTime(Duration duration) async {
    if (_currentUid == null || duration.inSeconds <= 0) return;
    await ApiService.instance.recordStudyTime(duration);
  }

  // ==========================================
  // COMPREHENSION
  // ==========================================

  Future<void> saveComprehension(
    String unitId,
    int percentage,
  ) async {
    final uid = _currentUid;

    if (uid == null) {
      throw Exception('Utilisateur non connecté.');
    }

    await _userDoc(uid).set({
      'comprehension.$unitId': percentage,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // UPDATE SKILL
  // ==========================================

  Future<void> updateSkill(
    String skill,
    int percentage,
  ) async {
    final uid = _currentUid;

    if (uid == null) {
      throw Exception('Utilisateur non connecté.');
    }

    await _userDoc(uid).set({
      'skills.$skill': percentage,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // ADD XP
  // ==========================================

  Future<void> addXp(int amount) async {
    final uid = _currentUid;

    if (uid == null || amount <= 0) {
      return;
    }

    await _userDoc(uid).set({
      'xp': FieldValue.increment(amount),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }


  // ==========================================
  // MINI-GAMES (scores et XP propres à chaque utilisateur)
  // ==========================================

  Future<Map<String, int>> getGameHighScores() async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Utilisateur non connecté.');

    final snapshot = await _userDoc(uid).get();
    final raw = snapshot.data()?['gameStats'];
    if (raw is! Map) return <String, int>{};

    final scores = <String, int>{};
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is Map) {
        scores[entry.key.toString()] =
            (value['bestScore'] as num?)?.toInt() ?? 0;
      }
    }
    return scores;
  }

  /// Enregistre une partie et crédite ses XP dans une transaction unique.
  /// Les statistiques sont stockées dans le document privé de l'utilisateur.
  Future<void> recordGameResult({
    required String gameId,
    required int score,
    required int xp,
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Utilisateur non connecté.');
    if (gameId.trim().isEmpty || score < 0 || xp < 0) {
      throw ArgumentError('Résultat de jeu invalide.');
    }

    final ref = _userDoc(uid);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) {
        throw Exception('Profil utilisateur introuvable.');
      }

      final data = snapshot.data() ?? <String, dynamic>{};
      final rawStats = data['gameStats'];
      final stats = rawStats is Map
          ? Map<String, dynamic>.from(rawStats)
          : <String, dynamic>{};
      final rawGame = stats[gameId];
      final previous = rawGame is Map
          ? Map<String, dynamic>.from(rawGame)
          : <String, dynamic>{};
      final best = (previous['bestScore'] as num?)?.toInt() ?? 0;
      final plays = (previous['plays'] as num?)?.toInt() ?? 0;

      stats[gameId] = {
        'bestScore': score > best ? score : best,
        'lastScore': score,
        'plays': plays + 1,
        'lastPlayedAt': FieldValue.serverTimestamp(),
      };

      transaction.set(ref, {
        'gameStats': stats,
        'xp': FieldValue.increment(xp),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }


  // ==========================================
  // MARK SHADOWING TASK DONE
  // ==========================================

  Future<void> markShadowingDone(
    String unitId,
    String taskId,
  ) async {
    final uid = _currentUid;

    if (uid == null) {
      throw Exception('Utilisateur non connecté.');
    }

    await _userDoc(uid).set({
      'shadowingDone.$unitId': FieldValue.arrayUnion([taskId]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // DASHBOARD: COMPÉTENCES CALCULÉES SUR TOUT LE CURSUS
  // ==========================================

  String? _skillForModuleType(String rawType) {
    switch (rawType.trim().toLowerCase()) {
      case 'grammar':
      case 'grammaire':
        return 'grammar';
      case 'vocabulary':
      case 'vocabulaire':
        return 'vocabulary';
      case 'listening':
      case 'écoute':
      case 'ecoute':
        return 'listening';
      case 'shadowing':
      case 'speaking':
      case 'oral':
      case 'expression orale':
        return 'speaking';
      default:
        return null;
    }
  }

  /// Statistiques globales du tableau de bord, limitées au compte connecté.
  Future<Map<String, int>> getDashboardOverview() async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Utilisateur non connecté.');

    final snapshot = await _userDoc(uid).get();
    final data = snapshot.data() ?? <String, dynamic>{};
    final completedModules = data['completedModules'];
    final completedUnits = data['completedUnits'];

    return {
      'modules': completedModules is List ? completedModules.length : 0,
      'units': completedUnits is List ? completedUnits.length : 0,
    };
  }

  Future<Map<String, Map<String, int>>> getSkillUnitStats() async {
    final progress = await _currentProgress();
    final completedModules = progress['completedModules'] as Set<String>;
    final result = <String, Map<String, int>>{
      'grammar': {'total': 0, 'completed': 0},
      'vocabulary': {'total': 0, 'completed': 0},
      'listening': {'total': 0, 'completed': 0},
      'speaking': {'total': 0, 'completed': 0},
    };

    final levels = await _db.collection('levels').get();
    for (final level in levels.docs) {
      final units = await level.reference.collection('units').get();
      for (final unit in units.docs) {
        final modules = await unit.reference.collection('modules').get();
        final modulesBySkill = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
        for (final item in modules.docs) {
          final skill = _skillForModuleType(item.data()['type']?.toString() ?? '');
          if (skill == null) continue;
          modulesBySkill.putIfAbsent(skill, () => []).add(item);
        }

        for (final entry in modulesBySkill.entries) {
          final stat = result[entry.key]!;
          stat['total'] = stat['total']! + 1;
          final allDone = entry.value.every((item) => completedModules.contains(
            _moduleKey(level.id, unit.id, item.id),
          ));
          if (allDone) stat['completed'] = stat['completed']! + 1;
        }
      }
    }
    return result;
  }

  Future<Map<String, dynamic>?> getNextIncompleteUnit() async {
    final progress = await _currentProgress();
    final currentRank = _levelOrder[progress['level'] as String] ?? 1;
    final levels = await _db.collection('levels').get();
    final orderedLevels = levels.docs.toList()
      ..sort((a, b) {
        final rankA = _levelOrder[a.id.toUpperCase()] ?? 99;
        final rankB = _levelOrder[b.id.toUpperCase()] ?? 99;
        final distanceA = rankA < currentRank ? 100 + currentRank - rankA : rankA - currentRank;
        final distanceB = rankB < currentRank ? 100 + currentRank - rankB : rankB - currentRank;
        return distanceA.compareTo(distanceB);
      });

    for (final level in orderedLevels) {
      final units = await getUnits(level.id);
      for (final unit in units) {
        if (unit.isLocked || unit.isCompleted) continue;
        final modules = await getModules(level.id, unit.id);
        module.ModuleModel? nextModule;
        for (final item in modules) {
          if (!item.isCompleted && !item.isLocked) {
            nextModule = item;
            break;
          }
        }
        if (nextModule == null) continue;
        return {
          'levelId': level.id,
          'levelName': level.data()['name']?.toString() ?? level.id,
          'unitId': unit.id,
          'title': unit.title,
          'number': 'UNITÉ ${unit.order}',
          'moduleId': nextModule.id,
          'moduleTitle': nextModule.title,
        };
      }
    }
    return null;
  }

  // ==========================================
  // GET LEVELS
  // ==========================================

  Future<QuerySnapshot<Map<String, dynamic>>> getLevels() async {
    return _db.collection('levels').get();
  }

  // ==========================================
  // GET UNITS
  // ==========================================

  Future<List<UnitModel>> getUnits(String levelId) async {
    final progress = await _currentProgress();
    final placement = progress['level'] as String;
    final placementRank = _levelOrder[placement] ?? 1;
    final rank = _levelOrder[levelId.toUpperCase()] ?? 99;
    final completedModules = progress['completedModules'] as Set<String>;
    final completedUnitKeys =
        await _completedUnitKeysFromModules(\n          levelId,\n          completedModules,\n          progress['completedUnits'] as Set<String>,\n        );

    final snapshot = await _db.collection('levels')
        .doc(levelId).collection('units').get();
    final docs = snapshot.docs.toList()
      ..sort((a, b) => ((a.data()['order'] as num?)?.toInt() ?? 0)
          .compareTo((b.data()['order'] as num?)?.toInt() ?? 0));

    final levelUnlocked = rank <= placementRank ||
        await _isPreviousLevelCompleted(levelId);
    final units = <UnitModel>[];
    for (var i = 0; i < docs.length; i++) {
      final doc = docs[i];
      final key = _unitKey(levelId, doc.id);
      final completed = completedUnitKeys.contains(key);
      final previousCompleted = i == 0 ||
          completedUnitKeys.contains(_unitKey(levelId, docs[i - 1].id));
      final unlocked = levelUnlocked &&
          (rank < placementRank || previousCompleted);
      final curriculumOverrides = levelId.toUpperCase() == 'A1'
          ? <String, Map<String, String>>{
              'A1_U1': {
                'title': 'English Foundations',
                'description': 'Les pronoms personnels, les nombres, les jours de la semaine et les mois.',
              },
              'A1_U2': {
                'title': 'First Contacts',
                'description': 'Saluer, prendre congé et faire connaissance lors d’une première rencontre.',
              },
            }
          : const <String, Map<String, String>>{};
      final override = curriculumOverrides[doc.id];
      units.add(UnitModel.fromFirestore({
        ...doc.data(),
        if (override != null) ...override,
        'isLocked': !unlocked,
        'isCompleted': completed,
      }, doc.id));
    }
    return units;
  }


  // ==========================================
  // GET MODULES (progression individuelle)
  // ==========================================

  Future<List<module.ModuleModel>> getModules(
    String levelId,
    String unitId,
  ) async {
    final progress = await _currentProgress();
    final placement = progress['level'] as String;
    final placementRank = _levelOrder[placement] ?? 1;
    final rank = _levelOrder[levelId.toUpperCase()] ?? 99;
    final completedModules = progress['completedModules'] as Set<String>;
    final completedUnitKeys =
        await _completedUnitKeysFromModules(\n          levelId,\n          completedModules,\n          progress['completedUnits'] as Set<String>,\n        );

    final unitsSnapshot = await _db.collection('levels')
        .doc(levelId).collection('units').get();
    final units = unitsSnapshot.docs.toList()
      ..sort((a, b) => ((a.data()['order'] as num?)?.toInt() ?? 0)
          .compareTo((b.data()['order'] as num?)?.toInt() ?? 0));
    final unitIndex = units.indexWhere((doc) => doc.id == unitId);
    final levelUnlocked = rank <= placementRank ||
        await _isPreviousLevelCompleted(levelId);
    final unitUnlocked = levelUnlocked &&
        (rank < placementRank ||
            unitIndex <= 0 ||
            (unitIndex > 0 && completedUnitKeys.contains(
              _unitKey(levelId, units[unitIndex - 1].id),
            )));

    final snapshot = await _db.collection('levels')
        .doc(levelId).collection('units').doc(unitId)
        .collection('modules').get();
    final docs = snapshot.docs.toList()
      ..sort((a, b) => ((a.data()['order'] as num?)?.toInt() ?? 0)
          .compareTo((b.data()['order'] as num?)?.toInt() ?? 0));

    final result = <module.ModuleModel>[];
    for (var i = 0; i < docs.length; i++) {
      final doc = docs[i];
      final key = _moduleKey(levelId, unitId, doc.id);
      final completed = completedModules.contains(key);
      final previousCompleted = i == 0 ||
          completedModules.contains(_moduleKey(levelId, unitId, docs[i - 1].id));
      final unlocked = unitUnlocked &&
          (rank < placementRank || previousCompleted || completed);
      result.add(module.ModuleModel.fromFirestore({
        ...doc.data(),
        'isLocked': !unlocked,
        'isCompleted': completed,
      }, doc.id));
    }
    return result;
  }


  // ==========================================
  // COMPLETE MODULE (progression individuelle)
  // ==========================================

  Future<void> completeModule({
    required String levelId,
    required String unitId,
    required String moduleId,
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Utilisateur non connecté.');

    final modules = await getModules(levelId, unitId);
    final index = modules.indexWhere((item) => item.id == moduleId);
    if (index == -1) throw Exception('Module introuvable.');
    if (modules[index].isLocked) {
      throw Exception('Ce module est verrouillé. Termine le précédent.');
    }

    final moduleKey = _moduleKey(levelId, unitId, moduleId);
    final unitKey = _unitKey(levelId, unitId);
    final userRef = _userDoc(uid);

    await userRef.set({
      'completedModules': FieldValue.arrayUnion([moduleKey]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Après l'enregistrement du module, déterminer si toute l'unité est finie.
    final refreshed = await _currentProgress();
    final completedModules = refreshed['completedModules'] as Set<String>;
    final allModulesCompleted = modules.every(
      (item) => completedModules.contains(
        _moduleKey(levelId, unitId, item.id),
      ) || item.id == moduleId,
    );

    if (allModulesCompleted) {
      await userRef.set({
        'completedUnits': FieldValue.arrayUnion([unitKey]),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  // ==========================================
  /// Vérifie la progression privée de l'apprenant pour éviter de créditer
  /// plusieurs fois les XP d'un même module.
  Future<bool> isModuleCompleted({
    required String levelId,
    required String unitId,
    required String moduleId,
  }) async {
    final progress = await _currentProgress();
    final completed = progress['completedModules'] as Set<String>;
    return completed.contains(_moduleKey(levelId, unitId, moduleId));
  }

  // UPDATE PROFILE INFO (nom + avatar)
  // Ne touche pas à profileSetupCompleted / placementCompleted.
  // ==========================================

  Future<void> updateProfileInfo({
    required String name,
    required String avatar,
  }) async {
    final uid = _currentUid;

    if (uid == null) {
      throw Exception('Utilisateur non connecté.');
    }

    await _userDoc(uid).set({
      'name': name,
      'avatar': avatar,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // SETTINGS (thème, son, rappel)
  // ==========================================

  Future<void> updateSettings(Map<String, dynamic> values) async {
    final uid = _currentUid;

    if (uid == null || values.isEmpty) {
      return;
    }

    await _userDoc(uid).set({
      'settings': values,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // MOTS MAÎTRISÉS (vocabulaire)
  // ==========================================

  Future<void> markWordsMastered(List<String> words) async {
    final uid = _currentUid;

    if (uid == null || words.isEmpty) {
      return;
    }

    await _userDoc(uid).set({
      'masteredWords': FieldValue.arrayUnion(words),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // SÉRIE QUOTIDIENNE (streak)
  // À appeler à la fin d'une activité d'apprentissage.
  // ==========================================

  Future<void> touchStreak() async {
    final uid = _currentUid;

    if (uid == null) {
      return;
    }

    final ref = _userDoc(uid);
    final now = DateTime.now();

    String dayKey(DateTime date) =>
        '${date.year.toString().padLeft(4, '0')}-'
            '${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')}';

    final today = dayKey(now);
    final yesterday = dayKey(now.subtract(const Duration(days: 1)));

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data() ?? <String, dynamic>{};

      final lastDay = data['lastActiveDay'] as String?;

      if (lastDay == today) {
        return;
      }

      final currentStreak = (data['streak'] as num?)?.toInt() ?? 0;
      final bestStreak = (data['bestStreak'] as num?)?.toInt() ?? 0;

      final newStreak = lastDay == yesterday ? currentStreak + 1 : 1;

      transaction.set(
        ref,
        {
          'streak': newStreak,
          'bestStreak': newStreak > bestStreak ? newStreak : bestStreak,
          'lastActiveDay': today,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
  }

  // ==========================================
  // RÉSULTAT DÉTAILLÉ DU TEST DE NIVEAU
  // ==========================================

  Future<void> savePlacementResult({
    required String level,
    required int score,
    required int total,
    required List<Map<String, dynamic>> answers,
  }) async {
    final uid = _currentUid;

    if (uid == null) {
      throw Exception('Utilisateur non connecté.');
    }

    await _userDoc(uid).set({
      'placementResult': {
        'level': level,
        'score': score,
        'total': total,
        'answers': answers,
        'completedAt': FieldValue.serverTimestamp(),
      },
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // SUPPRESSION DES DONNÉES UTILISATEUR
  // (le compte FirebaseAuth est supprimé séparément)
  // ==========================================

  Future<void> deleteUserData() async {
    final uid = _currentUid;

    if (uid == null) {
      throw Exception('Utilisateur non connecté.');
    }

    await _userDoc(uid).delete();
  }
}
