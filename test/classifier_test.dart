import 'package:djib_dial/djib_dial.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PatternClassifier', () {
    final classifier = PatternClassifier(
      failure: [RegExp('insuffisant|invalide|erreur')],
      success: [RegExp('felicitations|activ|succes')],
    );

    test('failure patterns win over success patterns', () {
      // "activation" matches the success pattern "activ", but the explicit
      // refusal must dominate.
      expect(
        classifier.classify('Activation impossible : solde insuffisant.'),
        UssdOutcome.failure,
      );
    });

    test('success response', () {
      expect(
        classifier.classify('Félicitations, votre forfait a été activé.'),
        UssdOutcome.success,
      );
    });

    test('patterns run on the normalized text (diacritics folded)', () {
      // "Félicitations" only matches "felicitations" after normalization.
      expect(classifier.classify('Félicitations !'), UssdOutcome.success);
    });

    test('unrecognized response', () {
      expect(
        classifier.classify('Votre demande est en cours.'),
        UssdOutcome.unknown,
      );
    });

    test('empty response', () {
      expect(classifier.classify(''), UssdOutcome.unknown);
      expect(classifier.classify('   '), UssdOutcome.unknown);
    });

    test('custom normalizer replaces the French default', () {
      final caseSensitive = PatternClassifier(
        failure: [RegExp('DENIED')],
        success: [RegExp('OK')],
        normalize: (raw) => raw.trim(),
      );
      expect(caseSensitive.classify(' DENIED '), UssdOutcome.failure);
      expect(caseSensitive.classify('denied'), UssdOutcome.unknown);
    });
  });
}
