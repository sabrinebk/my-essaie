library;

/// Modèles d'une leçon de vocabulaire (mots + exercices).
///
/// Le même format JSON est utilisé par :
/// - assets/data/vocabulary_content.json (contenu local, hors-ligne)
/// - le champ `content` d'un module Firestore
/// - la réponse du backend POST /generate-lesson (type = vocabulary)

class VocabWord {
  final String en;
  final String fr;
  final String ipa;
  final String example;
  final String exampleFr;

  const VocabWord({
    required this.en,
    required this.fr,
    this.ipa = '',
    this.example = '',
    this.exampleFr = '',
  });

  factory VocabWord.fromMap(Map<String, dynamic> data) {
    return VocabWord(
      en: (data['en'] ?? '').toString(),
      fr: (data['fr'] ?? '').toString(),
      ipa: (data['ipa'] ?? '').toString(),
      example: (data['example'] ?? '').toString(),
      exampleFr: (data['example_fr'] ?? '').toString(),
    );
  }
}

/// Types d'exercices : fill_blank, meaning, translate.
class VocabExercise {
  final String type;
  final String question;
  final String hint;
  final List<String> options;
  final String answer;
  final String explanation;
  final String audio;

  const VocabExercise({
    required this.type,
    required this.question,
    this.hint = '',
    required this.options,
    required this.answer,
    this.explanation = '',
    this.audio = '',
  });

  factory VocabExercise.fromMap(Map<String, dynamic> data) {
    final rawOptions = data['options'];

    return VocabExercise(
      type: (data['type'] ?? 'meaning').toString(),
      question: (data['question'] ?? '').toString(),
      hint: (data['hint'] ?? '').toString(),
      options: rawOptions is List
          ? rawOptions.map((item) => item.toString()).toList()
          : <String>[],
      answer: (data['answer'] ?? '').toString(),
      explanation: (data['explanation'] ?? '').toString(),
      audio: (data['audio'] ?? '').toString(),
    );
  }

  bool get isFillBlank => type == 'fill_blank';

  bool get isValid =>
      question.isNotEmpty && options.length >= 2 && options.contains(answer);
}

class VocabularyLesson {
  final String title;
  final String introduction;
  final List<VocabWord> words;
  final List<VocabExercise> exercises;

  const VocabularyLesson({
    required this.title,
    this.introduction = '',
    required this.words,
    required this.exercises,
  });

  /// Retourne null si le contenu est inutilisable.
  static VocabularyLesson? tryParse(Map<String, dynamic> data) {
    final rawWords = data['words'];
    final rawExercises = data['exercises'];

    if (rawWords is! List || rawExercises is! List) return null;

    final words = rawWords
        .whereType<Map>()
        .map((item) => VocabWord.fromMap(Map<String, dynamic>.from(item)))
        .where((word) => word.en.isNotEmpty && word.fr.isNotEmpty)
        .toList();

    final exercises = rawExercises
        .whereType<Map>()
        .map((item) => VocabExercise.fromMap(Map<String, dynamic>.from(item)))
        .where((exercise) => exercise.isValid)
        .toList();

    if (words.isEmpty || exercises.isEmpty) return null;

    return VocabularyLesson(
      title: (data['title'] ?? '').toString(),
      introduction: (data['introduction'] ?? '').toString(),
      words: words,
      exercises: exercises,
    );
  }
}

/// Réponse de l'élève à un exercice (utilisée par l'écran de correction).
class VocabAttempt {
  final VocabExercise exercise;
  final String selected;

  const VocabAttempt({
    required this.exercise,
    required this.selected,
  });

  bool get isCorrect => selected == exercise.answer;
}
