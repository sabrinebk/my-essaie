/// Modèles du parcours : unités CEFR → leçon d'écoute, compréhension, Voice Shadowing.

class Vocab {
  final String en;
  final String fr;
  const Vocab(this.en, this.fr);
}

class CompQuestion {
  final String q;
  final List<String> options;
  final int answer;
  const CompQuestion(this.q, this.options, this.answer);
}

class ShadowSeed {
  final String genre; // clé de kGenres (comedy, detective, scifi…)
  final String title;
  final String text;
  const ShadowSeed(this.genre, this.title, this.text);
}

class ShadowText {
  final String id;
  final String unitId;
  final String level;
  final String genre;
  final String title;
  final String text;
  const ShadowText({
    required this.id,
    required this.unitId,
    required this.level,
    required this.genre,
    required this.title,
    required this.text,
  });
}

class LearningUnit {
  final String id;
  final String level; // A1..C1
  final int number;
  final String title;
  final String subtitle;
  final String passageTitle;
  final String passage;
  final List<Vocab> vocab;
  final List<CompQuestion> questions;
  final List<ShadowSeed> seeds;

  const LearningUnit({
    required this.id,
    required this.level,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.passageTitle,
    required this.passage,
    required this.vocab,
    required this.questions,
    required this.seeds,
  });

  List<ShadowText> get shadowing => [
        for (var i = 0; i < seeds.length; i++)
          ShadowText(
            id: '$id-s${i + 1}',
            unitId: id,
            level: level,
            genre: seeds[i].genre,
            title: seeds[i].title,
            text: seeds[i].text,
          ),
      ];

  List<String> get passageSentences =>
      passage.split(RegExp(r'(?<=[.!?])\s+')).where((s) => s.trim().isNotEmpty).toList();

  /// 3 phrases (4 à 18 mots) du texte, pour l'exercice « remets les mots dans l'ordre ».
  List<String> get reorderSentences {
    final all = passageSentences;
    final good = all.where((s) {
      final n = s.split(' ').length;
      return n >= 4 && n <= 18;
    }).toList();
    return (good.length >= 3 ? good : all).take(3).toList();
  }
}
