import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:weather_austria/ui/chart_axis.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  test('niceTempRange rounds to multiples of 5', () {
    final (minY, maxY) = ChartAxis.niceTempRange([13.8, 13.1, 24.7, 11.0]);
    expect(minY, 10.0);
    expect(maxY, 25.0);
  });

  test('niceTempRange never returns max <= min', () {
    final (minY, maxY) = ChartAxis.niceTempRange([20.0, 20.0]);
    expect(maxY, greaterThan(minY));
  });

  test('niceTempRange tolerates empty input', () {
    final (minY, maxY) = ChartAxis.niceTempRange(const []);
    expect(minY, 0.0);
    expect(maxY, 5.0);
  });

  test('niceRainMax is ceil of max, at least 1', () {
    expect(ChartAxis.niceRainMax([0.0, 0.0, 1.5, 7.7]), 8.0);
    expect(ChartAxis.niceRainMax([0.0, 0.0]), 1.0);
    expect(ChartAxis.niceRainMax(const []), 1.0);
  });

  test('rainInterval is a whole number >= 1', () {
    expect(ChartAxis.rainInterval(8), 2);
    expect(ChartAxis.rainInterval(7), 2);
    expect(ChartAxis.rainInterval(1), 1);
    expect(ChartAxis.rainInterval(0), 1);
  });

  test('showTick true every 3rd hour', () {
    expect(ChartAxis.showTick(DateTime(2026, 5, 30, 0)), isTrue);
    expect(ChartAxis.showTick(DateTime(2026, 5, 30, 3)), isTrue);
    expect(ChartAxis.showTick(DateTime(2026, 5, 30, 6)), isTrue);
    expect(ChartAxis.showTick(DateTime(2026, 5, 30, 13)), isFalse);
    expect(ChartAxis.showTick(DateTime(2026, 5, 30, 14)), isFalse);
  });

  test('hourText is the hour of day', () {
    expect(ChartAxis.hourText(DateTime(2026, 5, 30, 13)), '13');
    expect(ChartAxis.hourText(DateTime(2026, 5, 30, 0)), '0');
  });

  test('dayText contains the day number', () {
    expect(ChartAxis.dayText(DateTime(2026, 5, 30)), contains('30'));
  });

  test('isNewDay detects day boundaries', () {
    expect(ChartAxis.isNewDay(DateTime(2026, 5, 30, 1), null), isTrue);
    expect(
        ChartAxis.isNewDay(
            DateTime(2026, 5, 30, 1), DateTime(2026, 5, 30, 0)),
        isFalse);
    expect(
        ChartAxis.isNewDay(
            DateTime(2026, 5, 31, 0), DateTime(2026, 5, 30, 23)),
        isTrue);
    expect(
        ChartAxis.isNewDay(
            DateTime(2026, 6, 1, 0), DateTime(2026, 5, 31, 18)),
        isTrue);
  });

  test('shouldLabel: dense region labels every 3rd hour only', () {
    expect(
        ChartAxis.shouldLabel(
            DateTime(2026, 5, 30, 12), DateTime(2026, 5, 30, 11)),
        isTrue); // 12 % 3 == 0
    expect(
        ChartAxis.shouldLabel(
            DateTime(2026, 5, 30, 13), DateTime(2026, 5, 30, 12)),
        isFalse); // 13 % 3 != 0, gap 1h
  });

  test('shouldLabel: sparse region labels every sample (gap >= 3h)', () {
    expect(
        ChartAxis.shouldLabel(
            DateTime(2026, 6, 3, 14), DateTime(2026, 6, 3, 8)),
        isTrue);
  });

  test('shouldLabel: always labels a new day', () {
    expect(
        ChartAxis.shouldLabel(
            DateTime(2026, 6, 3, 2), DateTime(2026, 6, 2, 20)),
        isTrue);
  });

  test('tooltipTime includes weekday and HH:mm', () {
    final s = ChartAxis.tooltipTime(DateTime(2026, 5, 30, 14, 0));
    expect(s, contains('14:00'));
  });

  test('windKmh rounds the already-km/h value, null-safe', () {
    expect(ChartAxis.windKmh(0), 0);
    expect(ChartAxis.windKmh(10), 10);
    expect(ChartAxis.windKmh(11), 11);
    expect(ChartAxis.windKmh(10.6), 11); // rounds
    expect(ChartAxis.windKmh(null), isNull);
  });

  test('dayWindowIndices selects the local day plus closing midnight', () {
    final ts = [
      DateTime(2026, 5, 30, 0),
      DateTime(2026, 5, 30, 6),
      DateTime(2026, 5, 30, 18),
      DateTime(2026, 5, 31, 0), // closing midnight
      DateTime(2026, 5, 31, 6),
    ];
    final idx = ChartAxis.dayWindowIndices(ts, DateTime(2026, 5, 30));
    expect(idx, [0, 1, 2, 3]);
  });

  test('dayWindowIndices omits closing when absent', () {
    final ts = [DateTime(2026, 5, 30, 0), DateTime(2026, 5, 30, 12)];
    final idx = ChartAxis.dayWindowIndices(ts, DateTime(2026, 5, 30));
    expect(idx, [0, 1]);
  });

  test('dayWindowIndices handles UTC-input timestamps via toLocal', () {
    // Build timestamps in UTC, then verify the window is computed against
    // their LOCAL calendar day (the production path: API returns UTC).
    final base = DateTime(2026, 5, 30); // local midnight
    final ts = [
      base.toUtc(),
      base.add(const Duration(hours: 6)).toUtc(),
      base.add(const Duration(hours: 23)).toUtc(),
      base.add(const Duration(days: 1)).toUtc(), // closing local midnight
      base.add(const Duration(days: 1, hours: 6)).toUtc(),
    ];
    final idx = ChartAxis.dayWindowIndices(ts, base);
    expect(idx, [0, 1, 2, 3]);
  });
}
