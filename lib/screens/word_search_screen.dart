import 'dart:math';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../core/app_strings.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';

class WordSearchScreen extends StatefulWidget {
  final String level;
  final List<String> words;
  const WordSearchScreen({super.key, required this.level, required this.words});
  @override
  State<WordSearchScreen> createState() => _WordSearchScreenState();
}

class _WordSearchScreenState extends State<WordSearchScreen> {
  static const _colors = [AppColors.primary, Color(0xFFFF8A50), Color(0xFFE64A19), Color(0xFFFFA000), Color(0xFFBF360C)];
  final _random = Random();
  late int _size;
  late List<String> _grid;
  final List<String> _targets = [];
  final Map<String, List<int>> _found = {};
  Point<int>? _start;
  List<int> _line = [];

  @override
  void initState() { super.initState(); _newGame(); }

  void _newGame() {
    final words = (List.of(widget.words)..shuffle()).take(5).map((w) => w.toUpperCase()).toList();
    _size = max(8, words.map((w) => w.length).reduce(max)).toInt();
    _grid = List.filled(_size * _size, '');
    _targets.clear(); _found.clear();
    final dirs = [const Point(1, 0), const Point(0, 1),
      if (!widget.level.startsWith('A')) ...[const Point(1, 1), const Point(1, -1)]];
    for (final word in words) {
      for (var tries = 0; tries < 300; tries++) {
        final d = dirs[_random.nextInt(dirs.length)];
        final x = _random.nextInt(_size), y = _random.nextInt(_size);
        final cells = <int>[];
        for (var i = 0; i < word.length; i++) {
          final cx = x + d.x * i, cy = y + d.y * i;
          if (cx < 0 || cy < 0 || cx >= _size || cy >= _size) break;
          final index = cy * _size + cx;
          if (_grid[index] != '' && _grid[index] != word[i]) break;
          cells.add(index);
        }
        if (cells.length != word.length) continue;
        for (var i = 0; i < word.length; i++) { _grid[cells[i]] = word[i]; }
        _targets.add(word); break;
      }
    }
    for (var i = 0; i < _grid.length; i++) {
      if (_grid[i] == '') _grid[i] = String.fromCharCode(65 + _random.nextInt(26));
    }
  }

  Point<int> _cell(Offset p, double side) => Point(
    (p.dx / side * _size).floor().clamp(0, _size - 1).toInt(),
    (p.dy / side * _size).floor().clamp(0, _size - 1).toInt(),
  );

  void _drag(Offset position, double side) {
    final start = _start; if (start == null) return;
    final end = _cell(position, side);
    final dx = end.x - start.x, dy = end.y - start.y;
    final angle = (atan2(dy, dx) / (pi / 4)).round() * (pi / 4);
    final sx = cos(angle).round(), sy = sin(angle).round();
    final length = max(dx.abs(), dy.abs());
    final cells = <int>[];
    for (var i = 0; i <= length; i++) {
      final x = start.x + sx * i, y = start.y + sy * i;
      if (x < 0 || y < 0 || x >= _size || y >= _size) break;
      cells.add(y * _size + x);
    }
    setState(() => _line = cells);
  }

  Future<void> _release() async {
    final text = _line.map((i) => _grid[i]).join();
    final reversed = text.split('').reversed.join();
    var won = false;
    setState(() {
      for (final word in _targets) {
        if (!_found.containsKey(word) && (word == text || word == reversed)) {
          _found[word] = List<int>.from(_line);
          HapticFeedback.mediumImpact(); SystemSound.play(SystemSoundType.click);
          won = _found.length == _targets.length;
        }
      }
      _line = []; _start = null;
    });
    if (!won) return;
    final earnedXp = 5 + _found.length * 2;
    try {
      await FirestoreService.instance.recordGameResult(
        gameId: 'word_search', score: _found.length * 10, xp: earnedXp,
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Récompense non enregistrée : $error')),
      );
      return;
    }
    if (!mounted) return;
    final s = AppStrings.of(context);
    showDialog<void>(context: context, builder: (dialog) => AlertDialog(
      icon: const Icon(Icons.emoji_events, size: 64, color: Colors.amber),
      title: Text(s('completed')),
      content: Text('+$earnedXp XP', textAlign: TextAlign.center, style: const TextStyle(fontSize: 30)),
      actions: [
        TextButton(onPressed: () { Navigator.pop(dialog); Navigator.pop(context); }, child: Text(s('back'))),
        FilledButton(onPressed: () { Navigator.pop(dialog); setState(_newGame); }, child: Text(s('next'))),
      ],
    ));
  }

  Color? _colorOf(int index) {
    if (_line.contains(index)) return Colors.amber;
    final lines = _found.values.toList();
    for (var i = lines.length - 1; i >= 0; i--) {
      if (lines[i].contains(index)) return _colors[i % _colors.length];
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('${s('wordHunt')} · ${widget.level}')),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [AppColors.warmBackground, AppColors.peach],
        )),
        child: SafeArea(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text('${s('found')}: ${_found.length}/${_targets.length}', style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
              for (final w in _targets) Chip(label: Text(w, style: TextStyle(
                fontWeight: FontWeight.bold,
                decoration: _found.containsKey(w) ? TextDecoration.lineThrough : null))),
            ]),
            const SizedBox(height: 12),
            Expanded(child: Center(child: AspectRatio(
              aspectRatio: 1,
              child: Directionality(textDirection: TextDirection.ltr,
                child: LayoutBuilder(builder: (context, box) {
                  final side = box.maxWidth;
                  return GestureDetector(
                    onPanDown: (d) => _start = _cell(d.localPosition, side),
                    onPanStart: (d) => _drag(d.localPosition, side),
                    onPanUpdate: (d) => _drag(d.localPosition, side),
                    onPanEnd: (_) => _release(),
                    child: GridView.count(
                      crossAxisCount: _size,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      children: [
                        for (var i = 0; i < _grid.length; i++)
                          AnimatedScale(
                            scale: _line.contains(i) ? 1.12 : 1,
                            duration: const Duration(milliseconds: 150),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              margin: const EdgeInsets.all(2),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _colorOf(i) ?? Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: const [BoxShadow(color: Colors.black26, offset: Offset(0, 3), blurRadius: 2)],
                              ),
                              child: FittedBox(child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Text(_grid[i], style: TextStyle(fontWeight: FontWeight.bold,
                                  color: _colorOf(i) != null ? Colors.white : AppColors.textPrimary)),
                              )),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ),
            ))),
          ]),
        )),
      ),
    );
  }
}
