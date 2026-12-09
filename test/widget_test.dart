import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/data/seed_content.dart';

void main() {
  test('chaque question a une réponse valide', () {
    for (final q in placementQuestions) {
      expect(q.answerIndex, inInclusiveRange(0, q.options.length - 1));
    }
  });
}
