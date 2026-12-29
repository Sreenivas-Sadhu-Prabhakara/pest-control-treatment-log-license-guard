import 'package:flutter_test/flutter_test.dart';
import 'package:pest_guard/domain/decimals.dart';

/// Guards misleading-way 6: a mangled number. Commas must be a thousands
/// grouping or nothing; a fraction longer than the scale is refused, never
/// rounded to something that reads as "none".
void main() {
  group('thousands grouping', () {
    test('accepts international grouping', () {
      expect(dropThousandsGrouping('100,000'), '100000');
      expect(dropThousandsGrouping('1,234,567'), '1234567');
    });

    test('accepts Indian grouping', () {
      expect(dropThousandsGrouping('1,00,000'), '100000');
      expect(dropThousandsGrouping('12,34,567'), '1234567');
    });

    test('refuses a decimal comma', () {
      expect(dropThousandsGrouping('80,50'), isNull); // not 8050
    });

    test('refuses a misplaced group', () {
      expect(dropThousandsGrouping('1,5'), isNull);
      expect(
        dropThousandsGrouping('1,00,00'),
        isNull,
      ); // was once read as 10,000
    });

    test('plain digits pass through', () {
      expect(dropThousandsGrouping('1000'), '1000');
    });
  });

  group('parseScaled', () {
    test('keeps exactly scale places', () {
      expect(parseScaled('120.5', 3), 120500);
      expect(parseScaled('1', 2), 100);
      expect(parseScaled('0.125', 3), 125);
    });

    test('refuses a fraction longer than the scale instead of rounding', () {
      expect(parseScaled('1.2345', 3), isNull);
      expect(parseScaled('0.001', 2), isNull); // would become 0 — refuse
    });

    test('refuses a decimal comma and spaces inside the number', () {
      expect(parseScaled('80,50', 2), isNull);
      expect(parseScaled('1 000', 2), isNull);
      expect(parseScaled('2.0.0', 2), isNull);
    });

    test('accepts grouped integers with a decimal', () {
      expect(parseScaled('1,00,000.50', 2), 10000050);
    });
  });

  group('round-trip', () {
    test('format then parse returns the same value', () {
      for (final v in <int>[0, 5, 1000, 120500, 60150, 999999]) {
        final text = formatScaled(v, 3);
        expect(parseScaled(text, 3), v, reason: 'round-trip of $v via "$text"');
      }
    });

    test('trims trailing zeros', () {
      expect(formatScaled(1500, 3), '1.5');
      expect(formatScaled(120000, 3), '120');
      expect(formatScaled(125, 3), '0.125');
    });
  });
}
