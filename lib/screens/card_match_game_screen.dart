import 'dart:math';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../services/firestore_service.dart';
import '../core/app_strings.dart';
import '../theme/app_colors.dart';

class _Pair {
  final String word;
  final int imageIndex;
  const _Pair(this.word, this.imageIndex);
}

class _GameCard {
  final int id;
  final int pairId;
  final String label;
  final bool isPicture;
  final int? imageIndex;
  bool revealed = false;
  bool matched = false;
  _GameCard({required this.id, required this.pairId, required this.label, required this.isPicture, this.imageIndex});
}

class CardMatchGameScreen extends StatefulWidget {
  final String level;
  const CardMatchGameScreen({super.key, required this.level});
  @override
  State<CardMatchGameScreen> createState() => _CardMatchGameScreenState();
}

class _CardMatchGameScreenState extends State<CardMatchGameScreen> {
  static const Map<String, List<_Pair>> _decks = {
    'A1': [_Pair('boy', 2), _Pair('apple', 0), _Pair('cat', 4), _Pair('water', 19), _Pair('book', 1), _Pair('house', 9)],
    'A2': [_Pair('train', 18), _Pair('doctor', 7), _Pair('weather', 21), _Pair('kitchen', 10), _Pair('ticket', 16), _Pair('neighbor', 13)],
    'B1': [_Pair('waterfall', 20), _Pair('campsite', 3), _Pair('suitcase', 15), _Pair('traffic', 17), _Pair('harvest', 8), _Pair('wildlife', 23)],
    'B2': [_Pair('laboratory', 11), _Pair('courtroom', 6), _Pair('sculpture', 14), _Pair('wildfire', 22), _Pair('construction', 5), _Pair('negotiation', 12)],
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
      cards.add(_GameCard(id: id++, pairId: i, label: '', isPicture: true, imageIndex: pairs[i].imageIndex));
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
    final earnedXp = 5 + _matchedPairs.length * 3;
    var rewardSaved = true;
    try {
      await FirestoreService.instance.recordGameResult(
        gameId: 'card_match', score: score, xp: earnedXp,
      );
    } catch (error) {
      rewardSaved = false;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Récompense non enregistrée : $error')),
      );
    }
    if (!mounted) return;
    final s = AppStrings.of(context);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.emoji_events_rounded, color: AppColors.warning, size: 58),
        title: Text(s('congratulations'), textAlign: TextAlign.center),
        content: Text(rewardSaved ? '${s('allPairsFound')}\\n+${widget.xp} XP' : s('xpNotSaved'),
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        actions: [
          TextButton(onPressed: () { Navigator.pop(dialog); Navigator.pop(context); }, child: Text(s('return'))),
          FilledButton(onPressed: () { Navigator.pop(dialog); _newGame(); }, child: Text(s('replay'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('${s('cardMatch')} · ${widget.level}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text(s('matchInstructions'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('${s('pairsFound')} : ${_matchedPairs.length}/6  ·  ${s('moves')} : ${_moves}',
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
                    ? (card.isPicture
                        ? _AtlasImage(index: card.imageIndex!)
                        : FittedBox(child: Text(card.label, style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textPrimary,
                          ))))
                    : const Icon(Icons.help_outline_rounded, size: 32, color: AppColors.textHint),
                ),
              );
            },
          )),
          Text('${s('xpWhenDone')} (+5 à +23 XP)',
            style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}


class _AtlasImage extends StatefulWidget {
  final int index;
  const _AtlasImage({required this.index});
  @override
  State<_AtlasImage> createState() => _AtlasImageState();
}

class _AtlasImageState extends State<_AtlasImage> {
  ui.Image? _image;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = const AssetImage('assets/games/cards_atlas.webp')
        .resolve(createLocalImageConfiguration(context));
    if (_stream?.key == next.key) return;
    if (_stream != null && _listener != null) _stream!.removeListener(_listener!);
    _stream = next;
    _listener = ImageStreamListener((info, synchronousCall) {
      if (mounted) setState(() => _image = info.image);
    });
    next.addListener(_listener!);
  }

  @override
  void dispose() {
    if (_stream != null && _listener != null) _stream!.removeListener(_listener!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.expand(
        child: CustomPaint(painter: _AtlasPainter(image, widget.index)),
      ),
    );
  }
}

class _AtlasPainter extends CustomPainter {
  final ui.Image image;
  final int index;
  const _AtlasPainter(this.image, this.index);

  @override
  void paint(Canvas canvas, Size size) {
    final source = Rect.fromLTWH((index % 6) * 96.0, (index ~/ 6) * 96.0, 96, 96);
    canvas.drawImageRect(image, source, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(covariant _AtlasPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.index != index;
}
