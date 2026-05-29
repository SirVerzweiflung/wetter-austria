import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_austria/models/daily_forecast.dart';

void main() {
  test('parses the daily/2193 fixture', () {
    final raw = File('test/fixtures/daily_2193.json').readAsStringSync();
    final f = DailyForecast.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    expect(f.pointId, 2193);
    expect(f.days, isNotEmpty);
    final d0 = f.days.first;
    expect(d0.high, greaterThan(d0.low));
    expect(d0.rr, greaterThanOrEqualTo(0));
    expect(d0.symbol, inInclusiveRange(1, 32));
    for (var i = 1; i < f.days.length; i++) {
      expect(f.days[i].date.isAfter(f.days[i - 1].date), isTrue);
    }
  });

  test('parses an inline minimal payload', () {
    final f = DailyForecast.fromJson({
      'reference_time': '2026-05-29T08:00:00Z',
      'features': [
        {
          'properties': {
            'point_id': 2193,
            'forecast': [
              {'high': 27.0, 'low': 13.0, 'rr': 0.0, 'symbol': 2,
               'warning': 0, 'time': '2026-05-29'},
            ],
          },
        },
      ],
    });
    expect(f.pointId, 2193);
    expect(f.referenceTime, DateTime.utc(2026, 5, 29, 8));
    expect(f.days.single.date, DateTime(2026, 5, 29));
    expect(f.days.single.high, 27.0);
  });
}
