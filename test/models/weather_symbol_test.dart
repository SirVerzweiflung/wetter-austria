import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_austria/models/weather_symbol.dart';

void main() {
  test('maps known codes to German labels', () {
    expect(WeatherSymbol.labelDe(1), 'Wolkenlos');
    expect(WeatherSymbol.labelDe(17), 'Regenschauer');
    expect(WeatherSymbol.labelDe(26), 'Gewitter');
  });

  test('maps known codes to English labels', () {
    expect(WeatherSymbol.labelEn(2), 'Mostly clear');
    expect(WeatherSymbol.labelEn(28), 'Heavy Thunderstorm');
  });

  test('unknown code returns dash, never throws', () {
    expect(WeatherSymbol.labelDe(999), '—');
    expect(WeatherSymbol.labelEn(0), '—');
  });

  test('isWet true for rain/snow/thunder, false for clear', () {
    expect(WeatherSymbol.isWet(1), isFalse); // clear
    expect(WeatherSymbol.isWet(3), isFalse); // partly cloudy
    expect(WeatherSymbol.isWet(8), isTrue);  // light rain
    expect(WeatherSymbol.isWet(26), isTrue); // thunderstorm
  });

  test('icon returns a non-null IconData for every code 1..32', () {
    for (var c = 1; c <= 32; c++) {
      expect(WeatherSymbol.icon(c), isA<IconData>());
    }
  });
}
