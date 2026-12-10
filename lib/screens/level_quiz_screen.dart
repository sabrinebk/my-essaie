import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class LevelQuizScreen extends StatefulWidget {
  final String levelId;
  final String levelName;

  const LevelQuizScreen({
    super.key,
    required this.levelId,
    required this.levelName,
  });

  @override
  State<LevelQuizScreen> createState() => _LevelQuizScreenState();
}

class _LevelQuizScreenState extends State<LevelQuizScreen> {
  DateTime _startedAt = DateTime.now();
  final List<Map<String, dynamic>> _questions = [];
  bool _loading = true;
  bool _finished = false;
  String? _selected;
  bool _checked = false;
  int _index = 0;
  int _correct = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    try {
      final db = FirebaseFirestore.instance;
      final units = await db.collection('levels')
          .doc(widget.levelId).collection('units').get();
      final sortedUnits = units.docs.toList()
        ..sort((a, b) => ((a.data()['order'] as num?)?.toInt() ?? 0)
            .compareTo((b.data()['order'] as num?)?.toInt() ?? 0));

      for (final unit in sortedUnits) {
        final modules = await db.collection('levels')
            .doc(widget.levelId).collection('units').doc(unit.id)
            .collection('modules').get();
        final sortedModules = modules.docs.toList()
          ..sort((a, b) => ((a.data()['order'] as num?)?.toInt() ?? 0)
              .compareTo((b.data()['order'] as num?)?.toInt() ?? 0));

        for (final module in sortedModules) {
          final content = module.data()['content'];
          if (content is! Map) continue;

          final exercises = content['exercises'];
          if (exercises is List) {
            for (final raw in exercises) {
              if (raw is! Map) continue;
              final options = (raw['options'] as List? ?? [])
                  .map((value) => value.toString()).toList();
              final answer = raw['answer']?.toString();
              if (raw['question'] != null && options.length >= 2 &&
                  answer != null && options.contains(answer)) {
                _questions.add({
                  'question': raw['question'].toString(),
                  'options': options,
                  'answer': answer,
                  'explanation': raw['explanation']?.toString() ?? '',
                  'source': '${unit.data()['title'] ?? unit.id} — ${module.data()['title'] ?? module.id}',
                });
              }
            }
          }

          final listening = content['questions'];
          if (listening is List) {
            for (final raw in listening) {
              if (raw is! Map) continue;
              final options = (raw['options'] as List? ?? [])
                  .map((value) => value.toString()).toList();
              final index = raw['correct_index'];
              if (raw['question'] != null && options.length >= 2 &&
                  index is int && index >= 0 && index < options.length) {
                _questions.add({
                  'question': raw['question'].toString(),
                  'options': options,
                  'answer': options[index],
                  'explanation': raw['explanation']?.toString() ?? '',
                  'source': '${unit.data()['title'] ?? unit.id} — ${module.data()['title'] ?? module.id}',
                });
              }
            }
          }
        }
      }

      if (_questions.isEmpty) {
        throw Exception('Aucun exercice commun n’est disponible pour construire le quiz. Ouvre les leçons du niveau puis réessaie.');
      }
    } catch (error) {
      _error = error.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  void _check() {
    if (_selected == null || _checked) return;
    if (_selected == _questions[_index]['answer']) _correct++;
    setState(() => _checked = true);
  }

  Future<void> _next() async {
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _selected = null;
        _checked = false;
      });
      return;
    }

    final passed = _correct / _questions.length >= 0.7;
    final duration = DateTime.now().difference(_startedAt);
    if (passed) {
      try {
        final alreadyPassed =
            await FirestoreService.instance.hasCompletedLevelQuiz(widget.levelId);
        await FirestoreService.instance.completeLevelQuiz(
          levelId: widget.levelId,
          score: _correct,
          total: _questions.length,
        );
        if (!alreadyPassed) {
          await FirestoreService.instance.addXp(25);
        }
        await FirestoreService.instance.addStudyTime(duration);
        await FirestoreService.instance.touchStreak();
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossible d’enregistrer le résultat : $error')),
        );
        return;
      }
    }
    if (mounted) setState(() => _finished = true);
  }

  void _restartQuiz() {
    setState(() {
      _startedAt = DateTime.now();
      _finished = false;
      _selected = null;
      _checked = false;
      _index = 0;
      _correct = 0;
      _error = null;
    });
  }

  String _duration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return minutes > 0
        ? '$minutes min ${seconds.toString().padLeft(2, '0')} s'
        : '$seconds s';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text('Quiz final ${widget.levelId}')),
        body: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        )),
      );
    }
    if (_finished) {
      final percentage = (_correct * 100 / _questions.length).round();
      final passed = percentage >= 70;
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Résultat du niveau')),
        body: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(passed ? Icons.emoji_events : Icons.refresh,
                  color: passed ? AppColors.success : AppColors.primary, size: 72),
              const SizedBox(height: 18),
              Text(passed ? 'Niveau validé !' : 'Encore un effort !',
                  style: AppTextStyles.h1, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text('$_correct / ${_questions.length} bonnes réponses',
                  style: AppTextStyles.h2),
              Text('Résultat : $percentage%'),
              Text('Durée : ${_duration(DateTime.now().difference(_startedAt))}'),
              const SizedBox(height: 12),
              Text(passed
                  ? 'Le niveau suivant est maintenant débloqué. +25 XP'
                  : 'Il faut obtenir au moins 70 % pour valider ce niveau. Tu peux refaire le quiz.'),
              const SizedBox(height: 24),
              if (passed)
                SizedBox(width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Continuer'),
                  ),
                )
              else ...[
                SizedBox(width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _restartQuiz,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer le quiz'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Retour aux unités'),
                ),
              ],
            ],
          ),
        )),
      );
    }

    final question = _questions[_index];
    final options = question['options'] as List<String>;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Quiz final ${widget.levelId}')),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(value: (_index + 1) / _questions.length),
            const SizedBox(height: 18),
            Text('Question ${_index + 1} / ${_questions.length}',
                style: AppTextStyles.label.copyWith(color: AppColors.primary)),
            if ((question['source']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(question['source'].toString(), style: AppTextStyles.bodySecondary),
            ],
            const SizedBox(height: 12),
            Text(question['question'] as String, style: AppTextStyles.h2),
            const SizedBox(height: 18),
            RadioGroup<String>(
              groupValue: _selected,
              onChanged: (value) {
                if (_checked) return;
                setState(() => _selected = value);
              },
              child: Column(
                children: [
                  for (final option in options)
                    RadioListTile<String>(
                      value: option,
                      title: Text(option),
                      contentPadding: EdgeInsets.zero,
                    ),
                ],
              ),
            ),
            if (_checked)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _selected == question['answer']
                      ? 'Bonne réponse !'
                      : 'Correction : ${question['answer']}',
                  style: AppTextStyles.label.copyWith(
                    color: _selected == question['answer']
                        ? AppColors.success
                        : AppColors.error,
                  ),
                ),
              ),
            if (_checked && (question['explanation']?.toString() ?? '').trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  question['explanation'].toString(),
                  style: AppTextStyles.bodySecondary,
                ),
              ),
            const Spacer(),
            ElevatedButton(
              onPressed: _checked ? _next : (_selected == null ? null : _check),
              child: Text(_checked
                  ? (_index == _questions.length - 1 ? 'Terminer le quiz' : 'Question suivante')
                  : 'Vérifier'),
            ),
          ],
        ),
      )),
    );
  }
}
