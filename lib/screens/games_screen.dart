import 'package:material_ui/material_ui.dart';
import '../core/app_strings.dart';
import '../models/user_profile.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import 'word_search_screen.dart';
import 'balloon_game_screen.dart';
import 'card_match_game_screen.dart';

const _gameLevels = [
  {'level': 'A1', 'requiredXp': 0},
  {'level': 'A2', 'requiredXp': 100},
  {'level': 'B1', 'requiredXp': 250},
  {'level': 'B2', 'requiredXp': 450},
];

int gameXp(String level) => const {'A1': 10, 'A2': 15, 'B1': 20, 'B2': 25}[level] ?? 10;

const _words = {
  'A1': 'cat dog car cup book bed sun son red pen hat hot',
  'A2': 'bridge ticket market doctor holiday weather kitchen chicken window winter quiet quite',
  'B1': 'achieve advice advise journey improve prove although through thought borrow lend effort',
  'B2': 'affect effect reliable relevant resilient assume resume ensure insure economic economy rise',
};

class GamesScreen extends StatefulWidget {
  final UserProfile profile;
  const GamesScreen({super.key, required this.profile});
  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  late Future<Map<String, int>> _scores;
  late final Stream<UserProfile?> _profileStream = FirestoreService.instance.profileStream();

  @override
  void initState() {
    super.initState();
    _scores = FirestoreService.instance.getGameHighScores();
  }

  Future<void> _open(Widget game) async {
    await Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => game));
    if (!mounted) return;
    setState(() => _scores = FirestoreService.instance.getGameHighScores());
  }

  Future<void> _chooseLevelAndOpen(String gameId, int currentXp) async {
    final selectedLevel = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppStrings.of(context)('chooseLevel')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: _gameLevels.map((item) {
            final levelName = item['level'] as String;
            final requiredXp = item['requiredXp'] as int;
            final unlocked = currentXp >= requiredXp;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                unlocked ? Icons.lock_open_rounded : Icons.lock_rounded,
                color: unlocked ? AppColors.success : AppColors.textSecondary,
              ),
              title: Text(levelName),
              subtitle: Text(requiredXp == 0 ? AppStrings.of(context)('availableAtStart') : AppStrings.of(context)('xpRequired', args: {'xp': '$requiredXp'})),
              enabled: unlocked,
              onTap: unlocked ? () => Navigator.of(dialogContext).pop(levelName) : null,
            );
          }).toList(),
        ),
      ),
    );
    if (selectedLevel == null || !mounted) return;
    final xp = gameXp(selectedLevel);
    final words = _words[selectedLevel]!.split(' ');
    switch (gameId) {
      case 'word_search':
        await _open(WordSearchScreen(level: selectedLevel, words: words, xp: xp));
        break;
      case 'balloon':
        await _open(BalloonGameScreen(level: selectedLevel, words: words, xp: xp));
        break;
      case 'card_match':
        await _open(CardMatchGameScreen(level: selectedLevel, xp: xp));
        break;
    }
  }

  Widget _gameTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required int score,
    required int xp,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(
              width: 54, height: 54,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: color, size: 29),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 7),
              Text('Meilleur score : $score  ·  +$xp XP',
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
            ])),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return StreamBuilder<UserProfile?>(
      stream: _profileStream,
      initialData: widget.profile,
      builder: (context, profileSnapshot) {
        final profile = profileSnapshot.data ?? widget.profile;
        return FutureBuilder<Map<String, int>>(
          future: _scores,
          builder: (context, scoreSnapshot) {
            final scores = scoreSnapshot.data ?? const <String, int>{};
            return ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(children: [
                    const CircleAvatar(radius: 27, backgroundColor: Colors.white24,
                      child: Icon(Icons.sports_esports_rounded, color: Colors.white, size: 30)),
                    const SizedBox(width: 14),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s('games'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                      Text('${s('level')} ${(profile.level ?? 'A1').toUpperCase()} • ${profile.xp} XP',
                        style: const TextStyle(color: Colors.white)),
                      Text(s('gameIntro'), style: TextStyle(color: Colors.white70)),
                    ])),
                  ]),
                ),
                const SizedBox(height: 18),
                if (scoreSnapshot.connectionState == ConnectionState.waiting) const LinearProgressIndicator(),
                if (scoreSnapshot.hasError)
                  const Text('Les meilleurs scores ne sont pas disponibles pour le moment.',
                    style: TextStyle(color: AppColors.textSecondary)),
                _gameTile(
                  icon: Icons.grid_view_rounded, color: AppColors.teal,
                  title: s('wordHunt'), subtitle: s('wordHuntDesc'),
                  score: scores['word_search'] ?? 0, xp: gameXp((profile.level ?? 'A1').toUpperCase()),
                  onTap: () => _chooseLevelAndOpen('word_search', profile.xp),
                ),
                _gameTile(
                  icon: Icons.celebration_rounded, color: AppColors.primary,
                  title: s('balloonPop'), subtitle: s('balloonDesc'),
                  score: scores['balloon'] ?? 0, xp: gameXp((profile.level ?? 'A1').toUpperCase()),
                  onTap: () => _chooseLevelAndOpen('balloon', profile.xp),
                ),
                _gameTile(
                  icon: Icons.style_rounded, color: AppColors.purple,
                  title: s('cardMatch'), subtitle: s('cardMatchDesc'),
                  score: scores['card_match'] ?? 0, xp: gameXp((profile.level ?? 'A1').toUpperCase()),
                  onTap: () => _chooseLevelAndOpen('card_match', profile.xp),
                ),
                const SizedBox(height: 8),
                Text(s('scoreSaved'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ],
            );
          },
        );
      },
    );
  }
}
