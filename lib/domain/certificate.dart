/// Builds a treatment certificate and warranty card from a contract's log.
///
/// IMPORTANT: there is no single prescribed national format for a pest-control
/// treatment certificate or an anti-termite warranty. The layout produced here
/// is **this tool's own working layout**. The operator must check it against
/// their own contract and against any format a client, bank or authority
/// requires before issuing it. The tool says so on the certificate itself, in
/// the app and in the README, and gates export behind an acknowledgement.
///
/// This builder is pure: it reads a [Register] and a [Contract] and returns a
/// [Certificate] value. Everything on the certificate is drawn from the frozen
/// treatment snapshots, not from current master data.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'chemical.dart';
import 'contract.dart';
import 'dates.dart';
import 'quantity.dart';
import 'register.dart';

/// The banner shown on every certificate and in the UI above it.
const String certificateLayoutNotice =
    'This layout is this tool\u2019s own working layout, not a prescribed '
    'official form. Check it against your contract and any format your client, '
    'bank or authority requires before you issue it.';

/// One treatment line rendered for the certificate.
class CertificateLine {
  const CertificateLine({
    required this.date,
    required this.product,
    required this.registrationNo,
    required this.activeIngredient,
    required this.concentration,
    required this.concentrationCheck,
    required this.batchNo,
    required this.area,
    required this.quantityApplied,
    required this.applicator,
    required this.corrected,
  });

  final CalendarDate date;
  final String product;
  final String registrationNo;
  final String activeIngredient;
  final Quantity concentration;
  final ConcentrationCheck concentrationCheck;
  final String batchNo;
  final Quantity area;
  final Quantity quantityApplied;
  final String applicator;

  /// True when this line is itself a correction of an earlier entry.
  final bool corrected;
}

class Certificate {
  const Certificate({
    required this.contract,
    required this.firmName,
    required this.generatedAt,
    required this.lines,
    required this.areaTotals,
    required this.quantityTotals,
    required this.warranty,
    required this.warnings,
    required this.logIntact,
    required this.logBrokenAt,
  });

  final Contract contract;
  final String firmName;
  final DateTime generatedAt;
  final List<CertificateLine> lines;
  final Map<String, String> areaTotals;
  final Map<String, String> quantityTotals;
  final WarrantyStatus warranty;

  /// Loud notes the operator must read before issuing: out-of-label
  /// concentrations, unverifiable concentrations, a missing warranty term, a
  /// broken log. Empty only when there is genuinely nothing to flag.
  final List<String> warnings;

  final bool logIntact;
  final int logBrokenAt;

  bool get hasTreatments => lines.isNotEmpty;

  /// The whole certificate as plain text, for copying or printing.
  String get plainText {
    final b = StringBuffer();
    void line([String s = '']) => b.writeln(s);

    line('TREATMENT CERTIFICATE & WARRANTY (draft)');
    line('!! $certificateLayoutNotice');
    line();
    if (firmName.isNotEmpty) line('Issued by: $firmName');
    line('Client:   ${contract.client}');
    line('Site:     ${contract.site}');
    line('Service:  ${contract.serviceType.label}');
    line('Generated: ${formatTimestamp(generatedAt)}');
    line();

    if (!logIntact) {
      line(
        '*** TREATMENT LOG FAILS VERIFICATION at entry $logBrokenAt — do not',
      );
      line('    issue this certificate until the log is checked. ***');
      line();
    }

    if (lines.isEmpty) {
      line('No treatments have been logged for this contract yet.');
      line('A certificate cannot attest to work that is not in the log.');
      return b.toString();
    }

    line('Treatments (from the tamper-evident log):');
    for (final l in lines) {
      final tag = l.corrected ? ' [correction]' : '';
      line('  ${l.date.readable}$tag');
      final reg = l.registrationNo.isEmpty ? '' : '  (reg ${l.registrationNo})';
      line('    Chemical:      ${l.product}$reg');
      if (l.activeIngredient.isNotEmpty) {
        line('    Active:        ${l.activeIngredient}');
      }
      line(
        '    Concentration: ${l.concentration.label}  — ${l.concentrationCheck.message}',
      );
      if (l.batchNo.isNotEmpty) line('    Batch:         ${l.batchNo}');
      line('    Area treated:  ${l.area.label}');
      line('    Quantity used: ${l.quantityApplied.label}');
      if (l.applicator.isNotEmpty) line('    Applicator:    ${l.applicator}');
      line();
    }

    line('Totals:');
    if (areaTotals.isEmpty) {
      line('  Area treated:  none recorded');
    } else {
      areaTotals.forEach(
        (unit, total) => line('  Area treated:  $total $unit'),
      );
    }
    if (quantityTotals.isEmpty) {
      line('  Quantity used: none recorded');
    } else {
      quantityTotals.forEach(
        (unit, total) => line('  Quantity used: $total $unit'),
      );
    }
    line();

    line('Warranty:');
    if (warranty.years == null) {
      line('  No warranty term is set on this contract.');
    } else if (warranty.expiry == null) {
      line(
        '  Term ${warranty.years} year(s), but no treatment date to run it from.',
      );
    } else {
      line('  Term:        ${warranty.years} year(s)');
      line(
        '  From:        ${warranty.lastTreatment!.readable} (last treatment)',
      );
      line('  Valid until: ${warranty.expiry!.readable}');
    }
    line();

    if (warnings.isNotEmpty) {
      line('Please read before issuing:');
      for (final w in warnings) {
        line('  - $w');
      }
      line();
    }

    line(
      'Log integrity: ${logIntact ? 'verified' : 'FAILED at entry $logBrokenAt'}',
    );
    return b.toString();
  }
}

/// Builds the certificate for [contract] from [register], as of [now].
Certificate buildCertificate(
  Register register,
  Contract contract, {
  required DateTime now,
}) {
  final effective = register.effectiveTreatments(contract.id);
  final chainResult = register.verifyLog();
  final lines = <CertificateLine>[];
  final warnings = <String>[];

  for (final t in effective) {
    final check = t.concentrationCheck;
    lines.add(
      CertificateLine(
        date: t.eventDate,
        product: t.chemical.productName,
        registrationNo: t.chemical.registrationNo,
        activeIngredient: t.chemical.activeIngredient,
        concentration: t.concentration,
        concentrationCheck: check,
        batchNo: t.batchNo,
        area: t.area,
        quantityApplied: t.quantityApplied,
        applicator: t.applicator,
        corrected: t.isCorrection,
      ),
    );
    switch (check) {
      case ConcentrationCheck.aboveLabel:
        warnings.add(
          '${t.chemical.productName} on ${t.eventDate.readable}: concentration ${t.concentration.label} is ABOVE the recorded label range.',
        );
      case ConcentrationCheck.belowLabel:
        warnings.add(
          '${t.chemical.productName} on ${t.eventDate.readable}: concentration ${t.concentration.label} is below the recorded label range.',
        );
      case ConcentrationCheck.rangeNotSet:
        warnings.add(
          '${t.chemical.productName} on ${t.eventDate.readable}: no label range on file — the concentration could not be checked.',
        );
      case ConcentrationCheck.notInRegister:
        warnings.add(
          '${t.chemical.productName} on ${t.eventDate.readable}: not in the chemical register — the concentration could not be checked.',
        );
      case ConcentrationCheck.withinLabel:
        break;
    }
  }

  final warranty = register.warrantyFor(contract);
  if (warranty.years == null) {
    warnings.add(
      'No warranty term is set on this contract, so no warranty period is stated.',
    );
  } else if (warranty.expiry == null) {
    warnings.add(
      'A warranty term is set but no treatment has been logged, so no end date can be computed.',
    );
  }
  if (!chainResult.isIntact) {
    warnings.add(
      'The treatment log fails verification at entry ${chainResult.brokenAt}. Do not issue until it is checked.',
    );
  }

  return Certificate(
    contract: contract,
    firmName: register.firmName,
    generatedAt: now,
    lines: lines,
    areaTotals: totalsByUnit(
      effective.map((t) => t.area).where((q) => !q.isZero),
    ),
    quantityTotals: totalsByUnit(
      effective.map((t) => t.quantityApplied).where((q) => !q.isZero),
    ),
    warranty: warranty,
    warnings: warnings,
    logIntact: chainResult.isIntact,
    logBrokenAt: chainResult.brokenAt,
  );
}
