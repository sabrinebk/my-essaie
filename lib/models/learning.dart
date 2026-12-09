/// Core learning models used throughout the app.
///
/// These classes describe the structure of a learning unit.
/// They do not contain UI code or Firestore logic.
library;

class Vocab {
  final String en;
  final String fr;

  const Vocab(
    this.en,
    this.fr,
  );
}

class CompQuestion {
  final String q;
  final List<String> options;
  final int answer;

  const CompQuestion(
    this.q,
    this.options,
    this.answer,
  );
}

class ShadowSeed {
  /// Key used by the genre system.
  /// Examples: comedy, detective, scifi...
  final String genre;

  final String title;
  final String text;

  const ShadowSeed(
    this.genre,
    this.title,
    this.text,
  );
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

/// One complete learning unit.
///
/// A unit contains:
/// - vocabulary
/// - listening/comprehension passage
/// - comprehension questions
/// - voice-shadowing exercises
class LearningUnit {
  final String id;

  /// CEFR level:
  /// A1, A2, B1, B2, C1
  final String level;

  final int number;

  final String title;
  final String subtitle;

  /// Main listening/reading passage.
  final String passageTitle;
  final String passage;

  /// Vocabulary associated with this unit.
  final List<Vocab> vocab;

  /// Comprehension quiz.
  final List<CompQuestion> questions;

  /// Shadowing content.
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

  /// Converts the raw shadowing seeds into complete ShadowText objects.
  List<ShadowText> get shadowing {
    return [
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
  }

  /// Splits the passage into individual sentences.
  List<String> get passageSentences {
    return passage
        .split(RegExp(r'(?<=[.!?])\s+'))
        .where((sentence) => sentence.trim().isNotEmpty)
        .toList();
  }

  /// Returns up to 3 suitable sentences for the
  /// "put the words in order" exercise.
  ///
  /// Preferred sentence length:
  /// 4 to 18 words.
  List<String> get reorderSentences {
    final all = passageSentences;

    final good = all.where((sentence) {
      final wordCount = sentence.trim().split(RegExp(r'\s+')).length;

      return wordCount >= 4 && wordCount <= 18;
    }).toList();

    return (good.length >= 3 ? good : all).take(3).toList();
  }
}