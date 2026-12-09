import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/unit_model.dart';
import '../models/module_model.dart' as module;
import '../models/user_profile.dart';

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
  // SAVE PLACEMENT LEVEL + UNLOCK CONTENT
  // ==========================================


Future<void> saveLevel(String level) async {
  final uid = _currentUid;

  if (uid == null) {
    throw Exception('Utilisateur non connecté.');
  }

  const levelOrder = {
    'A1': 1,
    'A2': 2,
    'B1': 3,
    'B2': 4,
    'C1': 5,
    'C2': 6,
  };

  final selectedLevel = level.trim().toUpperCase();
  final selectedRank = levelOrder[selectedLevel];

  if (selectedRank == null) {
    throw Exception('Niveau invalide : $level');
  }

  final levelsSnapshot = await _db.collection('levels').get();

  if (levelsSnapshot.docs.isEmpty) {
    throw Exception('Aucun niveau trouvé dans Firestore.');
  }

  final updates = <
      MapEntry<
          DocumentReference<Map<String, dynamic>>,
          Map<String, dynamic>>>[];

  final foundLevels = <String>{};

  for (final levelDoc in levelsSnapshot.docs) {
    // Utiliser directement l'ID : A1, A2, B1, B2, C1, C2.
    final levelId = levelDoc.id.trim().toUpperCase();
    final rank = levelOrder[levelId];

    if (rank == null) continue;

    foundLevels.add(levelId);

    final isPreviousLevel = rank < selectedRank;
    final isPlacementLevel = rank == selectedRank;
    final isFutureLevel = rank > selectedRank;

    // Verrouillage du niveau.
    updates.add(
      MapEntry(levelDoc.reference, {
        'isLocked': isFutureLevel,
      }),
    );

    final unitsSnapshot =
        await levelDoc.reference.collection('units').get();

    final units = unitsSnapshot.docs.toList()
      ..sort((a, b) {
        final orderA = (a.data()['order'] as num?)?.toInt() ?? 0;
        final orderB = (b.data()['order'] as num?)?.toInt() ?? 0;
        return orderA.compareTo(orderB);
      });

    for (var unitIndex = 0; unitIndex < units.length; unitIndex++) {
      final unit = units[unitIndex];

      // Niveaux précédents : toutes les unités ouvertes.
      // Niveau obtenu : uniquement Unit 1.
      // Niveaux suivants : tout verrouillé.
      final unitUnlocked = isPreviousLevel ||
          (isPlacementLevel && unitIndex == 0);

      updates.add(
        MapEntry(unit.reference, {
          'isLocked': !unitUnlocked,
        }),
      );

      final modulesSnapshot =
          await unit.reference.collection('modules').get();

      final modules = modulesSnapshot.docs.toList()
        ..sort((a, b) {
          final orderA = (a.data()['order'] as num?)?.toInt() ?? 0;
          final orderB = (b.data()['order'] as num?)?.toInt() ?? 0;
          return orderA.compareTo(orderB);
        });

      for (var moduleIndex = 0;
          moduleIndex < modules.length;
          moduleIndex++) {
        // Niveaux précédents : tous les modules ouverts.
        // Niveau obtenu : premier module de Unit 1 uniquement.
        final moduleUnlocked = isPreviousLevel ||
            (isPlacementLevel &&
                unitIndex == 0 &&
                moduleIndex == 0);

        updates.add(
          MapEntry(modules[moduleIndex].reference, {
            'isLocked': !moduleUnlocked,
          }),
        );
      }
    }
  }

  // Vérifier que tous les niveaux attendus existent.
  for (final id in levelOrder.keys) {
    if (!foundLevels.contains(id)) {
      throw Exception('Le document du niveau $id est introuvable.');
    }
  }

  // Firestore : maximum 500 opérations par batch.
  for (var start = 0; start < updates.length; start += 450) {
    final end = (start + 450 < updates.length)
        ? start + 450
        : updates.length;

    final batch = _db.batch();

    for (final update in updates.sublist(start, end)) {
      batch.set(
        update.key,
        update.value,
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }

  // Enregistrer le résultat dans le profil.
  await _userDoc(uid).set({
    'level': selectedLevel,
    'placementCompleted': true,
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
}


  // ==========================================
  // STUDY TIME
  // ==========================================

  Future<void> addStudyTime(Duration duration) async {
    final uid = _currentUid;

    if (uid == null || duration.inMinutes <= 0) {
      return;
    }

    await _userDoc(uid).set({
      'todayMinutes': FieldValue.increment(duration.inMinutes),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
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
  // GET LEVELS
  // ==========================================

  Future<QuerySnapshot<Map<String, dynamic>>> getLevels() async {
    return _db.collection('levels').get();
  }

  // ==========================================
  // GET UNITS
  // ==========================================

  Future<List<UnitModel>> getUnits(String levelId) async {
    final snapshot = await _db
        .collection('levels')
        .doc(levelId)
        .collection('units')
        .get();

    final units = snapshot.docs
        .map((doc) => UnitModel.fromFirestore(doc.data(), doc.id))
        .toList();

    units.sort((a, b) => a.order.compareTo(b.order));

    return units;
  }

  // ==========================================
  // GET MODULES
  // ==========================================

  Future<List<module.ModuleModel>> getModules(
    String levelId,
    String unitId,
  ) async {
    final snapshot = await _db
        .collection('levels')
        .doc(levelId)
        .collection('units')
        .doc(unitId)
        .collection('modules')
        .get();

    final modules = snapshot.docs
        .map(
          (doc) => module.ModuleModel.fromFirestore(
            doc.data(),
            doc.id,
          ),
        )
        .toList();

    modules.sort((a, b) => a.order.compareTo(b.order));

    return modules;
  }

  // ==========================================
  // COMPLETE MODULE + UNLOCK NEXT CONTENT
  // ==========================================

  Future<void> completeModule({
    required String levelId,
    required String unitId,
    required String moduleId,
  }) async {
    final unitCollection = _db
        .collection('levels')
        .doc(levelId)
        .collection('units');

    final unitRef = unitCollection.doc(unitId);
    final modulesRef = unitRef.collection('modules');

    final modulesSnapshot = await modulesRef.get();

    final modules = modulesSnapshot.docs.toList()
      ..sort((a, b) {
        final orderA = (a.data()['order'] as num?)?.toInt() ?? 0;
        final orderB = (b.data()['order'] as num?)?.toInt() ?? 0;
        return orderA.compareTo(orderB);
      });

    final currentIndex = modules.indexWhere(
      (doc) => doc.id == moduleId,
    );

    if (currentIndex == -1) {
      throw Exception('Module introuvable.');
    }

    final batch = _db.batch();

    batch.set(
      modules[currentIndex].reference,
      {
        'isCompleted': true,
        'isLocked': false,
        'completedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    if (currentIndex + 1 < modules.length) {
      batch.set(
        modules[currentIndex + 1].reference,
        {'isLocked': false},
        SetOptions(merge: true),
      );
    }

    final allModulesCompleted = modules.every((doc) {
      return doc.id == moduleId ||
          doc.data()['isCompleted'] == true;
    });

    if (allModulesCompleted) {
      batch.set(
        unitRef,
        {
          'isCompleted': true,
          'isLocked': false,
          'completedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final unitsSnapshot = await unitCollection.get();

      final units = unitsSnapshot.docs.toList()
        ..sort((a, b) {
          final orderA = (a.data()['order'] as num?)?.toInt() ?? 0;
          final orderB = (b.data()['order'] as num?)?.toInt() ?? 0;
          return orderA.compareTo(orderB);
        });

      final unitIndex = units.indexWhere((doc) => doc.id == unitId);

      if (unitIndex != -1 && unitIndex + 1 < units.length) {
        final nextUnit = units[unitIndex + 1];

        batch.set(
          nextUnit.reference,
          {'isLocked': false},
          SetOptions(merge: true),
        );

        final nextModulesSnapshot =
            await nextUnit.reference.collection('modules').get();

        final nextModules = nextModulesSnapshot.docs.toList()
          ..sort((a, b) {
            final orderA = (a.data()['order'] as num?)?.toInt() ?? 0;
            final orderB = (b.data()['order'] as num?)?.toInt() ?? 0;
            return orderA.compareTo(orderB);
          });

        if (nextModules.isNotEmpty) {
          batch.set(
            nextModules.first.reference,
            {'isLocked': false},
            SetOptions(merge: true),
          );
        }
      }
    }

    await batch.commit();
  }

  // ==========================================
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
