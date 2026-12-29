import 'package:flutter/material.dart';

import '../domain/chemical.dart';
import '../domain/quantity.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

class ChemicalsScreen extends StatelessWidget {
  const ChemicalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final chemicals = store.register.chemicals.toList()
          ..sort(
            (a, b) => a.productName.toLowerCase().compareTo(
              b.productName.toLowerCase(),
            ),
          );
        return Scaffold(
          appBar: AppBar(title: const Text('Chemical register')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: store.blocked
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ChemicalEditScreen(),
                    ),
                  ),
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text(
                'This tool ships no pesticide data. Enter each product from its own approved label. '
                'A concentration is only checked against a label range you record here.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              if (chemicals.isEmpty)
                Text(
                  'Nothing here yet.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else
                ...chemicals.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        title: Text(
                          c.productName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        subtitle: Text(
                          <String>[
                            if (c.activeIngredient.isNotEmpty)
                              c.activeIngredient,
                            if (c.registrationNo.isNotEmpty)
                              'reg ${c.registrationNo}',
                            c.hasLabelRange
                                ? 'label ${c.labelConcMin!.number}–${c.labelConcMax!.number}%'
                                : 'no label range',
                          ].join(' · '),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ChemicalEditScreen(existing: c),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class ChemicalEditScreen extends StatefulWidget {
  const ChemicalEditScreen({this.existing, super.key});

  final Chemical? existing;

  @override
  State<ChemicalEditScreen> createState() => _ChemicalEditScreenState();
}

class _ChemicalEditScreenState extends State<ChemicalEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _active;
  late final TextEditingController _reg;
  late final TextEditingController _min;
  late final TextEditingController _max;
  late final TextEditingController _source;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.productName ?? '');
    _active = TextEditingController(text: e?.activeIngredient ?? '');
    _reg = TextEditingController(text: e?.registrationNo ?? '');
    _min = TextEditingController(text: e?.labelConcMin?.number ?? '');
    _max = TextEditingController(text: e?.labelConcMax?.number ?? '');
    _source = TextEditingController(text: e?.labelSource ?? '');
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _name,
      _active,
      _reg,
      _min,
      _max,
      _source,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final store = RegisterScope.read(context);
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = 'Enter the product name.');

    final minText = _min.text.trim();
    final maxText = _max.text.trim();
    Quantity? min, max;
    if (minText.isNotEmpty || maxText.isNotEmpty) {
      if (minText.isEmpty || maxText.isEmpty) {
        return setState(
          () => _error =
              'Enter both ends of the label range, or leave both blank.',
        );
      }
      min = Quantity.parse(minText, percentUnit);
      max = Quantity.parse(maxText, percentUnit);
      if (min == null || max == null) {
        return setState(
          () => _error = 'The label range must be numbers like 0.5 and 1.0.',
        );
      }
      if (min.milli > max.milli) {
        return setState(
          () => _error = 'The label minimum cannot be above the maximum.',
        );
      }
    }

    final id = widget.existing?.id ?? store.newChemicalId();
    final chemical = Chemical(
      id: id,
      productName: name,
      activeIngredient: _active.text.trim(),
      registrationNo: _reg.text.trim(),
      labelConcMin: min,
      labelConcMax: max,
      labelSource: _source.text.trim(),
    );
    final ok = await store.saveChemical(chemical);
    if (!ok) {
      return setState(() => _error = 'Could not save (storage is blocked).');
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final store = RegisterScope.read(context);
    await store.deleteChemical(widget.existing!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final lookAlike = store.register.chemicalByNormalizedName(
      _name.text,
      exceptId: widget.existing?.id,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add chemical' : 'Edit chemical'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (_error != null) AlertBanner(text: _error!),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Product name (as on the label)',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (lookAlike != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: StatusLine(
                text:
                    'Already on file as "${lookAlike.productName}". Edit that one instead of adding a near-duplicate?',
                color: AppTheme.warn(scheme),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _active,
            decoration: const InputDecoration(
              labelText: 'Active ingredient (e.g. Chlorpyrifos 20% EC)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reg,
            decoration: const InputDecoration(
              labelText: 'Registration number (CIB&RC / FPA), from the label',
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Label use-concentration range (%)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Copy the approved range from the label. Leave blank if the label gives none — the tool will then say it cannot check, never that a dose is fine.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _min,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Min %'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _max,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Max %'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _source,
            decoration: const InputDecoration(
              labelText: 'Source of these figures (e.g. label on 1L can, 2026)',
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: store.blocked ? null : _save,
            child: const Text('Save chemical'),
          ),
          if (widget.existing != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove from register'),
                onPressed: store.blocked ? null : _delete,
              ),
            ),
        ],
      ),
    );
  }
}
