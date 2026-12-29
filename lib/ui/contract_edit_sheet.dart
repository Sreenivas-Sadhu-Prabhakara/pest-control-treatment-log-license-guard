import 'package:flutter/material.dart';

import '../data/register_store.dart';
import '../domain/contract.dart';
import '../domain/dates.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the contract editor, for a new contract or an existing one.
Future<void> openContractEditor(
  BuildContext context,
  RegisterStore store, {
  Contract? existing,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ContractEditScreen(existing: existing),
    ),
  );
}

class ContractEditScreen extends StatefulWidget {
  const ContractEditScreen({this.existing, super.key});

  final Contract? existing;

  @override
  State<ContractEditScreen> createState() => _ContractEditScreenState();
}

class _ContractEditScreenState extends State<ContractEditScreen> {
  late final TextEditingController _client;
  late final TextEditingController _site;
  late final TextEditingController _warranty;
  late final TextEditingController _note;
  late ServiceType _type;
  late final List<TextEditingController> _dates;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _client = TextEditingController(text: e?.client ?? '');
    _site = TextEditingController(text: e?.site ?? '');
    _warranty = TextEditingController(text: e?.warrantyYears?.toString() ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _type = e?.serviceType ?? ServiceType.general;
    _dates = (e?.sortedSchedule ?? const <CalendarDate>[])
        .map((d) => TextEditingController(text: d.iso))
        .toList();
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _client,
      _site,
      _warranty,
      _note,
      ..._dates,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final store = RegisterScope.read(context);
    final client = _client.text.trim();
    final site = _site.text.trim();
    if (client.isEmpty) {
      setState(() => _error = 'Enter the client name.');
      return;
    }
    final dates = <CalendarDate>[];
    for (final c in _dates) {
      final text = c.text.trim();
      if (text.isEmpty) continue;
      final d = CalendarDate.parseIso(text);
      if (d == null) {
        setState(
          () => _error =
              'A scheduled date is not a real date: "$text" (use YYYY-MM-DD).',
        );
        return;
      }
      dates.add(d);
    }
    int? warranty;
    if (_warranty.text.trim().isNotEmpty) {
      warranty = int.tryParse(_warranty.text.trim());
      if (warranty == null || warranty <= 0) {
        setState(
          () =>
              _error = 'Warranty years must be a whole number, or left blank.',
        );
        return;
      }
    }
    final id = widget.existing?.id ?? store.newContractId();
    final contract = Contract(
      id: id,
      client: client,
      site: site,
      serviceType: _type,
      warrantyYears: warranty,
      scheduledDates: dates,
      note: _note.text.trim(),
    );
    final ok = await store.saveContract(contract);
    if (!ok) {
      setState(() => _error = 'Could not save (storage is blocked).');
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Look-alike contract already on file, matched ignoring case/spacing.
    final lookAlike = store.register.contractByKey(
      _client.text,
      _site.text,
      exceptId: widget.existing?.id,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'New contract' : 'Edit contract'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (_error != null) AlertBanner(text: _error!),
          TextField(
            controller: _client,
            decoration: const InputDecoration(labelText: 'Client'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _site,
            decoration: const InputDecoration(labelText: 'Site / address'),
            onChanged: (_) => setState(() {}),
          ),
          if (lookAlike != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: StatusLine(
                text:
                    'Looks like an existing contract: "${lookAlike.client} — ${lookAlike.site}". Add to that one instead of a second?',
                color: AppTheme.warn(scheme),
              ),
            ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ServiceType>(
            initialValue: _type,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Service type'),
            items: ServiceType.values
                .map(
                  (t) => DropdownMenuItem<ServiceType>(
                    value: t,
                    child: Text(t.label, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          if (_type.isFumigation)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: StatusLine(
                text:
                    'Fumigation needs separate permission from the Plant Protection Adviser (India). Track that permission as its own licence.',
                color: AppTheme.warn(scheme),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _warranty,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Warranty term (years, optional)',
              helperText: 'Your own contract term. Not a statutory figure.',
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Treatment schedule',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Planned dates. Whether each is done is read from the log, not ticked here.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          ..._dates.asMap().entries.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: DateField(
                      controller: e.value,
                      label: 'Planned date ${e.key + 1}',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    tooltip: 'Remove',
                    onPressed: () =>
                        setState(() => _dates.removeAt(e.key).dispose()),
                  ),
                ],
              ),
            ),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Add a planned date'),
            onPressed: () =>
                setState(() => _dates.add(TextEditingController())),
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
            child: const Text('Save contract'),
          ),
        ],
      ),
    );
  }
}
