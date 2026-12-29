import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/licence.dart';
import '../domain/statutory.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

class LicencesScreen extends StatelessWidget {
  const LicencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final register = store.register;
        final today = CalendarDate.fromLocal(DateTime.now());
        final alerts = register.licenceAlerts(today);
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          appBar: AppBar(title: const Text('Licence register')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: store.blocked
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LicenceEditScreen(),
                    ),
                  ),
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              SectionCard(
                title: 'Rules this tool refers to (${register.profile.label})',
                children: <Widget>[
                  for (final r in refsFor(register.profile)) ...<Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            r.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        _verifiedChip(context, r.verified),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.detail,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Source: ${r.sourceUrl}\n${r.sourceDate}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const Divider(height: 20),
                  ],
                  Text(
                    'You set the expiry dates below from your own documents. The tool does not decide '
                    'who needs which licence, and it never claims a licence makes you compliant.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Tracked licences',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              if (alerts.isEmpty)
                Text(
                  'None yet. Add the firm licence and each applicator\u2019s certificate.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else
                ...alerts.map((a) {
                  final (
                    String word,
                    Color color,
                    IconData icon,
                  ) = switch (a.status) {
                    LicenceStatus.expired => (
                      'Expired ${(-a.daysRemaining!)} day(s) ago',
                      AppTheme.alert(scheme),
                      Icons.error_outline,
                    ),
                    LicenceStatus.noExpiry => (
                      'No expiry date on file — cannot confirm it is valid',
                      AppTheme.warn(scheme),
                      Icons.help_outline,
                    ),
                    LicenceStatus.dueSoon => (
                      'Due in ${a.daysRemaining} day(s)',
                      AppTheme.warn(scheme),
                      Icons.schedule,
                    ),
                    LicenceStatus.current => (
                      'Current (${a.daysRemaining} day(s) left)',
                      AppTheme.ok(scheme),
                      Icons.verified_outlined,
                    ),
                  };
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${a.licence.holder} — ${a.licence.kind.label}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (a.licence.licenceNo.isNotEmpty)
                              LabelValue('Number', a.licence.licenceNo),
                            LabelValue(
                              'Expiry',
                              a.licence.expiryDate?.readable ?? 'not recorded',
                            ),
                            StatusLine(text: word, color: color, icon: icon),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        LicenceEditScreen(existing: a.licence),
                                  ),
                                ),
                                child: const Text('Edit'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Widget _verifiedChip(BuildContext context, bool verified) {
    final scheme = Theme.of(context).colorScheme;
    final color = verified ? AppTheme.ok(scheme) : AppTheme.warn(scheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        verified ? 'sourced' : 'unverified',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class LicenceEditScreen extends StatefulWidget {
  const LicenceEditScreen({this.existing, super.key});

  final Licence? existing;

  @override
  State<LicenceEditScreen> createState() => _LicenceEditScreenState();
}

class _LicenceEditScreenState extends State<LicenceEditScreen> {
  late final TextEditingController _holder;
  late final TextEditingController _number;
  late final TextEditingController _issue;
  late final TextEditingController _expiry;
  late final TextEditingController _note;
  late LicenceKind _kind;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _holder = TextEditingController(text: e?.holder ?? '');
    _number = TextEditingController(text: e?.licenceNo ?? '');
    _issue = TextEditingController(text: e?.issueDate?.iso ?? '');
    _expiry = TextEditingController(text: e?.expiryDate?.iso ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _kind = e?.kind ?? _defaultKind();
  }

  LicenceKind _defaultKind() {
    final profile = RegisterScope.read(context).register.profile;
    return profile == CountryProfile.philippines
        ? LicenceKind.phFdaOperator
        : LicenceKind.inPestControl;
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _holder,
      _number,
      _issue,
      _expiry,
      _note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  CalendarDate? _parseOptional(String raw, String field) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final d = CalendarDate.parseIso(text);
    if (d == null) _error = '$field is not a real date (use YYYY-MM-DD).';
    return d;
  }

  Future<void> _save() async {
    final store = RegisterScope.read(context);
    setState(() => _error = null);
    final holder = _holder.text.trim();
    if (holder.isEmpty) {
      return setState(() => _error = 'Enter who the licence belongs to.');
    }

    final issueText = _issue.text.trim();
    final expiryText = _expiry.text.trim();
    final issue = _parseOptional(issueText, 'Issue date');
    if (issueText.isNotEmpty && issue == null) return setState(() {});
    final expiry = _parseOptional(expiryText, 'Expiry date');
    if (expiryText.isNotEmpty && expiry == null) return setState(() {});

    final id = widget.existing?.id ?? store.newLicenceId();
    final licence = Licence(
      id: id,
      kind: _kind,
      holder: holder,
      licenceNo: _number.text.trim(),
      issueDate: issue,
      expiryDate: expiry,
      note: _note.text.trim(),
    );
    final ok = await store.saveLicence(licence);
    if (!ok) {
      return setState(() => _error = 'Could not save (storage is blocked).');
    }
    if (mounted) Navigator.of(context).pop();
  }

  void _suggestExpiry() {
    final store = RegisterScope.read(context);
    final years = defaultValidityYears(store.register.profile);
    final issue = CalendarDate.parseIso(_issue.text.trim());
    if (years == null) {
      setState(
        () => _error =
            'No suggested validity for this profile — enter the expiry date from the document.',
      );
      return;
    }
    if (issue == null) {
      setState(
        () => _error =
            'Enter a valid issue date first, then the expiry can be suggested.',
      );
      return;
    }
    setState(() {
      _expiry.text = issue.plusYears(years).iso;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final years = defaultValidityYears(store.register.profile);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add licence' : 'Edit licence'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (_error != null) AlertBanner(text: _error!),
          DropdownButtonFormField<LicenceKind>(
            initialValue: _kind,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Licence / certificate type',
            ),
            items: LicenceKind.values
                .map(
                  (k) => DropdownMenuItem<LicenceKind>(
                    value: k,
                    child: Text(k.label, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _kind = v ?? _kind),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _holder,
            decoration: const InputDecoration(
              labelText: 'Holder (firm or applicator)',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _number,
            decoration: const InputDecoration(
              labelText: 'Licence / certificate number',
            ),
          ),
          const SizedBox(height: 12),
          DateField(controller: _issue, label: 'Issue date (optional)'),
          const SizedBox(height: 12),
          DateField(
            controller: _expiry,
            label: 'Expiry date',
            helper: 'Copy this from the document.',
          ),
          if (years != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.auto_fix_high, size: 20),
                label: Text('Suggest expiry = issue + $years years (check it)'),
                onPressed: _suggestExpiry,
              ),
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
            child: const Text('Save licence'),
          ),
          if (widget.existing != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove'),
                onPressed: store.blocked
                    ? null
                    : () async {
                        await store.deleteLicence(widget.existing!.id);
                        if (context.mounted) Navigator.of(context).pop();
                      },
              ),
            ),
        ],
      ),
    );
  }
}
