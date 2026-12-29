import 'package:flutter_test/flutter_test.dart';
import 'package:pest_guard/domain/dates.dart';
import 'package:pest_guard/domain/money.dart';
import 'package:pest_guard/domain/quantity.dart';

void main() {
  group('Quantity', () {
    test('parses and labels with its unit', () {
      final q = Quantity.parse('120.5', 'sq m')!;
      expect(q.milli, 120500);
      expect(q.label, '120.5 sq m');
    });

    test('rejects a bad number', () {
      expect(Quantity.parse('1,5', '%'), isNull);
      expect(Quantity.parse('', 'L'), isNull);
    });

    test('totals never cross units', () {
      final totals = totalsByUnit(<Quantity>[
        Quantity.parse('120.5', 'sq m')!,
        Quantity.parse('80', 'sq m')!,
        Quantity.parse('4.2', 'L')!,
      ]);
      expect(totals['sq m'], '200.5');
      expect(totals['L'], '4.2');
    });

    test('empty input gives an empty map, not a zero', () {
      expect(totalsByUnit(<Quantity>[]), isEmpty);
    });

    test('round-trips through JSON', () {
      final q = Quantity.parse('0.125', '%')!;
      expect(Quantity.fromJson(q.toJson()), q);
    });
  });

  group('money', () {
    test('parses fees in major units to minor', () {
      expect(parseFeeMinor('1000'), 100000);
      expect(parseFeeMinor('₹1,000'), 100000);
      expect(parseFeeMinor('Rs 1000'), 100000);
      expect(parseFeeMinor('1,000.50'), 100050);
    });

    test('refuses a decimal comma', () {
      expect(parseFeeMinor('80,50'), isNull);
    });

    test('formats by grouping', () {
      expect(formatMoney(100000, Currency.inr), '₹1,000');
      expect(formatMoney(10000000, Currency.inr), '₹1,00,000');
      expect(formatMoney(10000000, Currency.php), '₱100,000');
    });

    test('fee input string round-trips', () {
      expect(parseFeeMinor(feeToInputString(100050)), 100050);
    });
  });

  group('CalendarDate', () {
    test('parses a real date and rejects an impossible one', () {
      expect(CalendarDate.parseIso('2026-03-10')!.readable, '10 Mar 2026');
      expect(CalendarDate.parseIso('2026-02-31'), isNull); // not rolled over
      expect(CalendarDate.parseIso('2026-13-01'), isNull);
    });

    test('plusYears clamps a leap day', () {
      expect(CalendarDate(2024, 2, 29).plusYears(1), CalendarDate(2025, 2, 28));
      expect(CalendarDate(2026, 3, 11).plusYears(5), CalendarDate(2031, 3, 11));
    });

    test('counts whole calendar days, leap years included', () {
      expect(
        CalendarDate(2026, 1, 1).differenceInDays(CalendarDate(2026, 12, 31)),
        364,
      );
      expect(
        CalendarDate(2024, 2, 28).differenceInDays(CalendarDate(2024, 3, 1)),
        2,
      );
      expect(
        CalendarDate(2026, 6, 1).differenceInDays(CalendarDate(2026, 5, 2)),
        -30,
      );
    });
  });
}
