import 'package:flutter/material.dart';

import '../data/register_store.dart';
import '../domain/chemical.dart';
import '../domain/dates.dart';
import '../domain/quantity.dart';
import '../domain/treatment.dart';
import 'app_scope.dart';
import 'chemicals_screen.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> openLogTreatment(
  BuildContext context,
  RegisterStore store,
  String contractId, {
  TreatmentEntry? correcting,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          LogTreatmentScreen(contractId: contractId, correcting: correcting),
    ),
  );
}

class LogTreatmentScreen extends StatefulWidget {
  const LogTreatmentScreen({
    required this.contractId,
    this.correcting,
    super.key,
  });

  final String contractId;
  final TreatmentEntry? correcting;

  @override
  State<LogTreatmentScreen> createState() => _LogTreatmentScreenState();
}

class _LogTreatmentScreenState extends State<LogTreatmentScreen> {
  final _event = TextEditingController();
  final _conc = TextEditingController();
  final _area = TextEditingController();
  final _qty = TextEditingController();
  final _batch = TextEditingController();
  final _applicator = TextEditingController();
  final _note = TextEditingController();
  String? _chemicalId;
  String _areaUnit = areaUnits.first;
  String _volUnit = volumeUnits.first;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.correcting;
    if (c != null) {
      _event.text = c.eventDate.iso;
      _conc.text = c.concentration.number;
      _area.text = c.area.number;
      _areaUnit = areaUnits.contains(c.area.unit)
          ? c.area.unit
          : areaUnits.first;
      _qty.text = c.quantityApplied.number;
      _volUnit = volumeUnits.contains(c.quantityApplied.unit)
          ? c.quantityApplied.unit
          : volumeUnits.first;
      _batch.text = c.batchNo;
      _applicator.text = c.applicator;
    }
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _event,
      _conc,
      _area,
      _qty,
      _batch,
      _applicator,
      _note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final store = RegisterScope.read(context);
    final chem = _chemicalId == null
        ? null
        : store.register.chemicalById(_chemicalId!);
    if (chem == null) {
      setState(() => _error = 'Pick a chemical from your register first.');
      return;
    }
    final event = CalendarDate.parseIso(_event.text.trim());
    if (event == null) {
      setState(
        () =>
            _error = 'The treatment date is not a real date (use YYYY-MM-DD).',
      );
      return;
    }
    final conc = Quantity.parse(_conc.text.trim(), percentUnit);
    final area = Quantity.parse(_area.text.trim(), _areaUnit);
    final qty = Quantity.parse(_qty.text.trim(), _volUnit);
    if (conc == null) {
      return setState(
        () => _error = 'Concentration must be a number like 1.0 (percent).',
      );
    }
    if (area == null) {
      return setState(() => _error = 'Area must be a number like 120.5.');
    }
    if (qty == null) {
      return setState(
        () => _error = 'Quantity used must be a number like 36.15.',
      );
    }

    final entry = await store.logTreatment(
      contractId: widget.contractId,
      kind: widget.correcting == null
          ? TreatmentKind.treatment
          : TreatmentKind.correction,
      supersedesId: widget.correcting?.id,
      eventDate: event,
      applicator: _applicator.text,
      chemical: chem,
      concentration: conc,
      area: area,
      quantityApplied: qty,
      batchNo: _batch.text,
      note: _note.text,
    );
    if (entry == null) {
      setState(() => _error = 'Could not save (storage is blocked).');
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final chemicals = store.register.chemicals.toList()
      ..sort(
        (a, b) =>
            a.productName.toLowerCase().compareTo(b.productName.toLowerCase()),
      );
    final selected = _chemicalId == null
        ? null
        : store.register.chemicalById(_chemicalId!);

    // Live check of the typed concentration against the selected chemical.
    final typedConc = Quantity.parse(_conc.text.trim(), percentUnit);
    final check = (selected != null && typedConc != null)
        ? selected.check(typedConc)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.correcting == null ? 'Log a treatment' : 'Log a correction',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (_error != null) AlertBanner(text: _error!),
          if (widget.correcting != null)
            StatusLine(
              text:
                  'This will supersede the entry dated ${widget.correcting!.eventDate.readable}. Both stay in the log.',
              color: AppTheme.warn(scheme),
            ),
          if (chemicals.isEmpty)
            AlertBanner(
              color: AppTheme.warn(scheme),
              text:
                  'Your chemical register is empty. Add the product from its label before logging a treatment, so the concentration can be checked and snapshotted.',
            ),
          DateField(
            controller: _event,
            label: 'Date treated',
            helper: 'The day the work was done.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('chemical-dropdown'),
            initialValue: _chemicalId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Chemical (from your register)',
            ),
            items: <DropdownMenuItem<String>>[
              for (final c in chemicals)
                DropdownMenuItem<String>(
                  value: c.id,
                  child: Text(c.productName, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _chemicalId = v),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Add a chemical'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ChemicalEditScreen(),
                ),
              ),
            ),
          ),
          if (selected != null && !selected.hasLabelRange)
            StatusLine(
              text:
                  'No label range on file for ${selected.productName}; its concentration cannot be checked.',
              color: AppTheme.warn(scheme),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _conc,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Concentration used (%)',
              hintText: 'e.g. 1.0',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (check != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: StatusLine(
                text: check.message,
                color: check == ConcentrationCheck.withinLabel
                    ? AppTheme.ok(scheme)
                    : check == ConcentrationCheck.aboveLabel
                    ? AppTheme.alert(scheme)
                    : AppTheme.warn(scheme),
              ),
            ),
          const SizedBox(height: 12),
          _valueUnitRow(
            label: 'Area treated',
            controller: _area,
            unit: _areaUnit,
            units: areaUnits,
            onUnit: (v) => setState(() => _areaUnit = v),
          ),
          const SizedBox(height: 12),
          _valueUnitRow(
            label: 'Quantity used',
            controller: _qty,
            unit: _volUnit,
            units: volumeUnits,
            onUnit: (v) => setState(() => _volUnit = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _batch,
            decoration: const InputDecoration(labelText: 'Batch / lot number'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _applicator,
            decoration: const InputDecoration(labelText: 'Applicator'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
            maxLines: 2,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: store.blocked ? null : _save,
            child: Text(
              widget.correcting == null
                  ? 'Add to the log'
                  : 'Add correction to the log',
            ),
          ),
        ],
      ),
    );
  }

  Widget _valueUnitRow({
    required String label,
    required TextEditingController controller,
    required String unit,
    required List<String> units,
    required ValueChanged<String> onUnit,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 128,
          child: DropdownButtonFormField<String>(
            initialValue: unit,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Unit'),
            items: units
                .map((u) => DropdownMenuItem<String>(value: u, child: Text(u)))
                .toList(),
            onChanged: (v) => onUnit(v ?? unit),
          ),
        ),
      ],
    );
  }
}
