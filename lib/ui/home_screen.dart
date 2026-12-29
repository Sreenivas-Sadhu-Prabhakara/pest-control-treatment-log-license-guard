import 'package:flutter/material.dart';

import '../data/register_store.dart';
import '../domain/dates.dart';
import '../domain/licence.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'chemicals_screen.dart';
import 'contract_detail_screen.dart';
import 'contract_edit_sheet.dart';
import 'licences_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final today = CalendarDate.fromLocal(DateTime.now());
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Pest Guard'),
            actions: <Widget>[
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Settings',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (store.blocked)
                AlertBanner(
                  text:
                      '${store.loadError}\n\nWriting is turned off so the saved file is not overwritten. '
                      'Restore a backup, or use Settings to start a fresh register only if you have one.',
                ),
              if (!store.isPersistent)
                AlertBanner(
                  color: AppTheme.warn(scheme),
                  text:
                      'This device would not give the app storage, so nothing you enter will be kept after you close it.',
                ),
              if (store.isPersistent && store.saveError != null)
                AlertBanner(text: store.saveError!),
              _licenceCard(context, store, today),
              const SizedBox(height: 12),
              _chemicalsCard(context, store),
              const SizedBox(height: 12),
              _contractsCard(context, store, today),
              const SizedBox(height: 24),
              Text(
                'Part of Open MSME. Offline and on-device: this app makes no network calls. '
                'It does not decide who needs which licence or make anyone compliant.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _licenceCard(
    BuildContext context,
    RegisterStore store,
    CalendarDate today,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final alerts = store.register.licenceAlerts(today);
    final attention = alerts.where((a) => a.status.needsAttention).toList();

    return SectionCard(
      title: 'Licence guard',
      trailing: OutlinedButton(
        key: const Key('open-licences'),
        style: AppTheme.compact,
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const LicencesScreen())),
        child: const Text('Open'),
      ),
      children: <Widget>[
        if (alerts.isEmpty)
          Text(
            'No licences tracked yet. Add the firm licence and each applicator\u2019s '
            'certificate, with the expiry date printed on the document.',
            style: Theme.of(context).textTheme.bodyMedium,
          )
        else ...<Widget>[
          if (attention.isEmpty)
            StatusLine(
              text: 'All ${alerts.length} tracked licence(s) are current.',
              color: AppTheme.ok(scheme),
              icon: Icons.verified_outlined,
            )
          else
            StatusLine(
              text:
                  '${attention.length} of ${alerts.length} licence(s) need attention.',
              color: AppTheme.alert(scheme),
              icon: Icons.warning_amber_rounded,
            ),
          const SizedBox(height: 4),
          ...attention.take(3).map((a) => _alertRow(context, a)),
        ],
      ],
    );
  }

  Widget _alertRow(BuildContext context, LicenceAlert a) {
    final scheme = Theme.of(context).colorScheme;
    final (String word, Color color) = switch (a.status) {
      LicenceStatus.expired => (
        'expired ${(-a.daysRemaining!)} day(s) ago',
        AppTheme.alert(scheme),
      ),
      LicenceStatus.noExpiry => (
        'no expiry date on file',
        AppTheme.warn(scheme),
      ),
      LicenceStatus.dueSoon => (
        'due in ${a.daysRemaining} day(s)',
        AppTheme.warn(scheme),
      ),
      LicenceStatus.current => ('current', AppTheme.ok(scheme)),
    };
    return StatusLine(
      text: '${a.licence.holder} — ${a.licence.kind.label}: $word',
      color: color,
    );
  }

  Widget _chemicalsCard(BuildContext context, RegisterStore store) {
    return SectionCard(
      title: 'Chemical register',
      trailing: OutlinedButton(
        key: const Key('open-chemicals'),
        style: AppTheme.compact,
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const ChemicalsScreen()),
        ),
        child: const Text('Open'),
      ),
      children: <Widget>[
        Text(
          store.register.chemicals.isEmpty
              ? 'Empty. Add each product from its own label — the tool ships no pesticide data, '
                    'and will only check a concentration against a label range you have entered.'
              : '${store.register.chemicals.length} product(s) on file.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _contractsCard(
    BuildContext context,
    RegisterStore store,
    CalendarDate today,
  ) {
    final register = store.register;
    final contracts = register.contracts.toList()
      ..sort(
        (a, b) => a.client.toLowerCase().compareTo(b.client.toLowerCase()),
      );

    return SectionCard(
      title: 'Contracts',
      trailing: FilledButton(
        style: AppTheme.compact,
        onPressed: () => openContractEditor(context, store),
        child: const Text('Add'),
      ),
      children: <Widget>[
        if (contracts.isEmpty)
          Text(
            'No contracts yet. Add one, set its schedule, then log each treatment on site.',
            style: Theme.of(context).textTheme.bodyMedium,
          )
        else
          ...contracts.map((c) {
            final warranty = register.warrantyFor(c);
            final log = register.effectiveTreatments(c.id);
            final subtitle = StringBuffer(
              '${c.serviceType.label} · ${log.length} treatment(s)',
            );
            if (warranty.expiry != null) {
              subtitle.write(' · warranty to ${warranty.expiry!.readable}');
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${c.client} — ${c.site}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(subtitle.toString()),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ContractDetailScreen(contractId: c.id),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
