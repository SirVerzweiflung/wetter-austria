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
}
