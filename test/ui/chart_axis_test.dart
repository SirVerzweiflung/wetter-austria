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
}
