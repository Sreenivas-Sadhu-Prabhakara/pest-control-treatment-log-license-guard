import 'package:flutter/material.dart';

import '../domain/certificate.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

class CertificateScreen extends StatefulWidget {
  const CertificateScreen({required this.contractId, super.key});

  final String contractId;

  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  bool _acknowledged = false;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final register = store.register;
    final contract = register.contractById(widget.contractId);
    final scheme = Theme.of(context).colorScheme;

    if (contract == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Certificate')),
        body: const Center(child: Text('This contract was removed.')),
      );
    }

    final cert = buildCertificate(register, contract, now: DateTime.now());
    final canExport = _acknowledged && cert.logIntact && cert.hasTreatments;

    return Scaffold(
      appBar: AppBar(title: const Text('Certificate & warranty')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          AlertBanner(
            color: AppTheme.warn(scheme),
            text: certificateLayoutNotice,
          ),
          if (!cert.logIntact)
            AlertBanner(
              text:
                  'The treatment log fails verification at entry ${cert.logBrokenAt}. This certificate cannot be issued until the log is checked.',
            ),
          if (!cert.hasTreatments)
            AlertBanner(
              color: AppTheme.warn(scheme),
              text:
                  'No treatments are logged for this contract, so there is nothing to certify yet.',
            ),
          if (cert.warnings.isNotEmpty)
            SectionCard(
              title: 'Read before issuing',
              children: cert.warnings
                  .map(
                    (w) => StatusLine(
                      text: w,
                      color: AppTheme.alert(scheme),
                      icon: Icons.priority_high,
                    ),
                  )
                  .toList(),
            ),
          const SizedBox(height: 12),
          Text('Preview', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          MonoBox(cert.plainText),
          const SizedBox(height: 16),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _acknowledged,
            onChanged: (v) => setState(() => _acknowledged = v ?? false),
            title: const Text(
              'I have checked this layout against my contract and any form my client, bank or authority requires.',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.copy_all_outlined),
            label: const Text('Copy certificate text'),
            onPressed: canExport
                ? () => copyToClipboard(
                    context,
                    cert.plainText,
                    what: 'Certificate',
                  )
                : null,
          ),
          const SizedBox(height: 8),
          Text(
            'The app does not send or file anything. Copy the text, then paste it into your own document to print or share under your own name.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
