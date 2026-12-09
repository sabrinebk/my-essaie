import 'api_service.dart';

/// Explication d'une erreur par l'IA (backend POST /feedback/exercise).
/// Utilisé par le test de niveau et les exercices de vocabulaire.
class AiFeedbackService {
  AiFeedbackService._();

  static final instance = AiFeedbackService._();

  /// Retourne un texte prêt à afficher (explication + astuce éventuelle).
  /// Lance une [ApiException] si le backend est indisponible.
  Future<String> explain({
    required String level,
    required String exerciseType, // grammar | vocabulary | listening | quiz
    required String question,
    required String userAnswer,
    required String correctAnswer,
    String? topic,
  }) async {
    final result = await ApiService.instance.exerciseFeedback(
      // Le schéma du backend n'accepte que A1…C1.
      level: level == 'C2' ? 'C1' : level,
      exerciseType: exerciseType,
      question: question,
      userAnswer: userAnswer,
      correctAnswer: correctAnswer,
      topic: topic,
    );

    final explanation = (result['explanation'] ?? '').toString().trim();
    final tip = result['tip'];

    if (tip is String && tip.trim().isNotEmpty && tip.trim() != 'null') {
      return '$explanation\n\n💡 ${tip.trim()}';
    }

    return explanation;
  }
}
