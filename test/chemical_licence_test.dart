import 'package:flutter_test/flutter_test.dart';
import 'package:pest_guard/domain/chemical.dart';
import 'package:pest_guard/domain/dates.dart';
import 'package:pest_guard/domain/licence.dart';
import 'package:pest_guard/domain/quantity.dart';

void main() {
  group('ConcentrationCheck — misleading-way 2', () {
    Chemical withRange(String lo, String hi) => Chemical(
      id: 'c1',
      productName: 'Chlorpyrifos 20% EC',
      labelConcMin: Quantity.parse(lo, percentUnit),
      labelConcMax: Quantity.parse(hi, percentUnit),
    );

    test('within, below and above the recorded range', () {
      final c = withRange('0.5', '1.0');
      expect(
        c.check(Quantity.parse('1.0', '%')!),
        ConcentrationCheck.withinLabel,
      );
      expect(
        c.check(Quantity.parse('0.25', '%')!),
        ConcentrationCheck.belowLabel,
      );
      expect(
        c.check(Quantity.parse('1.5', '%')!),
        ConcentrationCheck.aboveLabel,
      );
    });

    test('no range on file never reads as within', () {
      const c = Chemical(id: 'c1', productName: 'Mystery');
      final result = c.check(Quantity.parse('1.0', '%')!);
      expect(result, ConcentrationCheck.rangeNotSet);
      expect(result.isReassuring, isFalse);
    });

    test('rangeNotSet and notInRegister are distinct from withinLabel', () {
      expect(ConcentrationCheck.rangeNotSet.isReassuring, isFalse);
      expect(ConcentrationCheck.notInRegister.isReassuring, isFalse);
      expect(ConcentrationCheck.withinLabel.isReassuring, isTrue);
    });

    test('names collapse look-alikes', () {
      expect(normalizeName('Termidor SC'), normalizeName('termidor-sc'));
      expect(normalizeName('A. Rao'), normalizeName('a rao'));
    });
  });

  group('Licence status — misleading-way 1', () {
    final today = CalendarDate(2026, 12, 29);
    Licence withExpiry(CalendarDate? d) => Licence(
      id: 'l1',
      kind: LicenceKind.inPestControl,
      holder: 'Firm',
      expiryDate: d,
    );

    test('current, due-soon and expired', () {
      expect(
        withExpiry(CalendarDate(2027, 12, 1)).status(today, leadDays: 90),
        LicenceStatus.current,
      );
      expect(
        withExpiry(CalendarDate(2027, 1, 15)).status(today, leadDays: 90),
        LicenceStatus.dueSoon,
      );
      expect(
        withExpiry(CalendarDate(2026, 12, 1)).status(today, leadDays: 90),
        LicenceStatus.expired,
      );
    });

    test('no expiry on file is a loud unknown, not current', () {
      final status = withExpiry(null).status(today, leadDays: 90);
      expect(status, LicenceStatus.noExpiry);
      expect(status.needsAttention, isTrue);
    });

    test('days remaining is null when no expiry', () {
      expect(withExpiry(null).daysRemaining(today), isNull);
      expect(withExpiry(CalendarDate(2026, 12, 31)).daysRemaining(today), 2);
    });
  });
}
