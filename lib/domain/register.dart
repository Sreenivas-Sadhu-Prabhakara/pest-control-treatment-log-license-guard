/// The whole dataset the tool holds: the country profile and alert settings,
/// the operator's chemical and licence registers, the contracts, and the
/// append-only treatment log.
///
/// Immutable — every change returns a new [Register] — which keeps the
/// derived sums and the hash-chain verification pure. Only the treatment log
/// is append-only; chemicals, licences and contracts are editable master data,
/// but the governing label values a past treatment was judged against are
/// frozen inside that treatment (see `treatment.dart`), so editing a chemical
/// cannot rewrite a past record.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'chemical.dart';
import 'contract.dart';
import 'dates.dart';
import 'hash_chain.dart';
import 'licence.dart';
import 'quantity.dart';
import 'statutory.dart';
import 'treatment.dart';

/// A contract's warranty standing, derived from its log.
class WarrantyStatus {
  const WarrantyStatus({
    required this.years,
    required this.lastTreatment,
    required this.expiry,
  });

  /// `null` when the contract carries no warranty term.
  final int? years;

  /// The latest effective treatment date, or `null` when none is logged.
  final CalendarDate? lastTreatment;

  /// The computed expiry, or `null` when a term or a treatment is missing.
  final CalendarDate? expiry;

  bool get isDerivable => expiry != null;
}

/// A licence with its status today, for the guard list.
class LicenceAlert {
  const LicenceAlert({
    required this.licence,
    required this.status,
    this.daysRemaining,
  });

  final Licence licence;
  final LicenceStatus status;
  final int? daysRemaining;
}

class Register {
  const Register({
    this.profile = CountryProfile.india,
    this.alertLeadDays = 90,
    this.firmName = '',
    this.chemicals = const <Chemical>[],
    this.licences = const <Licence>[],
    this.contracts = const <Contract>[],
    this.treatments = const <TreatmentEntry>[],
  });

  static const Register empty = Register();

  /// How far ahead a licence counts as "due soon".
  final int alertLeadDays;
  final CountryProfile profile;

  /// The operator's own firm name, printed as the issuer on certificates.
  final String firmName;
  final List<Chemical> chemicals;
  final List<Licence> licences;
  final List<Contract> contracts;

  /// The treatment log, in the order entries were sealed onto the chain.
  final List<TreatmentEntry> treatments;

  // --------------------------------------------------------------- queries

  Chemical? chemicalById(String id) =>
      _firstWhere(chemicals, (c) => c.id == id);
  Contract? contractById(String id) =>
      _firstWhere(contracts, (c) => c.id == id);
  Licence? licenceById(String id) => _firstWhere(licences, (l) => l.id == id);

  /// A chemical with the same normalized name, so the same product is not
  /// entered twice as two different-looking records.
  Chemical? chemicalByNormalizedName(String name, {String? exceptId}) {
    final needle = normalizeName(name);
    if (needle.isEmpty) return null;
    return _firstWhere(
      chemicals,
      (c) => c.normalizedName == needle && c.id != exceptId,
    );
  }

  /// A contract with the same client+site key, for the same reason.
  Contract? contractByKey(String client, String site, {String? exceptId}) {
    final needle = '${normalizeName(client)}|${normalizeName(site)}';
    return _firstWhere(
      contracts,
      (c) => c.normalizedKey == needle && c.id != exceptId,
    );
  }

  /// The ids of entries that some later entry supersedes.
  Set<String> get supersededIds =>
      treatments.map((t) => t.supersedesId).whereType<String>().toSet();

  /// Every log line for a contract, in log order (oldest first).
  List<TreatmentEntry> logFor(String contractId) =>
      treatments.where((t) => t.contractId == contractId).toList();

  /// The treatments that still stand for a contract: those not superseded by
  /// any correction. Computed from the whole log, so a correction recorded out
  /// of order gives the same result as one recorded in order.
  List<TreatmentEntry> effectiveTreatments(String contractId) {
    final superseded = supersededIds;
    return treatments
        .where((t) => t.contractId == contractId && !superseded.contains(t.id))
        .toList()
      ..sort((a, b) => a.eventDate.compareTo(b.eventDate));
  }

  /// The latest effective treatment date for a contract, or `null`.
  CalendarDate? lastTreatmentDate(String contractId) {
    CalendarDate? last;
    for (final t in effectiveTreatments(contractId)) {
      if (last == null || t.eventDate.isAfter(last)) last = t.eventDate;
    }
    return last;
  }

  /// The warranty standing for [contract]: expiry is the last effective
  /// treatment date plus the warranty term, or `null` when either is missing.
  WarrantyStatus warrantyFor(Contract contract) {
    final last = lastTreatmentDate(contract.id);
    final years = contract.warrantyYears;
    final expiry = (last != null && years != null)
        ? last.plusYears(years)
        : null;
    return WarrantyStatus(years: years, lastTreatment: last, expiry: expiry);
  }

  /// Licences with their status today, worst first (expired, then no-expiry,
  /// then due-soon, then current). A licence with no expiry on file sorts near
  /// the top because it cannot be relied on.
  List<LicenceAlert> licenceAlerts(CalendarDate today) {
    final alerts = licences.map((l) {
      final status = l.status(today, leadDays: alertLeadDays);
      return LicenceAlert(
        licence: l,
        status: status,
        daysRemaining: l.daysRemaining(today),
      );
    }).toList();
    int rank(LicenceStatus s) => switch (s) {
      LicenceStatus.expired => 0,
      LicenceStatus.noExpiry => 1,
      LicenceStatus.dueSoon => 2,
      LicenceStatus.current => 3,
    };
    alerts.sort((a, b) {
      final byStatus = rank(a.status).compareTo(rank(b.status));
      if (byStatus != 0) return byStatus;
      final da = a.daysRemaining, db = b.daysRemaining;
      if (da != null && db != null) return da.compareTo(db);
      return a.licence.holder.toLowerCase().compareTo(
        b.licence.holder.toLowerCase(),
      );
    });
    return alerts;
  }

  /// Licences needing attention (expired, due soon, or no expiry on file).
  int attentionCount(CalendarDate today) =>
      licenceAlerts(today).where((a) => a.status.needsAttention).length;

  // --------------------------------------------------------------- the log

  /// Appends a treatment (or a correction) to the log, sealing it onto the
  /// chain. The caller supplies the id and the recording time; the previous
  /// hash and the new hash are computed here, so the chain cannot be skipped.
  Register appendTreatment({
    required String id,
    required String contractId,
    required TreatmentKind kind,
    String? supersedesId,
    required CalendarDate eventDate,
    required DateTime recordedAt,
    required String applicator,
    required ChemicalSnapshot chemical,
    required Quantity concentration,
    required Quantity area,
    required Quantity quantityApplied,
    String batchNo = '',
    String note = '',
  }) {
    final prevHash = treatments.isEmpty ? genesisHash : treatments.last.hash;
    final entry = TreatmentEntry.seal(
      id: id,
      contractId: contractId,
      kind: kind,
      supersedesId: supersedesId,
      eventDate: eventDate,
      recordedAt: recordedAt,
      applicator: applicator,
      chemical: chemical,
      concentration: concentration,
      area: area,
      quantityApplied: quantityApplied,
      batchNo: batchNo,
      note: note,
      prevHash: prevHash,
    );
    return copyWith(treatments: <TreatmentEntry>[...treatments, entry]);
  }

  /// Re-walks the whole log and reports the first entry that does not verify.
  ChainResult verifyLog() =>
      verifyChain(treatments.map((t) => t.link).toList());

  // ------------------------------------------------------- master mutation

  Register withChemical(Chemical chemical) {
    final next = chemicals.where((c) => c.id != chemical.id).toList()
      ..add(chemical);
    return copyWith(chemicals: next);
  }

  Register withoutChemical(String id) =>
      copyWith(chemicals: chemicals.where((c) => c.id != id).toList());

  Register withLicence(Licence licence) {
    final next = licences.where((l) => l.id != licence.id).toList()
      ..add(licence);
    return copyWith(licences: next);
  }

  Register withoutLicence(String id) =>
      copyWith(licences: licences.where((l) => l.id != id).toList());

  Register withContract(Contract contract) {
    final next = contracts.where((c) => c.id != contract.id).toList()
      ..add(contract);
    return copyWith(contracts: next);
  }

  Register withoutContract(String id) => copyWith(
    contracts: contracts.where((c) => c.id != id).toList(),
    // The contract's log lines stay: the record of what was applied does
    // not vanish because a contract was removed from the list.
  );

  Register copyWith({
    CountryProfile? profile,
    int? alertLeadDays,
    String? firmName,
    List<Chemical>? chemicals,
    List<Licence>? licences,
    List<Contract>? contracts,
    List<TreatmentEntry>? treatments,
  }) => Register(
    profile: profile ?? this.profile,
    alertLeadDays: alertLeadDays ?? this.alertLeadDays,
    firmName: firmName ?? this.firmName,
    chemicals: chemicals ?? this.chemicals,
    licences: licences ?? this.licences,
    contracts: contracts ?? this.contracts,
    treatments: treatments ?? this.treatments,
  );

  // -------------------------------------------------------------- storage

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': 1,
    'profile': profile.code,
    'alertLeadDays': alertLeadDays,
    if (firmName.isNotEmpty) 'firmName': firmName,
    'chemicals': chemicals.map((c) => c.toJson()).toList(),
    'licences': licences.map((l) => l.toJson()).toList(),
    'contracts': contracts.map((c) => c.toJson()).toList(),
    'treatments': treatments.map((t) => t.toJson()).toList(),
  };

  /// Reads a register back, throwing [FormatException] on anything it cannot
  /// read cleanly. Unlike a shop ledger, a treatment log must NOT silently
  /// drop a line it cannot parse: a short log that reads as "nothing applied"
  /// is the dangerous failure. The caller surfaces the exception loudly and
  /// refuses to write until it is resolved.
  static Register fromJsonStrict(Object? raw) {
    if (raw is! Map) throw const FormatException('not a register object');
    final version = raw['version'];
    if (version != 1) {
      throw FormatException('unknown register version: $version');
    }
    final chemicals = _parseList(
      raw['chemicals'],
      Chemical.fromJson,
      'chemical',
    );
    final licences = _parseList(raw['licences'], Licence.fromJson, 'licence');
    final contracts = _parseList(
      raw['contracts'],
      Contract.fromJson,
      'contract',
    );
    final treatments = _parseList(
      raw['treatments'],
      TreatmentEntry.fromJson,
      'treatment',
    );
    final lead = raw['alertLeadDays'];
    return Register(
      profile: CountryProfile.fromCode(raw['profile'] as String?),
      alertLeadDays: lead is int && lead >= 0 ? lead : 90,
      firmName: raw['firmName'] is String ? raw['firmName'] as String : '',
      chemicals: chemicals,
      licences: licences,
      contracts: contracts,
      treatments: treatments,
    );
  }
}

List<T> _parseList<T>(Object? raw, T? Function(Object?) parse, String what) {
  if (raw == null) return <T>[];
  if (raw is! List) throw FormatException('$what list is not a list');
  final out = <T>[];
  for (var i = 0; i < raw.length; i++) {
    final parsed = parse(raw[i]);
    if (parsed == null) throw FormatException('$what record $i is unreadable');
    out.add(parsed);
  }
  return out;
}

T? _firstWhere<T>(List<T> items, bool Function(T) test) {
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}
