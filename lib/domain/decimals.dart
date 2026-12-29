/// Exact decimal parsing shared by money and quantities.
///
/// Every number a regulator or a warranty claim could reconcile — a
/// concentration, an area, a litre of dilute, a licence fee — is held as a
/// whole number of minor units in an `int`, never as a binary `double`, so a
/// column of them sums exactly.
///
/// Typed input is messy. A comma may be a thousands separator (Indian
/// `1,00,000` or international `100,000`) or, in some keyboards, a decimal
/// point. Guessing is how `80,50` once became `8,050`. This parser accepts a
/// comma ONLY as a well-formed thousands group and refuses everything else,
/// naming what it refused, rather than stripping commas blindly.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Validates the grouping of [intPart] (the part left of any decimal point)
/// and returns it with the commas removed, or `null` if the grouping is not a
/// well-formed Indian or international thousands grouping.
///
/// A plain run of digits with no comma is returned unchanged.
String? dropThousandsGrouping(String intPart) {
  if (intPart.isEmpty) return null;
  if (!intPart.contains(',')) {
    return RegExp(r'^\d+$').hasMatch(intPart) ? intPart : null;
  }
  final groups = intPart.split(',');
  if (groups.any((g) => !RegExp(r'^\d+$').hasMatch(g))) return null;
  final western = _isWestern(groups);
  final indian = _isIndian(groups);
  if (!western && !indian) return null;
  return groups.join();
}

/// `1,234` / `12,345,678`: a 1-3 digit lead, then groups of exactly 3.
bool _isWestern(List<String> g) {
  if (g.length < 2) return false;
  if (g.first.isEmpty || g.first.length > 3) return false;
  return g.skip(1).every((x) => x.length == 3);
}

/// `1,00,000` / `12,34,567`: a 1-2 digit lead, groups of exactly 2, then a
/// final group of exactly 3.
bool _isIndian(List<String> g) {
  if (g.length < 2) return false;
  if (g.first.isEmpty || g.first.length > 2) return false;
  if (g.last.length != 3) return false;
  return g.sublist(1, g.length - 1).every((x) => x.length == 2);
}

/// Parses [raw] into an integer scaled by `10^scale`, keeping exactly [scale]
/// decimal places, or `null` if [raw] is not a clean non-negative decimal.
///
/// A fraction longer than [scale] places is **rejected**, never rounded: a
/// quantity the user did not mean to round should fail loudly, not shrink to
/// something that reads as "none". A leading `+`/`-` sign, spaces inside the
/// number, or a comma used as a decimal point are all rejected.
int? parseScaled(String raw, int scale) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  if (s.contains(' ')) return null;
  final dot = s.indexOf('.');
  final intPart = dot < 0 ? s : s.substring(0, dot);
  final fracPart = dot < 0 ? '' : s.substring(dot + 1);
  if (dot >= 0 && s.indexOf('.', dot + 1) >= 0) return null; // two dots
  final whole = dropThousandsGrouping(intPart);
  if (whole == null) return null;
  if (fracPart.contains(',') ||
      (dot >= 0 && !RegExp(r'^\d+$').hasMatch(fracPart))) {
    return null;
  }
  if (fracPart.length > scale) return null; // would round; refuse instead
  final digits = whole + fracPart.padRight(scale, '0');
  return int.tryParse(digits); // null on an absurdly long run
}

/// Renders an integer scaled by `10^scale` back to a plain decimal string with
/// trailing zeros trimmed: `1200`, `1.5`, `0.125`. No grouping and no sign, so
/// it round-trips back through [parseScaled].
String formatScaled(int value, int scale) {
  final factor = _pow10(scale);
  final whole = value ~/ factor;
  final frac = value % factor;
  if (frac == 0) return '$whole';
  var fracText = frac.toString().padLeft(scale, '0');
  fracText = fracText.replaceFirst(RegExp(r'0+$'), '');
  return '$whole.$fracText';
}

int _pow10(int n) {
  var p = 1;
  for (var i = 0; i < n; i++) {
    p *= 10;
  }
  return p;
}
