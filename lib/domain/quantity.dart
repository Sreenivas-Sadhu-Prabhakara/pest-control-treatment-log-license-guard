/// A measured quantity: an exact decimal paired with its unit.
///
/// Concentration (`%`), area (`sq m` / `running m`) and the volume or mass of
/// chemical applied (`L` / `ml` / `kg` / `g`) are all quantities a warranty
/// claim or an inspector reconciles, so they are held to the same standard as
/// money: an exact integer of thousandths, never a binary double, with the
/// unit carried next to the number so it can never be summed across units by
/// accident.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'decimals.dart';

/// Thousandths: three decimal places are kept, which covers a concentration
/// like `0.005%` and a length like `12.5 m` without pulling in a float.
const int quantityScale = 3;

/// Units the tool offers, grouped by the field that uses them. Each is a
/// plain label; the tool never converts between them.
const List<String> areaUnits = <String>['sq m', 'running m'];
const List<String> volumeUnits = <String>['L', 'ml', 'kg', 'g'];
const String percentUnit = '%';

/// A non-negative amount of something, in a named unit.
class Quantity {
  const Quantity({required this.milli, required this.unit});

  /// The value times 1000 (see [quantityScale]).
  final int milli;

  /// The unit, exactly as shown to the user and written to the certificate.
  final String unit;

  /// Parses [raw] in [unit], or returns `null` when [raw] is not a clean,
  /// non-negative decimal with at most three places (see [parseScaled]).
  static Quantity? parse(String raw, String unit) {
    final milli = parseScaled(raw, quantityScale);
    if (milli == null) return null;
    return Quantity(milli: milli, unit: unit);
  }

  bool get isZero => milli == 0;

  /// The number alone, trailing zeros trimmed: `1.5`, `120`, `0.125`.
  String get number => formatScaled(milli, quantityScale);

  /// Number and unit together: `120.5 sq m`.
  String get label => '$number $unit';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'milli': milli,
    'unit': unit,
  };

  static Quantity? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final milli = raw['milli'];
    final unit = raw['unit'];
    if (milli is! int || milli < 0) return null;
    if (unit is! String || unit.isEmpty) return null;
    return Quantity(milli: milli, unit: unit);
  }

  @override
  bool operator ==(Object other) =>
      other is Quantity && other.milli == milli && other.unit == unit;

  @override
  int get hashCode => Object.hash(milli, unit);

  @override
  String toString() => label;
}

/// Sums [quantities] within each unit, so a certificate can report
/// `240.5 sq m` and `4.2 L` without ever adding litres to square metres.
///
/// Returns a unit → formatted-total map, units in first-seen order. An empty
/// input gives an empty map, which the caller must show as "none recorded"
/// rather than "0".
Map<String, String> totalsByUnit(Iterable<Quantity> quantities) {
  final sums = <String, int>{};
  for (final q in quantities) {
    sums[q.unit] = (sums[q.unit] ?? 0) + q.milli;
  }
  return sums.map(
    (unit, milli) => MapEntry(unit, formatScaled(milli, quantityScale)),
  );
}
