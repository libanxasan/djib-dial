import 'package:djib_dial/djib_dial.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeUssdText', () {
    test('lowercase, diacritics folded, whitespace collapsed', () {
      expect(
        normalizeUssdText('Félicitations,  votre   forfait a été activé.'),
        'felicitations, votre forfait a ete active.',
      );
    });

    test('French navigation lines are stripped', () {
      const raw = 'Forfait Median valable\n\n00: menu\n0: retour\nsuivant';
      expect(normalizeUssdText(raw), 'forfait median valable');
    });

    test('custom navigation-line pattern', () {
      const raw = 'Bundle active\n0: back';
      // Default (French) pattern leaves the English nav line alone…
      expect(normalizeUssdText(raw), 'bundle active 0: back');
      // …a custom pattern strips it.
      expect(
        normalizeUssdText(
          raw,
          navLinePattern: RegExp(r'^\s*0\s*:\s*back\s*$', multiLine: true),
        ),
        'bundle active',
      );
    });

    test('custom diacritic fold', () {
      expect(
        normalizeUssdText('Mañana', diacritics: 'ñÑ', plainEquivalents: 'nN'),
        'manana',
      );
    });
  });

  group('parseFlexibleNumber', () {
    test('comma decimal', () {
      expect(parseFlexibleNumber('157,22'), closeTo(157.22, 0.001));
    });

    test('dot decimal', () {
      expect(parseFlexibleNumber('6.57'), closeTo(6.57, 0.001));
    });

    test('dot thousands, comma decimal', () {
      expect(parseFlexibleNumber('1.250,50'), closeTo(1250.50, 0.001));
    });

    test('space thousands, comma decimal', () {
      expect(parseFlexibleNumber('1 250,50'), closeTo(1250.50, 0.001));
    });

    test('plain integer', () {
      expect(parseFlexibleNumber('500'), 500);
    });

    test('sentence-ending punctuation trimmed', () {
      expect(parseFlexibleNumber('120.00.'), closeTo(120.0, 0.001));
    });

    test('no number', () {
      expect(parseFlexibleNumber(''), isNull);
      expect(parseFlexibleNumber('abc'), isNull);
    });
  });
}
