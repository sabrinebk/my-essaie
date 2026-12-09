import 'dart:convert';
import 'dart:io';

import 'package:flutter_application_1/data/seed_content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Test de niveau : 20 questions, 4 par niveau, réponses valides', () {
    expect(placementQuestions.length, 20);

    final perLevel = <String, int>{};

    for (final q in placementQuestions) {
      perLevel[q.level] = (perLevel[q.level] ?? 0) + 1;
      expect(q.answerIndex, inInclusiveRange(0, q.options.length - 1));
    }

    expect(perLevel.values.every((count) => count == 4), isTrue);
  });

  test('Vocabulaire : chaque leçon locale a 8 mots et 8 exercices valides', () {
    final raw = File('lib/assets/data/vocabulary_content.json').readAsStringSync();
    final lessons = json.decode(raw) as Map<String, dynamic>;

    expect(lessons.length, 18);

    lessons.forEach((moduleId, value) {
      final lesson = value as Map<String, dynamic>;
      final words = lesson['words'] as List;
      final exercises = lesson['exercises'] as List;

      expect(words.length, 8, reason: moduleId);
      expect(exercises.length, 8, reason: moduleId);

      for (final item in exercises) {
        final exercise = item as Map<String, dynamic>;
        final options = (exercise['options'] as List).cast<String>();

        expect(options.length, 4, reason: moduleId);
        expect(options.toSet().length, 4, reason: moduleId);
        expect(options, contains(exercise['answer']), reason: moduleId);
      }
    });
  });
}
