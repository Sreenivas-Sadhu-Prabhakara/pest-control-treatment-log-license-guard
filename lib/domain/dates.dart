/// Calendar-date arithmetic for schedules, warranties and licence expiry.
///
/// Everything here works on the *calendar day*, not on a 24-hour span, so
/// "90 days before expiry" and "5 years after the last treatment" land on the
/// day a person would mark on a wall calendar, in their own time zone.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

const List<String> _months = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// A calendar date with no time of day. Used for every date the operator
/// asserts (a treatment date, a licence expiry) so it never drifts by a time
/// zone or a daylight-saving hour.
class CalendarDate implements Comparable<CalendarDate> {
  const CalendarDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  /// The calendar day [at] falls on in local time — the right "today" to take
  /// at the moment of entry.
  factory CalendarDate.fromLocal(DateTime at) =>
      CalendarDate(at.year, at.month, at.day);

  /// Parses `YYYY-MM-DD`, or `null` if it is not a real date (31 Feb is
  /// rejected, not rolled over to March).
  static CalendarDate? parseIso(String raw) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw.trim());
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12) return null;
    if (d < 1 || d > _daysInMonth(y, mo)) return null;
    return CalendarDate(y, mo, d);
  }

  String get iso =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  /// `10 Jan 2026`.
  String get readable => '$day ${_months[month - 1]} $year';

  /// This date plus [years], clamping 29 Feb to 28 Feb in a non-leap year so a
  /// five-year warranty from a leap day still lands on a real date.
  CalendarDate plusYears(int years) {
    final y = year + years;
    final d = day > _daysInMonth(y, month) ? _daysInMonth(y, month) : day;
    return CalendarDate(y, month, d);
  }

  /// Whole calendar days from this date to [other]; positive when [other] is
  /// later. `expiry.differenceInDays(today)` negative means already expired.
  int differenceInDays(CalendarDate other) => other._epochDay - _epochDay;

  /// Days since 1970-01-01, by the proleptic Gregorian calendar.
  int get _epochDay {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    final jdn =
        day +
        (153 * m + 2) ~/ 5 +
        365 * y +
        y ~/ 4 -
        y ~/ 100 +
        y ~/ 400 -
        32045;
    return jdn - 2440588;
  }

  @override
  int compareTo(CalendarDate other) => _epochDay.compareTo(other._epochDay);

  bool isBefore(CalendarDate other) => _epochDay < other._epochDay;
  bool isAfter(CalendarDate other) => _epochDay > other._epochDay;

  @override
  bool operator ==(Object other) =>
      other is CalendarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => iso;
}

int _daysInMonth(int year, int month) {
  const lengths = <int>[31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  if (month == 2 && _isLeap(year)) return 29;
  return lengths[month - 1];
}

bool _isLeap(int year) => year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);

/// `YYYY-MM-DD HH:MM` in local time, for the "recorded at" stamp.
String formatTimestamp(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${at.year}-${two(at.month)}-${two(at.day)} ${two(at.hour)}:${two(at.minute)}';
}
