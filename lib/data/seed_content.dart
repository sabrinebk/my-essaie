import '../models/question.dart';

/// Contenu local de démarrage (fonctionne hors-ligne).
/// Plus tard : à migrer dans Firestore (collections units / lessons) pour le mettre à jour sans republier l'app.
Question _q(String id, String lvl, String prompt, List<String> opts, int ans, [String topic = '']) =>
    Question(id: id, level: lvl, prompt: prompt, options: opts, answerIndex: ans, topic: topic);

/// Test de positionnement : 3 questions par niveau, de A1 à C1.
final List<Question> placementQuestions = [
  _q('p1', 'A1', 'She ___ a student.', ['am', 'is', 'are'], 1, 'verb be'),
  _q('p2', 'A1', 'I have ___ apple.', ['a', 'an', 'the'], 1, 'articles'),
  _q('p3', 'A1', 'He ___ football every Sunday.', ['play', 'plays', 'playing'], 1, 'present simple'),
  _q('p4', 'A2', 'Yesterday I ___ to the cinema.', ['go', 'goed', 'went'], 2, 'past simple'),
  _q('p5', 'A2', 'This book is ___ than that one.', ['more good', 'better', 'best'], 1, 'comparatives'),
  _q('p6', 'A2', 'Look! It ___ now.', ['rains', 'is raining', 'rained'], 1, 'present continuous'),
  _q('p7', 'B1', 'I ___ in London since 2020.', ['live', 'lived', 'have lived'], 2, 'present perfect'),
  _q('p8', 'B1', 'If it rains, we ___ at home.', ['stay', 'will stay', 'would stay'], 1, 'first conditional'),
  _q('p9', 'B1', 'You ___ wear a seat belt. It is the law.', ['must', 'mustn\'t', 'don\'t have to'], 0, 'modals'),
  _q('p10', 'B2', 'If I ___ rich, I would travel the world.', ['am', 'were', 'will be'], 1, 'second conditional'),
  _q('p11', 'B2', 'The report ___ by the team yesterday.', ['wrote', 'was written', 'has wrote'], 1, 'passive'),
  _q('p12', 'B2', 'She said she ___ tired.', ['is', 'was', 'will be'], 1, 'reported speech'),
  _q('p13', 'C1', 'If I ___ known, I would have helped.', ['have', 'had', 'would have'], 1, 'third conditional'),
  _q('p14', 'C1', 'Never ___ such a beautiful view.', ['I have seen', 'have I seen', 'I saw'], 1, 'inversion'),
  _q('p15', 'C1', 'I wish I ___ harder last year.', ['studied', 'had studied', 'would study'], 1, 'wish'),
];
