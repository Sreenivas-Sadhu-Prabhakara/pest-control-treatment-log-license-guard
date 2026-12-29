import 'package:flutter_test/flutter_test.dart';
import 'package:pest_guard/data/register_repository.dart';
import 'package:pest_guard/data/register_store.dart';
import 'package:pest_guard/domain/chemical.dart';
import 'package:pest_guard/domain/contract.dart';
import 'package:pest_guard/domain/dates.dart';
import 'package:pest_guard/domain/quantity.dart';
import 'package:pest_guard/domain/treatment.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Record it, close the app, open it again, and it is still there" — tested
/// against the real repository over a mock storage backend, including that the
/// hash chain still verifies after a reload.
void main() {
  test('a logged treatment survives a reload and still verifies', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();

    final store = RegisterStore(RegisterRepository(prefs));
    final chem = Chemical(
      id: store.newChemicalId(),
      productName: 'Chlorpyrifos 20% EC',
      labelConcMin: Quantity.parse('0.5', '%'),
      labelConcMax: Quantity.parse('1.0', '%'),
    );
    await store.saveChemical(chem);
    final contract = Contract(
      id: store.newContractId(),
      client: 'Meadows HOA',
      site: 'Villa 12',
      warrantyYears: 5,
    );
    await store.saveContract(contract);
    await store.logTreatment(
      contractId: contract.id,
      kind: TreatmentKind.treatment,
      eventDate: CalendarDate(2026, 3, 10),
      applicator: 'R. Kumar',
      chemical: chem,
      concentration: Quantity.parse('1.0', '%')!,
      area: Quantity.parse('120.5', 'sq m')!,
      quantityApplied: Quantity.parse('36.15', 'L')!,
      batchNo: 'CPX-221',
    );

    // A fresh store over the same storage — as if the app were reopened.
    final reopened = RegisterStore(RegisterRepository(prefs));
    expect(reopened.loadError, isNull);
    expect(reopened.register.contracts, hasLength(1));
    expect(reopened.register.treatments, hasLength(1));
    expect(reopened.register.verifyLog().isIntact, isTrue);
    final cert = reopened.register.warrantyFor(
      reopened.register.contracts.single,
    );
    expect(cert.expiry, CalendarDate(2031, 3, 10));
  });
}
