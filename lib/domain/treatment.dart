/// One line in the treatment log — the legally significant record.
///
/// The log is append-only. There is no edit and no delete: a mistake is fixed
/// by appending a *correction* that names and supersedes the original, and
/// both stay in the log. Each entry carries the hash of the entry before it
/// (see `hash_chain.dart`), so the log is tamper-evident.
///
/// The chemical's label range is **snapshotted into the entry** at the moment
/// it is logged. A later edit to the chemical register therefore cannot change
/// how a past treatment's concentration reads — a concentration that was above
/// label when applied stays above label in the record.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'chemical.dart';
import 'dates.dart';
import 'hash_chain.dart';
import 'quantity.dart';

/// Whether an entry records a treatment or corrects an earlier one.
enum TreatmentKind {
  treatment,
  correction;

  String get code =>
      this == TreatmentKind.correction ? 'correction' : 'treatment';

  static TreatmentKind fromCode(String? code) =>
      code == 'correction' ? TreatmentKind.correction : TreatmentKind.treatment;
}

/// The chemical as it stood when a treatment was logged. Frozen inside the
/// entry so the record cannot be reinterpreted later.
class ChemicalSnapshot {
  const ChemicalSnapshot({
    required this.productName,
    this.activeIngredient = '',
    this.registrationNo = '',
    this.labelConcMin,
    this.labelConcMax,
  });

  final String productName;
  final String activeIngredient;
  final String registrationNo;
  final Quantity? labelConcMin;
  final Quantity? labelConcMax;

  factory ChemicalSnapshot.of(Chemical c) => ChemicalSnapshot(
    productName: c.productName,
    activeIngredient: c.activeIngredient,
    registrationNo: c.registrationNo,
    labelConcMin: c.labelConcMin,
    labelConcMax: c.labelConcMax,
  );

  /// Checks [used] against the snapshotted range, exactly as [Chemical.check].
  ConcentrationCheck check(Quantity used) {
    final lo = labelConcMin;
    final hi = labelConcMax;
    if (lo == null || hi == null) return ConcentrationCheck.rangeNotSet;
    if (used.milli < lo.milli) return ConcentrationCheck.belowLabel;
    if (used.milli > hi.milli) return ConcentrationCheck.aboveLabel;
    return ConcentrationCheck.withinLabel;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'productName': productName,
    if (activeIngredient.isNotEmpty) 'activeIngredient': activeIngredient,
    if (registrationNo.isNotEmpty) 'registrationNo': registrationNo,
    if (labelConcMin != null) 'labelConcMin': labelConcMin!.toJson(),
    if (labelConcMax != null) 'labelConcMax': labelConcMax!.toJson(),
  };

  static ChemicalSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['productName'];
    if (name is! String || name.trim().isEmpty) return null;
    return ChemicalSnapshot(
      productName: name,
      activeIngredient: raw['activeIngredient'] is String
          ? raw['activeIngredient'] as String
          : '',
      registrationNo: raw['registrationNo'] is String
          ? raw['registrationNo'] as String
          : '',
      labelConcMin: Quantity.fromJson(raw['labelConcMin']),
      labelConcMax: Quantity.fromJson(raw['labelConcMax']),
    );
  }
}

/// One treatment-log entry.
class TreatmentEntry {
  const TreatmentEntry({
    required this.id,
    required this.contractId,
    required this.kind,
    required this.eventDate,
    required this.recordedAt,
    required this.applicator,
    required this.chemical,
    required this.concentration,
    required this.area,
    required this.quantityApplied,
    this.batchNo = '',
    this.note = '',
    this.supersedesId,
    required this.prevHash,
    required this.hash,
  });

  final String id;
  final String contractId;
  final TreatmentKind kind;

  /// The day the treatment was actually carried out, as asserted by the
  /// operator. Separate from [recordedAt], which is when the line was keyed.
  final CalendarDate eventDate;
  final DateTime recordedAt;

  final String applicator;
  final ChemicalSnapshot chemical;
  final Quantity concentration;
  final Quantity area;
  final Quantity quantityApplied;
  final String batchNo;
  final String note;

  /// For a correction, the id of the entry it replaces; otherwise `null`.
  final String? supersedesId;

  final String prevHash;
  final String hash;

  /// Builds a new entry and seals it onto the chain: computes its hash from
  /// [prevHash] and its own content, so a caller can never forget to hash.
  static TreatmentEntry seal({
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
    required String prevHash,
  }) {
    final draft = TreatmentEntry(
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
      hash: '',
    );
    final hash = chainHash(prevHash, draft.hashContent);
    return TreatmentEntry(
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
      hash: hash,
    );
  }

  /// This entry as a verifier link.
  ChainLink get link =>
      ChainLink(prevHash: prevHash, hash: hash, content: hashContent);

  bool get isCorrection => kind == TreatmentKind.correction;

  ConcentrationCheck get concentrationCheck => chemical.check(concentration);

  /// The content that is hashed — everything except the hash fields. The
  /// canonical form in `hash_chain.dart` sorts these keys, so insertion order
  /// here does not matter.
  Map<String, Object?> get hashContent => <String, Object?>{
    'id': id,
    'contractId': contractId,
    'kind': kind.code,
    'eventDate': eventDate.iso,
    'recordedAt': recordedAt.toUtc().toIso8601String(),
    'applicator': applicator,
    'chemical': chemical.toJson(),
    'concentration': concentration.toJson(),
    'area': area.toJson(),
    'quantityApplied': quantityApplied.toJson(),
    'batchNo': batchNo,
    'note': note,
    'supersedesId': supersedesId,
  };

  Map<String, dynamic> toJson() => <String, dynamic>{
    ...hashContent,
    'prevHash': prevHash,
    'hash': hash,
  };

  static TreatmentEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final contractId = raw['contractId'];
    final eventDate = raw['eventDate'] is String
        ? CalendarDate.parseIso(raw['eventDate'] as String)
        : null;
    final recordedAt = raw['recordedAt'] is String
        ? DateTime.tryParse(raw['recordedAt'] as String)
        : null;
    final chemical = ChemicalSnapshot.fromJson(raw['chemical']);
    final concentration = Quantity.fromJson(raw['concentration']);
    final area = Quantity.fromJson(raw['area']);
    final quantityApplied = Quantity.fromJson(raw['quantityApplied']);
    final prevHash = raw['prevHash'];
    final hash = raw['hash'];
    if (id is! String || id.isEmpty) return null;
    if (contractId is! String || contractId.isEmpty) return null;
    if (eventDate == null || recordedAt == null) return null;
    if (chemical == null ||
        concentration == null ||
        area == null ||
        quantityApplied == null) {
      return null;
    }
    if (prevHash is! String || hash is! String) return null;
    final applicator = raw['applicator'];
    final supersedes = raw['supersedesId'];
    return TreatmentEntry(
      id: id,
      contractId: contractId,
      kind: TreatmentKind.fromCode(raw['kind'] as String?),
      eventDate: eventDate,
      recordedAt: recordedAt.toLocal(),
      applicator: applicator is String ? applicator : '',
      chemical: chemical,
      concentration: concentration,
      area: area,
      quantityApplied: quantityApplied,
      batchNo: raw['batchNo'] is String ? raw['batchNo'] as String : '',
      note: raw['note'] is String ? raw['note'] as String : '',
      supersedesId: supersedes is String && supersedes.isNotEmpty
          ? supersedes
          : null,
      prevHash: prevHash,
      hash: hash,
    );
  }
}
