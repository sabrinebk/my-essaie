import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';

class _Pair {
  final String word;
  final String emoji;
  const _Pair(this.word, this.emoji);
}

class _GameCard {
  final int id;
  final int pairId;
  final String label;
  final bool isPicture;
  bool revealed = false;
  bool matched = false;
  _GameCard({required this.id, required this.pairId, required this.label, required this.isPicture});
}

class CardMatchGameScreen extends StatefulWidget {
  final String level;
  final int xp;
  const CardMatchGameScreen({super.key, required this.level, required this.xp});
  @override
  State<CardMatchGameScreen> createState() => _CardMatchGameScreenState();
}

class _CardMatchGameScreenState extends State<CardMatchGameScreen> {
  static const Map<String, List<_Pair>> _decks = {
    'A1': [_Pair('boy', '👦'), _Pair('apple', '🍎'), _Pair('cat', '🐱'), _Pair('water', '💧'), _Pair('book', '📘'), _Pair('house', '🏠')],
    'A2': [_Pair('train', '🚆'), _Pair('doctor', '🩺'), _Pair('weather', '🌦️'), _Pair('kitchen', '🍳'), _Pair('ticket', '🎟️'), _Pair('neighbor', '🏡')],
    'B1': [_Pair('waterfall', '🏞️'), _Pair('campsite', '⛺'), _Pair('suitcase', '🧳'), _Pair('traffic', '🚦'), _Pair('harvest', '🌾'), _Pair('wildlife', '🦌')],
    'B2': [_Pair('laboratory', '🧪'), _Pair('courtroom', '⚖️'), _Pair('sculpture', '🗿'), _Pair('wildfire', '🔥'), _Pair('construction', '🏗️'), _Pair('negotiation', '🤝')],
  };

  late List<_GameCard> _cards;
  final Set<int> _matchedPairs = {};
  int? _firstIndex;
  int _moves = 0;
  bool _checking = false;
  bool _finished = false;

  @override
  void initState() { super.initState(); _newGame(); }

  void _newGame() {
    final pairs = _decks[widget.level] ?? _decks['A1']!;
    final cards = <_GameCard>[];
    var id = 0;
    for (var i = 0; i < pairs.length; i++) {
      cards.add(_GameCard(id: id++, pairId: i, label: pairs[i].word, isPicture: false));
      cards.add(_GameCard(id: id++, pairId: i, label: pairs[i].emoji, isPicture: true));
    }
    cards.shuffle(Random());
    setState(() {
      _cards = cards; _matchedPairs.clear(); _firstIndex = null;
      _moves = 0; _checking = false; _finished = false;
    });
  }

  Future<void> _tap(int index) async {
    if (_checking || _finished) return;
    final card = _cards[index];
    if (card.revealed || card.matched) return;
    setState(() => card.revealed = true);
    if (_firstIndex == null) { _firstIndex = index; return; }

    final first = _cards[_firstIndex!];
    _moves++;
    _checking = true;
    if (first.pairId == card.pairId && first.isPicture != card.isPicture) {
      setState(() {
        first.matched = true; card.matched = true;
        _matchedPairs.add(card.pairId);
        _firstIndex = null; _checking = false;
      });
      if (_matchedPairs.length == 6) await _finish();
      return;
    }

    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() {
      first.revealed = false; card.revealed = false;
      _firstIndex = null; _checking = false;
    });
  }

  Future<void> _finish() async {
    if (_finished) return;
    _finished = true;
    final score = max(0, 120 - _moves * 5).toInt();
    try {
      await FirestoreService.instance.recordGameResult(
        gameId: 'card_match', score: score, xp: widget.xp,
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Récompense non enregistrée : $error')),
      );
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.emoji_events_rounded, color: AppColors.warning, size: 58),
        title: const Text('Bravo !', textAlign: TextAlign.center),
        content: Text('Toutes les paires sont trouvées.\\n+${widget.xp} XP',
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        actions: [
          TextButton(onPressed: () { Navigator.pop(dialog); Navigator.pop(context); }, child: const Text('Retour')),
          FilledButton(onPressed: () { Navigator.pop(dialog); _newGame(); }, child: const Text('Rejouer')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Card Match · ${widget.level}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text('Associe chaque mot à son image.', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('Paires trouvées : ${_matchedPairs.length}/6  ·  Coups : ${_moves}',
            style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 14),
          Expanded(child: GridView.builder(
            itemCount: _cards.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.92,
            ),
            itemBuilder: (context, index) {
              final card = _cards[index];
              final visible = card.revealed || card.matched;
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: card.matched ? null : () => _tap(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    color: card.matched ? AppColors.successLight : visible ? AppColors.primaryLight : AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: card.matched ? AppColors.success : AppColors.border, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(8),
                  child: visible
                    ? FittedBox(child: Text(card.label, style: TextStyle(
                        fontSize: card.isPicture ? 38 : 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      )))
                    : const Icon(Icons.help_outline_rounded, size: 32, color: AppColors.textHint),
                ),
              );
            },
          )),
          Text('+${widget.xp} XP si tu retrouves toutes les paires.',
            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
