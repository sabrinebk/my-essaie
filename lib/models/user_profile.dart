import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final String? level; // null = test de positionnement pas encore passé
  final String? avatar; // null = profil (avatar + surnom) pas encore créé
  final int xp;
  final int streak;
  final List<String> completedLessons;
  final DateTime? lastActive;
  final int dailySeconds;
  final String? dailyDate; // yyyy-MM-dd
  final Map<String, int> skills;
  final Map<String, dynamic> progress; // unitId -> {listening, comp, shadow[]}

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    this.level,
    this.avatar,
    this.xp = 0,
    this.streak = 0,
    this.completedLessons = const [],
    this.lastActive,
    this.dailySeconds = 0,
    this.dailyDate,
    this.skills = const {},
    this.progress = const {},
  });

  factory UserProfile.fromMap(String uid, Map<String, dynamic> m) => UserProfile(
        uid: uid,
        displayName: m['displayName'] ?? '',
        email: m['email'] ?? '',
        level: m['level'],
        avatar: m['avatar'],
        xp: (m['xp'] ?? 0) as int,
        streak: (m['streak'] ?? 0) as int,
        completedLessons: List<String>.from(m['completedLessons'] ?? []),
        lastActive: (m['lastActive'] as Timestamp?)?.toDate(),
        dailySeconds: (m['dailySeconds'] ?? 0) as int,
        dailyDate: m['dailyDate'],
        skills: Map<String, int>.from(
            (m['skills'] ?? {}).map((k, v) => MapEntry(k as String, (v as num).toInt()))),
        progress: Map<String, dynamic>.from(m['progress'] ?? {}),
      );

  static String todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// Minutes étudiées aujourd'hui (0 si le compteur date d'un autre jour).
  int get todayMinutes => dailyDate == todayKey() ? dailySeconds ~/ 60 : 0;

  int skill(String key) => skills[key] ?? 0;

  Map<String, dynamic> _unit(String id) => Map<String, dynamic>.from((progress[id] ?? {}) as Map);
  bool listeningDone(String unitId) => _unit(unitId)['listening'] == true;
  int comprehension(String unitId) => (_unit(unitId)['comp'] as num?)?.toInt() ?? 0;
  Set<String> shadowDone(String unitId) => Set<String>.from((_unit(unitId)['shadow'] ?? []) as List);

  /// Badges débloqués selon l'XP et la série.
  List<String> get badges => [
        if (xp >= 50) 'Premiers pas',
        if (xp >= 250) 'Apprenti',
        if (xp >= 1000) 'Expert',
        if (streak >= 3) 'Série de 3 jours',
        if (streak >= 7) 'Série de 7 jours',
      ];
}
