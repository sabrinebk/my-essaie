import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../core/app_strings.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';

class BalloonGameScreen extends StatefulWidget {
  final String level;
  final List<String> words;
  const BalloonGameScreen({super.key, required this.level, required this.words});
  @override
  State<BalloonGameScreen> createState() => _BalloonGameScreenState();
}

class _BalloonGameScreenState extends State<BalloonGameScreen> with SingleTickerProviderStateMixin {
  late final _fly = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  late List<String> _rounds;
  late List<String> _letters;
  final Set<int> _popped = {};
  Timer? _timer;
  int _round = 0, _typed = 0, _hearts = 3;
  bool _peek = true;
  bool _checking = false;
  String get _word => _rounds[_round];

  @override
  void initState() { super.initState(); _restart(); }

  void _restart() {
    _rounds = (List.of(widget.words)..shuffle()).take(3).map((w) => w.toUpperCase()).toList();
    _round = 0; _hearts = 3; _checking = false; _load();
  }

  void _load() {
    _letters = _word.split('')..shuffle();
    _popped.clear(); _typed = 0; _peek = true;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _peek = false);
    });
  }

  @override
  void dispose() { _timer?.cancel(); _fly.dispose(); super.dispose(); }

  Future<void> _pop(int i) async {
    if (_peek || _popped.contains(i) || _checking) return;
    if (_letters[i] != _word[_typed]) {
      setState(() => _hearts--);
      if (_hearts == 0) _end(false);
      return;
    }

    var completed = false;
    setState(() {
      _popped.add(i);
      _typed++;
      if (_typed < _word.length) return;
      if (_round + 1 < _rounds.length) {
        _round++;
        _load();
      } else {
        completed = true;
        _checking = true;
      }
    });

    if (completed) {
      final earnedXp = 3 + _rounds.length * 3;
      try {
        await FirestoreService.instance.recordGameResult(
          gameId: 'balloon',
          score: _rounds.length * 10,
          xp: earnedXp,
        );
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Récompense non enregistrée : $error')),
          );
          _end(false);
        }
        return;
      }
      if (mounted) _end(true, xp: earnedXp);
    }
  }

  void _end(bool won, {int xp = 0}) {
    final s = AppStrings.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        title: Text(won ? '🎉 ${s('completed')}' : '💥 ${s('tryAgain')}', textAlign: TextAlign.center),
        content: won ? Text('+$xp XP', textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: AppColors.primary)) : null,
        actions: [
          TextButton(onPressed: () { Navigator.pop(dialog); Navigator.pop(context); }, child: Text(s('back'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () { Navigator.pop(dialog); setState(_restart); },
            child: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.warmBackground,
      appBar: AppBar(title: Text('${s('balloonPop')} 🎈 ${widget.level}')),
      body: SafeArea(child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          Text('${List.filled(_hearts, '❤️').join()}${List.filled(3 - _hearts, '🤍').join()}   ${_round + 1}/${_rounds.length}',
            style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FittedBox(child: Text(
              _peek ? _word : [for (var i = 0; i < _word.length; i++) i < _typed ? _word[i] : '_'].join(' '),
              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: AppColors.primary),
            )),
          ),
          Expanded(child: LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: _fly,
              builder: (context, _) => Stack(children: [
                for (var i = 0; i < _letters.length; i++)
                  if (!_popped.contains(i))
                    Positioned(
                      left: (i % 4) * box.maxWidth / 4 + (box.maxWidth / 4 - 70) / 2 +
                        sin((_fly.value + i / 5) * 2 * pi) * 8,
                      top: (1 - (_fly.value + i / _letters.length) % 1) * (box.maxHeight + 100) - 100,
                      child: _balloon(i),
                    ),
              ]),
            ),
          )),
        ]),
      )),
    );
  }

  Widget _balloon(int i) {
    const colors = [AppColors.primary, Color(0xFFFF8A50), Color(0xFFFFB300), Color(0xFFE64A19)];
    return GestureDetector(
      onTapDown: (_) { _pop(i); },
      child: Column(children: [
        Container(
          width: 70, height: 84, alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors[i % colors.length],
            borderRadius: const BorderRadius.all(Radius.elliptical(35, 42)),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 6))],
          ),
          child: Text(_letters[i], style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white)),
        ),
        Container(width: 2, height: 16, color: Colors.black26),
      ]),
    );
  }
}
