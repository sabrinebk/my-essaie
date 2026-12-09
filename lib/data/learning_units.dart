import '../models/learning.dart';

const List<LearningUnit> learningUnits = [
  LearningUnit(
    id: 'a1-u1',
    level: 'A1',
    number: 1,
    title: 'Introducing Yourself',
    subtitle: 'Basic introductions and personal information',
    passageTitle: 'A New Student',
    passage: '''
Hello! My name is Emma.
I am a new student at the university.
I live in London with my family.
I like learning English and meeting new people.
''',
    vocab: [
      Vocab('student', 'étudiant'),
      Vocab('university', 'université'),
      Vocab('family', 'famille'),
      Vocab('people', 'personnes'),
    ],
    questions: [
      CompQuestion(
        'What is Emma?',
        [
          'A teacher',
          'A student',
          'A doctor',
          'A driver',
        ],
        1,
      ),
      CompQuestion(
        'Where does Emma live?',
        [
          'Paris',
          'London',
          'Rome',
          'Madrid',
        ],
        1,
      ),
    ],
    seeds: [
      ShadowSeed(
        'comedy',
        'A Simple Introduction',
        'Hello! My name is Emma and I am a student.',
      ),
      ShadowSeed(
        'detective',
        'The New Student',
        'Emma is a new student at the university.',
      ),
      ShadowSeed(
        'scifi',
        'A New World',
        'I live in London and I enjoy learning English.',
      ),
    ],
  ),

  // Add your other units here...
];

/// Returns all units belonging to a specific CEFR level.
List<LearningUnit> unitsForLevel(String level) {
  return learningUnits
      .where((unit) => unit.level == level)
      .toList();
}