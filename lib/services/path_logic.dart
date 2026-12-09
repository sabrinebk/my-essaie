import '../core/constants.dart';
import '../data/learning_units.dart';
import '../models/learning.dart';
import '../models/user_profile.dart';

/// Règles du parcours personnalisé (niveau CEFR → unités ouvertes / recommandées).
class PathLogic {
  /// Unité terminée = leçon d'écoute faite + compréhension ≥ 60 % + 3 textes de shadowing réussis.
  static bool isComplete(UserProfile p, LearningUnit u) =>
      p.listeningDone(u.id) && p.comprehension(u.id) >= 60 && p.shadowDone(u.id).length >= 3;

  static int activitiesDone(UserProfile p, LearningUnit u) =>
      (p.listeningDone(u.id) ? 1 : 0) +
      (p.comprehension(u.id) >= 60 ? 1 : 0) +
      (p.shadowDone(u.id).length >= 3 ? 1 : 0);

  static double progress(UserProfile p, LearningUnit u) {
    final shadow = (p.shadowDone(u.id).length / u.seeds.length).clamp(0.0, 1.0);
    return ((p.listeningDone(u.id) ? 1 : 0) + (p.comprehension(u.id) >= 60 ? 1 : 0) + shadow) / 3;
  }

  /// Ouverte si elle est au niveau de l'utilisateur (ou en dessous), ou si l'unité précédente est terminée.
  static bool isUnlocked(UserProfile p, int index) {
    if (index >= learningUnits.length) return false;
    final u = learningUnits[index];
    final userIdx = kLevels.indexOf(p.level ?? 'A1');
    if (kLevels.indexOf(u.level) <= userIdx) return true;
    return index > 0 && isComplete(p, learningUnits[index - 1]);
  }

  /// Prochaine unité conseillée : première unité non terminée à partir du niveau de l'utilisateur.
  static LearningUnit recommended(UserProfile p) {
    final userIdx = kLevels.indexOf(p.level ?? 'A1');
    for (var i = 0; i < learningUnits.length; i++) {
      final u = learningUnits[i];
      if (kLevels.indexOf(u.level) >= userIdx && isUnlocked(p, i) && !isComplete(p, u)) return u;
    }
    return learningUnits.last;
  }
}