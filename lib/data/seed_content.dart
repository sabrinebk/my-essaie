import '../models/question.dart';

/// Contenu local de démarrage (fonctionne hors-ligne).
/// Plus tard : à migrer dans Firestore (collections units / lessons) pour le mettre à jour sans republier l'app.
Question _q(String id, String lvl, String prompt, List<String> opts, int ans, [String topic = '']) =>
    Question(id: id, level: lvl, prompt: prompt, options: opts, answerIndex: ans, topic: topic);

/// Test de positionnement : 4 questions par niveau, de A1 à C1.
final List<Question> placementQuestions = [
  _q('p1', 'A1', 'She ___ a student.', ['am', 'is', 'are'], 1, 'verb be'),
  _q('p2', 'A1', 'I have ___ apple.', ['a', 'an', 'the'], 1, 'articles'),
  _q('p3', 'A1', 'He ___ football every Sunday.', ['play', 'plays', 'playing'], 1, 'present simple'),
  _q('p4', 'A1', 'What ___ your name?', ['is', 'are', 'do'], 0, 'questions with be'),
  _q('p5', 'A2', 'Yesterday I ___ to the cinema.', ['go', 'goed', 'went'], 2, 'past simple'),
  _q('p6', 'A2', 'This book is ___ than that one.', ['more good', 'better', 'best'], 1, 'comparatives'),
  _q('p7', 'A2', 'Look! It ___ now.', ['rains', 'is raining', 'rained'], 1, 'present continuous'),
  _q('p8', 'A2', 'There ___ two apples on the table.', ['is', 'are', 'be'], 1, 'there is / there are'),
  _q('p9', 'B1', 'I ___ in London since 2020.', ['live', 'lived', 'have lived'], 2, 'present perfect'),
  _q('p10', 'B1', 'If it rains, we ___ at home.', ['stay', 'will stay', 'would stay'], 1, 'first conditional'),
  _q('p11', 'B1', 'You ___ wear a seat belt. It is the law.', ['must', 'mustn\'t', 'don\'t have to'], 0, 'modals'),
  _q('p12', 'B1', 'I am not used to ___ up early.', ['get', 'getting', 'got'], 1, 'be used to'),
  _q('p13', 'B2', 'If I ___ rich, I would travel the world.', ['am', 'were', 'will be'], 1, 'second conditional'),
  _q('p14', 'B2', 'The report ___ by the team yesterday.', ['wrote', 'was written', 'has wrote'], 1, 'passive'),
  _q('p15', 'B2', 'She said she ___ tired.', ['is', 'was', 'will be'], 1, 'reported speech'),
  _q('p16', 'B2', 'By next year, I ___ my degree.', ['will finish', 'will have finished', 'finish'], 1, 'future perfect'),
  _q('p17', 'C1', 'If I ___ known, I would have helped.', ['have', 'had', 'would have'], 1, 'third conditional'),
  _q('p18', 'C1', 'Never ___ such a beautiful view.', ['I have seen', 'have I seen', 'I saw'], 1, 'inversion'),
  _q('p19', 'C1', 'I wish I ___ harder last year.', ['studied', 'had studied', 'would study'], 1, 'wish'),
  _q('p20', 'C1', 'Not only ___ late, but he also forgot the documents.', ['he arrived', 'did he arrive', 'he did arrive'], 1, 'inversion'),
];
