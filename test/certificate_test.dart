import 'package:flutter_test/flutter_test.dart';
import 'package:pest_guard/domain/certificate.dart';
import 'package:pest_guard/domain/dates.dart';
import 'package:pest_guard/domain/register.dart';

import 'register_test.dart' show contract, seeded;

/// The tool's main job, checked against a hand calculation:
///
///   t1  2026-03-10  1.0% over 120.5 sq m, 36.15 L  (within 0.5–1.0% label)
///   t2  2026-03-11  1.5% over 80 sq m,    24 L     (ABOVE label)
///
///   area total     = 120.5 + 80    = 200.5 sq m
///   quantity total = 36.15 + 24    = 60.15 L
///   warranty       = last date 2026-03-11 + 5 years = 2031-03-11
///   warnings       = one, for the above-label concentration on t2
void main() {
  test('certificate matches the hand calculation', () {
    final cert = buildCertificate(
      seeded(),
      contract,
      now: DateTime(2026, 3, 12, 10, 0),
    );

    expect(cert.hasTreatments, isTrue);
    expect(cert.lines, hasLength(2));
    expect(cert.areaTotals['sq m'], '200.5');
    expect(cert.quantityTotals['L'], '60.15');
    expect(cert.warranty.expiry, CalendarDate(2031, 3, 11));
    expect(cert.logIntact, isTrue);

    // Exactly one warning: the above-label concentration.
    expect(cert.warnings, hasLength(1));
    expect(cert.warnings.single, contains('ABOVE'));

    final text = cert.plainText;
    expect(text, contains('this tool\u2019s own working layout'));
    expect(text, contains('Valid until: 11 Mar 2031'));
    expect(text, contains('200.5 sq m'));
    expect(text, contains('60.15 L'));
  });

  test('an empty log cannot be certified as work done', () {
    final r = seeded().copyWith(treatments: const []); // same contract, no log
    final cert = buildCertificate(r, contract, now: DateTime(2026, 3, 12));
    expect(cert.hasTreatments, isFalse);
    expect(cert.plainText, contains('No treatments have been logged'));
  });

  test('a broken log stamps the certificate, not a clean pass', () {
    // Tamper with a saved area but keep the stored hash, then reload.
    final json = seeded().toJson();
    final t0 = (json['treatments'] as List)[0] as Map<String, dynamic>;
    (t0['area'] as Map<String, dynamic>)['milli'] = 1;
    final tampered = Register.fromJsonStrict(json);

    final cert = buildCertificate(
      tampered,
      contract,
      now: DateTime(2026, 3, 12),
    );
    expect(cert.logIntact, isFalse);
    expect(cert.plainText, contains('FAILS VERIFICATION'));
  });
}
