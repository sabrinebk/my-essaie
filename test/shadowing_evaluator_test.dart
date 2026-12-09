import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/services/shadowing_evaluator.dart';

void main() {
  const ref = "Hi! I'm Mia, your new neighbour. Nice to meet you!";

  test('lecture parfaite = 100 %', () {
    final r = ShadowingEvaluator.evaluate(ref, "hi I'm mia your new neighbour nice to meet you");
    expect(r.score, 100);
    expect(r.words.every((w) => w.status == 'correct'), true);
  });

  test('mot oublié et mot faux sont signalés', () {
    final r = ShadowingEvaluator.evaluate(ref, 'hi I\'m mia your new neighbour nice to meat you');
    final bad = r.words.where((w) => w.status != 'correct').toList();
    expect(bad.length, 1);
    expect(bad.first.word, 'meet');
    expect(bad.first.heard, 'meat');

    final r2 = ShadowingEvaluator.evaluate(ref, 'hi mia your new neighbour nice to meet you');
    expect(r2.words.firstWhere((w) => w.status == 'missing').word, "i'm");
  });

  test('les chiffres sont convertis en mots', () {
    final r = ShadowingEvaluator.evaluate('I am twenty years old', 'I am 20 years old');
    expect(r.score, 100);
  });

  test('nombre de mots = nombre de spans du texte affiché', () {
    final r = ShadowingEvaluator.evaluate(ref, 'nothing');
    expect(r.words.length, ShadowingEvaluator.spans(ref).length);
  });
}
