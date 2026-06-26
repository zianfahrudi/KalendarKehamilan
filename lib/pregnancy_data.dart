import 'dart:math' as math;

/// Total gestation length used by the wheel (40 weeks).
const int kGestationDays = 280;

/// Days mapped around the calendar ring (non-leap reference year).
const int kCalendarDays = 365;

/// Indonesian month abbreviations (index 0 == January).
const List<String> kMonthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Full Indonesian month names for the wheel labels.
const List<String> kMonthLong = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Indonesian day names keyed by [DateTime.weekday] (1 == Monday).
const Map<int, String> kDayName = {
  1: 'Senin',
  2: 'Selasa',
  3: 'Rabu',
  4: 'Kamis',
  5: 'Jumat',
  6: 'Sabtu',
  7: 'Minggu',
};

/// Cumulative days before the start of each month (non-leap reference).
const List<int> _daysInMonth = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

/// Ideal fetal/maternal milestones per gestational week.
///
/// Values mirror the printed Indonesian pregnancy wheel (roda kehamilan):
/// fetal weight in grams, fetal length in cm and the mother's recommended
/// cumulative weight gain in kg.
class WeekMilestone {
  const WeekMilestone(this.weightGram, this.lengthCm, this.motherGainKg);

  final int weightGram;
  final double lengthCm;
  final double motherGainKg;
}

const Map<int, WeekMilestone> kWeekMilestones = {
  8: WeekMilestone(3, 1.6, 0.5),
  9: WeekMilestone(5, 2.3, 0.7),
  10: WeekMilestone(7, 3.1, 0.9),
  11: WeekMilestone(14, 4.1, 1.1),
  12: WeekMilestone(23, 5.4, 1.4),
  13: WeekMilestone(43, 7.4, 2.0),
  14: WeekMilestone(70, 8.7, 2.3),
  15: WeekMilestone(100, 10.1, 2.7),
  16: WeekMilestone(140, 11.6, 3.4),
  17: WeekMilestone(190, 13.0, 3.8),
  18: WeekMilestone(240, 14.2, 4.3),
  19: WeekMilestone(300, 15.3, 4.8),
  20: WeekMilestone(360, 16.4, 5.0),
  21: WeekMilestone(430, 25.6, 5.5),
  22: WeekMilestone(501, 27.8, 6.0),
  23: WeekMilestone(600, 28.9, 6.4),
  24: WeekMilestone(660, 30.0, 6.8),
  25: WeekMilestone(760, 34.6, 7.2),
  26: WeekMilestone(901, 35.6, 7.4),
  27: WeekMilestone(1001, 36.6, 7.9),
  28: WeekMilestone(1175, 37.6, 8.4),
  29: WeekMilestone(1350, 38.6, 8.9),
  30: WeekMilestone(1500, 39.9, 9.2),
  31: WeekMilestone(1700, 41.1, 9.5),
  32: WeekMilestone(1825, 42.4, 9.8),
  33: WeekMilestone(2001, 43.7, 10.0),
  34: WeekMilestone(2160, 45.0, 10.4),
  35: WeekMilestone(2340, 46.3, 10.5),
  36: WeekMilestone(2500, 47.0, 10.8),
  37: WeekMilestone(2640, 47.2, 11.0),
  38: WeekMilestone(2775, 47.5, 11.0),
  39: WeekMilestone(3001, 49.0, 11.5),
  40: WeekMilestone(3250, 50.0, 12.0),
  41: WeekMilestone(3501, 50.5, 12.5),
  42: WeekMilestone(4001, 51.0, 13.0),
  43: WeekMilestone(4250, 51.5, 13.5),
  44: WeekMilestone(4501, 52.5, 14.0),
};

/// Returns the milestone for [week], clamping to the available range.
WeekMilestone milestoneForWeek(int week) {
  if (week <= 8) return kWeekMilestones[8]!;
  if (week >= 44) return kWeekMilestones[44]!;
  return kWeekMilestones[week] ?? kWeekMilestones[8]!;
}

/// Formats a date as `6 Apr 2026`.
String formatShortDate(DateTime d) =>
    '${d.day} ${kMonthShort[d.month - 1]} ${d.year}';

/// Formats a date as `Rabu, 25 Mar 2026`.
String formatLongDate(DateTime d) =>
    '${kDayName[d.weekday]}, ${formatShortDate(d)}';

/// Day-of-year (0-based) for [d] using the non-leap reference layout.
int dayOfYear(DateTime d) {
  int doy = d.day - 1;
  for (int m = 0; m < d.month - 1; m++) {
    doy += _daysInMonth[m];
  }
  return doy;
}

/// Converts a 0-based [doy] to a (month, day) pair on the reference calendar.
({int month, int day}) monthDayFromDayOfYear(int doy) {
  int remaining = doy % kCalendarDays;
  for (int m = 0; m < 12; m++) {
    if (remaining < _daysInMonth[m]) {
      return (month: m + 1, day: remaining + 1);
    }
    remaining -= _daysInMonth[m];
  }
  return (month: 12, day: 31);
}

/// Immutable snapshot of the calculation shown beside the wheel.
class PregnancyResult {
  const PregnancyResult({
    required this.lastPeriod,
    required this.dueDate,
    required this.today,
    required this.gestationDays,
    required this.milestone,
  });

  final DateTime lastPeriod;
  final DateTime dueDate;
  final DateTime today;
  final int gestationDays;
  final WeekMilestone milestone;

  int get weeks => gestationDays ~/ 7;
  int get days => gestationDays % 7;

  /// Conception is estimated at two weeks after the last period.
  DateTime get conception => lastPeriod.add(const Duration(days: 14));

  String get ageLabel {
    if (gestationDays <= 0) return 'Belum mulai';
    final w = weeks;
    final d = days;
    if (d == 0) return '$w minggu';
    return '$w minggu $d hari';
  }
}

/// Computes the full result for a given [lastPeriod] date.
PregnancyResult computeResult(DateTime lastPeriod, {DateTime? now}) {
  final today = _dateOnly(now ?? DateTime.now());
  final lmp = _dateOnly(lastPeriod);
  final due = lmp.add(const Duration(days: kGestationDays));
  final gestation = today.difference(lmp).inDays;
  final clampedWeek = (gestation ~/ 7).clamp(8, 44);
  return PregnancyResult(
    lastPeriod: lmp,
    dueDate: due,
    today: today,
    gestationDays: gestation < 0 ? 0 : gestation,
    milestone: milestoneForWeek(clampedWeek),
  );
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Resolves a reference (month, day) into the most recent occurrence that is
/// not in the future relative to [reference]. This lets the wheel encode only
/// month/day while the calculation still gets a concrete year.
DateTime resolveRecentDate(int month, int day, DateTime reference) {
  final today = _dateOnly(reference);
  // Guard against invalid combos such as 29 Feb on a non-leap year.
  int safeDay = day;
  final lastDay = DateTime(today.year, month + 1, 0).day;
  if (safeDay > lastDay) safeDay = lastDay;
  var candidate = DateTime(today.year, month, safeDay);
  if (candidate.isAfter(today)) {
    candidate = DateTime(today.year - 1, month, safeDay);
  }
  return candidate;
}

/// Resting angle of the `menstruasi terakhir` needle on the (un-rotated) inner
/// disc. It points up and slightly to the left, matching the printed wheel.
const double kNeedleAngle = -0.20; // clockwise from top (negative = left of up)

/// Maps a calendar [date] to the inner-disc rotation (radians, clockwise) that
/// brings the needle to that date on the fixed month ring.
///
/// The month ring is fixed: a date at day-of-year fraction `f` sits at the
/// clockwise-from-top angle `f * 2pi`. The needle rests at [kNeedleAngle] and
/// rotates with the disc, so we need `kNeedleAngle + rot == f * 2pi`.
double rotationForDate(DateTime date) {
  final f = dayOfYear(date) / kCalendarDays;
  return _normalizeAngle(f * 2 * math.pi - kNeedleAngle);
}

/// Inverse of [rotationForDate]: which (month, day) the needle points at on the
/// fixed month ring for a given disc [rotation].
({int month, int day}) dateUnderNeedle(double rotation) {
  // f = (rot + kNeedleAngle) / (2pi)
  double f = (rotation + kNeedleAngle) / (2 * math.pi);
  f = f - f.floorToDouble(); // wrap into [0,1)
  final doy = (f * kCalendarDays).round() % kCalendarDays;
  return monthDayFromDayOfYear(doy);
}

double _normalizeAngle(double a) {
  final twoPi = 2 * math.pi;
  double r = a % twoPi;
  if (r < 0) r += twoPi;
  return r;
}
