import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_profile.dart';

class FirestoreService {
  FirestoreService._();
  static final instance = FirestoreService._();

  final _db = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  DocumentReference<Map<String, dynamic>> get _userRef => _db.collection('users').doc(_uid);

  /// Crée le profil à l'inscription (appelé depuis SignupScreen).
  Future<void> createProfile({required String name, required String email}) =>
      _userRef.set({
        'displayName': name,
        'email': email,
        'level': null,
        'avatar': null,
        'xp': 0,
        'streak': 0,
        'completedLessons': [],
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  /// Flux temps réel du profil (pour le dashboard / profil).
  Stream<UserProfile?> profileStream() => _userRef.snapshots().map(
      (s) => s.exists ? UserProfile.fromMap(s.id, s.data()!) : null);

  /// Écran « Crée ton profil » : avatar + surnom.
  Future<void> saveProfileSetup({required String nickname, required String avatar}) async {
    await FirebaseAuth.instance.currentUser?.updateDisplayName(nickname);
    await _userRef.set({'displayName': nickname, 'avatar': avatar}, SetOptions(merge: true));
  }

  /// Ajoute le temps passé sur une activité au compteur du jour (objectif quotidien).
  Future<void> addStudyTime(Duration d) async {
    if (d.inSeconds < 10) return;
    final today = UserProfile.todayKey();
    await _db.runTransaction((tx) async {
      final data = (await tx.get(_userRef)).data() ?? {};
      final same = data['dailyDate'] == today;
      final secs = (same ? (data['dailySeconds'] ?? 0) as int : 0) + d.inSeconds;
      tx.set(_userRef, {'dailyDate': today, 'dailySeconds': secs}, SetOptions(merge: true));
    });
  }

  /// Met à jour une compétence (0-100) par moyenne glissante.
  Future<void> updateSkill(String key, int value) async {
    await _db.runTransaction((tx) async {
      final data = (await tx.get(_userRef)).data() ?? {};
      final old = ((data['skills'] ?? {}) as Map)[key] as num?;
      final next = old == null ? value : (old * 0.7 + value * 0.3).round();
      tx.set(_userRef, {'skills': {key: next}}, SetOptions(merge: true));
    });
  }

  // ───────────── Progression du parcours ─────────────
  Future<void> markListeningDone(String unitId) => _userRef.set({
        'progress': {unitId: {'listening': true}}
      }, SetOptions(merge: true));

  /// Garde le meilleur score (%) des exercices de compréhension.
  Future<void> saveComprehension(String unitId, int pct) async {
    await _db.runTransaction((tx) async {
      final data = (await tx.get(_userRef)).data() ?? {};
      final old = ((((data['progress'] ?? {}) as Map)[unitId] ?? {}) as Map)['comp'] as num? ?? 0;
      if (pct > old) {
        tx.set(_userRef, {
          'progress': {unitId: {'comp': pct}}
        }, SetOptions(merge: true));
      }
    });
  }

  Future<void> markShadowingDone(String unitId, String textId) => _userRef.set({
        'progress': {
          unitId: {'shadow': FieldValue.arrayUnion([textId])}
        }
      }, SetOptions(merge: true));

  Future<void> saveLevel(String level) => _userRef.set({'level': level}, SetOptions(merge: true));

  /// Ajoute de l'XP et met à jour la série (streak) de jours consécutifs.
  Future<void> addXp(int amount, {String? completedLessonId}) async {
    await _db.runTransaction((tx) async {
      final snap = await tx.get(_userRef);
      final data = snap.data() ?? {};
      final last = (data['lastActive'] as Timestamp?)?.toDate();
      final today = DateTime.now();
      final d0 = DateTime(today.year, today.month, today.day);
      var streak = (data['streak'] ?? 0) as int;
      if (last == null) {
        streak = 1;
      } else {
        final diff = d0.difference(DateTime(last.year, last.month, last.day)).inDays;
        if (diff == 1) streak += 1;
        if (diff > 1) streak = 1;
        if (diff == 0 && streak == 0) streak = 1;
      }
      tx.set(_userRef, {
        'xp': FieldValue.increment(amount),
        'streak': streak,
        'lastActive': FieldValue.serverTimestamp(),
        if (completedLessonId != null)
          'completedLessons': FieldValue.arrayUnion([completedLessonId]),
      }, SetOptions(merge: true));
    });
  }

  /// Historique des exercices (utile pour des révisions personnalisées).
  Future<void> logAttempt({
    required String exerciseId,
    required bool correct,
    required String type,
  }) =>
      _userRef.collection('attempts').add({
        'exerciseId': exerciseId,
        'correct': correct,
        'type': type,
        'at': FieldValue.serverTimestamp(),
      });
}
