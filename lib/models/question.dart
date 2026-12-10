class Question {
  final String id;
  final String level; // A1..C1
  final String prompt;
  final List<String> options;
  final int answerIndex;
  final String topic;

  const Question({
    required this.id,
    required this.level,
    required this.prompt,
    required this.options,
    required this.answerIndex,
    this.topic = '',
  });

  String get correctAnswer => options[answerIndex];
}
