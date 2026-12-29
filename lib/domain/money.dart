/// Money for the licence fees this tool shows for reference.
///
/// Whole minor units (paise / centavos) in an `int`. Fees are the only money
/// here and they are reference figures the operator can edit, but they still
/// go through exact integer arithmetic so a displayed fee is never a float.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'decimals.dart';

/// Minor units in one major unit. 100 for both supported currencies.
const int minorUnitsPerMajor = 100;

/// The two currencies, matching the two country profiles.
enum Currency {
  inr('INR', '₹', DigitGrouping.indian),
  php('PHP', '₱', DigitGrouping.western);

  const Currency(this.code, this.symbol, this.grouping);

  final String code;
  final String symbol;
  final DigitGrouping grouping;

  static Currency fromCode(String? code) {
    for (final c in Currency.values) {
      if (c.code == code) return c;
    }
    return Currency.inr;
  }
}

enum DigitGrouping { indian, western }

/// Parses a fee written in major units (`1000`, `1,000`, `1,00,000`) into
/// minor units, or `null` when it is not a clean amount. A comma is accepted
/// only as a thousands group (see [parseScaled]); `1,5` and `80,50` are
/// refused rather than guessed.
int? parseFeeMinor(String raw) {
  var s = raw.trim();
  if (s.startsWith('₹') || s.startsWith('₱')) s = s.substring(1).trim();
  final lower = s.toLowerCase();
  if (lower.startsWith('rs.')) {
    s = s.substring(3).trim();
  } else if (lower.startsWith('rs')) {
    s = s.substring(2).trim();
  }
  return parseScaled(s, 2);
}

/// `₹1,000` / `₱1,000.50`. The fractional part shows only when non-zero.
String formatMoney(int minor, Currency currency, {bool withSymbol = true}) {
  final negative = minor < 0;
  final abs = negative ? -minor : minor;
  final major = abs ~/ minorUnitsPerMajor;
  final frac = abs % minorUnitsPerMajor;
  final body = StringBuffer(groupDigits(major.toString(), currency.grouping));
  if (frac != 0) body.write('.${frac.toString().padLeft(2, '0')}');
  final symbol = withSymbol ? currency.symbol : '';
  return '${negative ? '-' : ''}$symbol$body';
}

/// The plain number `1000` / `1000.50` for an edit field, so it reads back
/// through [parseFeeMinor] unchanged.
String feeToInputString(int minor) {
  final major = minor ~/ minorUnitsPerMajor;
  final frac = minor % minorUnitsPerMajor;
  return frac == 0 ? '$major' : '$major.${frac.toString().padLeft(2, '0')}';
}

/// Groups [digits] (`0`-`9` only) for display.
String groupDigits(String digits, DigitGrouping grouping) {
  if (digits.length <= 3) return digits;
  switch (grouping) {
    case DigitGrouping.western:
      return _groupFromRight(digits, 3);
    case DigitGrouping.indian:
      final last3 = digits.substring(digits.length - 3);
      final rest = digits.substring(0, digits.length - 3);
      return '${_groupFromRight(rest, 2)},$last3';
  }
}

String _groupFromRight(String digits, int size) {
  final out = <String>[];
  var end = digits.length;
  while (end > size) {
    out.insert(0, digits.substring(end - size, end));
    end -= size;
  }
  out.insert(0, digits.substring(0, end));
  return out.join(',');
}
