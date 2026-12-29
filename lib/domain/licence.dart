/// Licences the firm and its applicators must keep current.
///
/// The tool tracks expiry dates the operator copies from the actual documents;
/// it does not decide who needs which licence. The India / Philippines picture
/// is unsettled (see `statutory.dart`), so the kinds here are offered as
/// options, each shown with its source, and the Philippine profile offers both
/// an FDA and an FPA field rather than implying one agency covers everything.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';

/// The kinds of licence the tool can hold a date for.
enum LicenceKind {
  inPestControl(
    'IN-PCL',
    'Pest control licence (India, Insecticides Rules Form VI)',
  ),
  phFdaOperator('PH-FDA-OP', 'FDA pest-control operator licence (Philippines)'),
  phFdaHandler('PH-FDA-HD', 'FDA certified pesticide handler (Philippines)'),
  phFpa('PH-FPA', 'FPA licence / registration (Philippines)'),
  other('OTHER', 'Other licence or certificate');

  const LicenceKind(this.code, this.label);

  final String code;
  final String label;

  static LicenceKind fromCode(String? code) {
    for (final k in LicenceKind.values) {
      if (k.code == code) return k;
    }
    return LicenceKind.other;
  }
}

/// How a licence stands today. [noExpiry] is a loud "unknown", never folded
/// into "current": a licence with no expiry on file is not known to be valid.
enum LicenceStatus {
  expired,
  dueSoon,
  current,
  noExpiry;

  /// True for anything the operator must act on or cannot rely on.
  bool get needsAttention => this != LicenceStatus.current;
}

/// A tracked licence or certificate.
class Licence {
  const Licence({
    required this.id,
    required this.kind,
    required this.holder,
    this.licenceNo = '',
    this.issueDate,
    this.expiryDate,
    this.note = '',
  });

  final String id;
  final LicenceKind kind;

  /// The firm or the individual applicator the licence belongs to.
  final String holder;

  final String licenceNo;
  final CalendarDate? issueDate;

  /// Copied from the document. `null` means not recorded — which the tool
  /// treats as an attention state, not as "fine".
  final CalendarDate? expiryDate;

  final String note;

  /// Days from [today] to expiry (negative once expired), or `null` when no
  /// expiry is on file.
  int? daysRemaining(CalendarDate today) =>
      expiryDate == null ? null : today.differenceInDays(expiryDate!);

  /// The status today, treating anything within [leadDays] of expiry as due.
  LicenceStatus status(CalendarDate today, {required int leadDays}) {
    final left = daysRemaining(today);
    if (left == null) return LicenceStatus.noExpiry;
    if (left < 0) return LicenceStatus.expired;
    if (left <= leadDays) return LicenceStatus.dueSoon;
    return LicenceStatus.current;
  }

  Licence copyWith({
    LicenceKind? kind,
    String? holder,
    String? licenceNo,
    Object? issueDate = _keep,
    Object? expiryDate = _keep,
    String? note,
  }) => Licence(
    id: id,
    kind: kind ?? this.kind,
    holder: holder ?? this.holder,
    licenceNo: licenceNo ?? this.licenceNo,
    issueDate: issueDate == _keep ? this.issueDate : issueDate as CalendarDate?,
    expiryDate: expiryDate == _keep
        ? this.expiryDate
        : expiryDate as CalendarDate?,
    note: note ?? this.note,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'kind': kind.code,
    'holder': holder,
    if (licenceNo.isNotEmpty) 'licenceNo': licenceNo,
    if (issueDate != null) 'issueDate': issueDate!.iso,
    if (expiryDate != null) 'expiryDate': expiryDate!.iso,
    if (note.isNotEmpty) 'note': note,
  };

  static Licence? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final holder = raw['holder'];
    if (id is! String || id.isEmpty) return null;
    if (holder is! String || holder.trim().isEmpty) return null;
    return Licence(
      id: id,
      kind: LicenceKind.fromCode(raw['kind'] as String?),
      holder: holder,
      licenceNo: raw['licenceNo'] is String ? raw['licenceNo'] as String : '',
      issueDate: raw['issueDate'] is String
          ? CalendarDate.parseIso(raw['issueDate'] as String)
          : null,
      expiryDate: raw['expiryDate'] is String
          ? CalendarDate.parseIso(raw['expiryDate'] as String)
          : null,
      note: raw['note'] is String ? raw['note'] as String : '',
    );
  }
}

const Object _keep = Object();
