import 'package:flutter_test/flutter_test.dart';
import 'package:pest_guard/domain/chemical.dart';
import 'package:pest_guard/domain/contract.dart';
import 'package:pest_guard/domain/dates.dart';
import 'package:pest_guard/domain/licence.dart';
import 'package:pest_guard/domain/quantity.dart';
import 'package:pest_guard/domain/register.dart';
import 'package:pest_guard/domain/treatment.dart';

/// A chemical with a 0.5–1.0% recorded label range.
final chem = Chemical(
  id: 'c1',
  productName: 'Chlorpyrifos 20% EC',
  activeIngredient: 'Chlorpyrifos 20%',
  registrationNo: 'CIR-12345',
  labelConcMin: Quantity.parse('0.5', '%'),
  labelConcMax: Quantity.parse('1.0', '%'),
);

const contract = Contract(
  id: 'k1',
  client: 'Meadows HOA',
  site: 'Villa 12',
  serviceType: ServiceType.antiTermite,
  warrantyYears: 5,
);

Register appendT1(Register r) => r.appendTreatment(
  id: 'e1',
  contractId: 'k1',
  kind: TreatmentKind.treatment,
  eventDate: CalendarDate(2026, 3, 10),
  recordedAt: DateTime(2026, 3, 10, 9, 0),
  applicator: 'R. Kumar',
  chemical: ChemicalSnapshot.of(chem),
  concentration: Quantity.parse('1.0', '%')!,
  area: Quantity.parse('120.5', 'sq m')!,
  quantityApplied: Quantity.parse('36.15', 'L')!,
  batchNo: 'CPX-221',
);

Register appendT2(Register r) => r.appendTreatment(
  id: 'e2',
  contractId: 'k1',
  kind: TreatmentKind.treatment,
  eventDate: CalendarDate(2026, 3, 11),
  recordedAt: DateTime(2026, 3, 11, 9, 0),
  applicator: 'R. Kumar',
  chemical: ChemicalSnapshot.of(chem),
  concentration: Quantity.parse('1.5', '%')!, // above label
  area: Quantity.parse('80', 'sq m')!,
  quantityApplied: Quantity.parse('24', 'L')!,
  batchNo: 'CPX-221',
);

Register seeded() {
  var r = Register.empty.withChemical(chem).withContract(contract);
  r = appendT1(r);
  r = appendT2(r);
  return r;
}

void main() {
  test('appending seals a verifiable chain in order', () {
    final r = seeded();
    expect(r.treatments, hasLength(2));
    expect(r.treatments[0].prevHash, isNot(r.treatments[1].prevHash));
    expect(r.treatments[1].prevHash, r.treatments[0].hash);
    expect(r.verifyLog().isIntact, isTrue);
  });

  test('a correction supersedes the original regardless of record order', () {
    // Record t1, t2, THEN a correction of t1 (recorded last, out of order).
    var r = seeded();
    r = r.appendTreatment(
      id: 'e3',
      contractId: 'k1',
      kind: TreatmentKind.correction,
      supersedesId: 'e1',
      eventDate: CalendarDate(2026, 3, 10),
      recordedAt: DateTime(2026, 3, 12, 9, 0),
      applicator: 'R. Kumar',
      chemical: ChemicalSnapshot.of(chem),
      concentration: Quantity.parse('0.8', '%')!,
      area: Quantity.parse('121', 'sq m')!,
      quantityApplied: Quantity.parse('36.3', 'L')!,
      batchNo: 'CPX-221',
    );

    final effective = r.effectiveTreatments('k1');
    expect(effective.map((t) => t.id), containsAll(<String>['e3', 'e2']));
    expect(effective.map((t) => t.id), isNot(contains('e1')));
    expect(effective, hasLength(2));
    // The log itself keeps all three lines, append-only.
    expect(r.logFor('k1'), hasLength(3));
    expect(r.verifyLog().isIntact, isTrue);
  });

  test('warranty expiry derives from the last effective treatment', () {
    final w = seeded().warrantyFor(contract);
    expect(w.lastTreatment, CalendarDate(2026, 3, 11));
    expect(w.expiry, CalendarDate(2031, 3, 11)); // +5 years
  });

  test('no treatment means no derivable warranty, not a reassuring date', () {
    final w = Register.empty.withContract(contract).warrantyFor(contract);
    expect(w.lastTreatment, isNull);
    expect(w.isDerivable, isFalse);
  });

  group('misleading-way 1 — licence alerts surface loudly', () {
    final today = CalendarDate(2026, 12, 29);
    test('expired and no-expiry sort above current and count as attention', () {
      final r = Register.empty.copyWith(
        licences: <Licence>[
          Licence(
            id: 'l1',
            kind: LicenceKind.inPestControl,
            holder: 'Firm',
            expiryDate: CalendarDate(2030, 1, 1),
          ),
          const Licence(
            id: 'l2',
            kind: LicenceKind.phFdaHandler,
            holder: 'Applicator A',
          ), // no expiry
          Licence(
            id: 'l3',
            kind: LicenceKind.inPestControl,
            holder: 'Firm',
            expiryDate: CalendarDate(2026, 1, 1),
          ), // expired
        ],
      );
      final alerts = r.licenceAlerts(today);
      expect(alerts.first.status, LicenceStatus.expired);
      expect(alerts[1].status, LicenceStatus.noExpiry);
      expect(r.attentionCount(today), 2);
    });
  });

  group('misleading-way 3/trap 23 — a damaged file is refused, loudly', () {
    test('round-trips a clean register', () {
      final r = seeded();
      final back = Register.fromJsonStrict(r.toJson());
      expect(back.treatments, hasLength(2));
      expect(back.verifyLog().isIntact, isTrue);
      expect(back.contractById('k1')!.client, 'Meadows HOA');
    });

    test(
      'an unreadable treatment record throws rather than loading as empty',
      () {
        final json = seeded().toJson();
        (json['treatments'] as List)[0] = <String, dynamic>{
          'id': 'e1',
        }; // gutted
        expect(() => Register.fromJsonStrict(json), throwsFormatException);
      },
    );

    test('an unknown version throws', () {
      final json = seeded().toJson();
      json['version'] = 2;
      expect(() => Register.fromJsonStrict(json), throwsFormatException);
    });

    test('a treatment edited in storage fails verification at its index', () {
      final json = seeded().toJson();
      // Change a saved area but keep the stored hash: a silent tamper.
      final t0 = (json['treatments'] as List)[0] as Map<String, dynamic>;
      (t0['area'] as Map<String, dynamic>)['milli'] = 999999;
      final tampered = Register.fromJsonStrict(json);
      final result = tampered.verifyLog();
      expect(result.isIntact, isFalse);
      expect(result.brokenAt, 0);
    });
  });
}
