import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/user_profile.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';

class GamesScreen extends StatefulWidget {
  final UserProfile profile;
  const GamesScreen({super.key, required this.profile});
  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  late Future<Map<String, int>> _scores;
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

  Future<void> _chooseLevelAndOpen(String gameId) async {
    // Quatre paliers seulement, débloqués progressivement avec les XP gagnés.
    const levels = [
      {'level': 'A1', 'xp': 0},
      {'level': 'A2', 'xp': 100},
      {'level': 'B1', 'xp': 250},
      {'level': 'B2', 'xp': 450},
    ];

    final selectedLevel = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choisir un niveau'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: levels.map((item) {
            final levelName = item['level'] as String;
            final requiredXp = item['xp'] as int;
            final unlocked = widget.profile.xp >= requiredXp;

            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                unlocked ? Icons.lock_open_rounded : Icons.lock_rounded,
                color: unlocked ? AppColors.success : AppColors.textSecondary,
              ),
              title: Text(levelName),
              subtitle: Text(
                requiredXp == 0
                    ? 'Accessible dès le début'
                    : '$requiredXp XP nécessaires',
              ),
              enabled: unlocked,
              onTap: unlocked
                  ? () => Navigator.of(dialogContext).pop(levelName)
                  : null,
            );
          }).toList(),
        ),
      ),
    );

    if (selectedLevel == null || !mounted) return;

    final Widget game;
    switch (gameId) {
      case 'picture_match':
        game = PictureMatchGame(level: selectedLevel);
        break;
      case 'speed_match':
        game = SpeedMatchGame(level: selectedLevel);
        break;
      default:
        game = SentenceBuilderGame(level: selectedLevel);
    }

    await _open(game);
  }

  @override
  Widget build(BuildContext context) {
    final level = (widget.profile.level ?? 'A1').toUpperCase();
    return FutureBuilder<Map<String, int>>(
      future: _scores,
      builder: (context, snapshot) {
        final scores = snapshot.data ?? const <String, int>{};
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(24)),
              child: Row(children: [
                const CircleAvatar(radius: 27, backgroundColor: Colors.white24,
                  child: Icon(Icons.sports_esports_rounded, color: Colors.white, size: 30)),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Espace jeux', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    Text('Niveau $level • ' + widget.profile.xp.toString() + ' XP',
                      style: const TextStyle(color: Colors.white)),
                    const Text('Apprends en jouant et gagne des XP !', style: TextStyle(color: Colors.white70)),
                  ])),
              ]),
            ),
            const SizedBox(height: 18),
            if (snapshot.connectionState == ConnectionState.waiting) const LinearProgressIndicator(),
            if (snapshot.hasError)
              const Text('Les meilleurs scores ne sont pas disponibles pour le moment.',
                style: TextStyle(color: AppColors.textSecondary)),
            _GameTile(icon: Icons.image_search_rounded, color: AppColors.teal,
              title: 'Picture Match', subtitle: 'Retrouve l’image correspondant au mot anglais.',
              score: scores['picture_match'] ?? 0,
              onTap: () => _chooseLevelAndOpen('picture_match')),
            _GameTile(icon: Icons.bolt_rounded, color: AppColors.purple,
              title: 'Speed Match', subtitle: 'Associe les mots à leur traduction avant la fin du chrono.',
              score: scores['speed_match'] ?? 0,
              onTap: () => _chooseLevelAndOpen('speed_match')),
            _GameTile(icon: Icons.extension_rounded, color: AppColors.warning,
              title: 'Sentence Builder', subtitle: 'Remets les mots dans le bon ordre.',
              score: scores['sentence_builder'] ?? 0,
              onTap: () => _chooseLevelAndOpen('sentence_builder')),
            const SizedBox(height: 8),
            const Text('Scores et XP enregistrés dans ton compte.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ],
        );
      },
    );
  }
}

class _GameTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final int score;
  final VoidCallback onTap;
  const _GameTile({required this.icon, required this.color, required this.title,
    required this.subtitle, required this.score, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12), elevation: 0,
    color: AppColors.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: AppColors.border)),
    child: InkWell(
      borderRadius: BorderRadius.circular(20), onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(width: 54, height: 54,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: color, size: 29)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 7),
              Text('Meilleur score : $score',
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
            ])),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
        ])),
    ),
  );
}

class _Word {
  final String en, fr, emoji;
  const _Word(this.en, this.fr, this.emoji);
}

const Map<String, List<_Word>> _wordSets = {
  'A1': [
    _Word('apple','pomme','🍎'), _Word('book','livre','📘'),
    _Word('cat','chat','🐱'), _Word('house','maison','🏠'),
    _Word('sun','soleil','☀️'), _Word('car','voiture','🚗'),
  ],
  'A2': [
    _Word('breakfast','petit-déjeuner','🥐'), _Word('market','marché','🛒'),
    _Word('umbrella','parapluie','☂️'), _Word('journey','voyage','🧳'),
    _Word('weather','météo','🌦️'), _Word('kitchen','cuisine','🍳'),
  ],
  'B1': [
    _Word('colleague','collègue','🤝'), _Word('deadline','date limite','⏳'),
    _Word('improve','améliorer','📈'), _Word('decision','décision','⚖️'),
    _Word('knowledge','connaissance','🧠'), _Word('suggest','suggérer','💬'),
  ],
  'B2': [
    _Word('negotiate','négocier','🤝'), _Word('achievement','réussite','🏆'),
    _Word('environment','environnement','🌍'), _Word('efficient','efficace','⚙️'),
    _Word('research','recherche','🔬'), _Word('evidence','preuve','🔎'),
  ],
  'C1': [
    _Word('ambiguity','ambiguïté','❔'), _Word('compelling','convaincant','💡'),
    _Word('consensus','consensus','🤝'), _Word('inevitable','inévitable','⏱️'),
    _Word('meticulous','minutieux','🔍'), _Word('resilience','résilience','🌱'),
  ],
};

List<_Word> _words(String level) => _wordSets[level] ?? _wordSets['A1']!;

Future<void> _saveResult(BuildContext context, String id, int score, int xp) async {
  try {
    await FirestoreService.instance.recordGameResult(gameId: id, score: score, xp: xp);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Impossible d’enregistrer le résultat. Vérifie ta connexion.')));
  }
}

class PictureMatchGame extends StatefulWidget {
  final String level;
  const PictureMatchGame({super.key, required this.level});
  @override
  State<PictureMatchGame> createState() => _PictureMatchGameState();
}

class _PictureMatchGameState extends State<PictureMatchGame> {
  final _random = Random();
  late final List<_Word> _pool;
  late _Word _target;
  late List<_Word> _choices;
  int _round = 0, _correct = 0;
  bool _answered = false, _done = false;
  String? _feedback;
  static const _rounds = 8;

  @override
  void initState() {
    super.initState();
    _pool = _words(widget.level);
    _newRound();
  }

  void _newRound() {
    _target = _pool[_round % _pool.length];
    final others = _pool.where((w) => w.en != _target.en).toList()..shuffle(_random);
    _choices = <_Word>[_target, ...others.take(3)]..shuffle(_random);
  }

  Future<void> _answer(_Word choice) async {
    if (_answered || _done) return;
    final right = choice.en == _target.en;
    setState(() {
      _answered = true;
      _feedback = right ? 'Bonne réponse !' : 'Pas tout à fait. Continue !';
      if (right) _correct++;
    });
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    if (_round + 1 == _rounds) {
      setState(() => _done = true);
      await _saveResult(context, 'picture_match', _correct * 10, 5 + _correct * 2);
    } else {
      setState(() {
        _round++;
        _answered = false;
        _feedback = null;
        _newRound();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Picture Match')),
    body: Padding(padding: const EdgeInsets.all(18),
      child: _done
        ? _GameResult(title: 'Bien joué !', score: _correct * 10,
            detail: '$_correct bonnes réponses sur $_rounds')
        : Column(children: [
            LinearProgressIndicator(value: (_round + 1) / _rounds),
            const SizedBox(height: 16),
            Text('Question ' + (_round + 1).toString() + ' / $_rounds',
              style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            Card(color: AppColors.primaryLight, elevation: 0,
              child: Padding(padding: const EdgeInsets.all(22),
                child: SizedBox(width: double.infinity,
                  child: Column(children: [
                    const Text('Trouve l’image correspondant à :'),
                    const SizedBox(height: 8),
                    Text(_target.en, style: const TextStyle(color: AppColors.primary,
                      fontSize: 28, fontWeight: FontWeight.w900)),
                  ])))),
            const SizedBox(height: 16),
            Expanded(child: GridView.count(crossAxisCount: 2,
              crossAxisSpacing: 12, mainAxisSpacing: 12,
              children: _choices.map((word) {
                final right = _answered && word.en == _target.en;
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _answered ? null : () => _answer(word),
                  child: Container(
                    decoration: BoxDecoration(
                      color: right ? AppColors.successLight : AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: right ? AppColors.success : AppColors.border)),
                    child: Center(child: Text(word.emoji, style: const TextStyle(fontSize: 54))),
                  ),
                );
              }).toList())),
            SizedBox(height: 30, child: Text(_feedback ?? 'Score : ' + (_correct * 10).toString(),
              style: const TextStyle(fontWeight: FontWeight.w700))),
          ])),
  );
}

class SpeedMatchGame extends StatefulWidget {
  final String level;
  const SpeedMatchGame({super.key, required this.level});
  @override
  State<SpeedMatchGame> createState() => _SpeedMatchGameState();
}

class _SpeedMatchGameState extends State<SpeedMatchGame> {
  late final List<_Word> _pool;
  late final List<int> _meaningOrder;
  final Set<int> _matched = {};
  int? _wordSelected, _meaningSelected;
  int _seconds = 45, _score = 0;
  bool _finished = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _pool = _words(widget.level);
    _meaningOrder = List<int>.generate(_pool.length, (i) => i)..shuffle(Random());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _finished) return;
      if (_seconds <= 1) {
        setState(() => _seconds = 0);
        _finish();
      } else {
        setState(() => _seconds--);
      }
    });
  }

  void _select(int index, bool wordSide) {
    if (_finished || _matched.contains(index)) return;
    var completed = false;
    setState(() {
      if (wordSide) {
        _wordSelected = index;
      } else {
        _meaningSelected = index;
      }
      if (_wordSelected != null && _meaningSelected != null) {
        if (_wordSelected == _meaningSelected) {
          _matched.add(index);
          _score += 20;
          completed = _matched.length == _pool.length;
        }
        _wordSelected = null;
        _meaningSelected = null;
      }
    });
    if (completed) _finish();
  }

  Future<void> _finish() async {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    if (mounted) setState(() {});
    await _saveResult(context, 'speed_match', _score, 3 + _matched.length * 3);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _choice(String label, int index, bool wordSide) {
    final matched = _matched.contains(index);
    final selected = wordSide ? _wordSelected == index : _meaningSelected == index;
    return Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(width: double.infinity,
        child: OutlinedButton(
          onPressed: matched ? null : () => _select(index, wordSide),
          style: OutlinedButton.styleFrom(
            backgroundColor: matched ? AppColors.successLight :
              selected ? AppColors.primaryLight : AppColors.surface,
            side: BorderSide(color: matched ? AppColors.success :
              selected ? AppColors.primary : AppColors.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          child: Text(label, textAlign: TextAlign.center),
        ))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Speed Match')),
    body: Padding(padding: const EdgeInsets.all(16),
      child: _finished
        ? _GameResult(title: _matched.length == _pool.length ? 'Tout est associé !' : 'Temps écoulé !',
            score: _score, detail: _matched.length.toString() + ' / ' + _pool.length.toString() + ' associations')
        : Column(children: [
            Text('Temps restant : $_seconds s',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: _seconds / 45),
            const SizedBox(height: 14),
            const Text('Choisis un mot anglais puis sa traduction.'),
            const SizedBox(height: 12),
            Expanded(child: Row(children: [
              Expanded(child: Column(children: List.generate(_pool.length,
                (i) => _choice(_pool[i].en, i, true)))),
              const SizedBox(width: 10),
              Expanded(child: Column(children: _meaningOrder
                .map((i) => _choice(_pool[i].fr, i, false)).toList())),
            ])),
            Text('Score : $_score', style: const TextStyle(fontWeight: FontWeight.w800)),
          ])),
  );
}

class SentenceBuilderGame extends StatefulWidget {
  final String level;
  const SentenceBuilderGame({super.key, required this.level});
  @override
  State<SentenceBuilderGame> createState() => _SentenceBuilderGameState();
}

class _SentenceBuilderGameState extends State<SentenceBuilderGame> {
  static const _sentences = [
    'I drink water every day',
    'She is reading a new book',
    'We play football after school',
    'They visited the museum yesterday',
    'My brother likes learning English',
  ];
  int _round = 0, _correct = 0, _score = 0;
  late List<String> _tokens;
  final List<int> _selected = [];
  String? _feedback;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  void _prepare() {
    _tokens = _sentences[_round].split(' ')..shuffle(Random());
    _selected.clear();
    _feedback = null;
  }

  void _check() {
    if (_selected.isEmpty) return;
    final answer = _selected.map((i) => _tokens[i]).join(' ');
    final right = answer == _sentences[_round];
    setState(() {
      _feedback = right ? 'Exact ! Très bonne phrase.' : 'Ce n’est pas encore ça. Réessaie.';
      if (right) {
        _correct++;
        _score += 20;
      }
    });
  }

  Future<void> _continue() async {
    if (_feedback == null) return;
    if (!_feedback!.startsWith('Exact')) {
      setState(() {
        _selected.clear();
        _feedback = null;
      });
      return;
    }
    if (_round + 1 < _sentences.length) {
      setState(() {
        _round++;
        _prepare();
      });
      return;
    }
    setState(() => _finished = true);
    await _saveResult(context, 'sentence_builder', _score, 5 + _correct * 3);
  }

  @override
  Widget build(BuildContext context) {
    final used = _selected.toSet();
    return Scaffold(
      appBar: AppBar(title: const Text('Sentence Builder')),
      body: Padding(padding: const EdgeInsets.all(18),
        child: _finished
          ? _GameResult(title: 'Bravo !', score: _score,
              detail: _correct.toString() + ' phrases correctes sur ' + _sentences.length.toString())
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              LinearProgressIndicator(value: (_round + 1) / _sentences.length),
              const SizedBox(height: 16),
              Text('Phrase ' + (_round + 1).toString() + ' / ' + _sentences.length.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              const Text('Appuie sur les mots dans le bon ordre :',
                textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              Container(constraints: const BoxConstraints(minHeight: 105),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(18)),
                child: Wrap(spacing: 7, runSpacing: 7,
                  children: _selected.map((i) => ActionChip(
                    label: Text(_tokens[i]),
                    onPressed: _feedback == null ? () => setState(() => _selected.remove(i)) : null,
                  )).toList())),
              const SizedBox(height: 18),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8,
                children: List.generate(_tokens.length, (i) {
                  if (used.contains(i)) return const SizedBox.shrink();
                  return ElevatedButton(
                    onPressed: _feedback == null ? () => setState(() => _selected.add(i)) : null,
                    child: Text(_tokens[i]));
                })),
              const Spacer(),
              if (_feedback != null)
                Padding(padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_feedback!, textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w700,
                      color: _feedback!.startsWith('Exact') ? AppColors.success : AppColors.error))),
              ElevatedButton(
                onPressed: _feedback == null ? (_selected.isEmpty ? null : _check) : _continue,
                child: Text(_feedback == null ? 'Vérifier' :
                  (_feedback!.startsWith('Exact') ? 'Continuer' : 'Réessayer'))),
              const SizedBox(height: 8),
              Text('Score : $_score', textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            ])),
    );
  }
}

class _GameResult extends StatelessWidget {
  final String title, detail;
  final int score;
  const _GameResult({required this.title, required this.score, required this.detail});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.emoji_events_rounded, color: AppColors.warning, size: 76),
      const SizedBox(height: 14),
      Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      Text(detail, style: const TextStyle(color: AppColors.textSecondary)),
      const SizedBox(height: 12),
      Text('$score points', style: const TextStyle(color: AppColors.primary,
        fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 20),
      ElevatedButton(onPressed: () => Navigator.pop(context),
        child: const Text('Retour aux jeux')),
    ]),
  );
}
