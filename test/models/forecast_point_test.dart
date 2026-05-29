import 'package:flutter_test/flutter_test.dart';
import 'package:weather_austria/models/forecast_point.dart';

void main() {
  test('parses a catalog entry', () {
    final p = ForecastPoint.fromJson({
      'point_id': 2193,
      'name': 'Wien',
      'elevation': 198,
      'priority': null,
      'is_capital': true,
      'bundesland': 'Wien',
      'state_id': 9,
      'lon': 16.37,
      'lat': 48.2097,
    });
    expect(p.id, 2193);
    expect(p.name, 'Wien');
    expect(p.elevation, 198);
    expect(p.isCapital, isTrue);
    expect(p.bundesland, 'Wien');
    expect(p.lat, closeTo(48.2097, 1e-4));
    expect(p.lon, closeTo(16.37, 1e-4));
  });

  test('tolerates missing/null elevation', () {
    final p = ForecastPoint.fromJson({
      'point_id': 1, 'name': 'X', 'elevation': null,
      'is_capital': false, 'bundesland': 'B', 'state_id': 1,
      'lon': 1.0, 'lat': 2.0,
    });
    expect(p.elevation, isNull);
    expect(p.isCapital, isFalse);
  });
}
