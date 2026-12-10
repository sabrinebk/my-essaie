
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/learning.dart';
import '../data/learning_units.dart';
import '../services/api_service.dart';
import '../services/audio_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class ListeningScreen extends StatefulWidget {
  final String levelId;
  final String unitId;
  final String moduleId;
  final String moduleTitle;
  final String topic;

  const ListeningScreen({
    super.key,
    required this.levelId,
    required this.unitId,
    required this.moduleId,
    required this.moduleTitle,
    required this.topic,
  });

  @override
  State<ListeningScreen> createState() => _ListeningScreenState();
}

class _ListeningScreenState extends State<ListeningScreen> {
  final FirestoreService _firestore = FirestoreService.instance;
  final DateTime _start = DateTime.now();
  final Random _random = Random();

  bool _isLoading = true;
  bool _isPlaying = false;
  bool _showText = false;
  bool _isExercise = false;
  bool _isQuiz = false;
  bool _isFinishing = false;

  String _passageTitle = '';
  String _passage = '';
  String _passageTranslation = '';
  String _lessonExplanation = '';

  List<Vocab> _vocab = [];
  List<String> _sentences = [];
  List<Map<String, dynamic>> _questions = [];
  int _questionIndex = 0;
  String? _selectedOption;
  bool _quizChecked = false;
  int _quizCorrectCount = 0;

  int _sentenceIndex = 0;
  int _correctCount = 0;

  List<String> _pool = [];
  List<String> _answer = [];

  bool? _isCorrect;

  @override
  void initState() {
    super.initState();
    _loadLesson();
  }

  @override
  void dispose() {
    AudioService.instance.stopPlayback();

    super.dispose();
  }

  // =========================================================
  // LOAD LESSON
  // =========================================================

  Future<void> _loadLesson() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    LearningUnit? localUnit;
    Map<String, dynamic>? firestoreContent;

    // 1. Load the module content from Firestore.
    try {
      final moduleDoc = await FirebaseFirestore.instance
          .collection('levels')
          .doc(widget.levelId)
          .collection('units')
          .doc(widget.unitId)
          .collection('modules')
          .doc(widget.moduleId)
          .get();

      final content = moduleDoc.data()?['content'];

      if (content is Map) {
        firestoreContent = Map<String, dynamic>.from(content);
      }
    } catch (e) {
      debugPrint('Listening Firestore error: $e');
    }

    // 2. Request the shared AI lesson. The backend serves its Firestore cache
    // or starts generation in the background; every learner receives the same base.
    try {
      final generated = await ApiService.instance.generateLesson(
        level: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        moduleType: 'listening',
        topic: widget.topic,
      );
      if (generated.isNotEmpty) firestoreContent = generated;

      final personalized = await ApiService.instance.generatePersonalizedExercises(
        level: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        moduleType: 'listening',
        topic: widget.topic,
        lesson: generated,
      );
      final privateQuestions = personalized?['questions'];
      if (privateQuestions is List) {
        _questions = privateQuestions
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (e) {
      debugPrint('Listening AI unavailable; using Firestore/local fallback: $e');
    }

    // 3. Find the corresponding local lesson.
    int? unitOrder;

    try {
      final unitDoc = await FirebaseFirestore.instance
          .collection('levels')
          .doc(widget.levelId)
          .collection('units')
          .doc(widget.unitId)
          .get();

      final order = unitDoc.data()?['order'];

      if (order is num) {
        unitOrder = order.toInt();
      }
    } catch (e) {
      debugPrint('Could not read unit order: $e');
    }

    localUnit = _findLocalUnit(unitOrder);

    // 4. Use generated/Firestore content first, then local lesson data.
    final content = firestoreContent ?? {};
    if (_questions.isEmpty && content['questions'] is List) {
      _questions = (content['questions'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    final localPassage = localUnit?.passage ?? '';

    final savedPassage = _readString(content, [
      'passage',
      'audio_text',
      'text',
    ]);

    final passage = savedPassage.isNotEmpty
        ? savedPassage
        : localPassage.isNotEmpty
            ? localPassage
            : widget.topic.trim().isNotEmpty
                ? widget.topic
                : widget.moduleTitle;

    final savedTitle = _readString(content, [
      'passageTitle',
      'passage_title',
      'title',
    ]);

    final passageTitle = savedTitle.isNotEmpty
        ? savedTitle
        : localUnit?.passageTitle ?? widget.moduleTitle;
    final passageTranslation = _readString(content, ['translation']);
    final lessonExplanation = _readString(content, ['explanation']);

    final vocab = _readVocab(content['vocab']);

    final sentences = _readSentences(content, passage, localUnit);

    if (!mounted) return;

    setState(() {
      _passage = passage;
      _passageTitle = passageTitle;
      _passageTranslation = passageTranslation;
      _lessonExplanation = lessonExplanation;
      _vocab = vocab.isNotEmpty ? vocab : (localUnit?.vocab ?? []);
      _sentences = sentences;
      _isLoading = false;
    });
  }

  LearningUnit? _findLocalUnit(int? order) {
    final level = widget.levelId.trim().toUpperCase();
    final unitId = widget.unitId.trim().toLowerCase();

    // Exact match, for example u1, u2, u3...
    for (final unit in learningUnits) {
      if (unit.id.toLowerCase() == unitId) {
        return unit;
      }
    }

    final levelUnits = unitsForLevel(level);

    // Match the Firestore unit order inside its level.
    if (order != null && order >= 1 && order <= levelUnits.length) {
      return levelUnits[order - 1];
    }

    // Match IDs such as unit1, unit_1 or u1.
    final match = RegExp(r'(\d+)$').firstMatch(unitId);

    if (match != null) {
      final number = int.tryParse(match.group(1)!);

      if (number != null) {
        final byNumber = levelUnits.where((u) => u.number == number);

        if (byNumber.isNotEmpty) {
          return byNumber.first;
        }

        if (number >= 1 && number <= levelUnits.length) {
          return levelUnits[number - 1];
        }
      }
    }

    // Try matching the topic or unit title.
    final topic = widget.topic.toLowerCase().trim();

    for (final unit in levelUnits) {
      if (topic.isNotEmpty &&
          (unit.title.toLowerCase().contains(topic) ||
              unit.subtitle.toLowerCase().contains(topic) ||
              unit.passageTitle.toLowerCase().contains(topic))) {
        return unit;
      }
    }

    // Last local fallback for this level.
    return levelUnits.isNotEmpty ? levelUnits.first : null;
  }

  String _readString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];

      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }

    return '';
  }

  List<Vocab> _readVocab(dynamic raw) {
    if (raw is! List) return [];

    final result = <Vocab>[];

    for (final item in raw) {
      if (item is Map) {
        final en = item['en']?.toString() ?? '';
        final fr = item['fr']?.toString() ?? '';

        if (en.trim().isNotEmpty) {
          result.add(Vocab(en, fr));
        }
      }
    }

    return result;
  }

  List<String> _readSentences(
    Map<String, dynamic> content,
    String passage,
    LearningUnit? localUnit,
  ) {
    final saved = content['reorderSentences'] ??
        content['reorder_sentences'];

    if (saved is List) {
      final sentences = saved
          .whereType<String>()
          .map((s) => s.trim())
          .where((s) => s.split(RegExp(r'\s+')).length >= 2)
          .toList();

      if (sentences.isNotEmpty) return sentences;
    }

    if (localUnit != null &&
        passage == localUnit.passage &&
        localUnit.reorderSentences.isNotEmpty) {
      return localUnit.reorderSentences;
    }

    final extracted = passage
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.split(RegExp(r'\s+')).length >= 4)
        .take(3)
        .toList();

    if (extracted.isNotEmpty) return extracted;

    if (passage.trim().split(RegExp(r'\s+')).length >= 2) {
      return [passage.trim()];
    }

    return [];
  }

  // =========================================================
  // AUDIO
  // =========================================================

  Future<void> _playAudio({bool slow = false}) async {
    if (_isPlaying || _passage.isEmpty) return;

    setState(() {
      _isPlaying = true;
    });

    try {
      if (slow) {
        await AudioService.instance.speakLocal(
          _passage,
          slow: true,
        );
      } else {
        await AudioService.instance.speakCached(_passage);
      }
    } catch (e) {
      debugPrint('Audio playback error: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible de lire l’audio : $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPlaying = false;
        });
      }
    }
  }

  Future<void> _speakWord(String word) async {
    try {
      await AudioService.instance.speakLocal(word);
    } catch (e) {
      debugPrint('Vocabulary audio error: $e');
    }
  }

  Future<void> _stopAudio() async {
    await AudioService.instance.stopPlayback();

    if (mounted) {
      setState(() {
        _isPlaying = false;
      });
    }
  }

  // =========================================================
  // WORD ORDER EXERCISE
  // =========================================================

  void _startExercise() {
    if (_sentences.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aucune phrase disponible pour cet exercice.'),
        ),
      );
      return;
    }

    AudioService.instance.stopPlayback();

    setState(() {
      _isExercise = true;
      _isQuiz = false;
      _sentenceIndex = 0;
      _correctCount = 0;
      _quizCorrectCount = 0;
      _questionIndex = 0;
      _selectedOption = null;
      _quizChecked = false;
    });

    _loadSentence();
  }

  void _loadSentence() {
    final sentence = _sentences[_sentenceIndex];

    final words = sentence
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    final shuffled = List<String>.from(words);

    if (shuffled.length > 1) {
      var attempts = 0;

      while (_sameWords(shuffled, words) && attempts < 10) {
        shuffled.shuffle(_random);
        attempts++;
      }
    }

    setState(() {
      _pool = shuffled;
      _answer = [];
      _isCorrect = null;
    });

    unawaited(AudioService.instance.speakCached(sentence));
  }

  bool _sameWords(List<String> first, List<String> second) {
    if (first.length != second.length) return false;

    for (var i = 0; i < first.length; i++) {
      if (first[i] != second[i]) return false;
    }

    return true;
  }

  void _addWord(int index) {
    if (_isCorrect != null || index >= _pool.length) return;

    setState(() {
      _answer.add(_pool.removeAt(index));
    });
  }

  void _removeWord(int index) {
    if (_isCorrect != null || index >= _answer.length) return;

    setState(() {
      _pool.add(_answer.removeAt(index));
    });
  }

  void _checkAnswer() {
    final expected = _sentences[_sentenceIndex]
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();

    final actual = _answer.join(' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();

    final correct = actual == expected;

    setState(() {
      _isCorrect = correct;

      if (correct) {
        _correctCount++;
      }
    });
  }

  Future<void> _nextSentence() async {
    if (_sentenceIndex < _sentences.length - 1) {
      setState(() {
        _sentenceIndex++;
      });

      _loadSentence();
      return;
    }

    if (_questions.isNotEmpty) {
      setState(() {
        _isExercise = false;
        _isQuiz = true;
        _questionIndex = 0;
        _selectedOption = null;
        _quizChecked = false;
      });
      return;
    }

    await _finishLesson();
  }

  void _checkQuizAnswer() {
    if (_quizChecked || _selectedOption == null || _questions.isEmpty) return;
    final question = _questions[_questionIndex];
    final options = (question['options'] as List? ?? []).map((e) => e.toString()).toList();
    final correctIndex = question['correct_index'];
    final selectedIndex = options.indexOf(_selectedOption!);
    if (selectedIndex == correctIndex) _quizCorrectCount++;
    setState(() => _quizChecked = true);
  }

  Future<void> _nextQuestion() async {
    if (_questionIndex < _questions.length - 1) {
      setState(() {
        _questionIndex++;
        _selectedOption = null;
        _quizChecked = false;
      });
      return;
    }
    await _finishLesson();
  }

  // =========================================================
  // FINISH AND SAVE PROGRESS
  // =========================================================

  Future<void> _finishLesson() async {
    if (_isFinishing) return;

    setState(() {
      _isFinishing = true;
    });

    final totalItems = _sentences.length + _questions.length;
    final totalCorrect = _correctCount + _quizCorrectCount;
    final percentage = totalItems == 0
        ? 0
        : (100 * totalCorrect / totalItems).round();

    final alreadyCompleted = await _firestore.isModuleCompleted(
      levelId: widget.levelId,
      unitId: widget.unitId,
      moduleId: widget.moduleId,
    );
    try {
      if (totalItems <= 0) {
        throw Exception('Aucun exercice n’a été proposé pour cette leçon.');
      }
      final attempt = await ApiService.instance.recordModuleAttempt(
        level: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        score: totalCorrect,
        total: totalItems,
        duration: DateTime.now().difference(_start),
      );
      final passed = attempt['passed'] == true;
      final xp = passed && !alreadyCompleted ? 15 + (totalCorrect * 5) : 0;

      // Save additional statistics without blocking completion.
      try {
        await _firestore.updateSkill('listening', percentage);
        await _firestore.addXp(xp);
      } catch (e) {
        debugPrint('Could not save listening statistics: $e');
      }

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(passed ? 'Leçon validée !' : 'Continue à t’entraîner'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  passed ? Icons.check_circle : Icons.refresh,
                  color: passed ? Colors.green : AppColors.primary,
                  size: 60,
                ),
                const SizedBox(height: 16),
                Text(
                  '$totalCorrect / $totalItems bonnes réponses',
                  style: AppTextStyles.h2,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Résultat : $percentage%',
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: 8),
                Text(
                  'Temps passé : ${_formatLessonDuration(DateTime.now().difference(_start))}',
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: 12),
                Text(
                  '+$xp XP',
                  style: AppTextStyles.h2.copyWith(
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  passed
                      ? 'Module validé et progression enregistrée.'
                      : 'Il faut obtenir au moins 60 % pour valider ce module. Tu peux le refaire.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).pop();
                },
                child: const Text('Continuer'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isFinishing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible de sauvegarder : $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  String _formatLessonDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return minutes > 0 ? '$minutes min ${seconds.toString().padLeft(2, '0')} s' : '$seconds s';
  }

  // =========================================================
  // UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          _isQuiz
              ? 'Compréhension ${_questionIndex + 1}/${_questions.length}'
              : (_isExercise
                  ? 'Remets dans l’ordre ${_sentenceIndex + 1}/${_sentences.length}'
                  : 'Leçon d’écoute'),
          style: AppTextStyles.h2,
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            AudioService.instance.stopPlayback();
            Navigator.of(context).pop();
          },
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _isQuiz
                ? _buildQuiz()
                : (_isExercise ? _buildExercise() : _buildLesson()),
      ),
    );
  }

  // =========================================================
  // PERSONALIZED LISTENING COMPREHENSION
  // =========================================================

  Widget _buildQuiz() {
    if (_questions.isEmpty) return const Center(child: Text('Aucune question disponible.'));
    final question = _questions[_questionIndex];
    final options = (question['options'] as List? ?? []).map((e) => e.toString()).toList();
    final correctIndex = question['correct_index'];
    final safeCorrectIndex = correctIndex is int && correctIndex >= 0 && correctIndex < options.length
        ? correctIndex
        : 0;
    final correctAnswer = options.isEmpty ? '' : options[safeCorrectIndex];
    final explanation = question['explanation']?.toString() ?? '';
    final selectedIndex = _selectedOption == null ? -1 : options.indexOf(_selectedOption!);
    final isCorrect = _quizChecked && selectedIndex == correctIndex;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(
            value: (_questionIndex + 1) / _questions.length,
            minHeight: 7,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(height: 22),
          Text('Question ${_questionIndex + 1} sur ${_questions.length}',
              style: AppTextStyles.label.copyWith(color: AppColors.primary)),
          const SizedBox(height: 12),
          Text(question['question']?.toString() ?? '', style: AppTextStyles.h2),
          const SizedBox(height: 18),
          RadioGroup<String>(
            groupValue: _selectedOption,
            onChanged: (value) {
              if (_quizChecked) return;
              setState(() => _selectedOption = value);
            },
            child: Column(
              children: [
                for (var i = 0; i < options.length; i++)
                  RadioListTile<String>(
                    value: options[i],
                    title: Text(options[i]),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          if (_quizChecked)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isCorrect ? AppColors.successLight : AppColors.inputFill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${isCorrect ? "Bonne réponse !" : "La bonne réponse : $correctAnswer"}\n$explanation',
                style: AppTextStyles.body,
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _quizChecked
                  ? _nextQuestion
                  : (_selectedOption == null ? null : _checkQuizAnswer),
              child: Text(_quizChecked
                  ? (_questionIndex == _questions.length - 1 ? 'Terminer' : 'Question suivante')
                  : 'Vérifier'),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // LESSON PAGE
  // =========================================================

  Widget _buildLesson() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Purple lesson card.
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF8065D8),
                  Color(0xFF5944AE),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.headphones_rounded,
                  color: Colors.white,
                  size: 42,
                ),
                const SizedBox(height: 18),
                const Text(
                  'LISTENING PRACTICE',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _passageTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.moduleTitle,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),

          if (_lessonExplanation.isNotEmpty) ...[
            _sectionTitle('1. Explication'),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(_lessonExplanation, style: AppTextStyles.body),
            ),
            const SizedBox(height: 22),
          ],

          // 2. Audio demonstration.
          _sectionTitle('2. Démonstration : écoute et observe'),

          const SizedBox(height: 12),

          // Audio controls.

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.graphic_eq_rounded,
                  size: 42,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _audioButton(
                        icon: Icons.play_arrow_rounded,
                        label: 'Écouter',
                        onPressed: _isPlaying
                            ? null
                            : () => _playAudio(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _audioButton(
                        icon: Icons.slow_motion_video,
                        label: 'Lent',
                        onPressed: _isPlaying
                            ? null
                            : () => _playAudio(slow: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _audioButton(
                        icon: Icons.stop_rounded,
                        label: 'Stop',
                        onPressed: _stopAudio,
                      ),
                    ),
                  ],
                ),
                if (_isPlaying) ...[
                  const SizedBox(height: 14),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 6),
                  const Text(
                    'Lecture en cours...',
                    style: AppTextStyles.bodySecondary,
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Passage visibility.
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.menu_book_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text(
                    'Texte du passage',
                    style: AppTextStyles.body,
                  ),
                  trailing: Icon(
                    _showText
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                  ),
                  onTap: () {
                    setState(() {
                      _showText = !_showText;
                    });
                  },
                ),
                if (_showText)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _passage,
                          style: AppTextStyles.body.copyWith(height: 1.7),
                        ),
                        if (_passageTranslation.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Divider(),
                          Text(
                            _passageTranslation,
                            style: AppTextStyles.bodySecondary.copyWith(height: 1.6),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Vocabulary.
          _sectionTitle('Vocabulaire'),

          const SizedBox(height: 12),

          if (_vocab.isEmpty)
            _emptyCard('Aucun vocabulaire disponible pour cette leçon.')
          else
            ..._vocab.map(_buildVocabCard),

          const SizedBox(height: 24),

          // Start exercise.
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.extension_rounded,
                  size: 40,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 10),
                const Text(
                  '3. Questions et exercices',
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 8),
                const Text(
                  'À toi de jouer !',
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Écoute les phrases puis remets les mots dans le bon ordre.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _sentences.isEmpty ? null : _startExercise,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Commencer l’exercice'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: AppTextStyles.h2,
    );
  }

  Widget _audioButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.border,
        padding: const EdgeInsets.symmetric(
          horizontal: 6,
          vertical: 13,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildVocabCard(Vocab vocab) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vocab.en,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  vocab.fr,
                  style: AppTextStyles.bodySecondary,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _speakWord(vocab.en),
            icon: const Icon(
              Icons.volume_up_rounded,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: AppTextStyles.bodySecondary,
      ),
    );
  }

  // =========================================================
  // WORD ORDER EXERCISE PAGE
  // =========================================================

  Widget _buildExercise() {
    final currentSentence = _sentences[_sentenceIndex];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(
            value: (_sentenceIndex + 1) / _sentences.length,
            minHeight: 7,
            borderRadius: BorderRadius.circular(10),
          ),

          const SizedBox(height: 22),

          Text(
            'Phrase ${_sentenceIndex + 1} sur ${_sentences.length}',
            style: AppTextStyles.label.copyWith(
              color: AppColors.primary,
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'Écoute et remets les mots dans le bon ordre.',
            style: AppTextStyles.h2,
          ),

          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.headphones_rounded,
                  color: AppColors.primary,
                  size: 38,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Écoute la phrase',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () {
                    AudioService.instance.speakCached(currentSentence);
                  },
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Écouter la phrase'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'Ta réponse',
            style: AppTextStyles.h2,
          ),

          const SizedBox(height: 12),

          Container(
            constraints: const BoxConstraints(minHeight: 100),
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _isCorrect == true
                    ? AppColors.successLight
                    : AppColors.border,
                width: 1.5,
              ),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_answer.isEmpty)
                  const Text(
                    'Sélectionne les mots ci-dessous...',
                    style: AppTextStyles.bodySecondary,
                  ),
                ...List.generate(_answer.length, (index) {
                  return ActionChip(
                    label: Text(_answer[index]),
                    onPressed: _isCorrect == null
                        ? () => _removeWord(index)
                        : null,
                    backgroundColor: AppColors.primary.withValues(
                      alpha: 0.12,
                    ),
                  );
                }),
              ],
            ),
          ),

          const SizedBox(height: 22),

          const Text(
            'Mots disponibles',
            style: AppTextStyles.h2,
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ...List.generate(_pool.length, (index) {
                return ActionChip(
                  label: Text(_pool[index]),
                  onPressed: _isCorrect == null
                      ? () => _addWord(index)
                      : null,
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.border),
                );
              }),
            ],
          ),

          const SizedBox(height: 20),

          if (_isCorrect != null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _isCorrect!
                    ? AppColors.successLight
                    : AppColors.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    _isCorrect! ? Icons.check_circle : Icons.info_outline,
                    color: _isCorrect! ? Colors.green : AppColors.error,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _isCorrect!
                          ? 'Bravo ! Bonne réponse.'
                          : 'Pas tout à fait. Réécoute et réessaie.',
                      style: AppTextStyles.body,
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 18),

          if (_isCorrect == null)
            ElevatedButton(
              onPressed: _answer.isEmpty ? null : _checkAnswer,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: const Text('Vérifier ma réponse'),
            )
          else if (!_isCorrect!)
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _pool = [
                    ..._pool,
                    ..._answer,
                  ]..shuffle(_random);

                  _answer = [];
                  _isCorrect = null;
                });
              },
              child: const Text('Réessayer'),
            )
          else
            ElevatedButton(
              onPressed: _isFinishing ? null : _nextSentence,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: _isFinishing
                  ? const CircularProgressIndicator()
                  : Text(
                      _sentenceIndex < _sentences.length - 1
                          ? 'Phrase suivante'
                          : 'Terminer la leçon',
                    ),
            ),
        ],
      ),
    );
  }
}
