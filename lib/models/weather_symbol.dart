import 'package:flutter/material.dart';

/// GeoSphere weather symbol codes (1..32) and their labels/icons.
/// Source: GeoSphere frontend bundle (Lg = German, Pg = English).
class WeatherSymbol {
  WeatherSymbol._();

  static const Map<int, String> _de = {
    1: 'Wolkenlos', 2: 'Heiter', 3: 'Wolkig', 4: 'Stark bewölkt', 5: 'Bedeckt',
    6: 'Bodennebel', 7: 'Hochnebel', 8: 'Leichter Regen', 9: 'Mäßiger Regen',
    10: 'Starker Regen', 11: 'Schneeregen', 12: 'Schneeregen', 13: 'Schneeregen',
    14: 'Leichter Schneefall', 15: 'Mäßiger Schneefall', 16: 'Starker Schneefall',
    17: 'Regenschauer', 18: 'Regenschauer', 19: 'Starker Regenschauer',
    20: 'Schneeregenschauer', 21: 'Schneeregenschauer', 22: 'Schneeregenschauer',
    23: 'Schneeschauer', 24: 'Schneeschauer', 25: 'Starker Schneeschauer',
    26: 'Gewitter', 27: 'Gewitter', 28: 'Starkes Gewitter',
    29: 'Gewitter mit Schneeregen', 30: 'Starkes Gewitter mit Schneeregen',
    31: 'Gewitter mit Schneefall', 32: 'Starkes Gewitter mit Schneefall',
  };

  static const Map<int, String> _en = {
    1: 'Clear', 2: 'Mostly clear', 3: 'Partly cloudy', 4: 'Mostly cloudy',
    5: 'Cloudy', 6: 'Groundfog', 7: 'High fog', 8: 'Light Rain',
    9: 'Moderate Rain', 10: 'Heavy Rain', 11: 'Sleet', 12: 'Sleet', 13: 'Sleet',
    14: 'Light Snowfall', 15: 'Moderate Snowfall', 16: 'Heavy Snowfall',
    17: 'Rain Shower', 18: 'Rain Shower', 19: 'Heavy Rain Shower',
    20: 'Sleet Shower', 21: 'Sleet Shower', 22: 'Sleet Shower',
    23: 'Snow Shower', 24: 'Snow Shower', 25: 'Heavy Snow Shower',
    26: 'Thunderstorm', 27: 'Thunderstorm', 28: 'Heavy Thunderstorm',
    29: 'Thunderstorm with Sleet', 30: 'Heavy Thunderstorm with Sleet',
    31: 'Thunderstorm with Snowfall', 32: 'Heavy Thunderstorm with Snowfall',
  };

  static String labelDe(int code) => _de[code] ?? '—';
  static String labelEn(int code) => _en[code] ?? '—';

  /// True when precipitation is expected (rain, sleet, snow, thunderstorm).
  static bool isWet(int code) => code >= 8 && code <= 32;

  /// A Material icon roughly matching the symbol category.
  static IconData icon(int code) {
    if (code < 1) return Icons.help_outline;  // unknown
    if (code == 1) return Icons.wb_sunny;      // clear
    if (code <= 3) return Icons.wb_cloudy;     // light cloud
    if (code <= 5) return Icons.cloud;         // cloudy/overcast
    if (code <= 7) return Icons.foggy;         // fog
    if (code <= 10) return Icons.water_drop;   // rain
    if (code <= 13) return Icons.grain;        // sleet
    if (code <= 16) return Icons.ac_unit;      // snow
    if (code <= 19) return Icons.grain;        // rain showers
    if (code <= 22) return Icons.grain;        // sleet showers
    if (code <= 25) return Icons.ac_unit;      // snow showers
    return Icons.thunderstorm;                 // 26..32 thunder
  }
}
