import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pest_guard/data/register_repository.dart';
import 'package:pest_guard/data/register_store.dart';
import 'package:pest_guard/domain/chemical.dart';
import 'package:pest_guard/domain/contract.dart';
import 'package:pest_guard/domain/dates.dart';
import 'package:pest_guard/domain/quantity.dart';
import 'package:pest_guard/domain/treatment.dart';
import 'package:pest_guard/main.dart';

/// Pumps the real app on a cheap phone (390x844), optionally at a larger text
/// scale, with a book held in memory (no storage plugin). The store, screens
/// and arithmetic are the real ones.
Future<RegisterStore> pumpApp(
  WidgetTester tester, {
  RegisterStore? store,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  if (textScale != 1.0) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final s = store ?? RegisterStore(RegisterRepository.unavailable());
  await tester.pumpWidget(PestGuardApp(store: s));
  await tester.pumpAndSettle();
  return s;
}

/// A store with one chemical, one contract and one logged treatment, so the
/// detail and certificate screens have something to render.
Future<RegisterStore> seededStore() async {
  final s = RegisterStore(RegisterRepository.unavailable());
  final chem = Chemical(
    id: s.newChemicalId(),
    productName: 'Chlorpyrifos 20% EC',
    registrationNo: 'CIR-12345',
    labelConcMin: Quantity.parse('0.5', '%'),
    labelConcMax: Quantity.parse('1.0', '%'),
  );
  await s.saveChemical(chem);
  final contract = Contract(
    id: s.newContractId(),
    client: 'Meadows HOA',
    site: 'Villa 12',
    serviceType: ServiceType.antiTermite,
    warrantyYears: 5,
  );
  await s.saveContract(contract);
  await s.logTreatment(
    contractId: contract.id,
    kind: TreatmentKind.treatment,
    eventDate: CalendarDate(2026, 3, 10),
    applicator: 'R. Kumar',
    chemical: chem,
    concentration: Quantity.parse('1.5', '%')!, // above label on purpose
    area: Quantity.parse('120.5', 'sq m')!,
    quantityApplied: Quantity.parse('36.15', 'L')!,
    batchNo: 'CPX-221',
  );
  return s;
}

void main() {
  testWidgets('empty home invites the first contract and warns of no data', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Pest Guard'), findsOneWidget);
    expect(find.text('Licence guard'), findsOneWidget);
    expect(find.text('Chemical register'), findsOneWidget);
    expect(find.text('Contracts'), findsOneWidget);
    expect(find.textContaining('No contracts yet'), findsOneWidget);
  });

  testWidgets(
    'full job: add a chemical, a contract, log a treatment, certificate gates on acknowledgement',
    (tester) async {
      final store = await pumpApp(tester);

      // 1. Add a chemical with a label range.
      await tester.tap(find.byKey(const Key('open-chemicals')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FloatingActionButton, 'Add'));
      await tester.pumpAndSettle();
      final cf = find.byType(TextField);
      await tester.enterText(cf.at(0), 'Chlorpyrifos 20% EC');
      await tester.enterText(cf.at(2), 'CIR-12345');
      await tester.enterText(cf.at(3), '0.5');
      await tester.enterText(cf.at(4), '1.0');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save chemical'));
      await tester.pumpAndSettle();
      expect(store.register.chemicals, hasLength(1));
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. Add a contract.
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      final kf = find.byType(TextField);
      await tester.enterText(kf.at(0), 'Meadows HOA');
      await tester.enterText(kf.at(1), 'Villa 12');
      await tester.enterText(kf.at(2), '5'); // warranty years
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save contract'));
      await tester.pumpAndSettle();
      expect(store.register.contracts, hasLength(1));

      // 3. Open the contract and log a treatment.
      await tester.tap(find.text('Meadows HOA — Villa 12'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Log a treatment'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('chemical-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chlorpyrifos 20% EC').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Today'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).at(1),
        '1.0',
      ); // concentration (within label)
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(2), '120.5'); // area
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(3), '36.15'); // quantity
      await tester.pumpAndSettle();
      final addLog = find.widgetWithText(FilledButton, 'Add to the log');
      await tester.ensureVisible(addLog);
      await tester.pumpAndSettle();
      await tester.tap(addLog);
      await tester.pumpAndSettle();

      expect(store.register.treatments, hasLength(1));
      expect(store.register.verifyLog().isIntact, isTrue);

      // 4. Certificate: copy is disabled until the layout is acknowledged.
      final certBtn = find.widgetWithText(
        OutlinedButton,
        'Certificate & warranty',
      );
      await tester.ensureVisible(certBtn);
      await tester.pumpAndSettle();
      await tester.tap(certBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('own working layout'), findsWidgets);
      // Scroll the certificate list so the acknowledgement and copy button build.
      await tester.drag(find.text('Preview'), const Offset(0, -500));
      await tester.pumpAndSettle();
      final copy = find.widgetWithText(FilledButton, 'Copy certificate text');
      final ack = find.byType(CheckboxListTile);
      expect(tester.widget<FilledButton>(copy).onPressed, isNull);
      await tester.tap(ack);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(copy).onPressed, isNotNull);
    },
  );

  testWidgets('every screen opens without overflow at text scale 1.3', (
    tester,
  ) async {
    final store = await seededStore();
    await pumpApp(tester, store: store, textScale: 1.3);

    // Licences (with the rules table).
    await tester.tap(find.byKey(const Key('open-licences')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rules this tool refers to'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Chemicals.
    await tester.tap(find.byKey(const Key('open-chemicals')));
    await tester.pumpAndSettle();
    expect(find.text('Chlorpyrifos 20% EC'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Contract detail, then certificate (with an above-label warning).
    final tile = find.text('Meadows HOA — Villa 12');
    await tester.scrollUntilVisible(
      tile,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Treatment log'), findsOneWidget);
    final certBtn2 = find.widgetWithText(
      OutlinedButton,
      'Certificate & warranty',
    );
    await tester.ensureVisible(certBtn2);
    await tester.pumpAndSettle();
    await tester.tap(certBtn2);
    await tester.pumpAndSettle();
    expect(find.textContaining('own working layout'), findsWidgets);
    // The above-label concentration surfaces as a warning near the top.
    expect(find.textContaining('ABOVE'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Settings — scroll to the "what it does not do" section near the bottom.
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Firm'), findsOneWidget);
    final notDo = find.text('What this tool does not do');
    await tester.scrollUntilVisible(
      notDo,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(notDo, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a treatment reaches the log only through Add to the log', (
    tester,
  ) async {
    final store = await pumpApp(tester, store: await seededStore());
    // Opening the log form and leaving it does not add an entry.
    await tester.tap(find.text('Meadows HOA — Villa 12'));
    await tester.pumpAndSettle();
    final before = store.register.treatments.length;
    await tester.tap(find.widgetWithText(FilledButton, 'Log a treatment'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(store.register.treatments, hasLength(before));
  });
}
