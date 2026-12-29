import 'dart:convert';

import 'package:flutter/material.dart';

import '../domain/statutory.dart';
import 'app_scope.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _firm;
  late final TextEditingController _lead;

  @override
  void initState() {
    super.initState();
    final register = RegisterScope.read(context).register;
    _firm = TextEditingController(text: register.firmName);
    _lead = TextEditingController(text: register.alertLeadDays.toString());
  }

  @override
  void dispose() {
    _firm.dispose();
    _lead.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final register = store.register;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            SectionCard(
              title: 'Firm',
              children: <Widget>[
                TextField(
                  controller: _firm,
                  decoration: const InputDecoration(
                    labelText: 'Firm name (printed on certificates)',
                  ),
                  onSubmitted: store.setFirmName,
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: store.blocked
                      ? null
                      : () => store.setFirmName(_firm.text),
                  child: const Text('Save firm name'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Country profile',
              children: <Widget>[
                DropdownButtonFormField<CountryProfile>(
                  initialValue: register.profile,
                  decoration: const InputDecoration(labelText: 'Profile'),
                  items: CountryProfile.values
                      .map(
                        (p) => DropdownMenuItem<CountryProfile>(
                          value: p,
                          child: Text(p.label),
                        ),
                      )
                      .toList(),
                  onChanged: store.blocked
                      ? null
                      : (v) => v == null ? null : store.setProfile(v),
                ),
                const SizedBox(height: 6),
                Text(
                  'Chooses which rules the licence register shows. The Philippine profile shows both an FDA and an FPA track, because the split between them was not confirmed.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Licence alerts',
              children: <Widget>[
                TextField(
                  controller: _lead,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Warn this many days before expiry',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: store.blocked
                      ? null
                      : () {
                          final n = int.tryParse(_lead.text.trim());
                          if (n != null && n >= 0) store.setLeadDays(n);
                        },
                  child: const Text('Save lead days'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Treatment log',
              children: <Widget>[
                Builder(
                  builder: (context) {
                    final result = register.verifyLog();
                    return StatusLine(
                      text: register.treatments.isEmpty
                          ? 'The log is empty.'
                          : result.isIntact
                          ? '${register.treatments.length} entries verify — the log is intact.'
                          : 'The log FAILS at entry ${result.brokenAt}.',
                      color: result.isIntact
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.error,
                      icon: result.isIntact
                          ? Icons.verified_outlined
                          : Icons.error_outline,
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Backup',
              children: <Widget>[
                Text(
                  'There is no cloud and no sync. The register lives only on this device — if it is lost or reset, the data goes with it. Copy this backup now and then and keep it somewhere safe.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Copy full backup (JSON)'),
                  onPressed: () => copyToClipboard(
                    context,
                    const JsonEncoder.withIndent(
                      '  ',
                    ).convert(register.toJson()),
                    what: 'Backup',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'What this tool does not do',
              children: <Widget>[
                _dont(
                  context,
                  'It makes no network calls. Nothing about your contracts, chemicals or clients leaves this device.',
                ),
                _dont(
                  context,
                  'It ships no pesticide data. Doses and label ranges are yours to enter from the product label.',
                ),
                _dont(
                  context,
                  'It does not decide who needs which licence, and it does not make anyone compliant, certified or eligible.',
                ),
                _dont(
                  context,
                  'Its certificate and warranty layout is its own, not a prescribed official form. Check it before issuing.',
                ),
                _dont(
                  context,
                  'It does not sync between devices and has no automatic backup.',
                ),
              ],
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Danger zone',
              children: <Widget>[
                OutlinedButton.icon(
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('Delete everything on this device'),
                  onPressed: () => _confirmDelete(context, store),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Part of Open MSME — open-source tools for MSMEs in India and the Philippines. MIT licensed.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dont(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('•  '),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );

  Future<void> _confirmDelete(BuildContext context, store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
          'This erases every contract, chemical, licence and treatment-log entry on this device. There is no undo and no other copy. Export a backup first if you have not.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.deleteEverything();
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}
