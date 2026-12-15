
class UserProfile {
  final String id;
  final String name;
  final String email;
  final String avatar;
  final String? level;
  final int streak;
  final int xp;
  final int todayMinutes;
  final List<String> badges;
  final List<String> completedLessons;
  final Map<String, dynamic> skills;
  final Map<String, dynamic> progress;
  final Map<String, dynamic> settings;
  final List<String> masteredWords;
  final int bestStreak;

  UserProfile({
    required this.id,
    required this.name,
    this.email = '',
    required this.avatar,
    this.level,
    this.streak = 0,
    this.xp = 0,
    this.todayMinutes = 0,
    this.badges = const [],
    this.completedLessons = const [],
    this.skills = const {},
    this.progress = const {},
    this.settings = const {},
    this.masteredWords = const [],
    this.bestStreak = 0,
  });

  factory UserProfile.fromMap(
      String id,
      Map<String, dynamic> data,
      ) {
    final rawSkills = data['skills'];
    final rawProgress = data['progress'];

    final skillsMap = rawSkills is Map
        ? Map<String, dynamic>.from(rawSkills)
        : <String, dynamic>{};

    final progressMap = rawProgress is Map
        ? Map<String, dynamic>.from(rawProgress)
        : <String, dynamic>{};

    final rawSettings = data['settings'];

    final settingsMap = rawSettings is Map
        ? Map<String, dynamic>.from(rawSettings)
        : <String, dynamic>{};

    final rawMastered = data['masteredWords'];

    final mastered = rawMastered is List
        ? rawMastered.map((item) => item.toString()).toList()
        : <String>[];

    final rawCompletedLessons = data['completedLessons'];

    final completed = rawCompletedLessons is List
        ? rawCompletedLessons.map((item) => item.toString()).toList()
        : <String>[];

    final dailySeconds = (data['dailySeconds'] as num?)?.toInt() ?? 0;
    final now = DateTime.now();
    final todayKey = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final recordedDate = data['todayDate']?.toString();
    final isToday = recordedDate == todayKey;
    final todayMinutes = isToday
        ? ((data['todayMinutes'] as num?)?.toInt() ?? (dailySeconds ~/ 60))
        : 0;

    return UserProfile(
      id: id,
      name: data['displayName'] as String? ??
          data['name'] as String? ??
          'Apprenant',
      email: data['email'] as String? ?? '',
      avatar: data['avatar'] as String? ?? '',
      level: data['level'] as String?,
      streak: (data['streak'] as num?)?.toInt() ?? 0,
      xp: (data['xp'] as num?)?.toInt() ?? 0,
      todayMinutes: todayMinutes,
      badges: data['badges'] is List
          ? List<String>.from(data['badges'])
          : <String>[],
      completedLessons: completed,
      skills: skillsMap,
      progress: progressMap,
      settings: settingsMap,
      masteredWords: mastered,
      bestStreak: (data['bestStreak'] as num?)?.toInt() ?? 0,
    );
  }

  String get displayName => name;

  int get wordsMastered => masteredWords.length;

  int skill(String type) {
    final value = skills[type];
    return value is num ? value.toInt() : 0;
  }

  Set<String> shadowDone(String unitId) {
    final unitProgress = progress[unitId];

    if (unitProgress is! Map) {
      return {};
    }

    final shadowTasks = unitProgress['shadow'];

    if (shadowTasks is! List) {
      return {};
    }

    return shadowTasks.map((item) => item.toString()).toSet();
  }

  int comprehension(String id) {
    final value = skills['comprehension'];

    if (value is num) {
      return value.toInt();
    }

    return 0;
  }

  bool listeningDone(String id) {
    return completedLessons.contains(id);
  }
}
