import 'package:intl/intl.dart';

/// Pure helpers for laying out the forecast charts' axes.
class ChartAxis {
  ChartAxis._();

  /// Temperature y-range rounded outward to multiples of 5.
  /// Returns (0,5) for empty input and guarantees max > min.
  static (double, double) niceTempRange(Iterable<double> values) {
    if (values.isEmpty) return (0, 5);
    final lo = values.reduce((a, b) => a < b ? a : b);
    final hi = values.reduce((a, b) => a > b ? a : b);
    final minY = (lo / 5).floor() * 5.0;
    var maxY = (hi / 5).ceil() * 5.0;
    if (maxY <= minY) maxY = minY + 5;
    return (minY, maxY);
  }

  /// Rain y-max: ceil of the largest value, never below 1.
  static double niceRainMax(Iterable<double> values) {
    if (values.isEmpty) return 1;
    final hi = values.reduce((a, b) => a > b ? a : b);
    final m = hi.ceilToDouble();
    return m < 1 ? 1 : m;
  }

  /// Whole-number gridline interval for the rain axis (~4 lines), min 1.
  static double rainInterval(double maxY) {
    final i = (maxY / 4).ceilToDouble();
    return i < 1 ? 1 : i;
  }

  /// Show an x-axis tick every third hour (also catches 6-hourly steps).
  static bool showTick(DateTime local) => local.hour % 3 == 0;

  /// Hour of day as a bare number, e.g. "13".
  static String hourText(DateTime local) => local.hour.toString();

  /// Short weekday + date for midnight ticks, e.g. "Fr. 30.5.".
  static String dayText(DateTime local) =>
      DateFormat('E d.M.', 'de').format(local);

  /// True when [cur] falls on a different calendar day than [prev]
  /// (or [prev] is null — the first sample always starts a day).
  static bool isNewDay(DateTime cur, DateTime? prev) =>
      prev == null ||
      cur.year != prev.year ||
      cur.month != prev.month ||
      cur.day != prev.day;

  /// Whether to draw a bottom-axis label at this sample. Consistent across
  /// the hourly (dense) and 6-hourly (sparse) regions: label day boundaries
  /// always, every 3rd hour in the dense region, and every sample once the
  /// cadence is >= 3h.
  static bool shouldLabel(DateTime cur, DateTime? prev) {
    if (isNewDay(cur, prev)) return true;
    if (showTick(cur)) return true;
    if (prev != null && cur.difference(prev).inHours.abs() >= 3) return true;
    return false;
  }

  /// Tooltip header: short weekday + 24h time, e.g. "Sa. 14:00".
  static String tooltipTime(DateTime local) =>
      DateFormat('E HH:mm', 'de').format(local);

  /// Wind speed rounded to a whole number. The frontend flexi `ff` series is
  /// already in km/h (it powers geosphere.at's own km/h charts), so this only
  /// rounds — no unit conversion. Null in -> null out.
  static int? windKmh(double? kmh) => kmh?.round();

  /// Ascending indices of [ts] whose LOCAL time is in
  /// `[dayStart, dayStart + 1 day)`, plus the first index at/after the next
  /// local midnight (the closing `00:00`) when present, so a plotted line
  /// reaches the day's right edge. [dayStart] must be a local midnight.
  static List<int> dayWindowIndices(List<DateTime> ts, DateTime dayStart) {
    dayStart = dayStart.toLocal();
    final next = DateTime(dayStart.year, dayStart.month, dayStart.day + 1);
    final out = <int>[];
    for (var i = 0; i < ts.length; i++) {
      final local = ts[i].toLocal();
      if (!local.isBefore(dayStart) && local.isBefore(next)) out.add(i);
    }
    for (var i = 0; i < ts.length; i++) {
      if (!ts[i].toLocal().isBefore(next)) {
        out.add(i);
        break;
      }
    }
    return out;
  }
}
