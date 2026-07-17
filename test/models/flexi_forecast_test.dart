import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_austria/models/flexi_forecast.dart';

void main() {
  test('parses the flexi/2193 fixture', () {
    final raw = File('test/fixtures/flexi_2193.json').readAsStringSync();
    final f = FlexiForecast.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    expect(f.timestamps, isNotEmpty);
    expect(f.t2m.length, f.timestamps.length);
    expect(f.rr.length, f.timestamps.length);
    expect(f.timestamps.first.isUtc, isTrue);
  });

  test('parses an inline payload and exposes series', () {
    final f = FlexiForecast.fromJson({
      'timestamps': ['2026-05-29T02:00:00Z', '2026-05-29T03:00:00Z'],
      'features': [
        {
          'properties': {
            'parameters': {
              't2m': {'data': [13.8, 13.1]},
              'rr': {'data': [0.0, 0.2]},
              'sy': {'data': [1, 3]},
            },
          },
        },
      ],
    });
    expect(f.timestamps.length, 2);
    expect(f.t2m, [13.8, 13.1]);
    expect(f.rr, [0.0, 0.2]);
    expect(f.series['sy'], [1.0, 3.0]);
  });

  test('null gaps in series are preserved as null', () {
    final f = FlexiForecast.fromJson({
      'timestamps': ['2026-05-29T02:00:00Z'],
      'features': [
        {'properties': {'parameters': {'t2m': {'data': [null]}}}},
      ],
    });
    expect(f.t2m, [null]);
    expect(f.rr, [null]); // missing series -> list of nulls, length matches
  });

  test('exposes wind speed (ff) and direction (dd) series', () {
    final flexi = FlexiForecast.fromJson(jsonDecode(
            File('test/fixtures/flexi_2193.json').readAsStringSync())
        as Map<String, dynamic>);
    expect(flexi.ff.length, flexi.timestamps.length);
    expect(flexi.dd.length, flexi.timestamps.length);
    expect(flexi.ff.any((v) => v != null), isTrue);
    expect(flexi.dd.any((v) => v != null), isTrue);
  });
}
