/// A pest-control contract: one client, one site, a planned schedule of
/// treatments and an optional warranty term.
///
/// The warranty term (in years) is a term of the operator's own contract, not
/// a statutory figure — the tool neither supplies nor checks it. The schedule
/// is a list of planned dates; whether each has been done is derived from the
/// treatment log, never stored as a tick that could drift from it.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'chemical.dart' show normalizeName;
import 'dates.dart';

/// The kind of service a contract covers. Fumigation is flagged because, in
/// India, it needs separate permission from the Plant Protection Adviser.
enum ServiceType {
  antiTermite('anti-termite', 'Anti-termite (pre/post construction)'),
  general('general', 'General pest control'),
  fumigation('fumigation', 'Fumigation'),
  rodent('rodent', 'Rodent control'),
  other('other', 'Other');

  const ServiceType(this.code, this.label);

  final String code;
  final String label;

  bool get isFumigation => this == ServiceType.fumigation;

  static ServiceType fromCode(String? code) {
    for (final t in ServiceType.values) {
      if (t.code == code) return t;
    }
    return ServiceType.other;
  }
}

class Contract {
  const Contract({
    required this.id,
    required this.client,
    required this.site,
    this.serviceType = ServiceType.general,
    this.warrantyYears,
    this.scheduledDates = const <CalendarDate>[],
    this.note = '',
  });

  final String id;
  final String client;
  final String site;
  final ServiceType serviceType;

  /// Operator's own warranty term, in whole years, or `null` for none.
  final int? warrantyYears;

  /// Planned treatment dates, earliest first.
  final List<CalendarDate> scheduledDates;

  final String note;

  String get normalizedKey => '${normalizeName(client)}|${normalizeName(site)}';

  List<CalendarDate> get sortedSchedule => scheduledDates.toList()..sort();

  Contract copyWith({
    String? client,
    String? site,
    ServiceType? serviceType,
    Object? warrantyYears = _keep,
    List<CalendarDate>? scheduledDates,
    String? note,
  }) => Contract(
    id: id,
    client: client ?? this.client,
    site: site ?? this.site,
    serviceType: serviceType ?? this.serviceType,
    warrantyYears: warrantyYears == _keep
        ? this.warrantyYears
        : warrantyYears as int?,
    scheduledDates: scheduledDates ?? this.scheduledDates,
    note: note ?? this.note,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'client': client,
    'site': site,
    'serviceType': serviceType.code,
    if (warrantyYears != null) 'warrantyYears': warrantyYears,
    'scheduledDates': scheduledDates.map((d) => d.iso).toList(),
    if (note.isNotEmpty) 'note': note,
  };

  static Contract? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final client = raw['client'];
    final site = raw['site'];
    if (id is! String || id.isEmpty) return null;
    if (client is! String || client.trim().isEmpty) return null;
    if (site is! String) return null;
    final dates = <CalendarDate>[];
    final rawDates = raw['scheduledDates'];
    if (rawDates is List) {
      for (final d in rawDates) {
        if (d is String) {
          final parsed = CalendarDate.parseIso(d);
          if (parsed != null) dates.add(parsed);
        }
      }
    }
    final wy = raw['warrantyYears'];
    return Contract(
      id: id,
      client: client,
      site: site,
      serviceType: ServiceType.fromCode(raw['serviceType'] as String?),
      warrantyYears: wy is int && wy > 0 ? wy : null,
      scheduledDates: dates,
      note: raw['note'] is String ? raw['note'] as String : '',
    );
  }
}

const Object _keep = Object();
