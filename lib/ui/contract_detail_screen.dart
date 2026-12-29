import 'package:flutter/material.dart';

import '../domain/chemical.dart';
import '../domain/dates.dart';
import '../domain/register.dart';
import '../domain/treatment.dart';
import 'app_scope.dart';
import 'certificate_screen.dart';
import 'contract_edit_sheet.dart';
import 'log_treatment_sheet.dart';
import 'theme.dart';
import 'widgets.dart';

class ContractDetailScreen extends StatelessWidget {
  const ContractDetailScreen({required this.contractId, super.key});

  final String contractId;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final register = store.register;
        final contract = register.contractById(contractId);
        final scheme = Theme.of(context).colorScheme;
        if (contract == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Contract')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('This contract was removed.'),
              ),
            ),
          );
        }

        final today = CalendarDate.fromLocal(DateTime.now());
        final log = register
            .logFor(contractId)
            .reversed
            .toList(); // newest first
        final superseded = register.supersededIds;
        final warranty = register.warrantyFor(contract);
        final chain = register.verifyLog();

        return Scaffold(
          appBar: AppBar(
            title: Text(contract.client),
            actions: <Widget>[
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit contract',
                onPressed: () =>
                    openContractEditor(context, store, existing: contract),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (!chain.isIntact)
                AlertBanner(
                  text:
                      'The treatment log fails verification at entry ${chain.brokenAt}. It may have been changed outside the app. Do not issue a certificate until this is resolved.',
                ),
              SectionCard(
                title: 'Contract',
                children: <Widget>[
                  LabelValue(
                    'Site',
                    contract.site.isEmpty ? '—' : contract.site,
                  ),
                  LabelValue('Service', contract.serviceType.label),
                  LabelValue(
                    'Warranty',
                    warranty.years == null
                        ? 'No term set'
                        : warranty.expiry == null
                        ? '${warranty.years} year(s) — no treatment logged yet'
                        : '${warranty.years} year(s), valid until ${warranty.expiry!.readable}',
                    valueColor: warranty.expiry != null
                        ? AppTheme.ok(scheme)
                        : null,
                  ),
                  if (contract.note.isNotEmpty)
                    LabelValue('Note', contract.note),
                ],
              ),
              const SizedBox(height: 12),
              _scheduleCard(context, contract, register, today),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Log a treatment'),
                onPressed: store.blocked
                    ? null
                    : () => openLogTreatment(context, store, contract.id),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.description_outlined),
                label: const Text('Certificate & warranty'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CertificateScreen(contractId: contract.id),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Treatment log',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Append-only and tamper-evident. A mistake is fixed by logging a correction, never by editing a line.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              if (log.isEmpty)
                Text(
                  'Nothing logged yet.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else
                ...log.map(
                  (t) => _logTile(
                    context,
                    store,
                    contract,
                    t,
                    superseded.contains(t.id),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _scheduleCard(
    BuildContext context,
    contract,
    Register register,
    CalendarDate today,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final dates = contract.sortedSchedule as List<CalendarDate>;
    final done = register
        .effectiveTreatments(contract.id)
        .map((t) => t.eventDate)
        .toSet();
    return SectionCard(
      title: 'Schedule',
      children: <Widget>[
        if (dates.isEmpty)
          Text(
            'No planned dates. Edit the contract to add them.',
            style: Theme.of(context).textTheme.bodyMedium,
          )
        else
          ...dates.map((d) {
            final isDone = done.contains(d);
            final (String word, Color color, IconData icon) = isDone
                ? ('done', AppTheme.ok(scheme), Icons.check_circle_outline)
                : d.isBefore(today)
                ? ('overdue', AppTheme.alert(scheme), Icons.error_outline)
                : ('upcoming', scheme.onSurfaceVariant, Icons.schedule);
            return StatusLine(
              text: '${d.readable} — $word',
              color: color,
              icon: icon,
            );
          }),
      ],
    );
  }

  Widget _logTile(
    BuildContext context,
    store,
    contract,
    TreatmentEntry t,
    bool isSuperseded,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final check = t.concentrationCheck;
    final checkColor = switch (check) {
      ConcentrationCheck.withinLabel => AppTheme.ok(scheme),
      ConcentrationCheck.aboveLabel => AppTheme.alert(scheme),
      _ => AppTheme.warn(scheme),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    t.eventDate.readable,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (t.isCorrection)
                  _badge(context, 'correction', AppTheme.warn(scheme)),
                if (isSuperseded)
                  _badge(context, 'superseded', scheme.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: 6),
            LabelValue(
              'Chemical',
              t.chemical.registrationNo.isEmpty
                  ? t.chemical.productName
                  : '${t.chemical.productName} (reg ${t.chemical.registrationNo})',
            ),
            LabelValue(
              'Concentration',
              t.concentration.label,
              valueColor: checkColor,
            ),
            StatusLine(text: check.message, color: checkColor),
            if (t.batchNo.isNotEmpty) LabelValue('Batch', t.batchNo),
            LabelValue('Area', t.area.label),
            LabelValue('Quantity used', t.quantityApplied.label),
            if (t.applicator.isNotEmpty) LabelValue('Applicator', t.applicator),
            if (t.note.isNotEmpty) LabelValue('Note', t.note),
            Text(
              'Recorded ${formatTimestamp(t.recordedAt)}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (!isSuperseded)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.edit_note, size: 20),
                  label: const Text('Log a correction'),
                  onPressed: store.blocked
                      ? null
                      : () => openLogTreatment(
                          context,
                          store,
                          contract.id,
                          correcting: t,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _badge(BuildContext context, String text, Color color) => Container(
    margin: const EdgeInsets.only(left: 6),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: color,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
