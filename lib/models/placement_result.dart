import 'question.dart';

/// Réponse donnée à une question du test de niveau.
class PlacementAnswer {
  final Question question;
  final int selectedIndex;

  const PlacementAnswer({
    required this.question,
    required this.selectedIndex,
  });

  bool get isCorrect => selectedIndex == question.answerIndex;

  String get selectedText => question.options[selectedIndex];

  /// Format enregistré dans Firestore : users/{uid}.placementResult.answers
  Map<String, dynamic> toMap() {
    return {
      'id': question.id,
      'level': question.level,
      'topic': question.topic,
      'selected': selectedText,
      'correct': question.correctAnswer,
      'isCorrect': isCorrect,
    };
  }
}
