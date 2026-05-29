# Weather Austria — Flutter Android App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a minimalist Android app (Flutter) that shows GeoSphere Austria weather forecasts — a daily overview, temperature + rain graphs for the coming days, and a searchable location picker with favourites — usable comfortably on a phone.

**Architecture:** Three layers. (1) **Models** parse the GeoSphere frontend JSON. (2) **Data** layer = `GeosphereApi` (raw HTTP) + `ForecastRepository` (caching) + `FavouritesStore` (shared_preferences). (3) **UI** = Riverpod providers feeding a single `HomeScreen` with two tabs (Overview, Graphs) and a bottom-sheet location picker. Native HTTP avoids the CORS wall a PWA would hit.

**Tech Stack:** Flutter 3.41 / Dart 3.11 · `flutter_riverpod` (state) · `http` (networking, `MockClient` for tests) · `fl_chart` (charts) · `shared_preferences` (persistence) · `intl` (date formatting).

**Data source (no auth, GeoJSON):** base `https://www.geosphere.at/data`
- `forecasts/points` → catalog of all named locations
- `forecasts/daily/{point_id}` → 8-day daily forecast for one point
- `forecasts/flexi/{point_id}` → time-series (temp/rain/wind/symbol) for charts
- Vienna = `point_id` **2193**. CORS note: API sends no `Access-Control-Allow-Origin`, so a browser PWA cannot call it directly — this is why we use a native Flutter app.

---

## File Structure

```
weather-austria/                      (repo root = Flutter project)
  pubspec.yaml                        deps
  lib/
    main.dart                         entry: ProviderScope, theme, HomeScreen
    theme.dart                        minimalist light/dark ThemeData
    models/
      weather_symbol.dart             code(1-32) -> de/en label + IconData + isWet
      forecast_point.dart             catalog entry (id, name, bundesland, lat/lon...)
      daily_forecast.dart            DailyForecast + DayEntry (parse daily GeoJSON)
      flexi_forecast.dart            FlexiForecast (timestamps + named series)
    data/
      geosphere_api.dart             raw HTTP: fetchPoints/fetchDaily/fetchFlexi
      forecast_repository.dart       caches points list; passes daily/flexi through
      favourites_store.dart          persist favourite ids + selected id
    providers/
      providers.dart                 all Riverpod providers
    ui/
      home_screen.dart               Scaffold + AppBar(location) + 2 tabs + About
      daily_overview.dart            list of DayCard for a point
      forecast_graphs.dart           temp LineChart + rain BarChart (fl_chart)
      location_picker.dart           bottom sheet: favourites + search catalog
      widgets/
        day_card.dart                one day row
        weather_icon.dart            IconData for a symbol code
        attribution.dart             "Data: GeoSphere Austria" credit
  test/
    models/{weather_symbol,forecast_point,daily_forecast,flexi_forecast}_test.dart
    data/{geosphere_api,forecast_repository,favourites_store}_test.dart
    ui/{daily_overview,location_picker}_test.dart
    fixtures/{daily_2193,flexi_2193,points}.json   captured API samples
```

**Type contracts (defined once, used everywhere):**
- `WeatherSymbol` — `static String labelDe(int)`, `labelEn(int)`, `bool isWet(int)`, `IconData icon(int)`.
- `ForecastPoint` — `int id`, `String name`, `int? elevation`, `bool isCapital`, `String bundesland`, `int stateId`, `double lat`, `double lon`; `factory fromJson(Map)`.
- `DayEntry` — `DateTime date`, `double high`, `double low`, `double rr`, `int symbol`, `int warning`.
- `DailyForecast` — `int pointId`, `DateTime referenceTime`, `List<DayEntry> days`; `factory fromJson(Map)`.
- `FlexiForecast` — `List<DateTime> timestamps`, `Map<String,List<double?>> series`; getters `List<double?> get t2m`/`rr`/`sy`; `factory fromJson(Map)`.
- `GeosphereApi({http.Client client, String baseUrl})` — `Future<List<ForecastPoint>> fetchPoints()`, `Future<DailyForecast> fetchDaily(int)`, `Future<FlexiForecast> fetchFlexi(int)`.
- `FavouritesStore` — `Future<List<int>> loadFavourites()`, `Future<void> saveFavourites(List<int>)`, `Future<int> loadSelected()`, `Future<void> saveSelected(int)`. Default favourite + selected = `2193`.
- `ForecastRepository(GeosphereApi api)` — `Future<List<ForecastPoint>> points()` (memo-cached), `fetchDaily`/`fetchFlexi` pass-through.

**Constants:** `kViennaPointId = 2193`, `kBaseUrl = 'https://www.geosphere.at/data'`.

---

## Task 0: Project scaffold & dependencies

**Files:**
- Create: whole Flutter project at repo root, `pubspec.yaml`, `analysis_options.yaml`
- Create: `lib/constants.dart`

- [ ] **Step 1: Create the Flutter project in the repo root**

The repo already exists and is a git repo. Scaffold Flutter into it (org sets the Android package id):

Run:
```bash
cd /home/luki/code/home/github/weather-austria
flutter create --org at.lukas --project-name weather_austria --platforms=android .
```
Expected: "All done!" and `android/`, `lib/main.dart`, `test/` created.

- [ ] **Step 2: Add dependencies**

Run:
```bash
cd /home/luki/code/home/github/weather-austria
flutter pub add flutter_riverpod http fl_chart shared_preferences intl
flutter pub add --dev mockito build_runner
```
Expected: `pubspec.yaml` updated, `flutter pub get` succeeds.

- [ ] **Step 3: Add the constants file**

Create `lib/constants.dart`:
```dart
/// Base URL of the GeoSphere Austria frontend forecast API (no auth).
const String kBaseUrl = 'https://www.geosphere.at/data';

/// Vienna ("Wien") — the default/startup location.
const int kViennaPointId = 2193;
```

- [ ] **Step 4: Capture API fixtures for offline tests**

Run (saves real responses so tests never hit the network):
```bash
cd /home/luki/code/home/github/weather-austria
mkdir -p test/fixtures
curl -s https://www.geosphere.at/data/forecasts/daily/2193 -o test/fixtures/daily_2193.json
curl -s https://www.geosphere.at/data/forecasts/flexi/2193 -o test/fixtures/flexi_2193.json
curl -s https://www.geosphere.at/data/forecasts/points -o test/fixtures/points.json
ls -la test/fixtures/
```
Expected: three non-empty `.json` files.

- [ ] **Step 5: Verify the project builds and analyzes clean**

Run:
```bash
cd /home/luki/code/home/github/weather-austria
flutter analyze
flutter test
```
Expected: analyze passes; the default widget test passes (we delete it in Task 13).

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "chore: scaffold flutter project, deps, api fixtures"
```

---

## Task 1: WeatherSymbol model

**Files:**
- Create: `lib/models/weather_symbol.dart`
- Test: `test/models/weather_symbol_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/models/weather_symbol_test.dart`:
```dart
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
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/models/weather_symbol_test.dart`
Expected: FAIL — `weather_symbol.dart` / `WeatherSymbol` not found.

- [ ] **Step 3: Implement the model**

Create `lib/models/weather_symbol.dart`:
```dart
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
    if (code <= 1) return Icons.wb_sunny;                 // clear
    if (code <= 3) return Icons.wb_cloudy;                // light cloud
    if (code <= 5) return Icons.cloud;                    // cloudy/overcast
    if (code <= 7) return Icons.foggy;                    // fog
    if (code <= 10) return Icons.water_drop;              // rain
    if (code <= 13) return Icons.weather_mix_placeholder; // sleet (replaced below)
    if (code <= 16) return Icons.ac_unit;                 // snow
    if (code <= 19) return Icons.grain;                   // rain showers
    if (code <= 22) return Icons.grain;                   // sleet showers
    if (code <= 25) return Icons.ac_unit;                 // snow showers
    return Icons.thunderstorm;                            // 26..32 thunder
  }
}
```
Note: `Icons.weather_mix_placeholder` is intentionally invalid to force the next step — replace it with `Icons.grain` (sleet ≈ mixed precip). Make that edit before running:
```dart
    if (code <= 13) return Icons.grain;                   // sleet
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/models/weather_symbol_test.dart`
Expected: PASS (all 5 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/models/weather_symbol.dart test/models/weather_symbol_test.dart
git commit -m "feat: weather symbol code->label/icon map"
```

---

## Task 2: ForecastPoint model

**Files:**
- Create: `lib/models/forecast_point.dart`
- Test: `test/models/forecast_point_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/models/forecast_point_test.dart`:
```dart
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
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/models/forecast_point_test.dart`
Expected: FAIL — `ForecastPoint` not defined.

- [ ] **Step 3: Implement the model**

Create `lib/models/forecast_point.dart`:
```dart
/// One selectable location from `forecasts/points`.
class ForecastPoint {
  final int id;
  final String name;
  final int? elevation;
  final bool isCapital;
  final String bundesland;
  final int stateId;
  final double lat;
  final double lon;

  const ForecastPoint({
    required this.id,
    required this.name,
    required this.elevation,
    required this.isCapital,
    required this.bundesland,
    required this.stateId,
    required this.lat,
    required this.lon,
  });

  factory ForecastPoint.fromJson(Map<String, dynamic> json) => ForecastPoint(
        id: json['point_id'] as int,
        name: json['name'] as String,
        elevation: (json['elevation'] as num?)?.toInt(),
        isCapital: json['is_capital'] as bool? ?? false,
        bundesland: json['bundesland'] as String? ?? '',
        stateId: (json['state_id'] as num?)?.toInt() ?? 0,
        lat: (json['lat'] as num).toDouble(),
        lon: (json['lon'] as num).toDouble(),
      );
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/models/forecast_point_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/models/forecast_point.dart test/models/forecast_point_test.dart
git commit -m "feat: ForecastPoint catalog model"
```

---

## Task 3: DailyForecast + DayEntry model

**Files:**
- Create: `lib/models/daily_forecast.dart`
- Test: `test/models/daily_forecast_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/models/daily_forecast_test.dart`:
```dart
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
    // dates are ascending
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
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/models/daily_forecast_test.dart`
Expected: FAIL — `DailyForecast` not defined.

- [ ] **Step 3: Implement the model**

Create `lib/models/daily_forecast.dart`:
```dart
/// One day of the daily overview.
class DayEntry {
  final DateTime date;
  final double high;
  final double low;
  final double rr; // total precipitation, mm
  final int symbol;
  final int warning;

  const DayEntry({
    required this.date,
    required this.high,
    required this.low,
    required this.rr,
    required this.symbol,
    required this.warning,
  });

  factory DayEntry.fromJson(Map<String, dynamic> j) => DayEntry(
        date: DateTime.parse(j['time'] as String),
        high: (j['high'] as num).toDouble(),
        low: (j['low'] as num).toDouble(),
        rr: (j['rr'] as num?)?.toDouble() ?? 0,
        symbol: (j['symbol'] as num).toInt(),
        warning: (j['warning'] as num?)?.toInt() ?? 0,
      );
}

/// `forecasts/daily/{id}` — a FeatureCollection with one point.
class DailyForecast {
  final int pointId;
  final DateTime referenceTime;
  final List<DayEntry> days;

  const DailyForecast({
    required this.pointId,
    required this.referenceTime,
    required this.days,
  });

  factory DailyForecast.fromJson(Map<String, dynamic> json) {
    final feature = (json['features'] as List).first as Map<String, dynamic>;
    final props = feature['properties'] as Map<String, dynamic>;
    final list = (props['forecast'] as List)
        .map((e) => DayEntry.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return DailyForecast(
      pointId: (props['point_id'] as num).toInt(),
      referenceTime: DateTime.parse(json['reference_time'] as String),
      days: list,
    );
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/models/daily_forecast_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/models/daily_forecast.dart test/models/daily_forecast_test.dart
git commit -m "feat: DailyForecast/DayEntry model + fixture parse"
```

---

## Task 4: FlexiForecast model

**Files:**
- Create: `lib/models/flexi_forecast.dart`
- Test: `test/models/flexi_forecast_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/models/flexi_forecast_test.dart`:
```dart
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
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/models/flexi_forecast_test.dart`
Expected: FAIL — `FlexiForecast` not defined.

- [ ] **Step 3: Implement the model**

Create `lib/models/flexi_forecast.dart`:
```dart
/// `forecasts/flexi/{id}` — parallel time-series for charts.
class FlexiForecast {
  final List<DateTime> timestamps;

  /// Parameter name (e.g. t2m, rr, sy, ff, fx, dd) -> values aligned to
  /// [timestamps]. Missing parameters yield a list of nulls of matching length.
  final Map<String, List<double?>> series;

  const FlexiForecast({required this.timestamps, required this.series});

  List<double?> _get(String key) =>
      series[key] ?? List<double?>.filled(timestamps.length, null);

  List<double?> get t2m => _get('t2m'); // temperature, °C
  List<double?> get rr => _get('rr');   // precipitation, mm
  List<double?> get sy => _get('sy');   // weather symbol code

  factory FlexiForecast.fromJson(Map<String, dynamic> json) {
    final timestamps = (json['timestamps'] as List)
        .map((e) => DateTime.parse(e as String))
        .toList();
    final feature = (json['features'] as List).first as Map<String, dynamic>;
    final props = feature['properties'] as Map<String, dynamic>;
    final params = (props['parameters'] as Map).cast<String, dynamic>();

    final series = <String, List<double?>>{};
    params.forEach((key, value) {
      final data = (value as Map)['data'] as List;
      series[key] =
          data.map((e) => e == null ? null : (e as num).toDouble()).toList();
    });

    return FlexiForecast(timestamps: timestamps, series: series);
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/models/flexi_forecast_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/models/flexi_forecast.dart test/models/flexi_forecast_test.dart
git commit -m "feat: FlexiForecast time-series model"
```

---

## Task 5: GeosphereApi HTTP client

**Files:**
- Create: `lib/data/geosphere_api.dart`
- Test: `test/data/geosphere_api_test.dart`

- [ ] **Step 1: Write the failing test (using http MockClient)**

Create `test/data/geosphere_api_test.dart`:
```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_austria/data/geosphere_api.dart';

void main() {
  String fixture(String name) =>
      File('test/fixtures/$name.json').readAsStringSync();

  test('fetchPoints hits the right URL and parses the list', () async {
    Uri? seen;
    final client = MockClient((req) async {
      seen = req.url;
      return http.Response(fixture('points'), 200,
          headers: {'content-type': 'application/json'});
    });
    final api = GeosphereApi(client: client, baseUrl: 'https://x/data');

    final points = await api.fetchPoints();

    expect(seen.toString(), 'https://x/data/forecasts/points');
    expect(points, isNotEmpty);
    expect(points.any((p) => p.id == 2193), isTrue);
  });

  test('fetchDaily targets daily/{id}', () async {
    Uri? seen;
    final client = MockClient((req) async {
      seen = req.url;
      return http.Response(fixture('daily_2193'), 200);
    });
    final api = GeosphereApi(client: client, baseUrl: 'https://x/data');

    final daily = await api.fetchDaily(2193);

    expect(seen.toString(), 'https://x/data/forecasts/daily/2193');
    expect(daily.pointId, 2193);
  });

  test('fetchFlexi targets flexi/{id}', () async {
    final client = MockClient((req) async {
      expect(req.url.toString(), 'https://x/data/forecasts/flexi/2193');
      return http.Response(fixture('flexi_2193'), 200);
    });
    final api = GeosphereApi(client: client, baseUrl: 'https://x/data');

    final flexi = await api.fetchFlexi(2193);
    expect(flexi.timestamps, isNotEmpty);
  });

  test('non-200 throws GeosphereApiException', () async {
    final client = MockClient((req) async => http.Response('nope', 500));
    final api = GeosphereApi(client: client, baseUrl: 'https://x/data');

    expect(api.fetchDaily(1), throwsA(isA<GeosphereApiException>()));
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/data/geosphere_api_test.dart`
Expected: FAIL — `GeosphereApi` not defined.

- [ ] **Step 3: Implement the client**

Create `lib/data/geosphere_api.dart`:
```dart
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/daily_forecast.dart';
import '../models/flexi_forecast.dart';
import '../models/forecast_point.dart';

class GeosphereApiException implements Exception {
  final String message;
  GeosphereApiException(this.message);
  @override
  String toString() => 'GeosphereApiException: $message';
}

/// Thin client over the GeoSphere frontend forecast API.
class GeosphereApi {
  final http.Client client;
  final String baseUrl;

  GeosphereApi({required this.client, required this.baseUrl});

  Future<dynamic> _getJson(String path) async {
    final uri = Uri.parse('$baseUrl/$path');
    final http.Response res;
    try {
      res = await client.get(uri);
    } catch (e) {
      throw GeosphereApiException('Network error: $e');
    }
    if (res.statusCode != 200) {
      throw GeosphereApiException('HTTP ${res.statusCode} for $uri');
    }
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Future<List<ForecastPoint>> fetchPoints() async {
    final data = await _getJson('forecasts/points') as List;
    return data
        .map((e) => ForecastPoint.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DailyForecast> fetchDaily(int pointId) async {
    final data = await _getJson('forecasts/daily/$pointId');
    return DailyForecast.fromJson(data as Map<String, dynamic>);
  }

  Future<FlexiForecast> fetchFlexi(int pointId) async {
    final data = await _getJson('forecasts/flexi/$pointId');
    return FlexiForecast.fromJson(data as Map<String, dynamic>);
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/data/geosphere_api_test.dart`
Expected: PASS (4 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/data/geosphere_api.dart test/data/geosphere_api_test.dart
git commit -m "feat: GeosphereApi http client"
```

---

## Task 6: FavouritesStore (shared_preferences)

**Files:**
- Create: `lib/data/favourites_store.dart`
- Test: `test/data/favourites_store_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/data/favourites_store_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_austria/constants.dart';
import 'package:weather_austria/data/favourites_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults to Vienna when nothing stored', () async {
    final store = FavouritesStore();
    expect(await store.loadFavourites(), [kViennaPointId]);
    expect(await store.loadSelected(), kViennaPointId);
  });

  test('round-trips favourites', () async {
    final store = FavouritesStore();
    await store.saveFavourites([2193, 101, 5925]);
    expect(await store.loadFavourites(), [2193, 101, 5925]);
  });

  test('round-trips selected location', () async {
    final store = FavouritesStore();
    await store.saveSelected(101);
    expect(await store.loadSelected(), 101);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/data/favourites_store_test.dart`
Expected: FAIL — `FavouritesStore` not defined.

- [ ] **Step 3: Implement the store**

Create `lib/data/favourites_store.dart`:
```dart
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';

/// Persists the user's favourite point ids and the currently selected point.
class FavouritesStore {
  static const _kFavourites = 'favourite_point_ids';
  static const _kSelected = 'selected_point_id';

  Future<List<int>> loadFavourites() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kFavourites);
    if (raw == null || raw.isEmpty) return [kViennaPointId];
    return raw.map(int.parse).toList();
  }

  Future<void> saveFavourites(List<int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kFavourites, ids.map((e) => '$e').toList());
  }

  Future<int> loadSelected() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kSelected) ?? kViennaPointId;
  }

  Future<void> saveSelected(int id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kSelected, id);
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/data/favourites_store_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/data/favourites_store.dart test/data/favourites_store_test.dart
git commit -m "feat: FavouritesStore persistence"
```

---

## Task 7: ForecastRepository (points caching)

**Files:**
- Create: `lib/data/forecast_repository.dart`
- Test: `test/data/forecast_repository_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/data/forecast_repository_test.dart`:
```dart
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_austria/data/geosphere_api.dart';
import 'package:weather_austria/data/forecast_repository.dart';

void main() {
  test('points() caches: catalog fetched once across calls', () async {
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      return http.Response(
          File('test/fixtures/points.json').readAsStringSync(), 200);
    });
    final repo = ForecastRepository(
        GeosphereApi(client: client, baseUrl: 'https://x/data'));

    final a = await repo.points();
    final b = await repo.points();

    expect(calls, 1);
    expect(identical(a, b), isTrue);
    expect(a.any((p) => p.id == 2193), isTrue);
  });

  test('lookup finds a point by id', () async {
    final client = MockClient((req) async => http.Response(
        File('test/fixtures/points.json').readAsStringSync(), 200));
    final repo = ForecastRepository(
        GeosphereApi(client: client, baseUrl: 'https://x/data'));
    await repo.points();

    expect(repo.lookup(2193)?.name, isNotNull);
    expect(repo.lookup(-1), isNull);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/data/forecast_repository_test.dart`
Expected: FAIL — `ForecastRepository` not defined.

- [ ] **Step 3: Implement the repository**

Create `lib/data/forecast_repository.dart`:
```dart
import '../models/daily_forecast.dart';
import '../models/flexi_forecast.dart';
import '../models/forecast_point.dart';
import 'geosphere_api.dart';

/// High-level access to forecasts; caches the (large) points catalog.
class ForecastRepository {
  final GeosphereApi api;
  ForecastRepository(this.api);

  List<ForecastPoint>? _pointsCache;
  Map<int, ForecastPoint> _byId = const {};

  Future<List<ForecastPoint>> points() async {
    final cached = _pointsCache;
    if (cached != null) return cached;
    final fetched = await api.fetchPoints();
    _pointsCache = fetched;
    _byId = {for (final p in fetched) p.id: p};
    return fetched;
  }

  /// Returns null if [points] has not been loaded or id is unknown.
  ForecastPoint? lookup(int id) => _byId[id];

  Future<DailyForecast> fetchDaily(int pointId) => api.fetchDaily(pointId);
  Future<FlexiForecast> fetchFlexi(int pointId) => api.fetchFlexi(pointId);
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/data/forecast_repository_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/data/forecast_repository.dart test/data/forecast_repository_test.dart
git commit -m "feat: ForecastRepository with points cache"
```

---

## Task 8: Riverpod providers

**Files:**
- Create: `lib/providers/providers.dart`
- Test: `test/data/providers_test.dart`

- [ ] **Step 1: Write the failing test**

Create `test/data/providers_test.dart`:
```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_austria/constants.dart';
import 'package:weather_austria/providers/providers.dart';

void main() {
  test('selectedPointProvider defaults to Vienna', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(selectedPointProvider), kViennaPointId);
  });

  test('favouritesProvider starts with Vienna and can add/remove', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(favouritesProvider.notifier);

    expect(container.read(favouritesProvider), [kViennaPointId]);
    notifier.toggle(101);
    expect(container.read(favouritesProvider), contains(101));
    notifier.toggle(101);
    expect(container.read(favouritesProvider), isNot(contains(101)));
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/data/providers_test.dart`
Expected: FAIL — providers not defined.

- [ ] **Step 3: Implement the providers**

Create `lib/providers/providers.dart`:
```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../constants.dart';
import '../data/favourites_store.dart';
import '../data/forecast_repository.dart';
import '../data/geosphere_api.dart';
import '../models/daily_forecast.dart';
import '../models/flexi_forecast.dart';
import '../models/forecast_point.dart';

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final apiProvider = Provider<GeosphereApi>((ref) => GeosphereApi(
      client: ref.watch(httpClientProvider),
      baseUrl: kBaseUrl,
    ));

final repositoryProvider = Provider<ForecastRepository>(
    (ref) => ForecastRepository(ref.watch(apiProvider)));

final favouritesStoreProvider =
    Provider<FavouritesStore>((ref) => FavouritesStore());

/// All selectable locations (loaded once, cached in the repository).
final pointsProvider = FutureProvider<List<ForecastPoint>>(
    (ref) => ref.watch(repositoryProvider).points());

/// Daily overview for one point.
final dailyProvider = FutureProvider.family<DailyForecast, int>(
    (ref, pointId) => ref.watch(repositoryProvider).fetchDaily(pointId));

/// Time-series for charts for one point.
final flexiProvider = FutureProvider.family<FlexiForecast, int>(
    (ref, pointId) => ref.watch(repositoryProvider).fetchFlexi(pointId));

/// Currently displayed location id (persisted).
class SelectedPointNotifier extends StateNotifier<int> {
  final FavouritesStore store;
  SelectedPointNotifier(this.store) : super(kViennaPointId) {
    store.loadSelected().then((v) => state = v);
  }
  void select(int id) {
    state = id;
    store.saveSelected(id);
  }
}

final selectedPointProvider =
    StateNotifierProvider<SelectedPointNotifier, int>(
        (ref) => SelectedPointNotifier(ref.watch(favouritesStoreProvider)));

/// Favourite location ids (persisted).
class FavouritesNotifier extends StateNotifier<List<int>> {
  final FavouritesStore store;
  FavouritesNotifier(this.store) : super([kViennaPointId]) {
    store.loadFavourites().then((v) => state = v);
  }
  void toggle(int id) {
    state = state.contains(id)
        ? (List.of(state)..remove(id))
        : [...state, id];
    store.saveFavourites(state);
  }
  bool contains(int id) => state.contains(id);
}

final favouritesProvider =
    StateNotifierProvider<FavouritesNotifier, List<int>>(
        (ref) => FavouritesNotifier(ref.watch(favouritesStoreProvider)));
```

Note: the test does not call `SharedPreferences.setMockInitialValues`, so the
async `loadFavourites/loadSelected` calls may fail silently in the background;
the synchronous initial state (`[kViennaPointId]` / `kViennaPointId`) is what the
test asserts. That is intentional and correct.

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/data/providers_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/providers/providers.dart test/data/providers_test.dart
git commit -m "feat: riverpod providers wiring"
```

---

## Task 9: Minimalist theme

**Files:**
- Create: `lib/theme.dart`

- [ ] **Step 1: Implement the theme (no test — pure config)**

Create `lib/theme.dart`:
```dart
import 'package:flutter/material.dart';

/// Clean, minimal Material 3 theme. Single teal seed, light + dark.
class AppTheme {
  static const _seed = Color(0xFF0B7A8C); // GeoSphere-ish teal

  static ThemeData light() => _base(Brightness.light);
  static ThemeData dark() => _base(Brightness.dark);

  static ThemeData _base(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        color: scheme.surfaceContainerHighest,
      ),
    );
  }
}
```

- [ ] **Step 2: Verify it compiles**

Run: `flutter analyze lib/theme.dart`
Expected: "No issues found!"

- [ ] **Step 3: Commit**

```bash
git add lib/theme.dart
git commit -m "feat: minimalist app theme"
```

---

## Task 10: WeatherIcon + Attribution widgets

**Files:**
- Create: `lib/ui/widgets/weather_icon.dart`
- Create: `lib/ui/widgets/attribution.dart`

- [ ] **Step 1: Implement WeatherIcon (no test — thin wrapper)**

Create `lib/ui/widgets/weather_icon.dart`:
```dart
import 'package:flutter/material.dart';
import '../../models/weather_symbol.dart';

/// Icon for a GeoSphere symbol code. Wet codes tinted blue, dry amber.
class WeatherIcon extends StatelessWidget {
  final int code;
  final double size;
  const WeatherIcon(this.code, {super.key, this.size = 28});

  @override
  Widget build(BuildContext context) {
    final wet = WeatherSymbol.isWet(code);
    return Icon(
      WeatherSymbol.icon(code),
      size: size,
      color: wet ? Colors.blue.shade400 : Colors.amber.shade600,
      semanticLabel: WeatherSymbol.labelDe(code),
    );
  }
}
```

- [ ] **Step 2: Implement Attribution (the required GeoSphere credit)**

Create `lib/ui/widgets/attribution.dart`:
```dart
import 'package:flutter/material.dart';

/// Mandatory data-source credit for GeoSphere Austria.
class Attribution extends StatelessWidget {
  const Attribution({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Text(
          'Wetterdaten: GeoSphere Austria (geosphere.at)',
          style: style,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
```

- [ ] **Step 3: Verify compile**

Run: `flutter analyze lib/ui/widgets/`
Expected: "No issues found!"

- [ ] **Step 4: Commit**

```bash
git add lib/ui/widgets/weather_icon.dart lib/ui/widgets/attribution.dart
git commit -m "feat: WeatherIcon + GeoSphere attribution widgets"
```

---

## Task 11: DayCard widget

**Files:**
- Create: `lib/ui/widgets/day_card.dart`

- [ ] **Step 1: Implement DayCard (no test — verified via DailyOverview widget test in Task 12)**

Create `lib/ui/widgets/day_card.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/daily_forecast.dart';
import '../../models/weather_symbol.dart';
import 'weather_icon.dart';

/// One row of the daily overview: weekday, icon, label, rain, high/low.
class DayCard extends StatelessWidget {
  final DayEntry day;
  const DayCard(this.day, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weekday = DateFormat('EEEE', 'de').format(day.date);
    final dayMonth = DateFormat('d.M.').format(day.date);

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(weekday,
                      style: theme.textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis),
                  Text(dayMonth, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            WeatherIcon(day.symbol),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                WeatherSymbol.labelDe(day.symbol),
                style: theme.textTheme.bodyMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (day.rr > 0) ...[
              Icon(Icons.water_drop,
                  size: 14, color: Colors.blue.shade300),
              const SizedBox(width: 2),
              Text('${day.rr.toStringAsFixed(1)}mm',
                  style: theme.textTheme.bodySmall),
              const SizedBox(width: 10),
            ],
            Text(
              '${day.high.round()}°',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              ' / ${day.low.round()}°',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 2: Verify compile**

Run: `flutter analyze lib/ui/widgets/day_card.dart`
Expected: "No issues found!"

- [ ] **Step 3: Commit**

```bash
git add lib/ui/widgets/day_card.dart
git commit -m "feat: DayCard row widget"
```

---

## Task 12: DailyOverview tab

**Files:**
- Create: `lib/ui/daily_overview.dart`
- Test: `test/ui/daily_overview_test.dart`

- [ ] **Step 1: Write the failing widget test**

Create `test/ui/daily_overview_test.dart`:
```dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:weather_austria/models/daily_forecast.dart';
import 'package:weather_austria/providers/providers.dart';
import 'package:weather_austria/ui/daily_overview.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  testWidgets('renders a card per forecast day', (tester) async {
    final daily = DailyForecast.fromJson(jsonDecode(
        File('test/fixtures/daily_2193.json').readAsStringSync())
        as Map<String, dynamic>);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        dailyProvider(2193).overrideWith((ref) async => daily),
      ],
      child: const MaterialApp(home: Scaffold(body: DailyOverview(2193))),
    ));
    await tester.pumpAndSettle();

    // One Card per day in the fixture.
    expect(find.byType(Card), findsNWidgets(daily.days.length));
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/ui/daily_overview_test.dart`
Expected: FAIL — `DailyOverview` not defined.

- [ ] **Step 3: Implement the widget**

Create `lib/ui/daily_overview.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import 'widgets/attribution.dart';
import 'widgets/day_card.dart';

/// Scrollable list of daily forecast cards for [pointId].
class DailyOverview extends ConsumerWidget {
  final int pointId;
  const DailyOverview(this.pointId, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dailyProvider(pointId));
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _Error(
        message: 'Vorhersage konnte nicht geladen werden.',
        onRetry: () => ref.invalidate(dailyProvider(pointId)),
      ),
      data: (daily) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(dailyProvider(pointId)),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            for (final day in daily.days) DayCard(day),
            const Attribution(),
          ],
        ),
      ),
    );
  }
}

class _Error extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _Error({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 8),
          FilledButton.tonal(
              onPressed: onRetry, child: const Text('Erneut versuchen')),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/ui/daily_overview_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/ui/daily_overview.dart test/ui/daily_overview_test.dart
git commit -m "feat: DailyOverview tab"
```

---

## Task 13: ForecastGraphs tab (temperature + rain)

**Files:**
- Create: `lib/ui/forecast_graphs.dart`
- Delete: `test/widget_test.dart` (default scaffold test, now obsolete)

- [ ] **Step 1: Delete the obsolete default test**

Run:
```bash
cd /home/luki/code/home/github/weather-austria
rm -f test/widget_test.dart
```

- [ ] **Step 2: Implement the graphs widget**

This widget shows a temperature line chart and a rain bar chart from the
flexi series. fl_chart needs `FlSpot(x, y)`; we use the timestamp index as x
and label a tick roughly once per day. Null gaps are skipped for the line and
treated as 0 for bars.

Create `lib/ui/forecast_graphs.dart`:
```dart
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/flexi_forecast.dart';
import '../providers/providers.dart';
import 'widgets/attribution.dart';

/// Temperature (line) + rain (bars) charts for the coming days.
class ForecastGraphs extends ConsumerWidget {
  final int pointId;
  const ForecastGraphs(this.pointId, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(flexiProvider(pointId));
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Grafik konnte nicht geladen werden.'),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () => ref.invalidate(flexiProvider(pointId)),
              child: const Text('Erneut versuchen'),
            ),
          ],
        ),
      ),
      data: (flexi) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Temperatur (°C)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(height: 200, child: _TempChart(flexi)),
          const SizedBox(height: 32),
          Text('Niederschlag (mm)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(height: 160, child: _RainChart(flexi)),
          const Attribution(),
        ],
      ),
    );
  }
}

/// Builds bottom-axis labels: show the weekday once per calendar day.
SideTitles _dayAxisTitles(List<DateTime> ts) {
  return SideTitles(
    showTitles: true,
    reservedSize: 28,
    interval: 1,
    getTitlesWidget: (value, meta) {
      final i = value.round();
      if (i < 0 || i >= ts.length) return const SizedBox.shrink();
      final local = ts[i].toLocal();
      // Label at the first index of each day (≈ midnight or first sample).
      final isFirstOfDay = i == 0 || ts[i - 1].toLocal().day != local.day;
      if (!isFirstOfDay) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(DateFormat('E', 'de').format(local),
            style: const TextStyle(fontSize: 11)),
      );
    },
  );
}

class _TempChart extends StatelessWidget {
  final FlexiForecast flexi;
  const _TempChart(this.flexi);

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final spots = <FlSpot>[];
    for (var i = 0; i < flexi.t2m.length; i++) {
      final v = flexi.t2m[i];
      if (v != null) spots.add(FlSpot(i.toDouble(), v));
    }
    return LineChart(LineChartData(
      gridData: const FlGridData(show: true, drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 34)),
        bottomTitles: AxisTitles(sideTitles: _dayAxisTitles(flexi.timestamps)),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          color: color,
          barWidth: 2,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
              show: true, color: color.withValues(alpha: 0.12)),
        ),
      ],
    ));
  }
}

class _RainChart extends StatelessWidget {
  final FlexiForecast flexi;
  const _RainChart(this.flexi);

  @override
  Widget build(BuildContext context) {
    final groups = <BarChartGroupData>[];
    for (var i = 0; i < flexi.rr.length; i++) {
      final v = flexi.rr[i] ?? 0;
      groups.add(BarChartGroupData(x: i, barRods: [
        BarChartRodData(
            toY: v, color: Colors.blue.shade400, width: 3, borderRadius: BorderRadius.zero),
      ]));
    }
    return BarChart(BarChartData(
      gridData: const FlGridData(show: true, drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 34)),
        bottomTitles: AxisTitles(sideTitles: _dayAxisTitles(flexi.timestamps)),
      ),
      barGroups: groups,
    ));
  }
}
```

- [ ] **Step 3: Verify compile + full test suite still green**

Run:
```bash
flutter analyze
flutter test
```
Expected: analyze clean; all tests pass.

Note: if `withValues(alpha:)` is unavailable on the resolved Flutter version,
replace with `color.withOpacity(0.12)`.

- [ ] **Step 4: Commit**

```bash
git add lib/ui/forecast_graphs.dart
git rm --cached test/widget_test.dart 2>/dev/null || true
git commit -m "feat: ForecastGraphs temp + rain charts"
```

---

## Task 14: LocationPicker (search + favourites)

**Files:**
- Create: `lib/ui/location_picker.dart`
- Test: `test/ui/location_picker_test.dart`

- [ ] **Step 1: Write the failing widget test**

Create `test/ui/location_picker_test.dart`:
```dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_austria/models/forecast_point.dart';
import 'package:weather_austria/providers/providers.dart';
import 'package:weather_austria/ui/location_picker.dart';

void main() {
  testWidgets('filters the catalog by the search text', (tester) async {
    final points = (jsonDecode(
            File('test/fixtures/points.json').readAsStringSync()) as List)
        .map((e) => ForecastPoint.fromJson(e as Map<String, dynamic>))
        .toList();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        pointsProvider.overrideWith((ref) async => points),
      ],
      child: const MaterialApp(home: Scaffold(body: LocationPicker())),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Wien');
    await tester.pumpAndSettle();

    expect(find.textContaining('Wien'), findsWidgets);
    // A clearly unrelated name should not be present after filtering.
    expect(find.text('Innsbruck'), findsNothing);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/ui/location_picker_test.dart`
Expected: FAIL — `LocationPicker` not defined.

- [ ] **Step 3: Implement the widget**

Create `lib/ui/location_picker.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/forecast_point.dart';
import '../providers/providers.dart';

/// Bottom-sheet content: search the catalog, star favourites, pick a location.
class LocationPicker extends ConsumerStatefulWidget {
  const LocationPicker({super.key});

  @override
  ConsumerState<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends ConsumerState<LocationPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final pointsAsync = ref.watch(pointsProvider);
    final favourites = ref.watch(favouritesProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: false,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Ort suchen…',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: pointsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) =>
                    const Center(child: Text('Ortsliste nicht verfügbar.')),
                data: (points) {
                  final results = _query.isEmpty
                      ? _favouritePoints(points, favourites)
                      : points
                          .where((p) => p.name
                              .toLowerCase()
                              .contains(_query.toLowerCase()))
                          .take(50)
                          .toList();
                  return ListView.builder(
                    itemCount: results.length,
                    itemBuilder: (_, i) =>
                        _row(context, ref, results[i], favourites),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<ForecastPoint> _favouritePoints(
      List<ForecastPoint> all, List<int> favIds) {
    final byId = {for (final p in all) p.id: p};
    return [for (final id in favIds) if (byId[id] != null) byId[id]!];
  }

  Widget _row(BuildContext context, WidgetRef ref, ForecastPoint p,
      List<int> favourites) {
    final isFav = favourites.contains(p.id);
    return ListTile(
      title: Text(p.name),
      subtitle: Text(p.bundesland),
      trailing: IconButton(
        icon: Icon(isFav ? Icons.star : Icons.star_border,
            color: isFav ? Colors.amber : null),
        tooltip: isFav ? 'Aus Favoriten entfernen' : 'Zu Favoriten',
        onPressed: () => ref.read(favouritesProvider.notifier).toggle(p.id),
      ),
      onTap: () {
        ref.read(selectedPointProvider.notifier).select(p.id);
        Navigator.of(context).maybePop();
      },
    );
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/ui/location_picker_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/ui/location_picker.dart test/ui/location_picker_test.dart
git commit -m "feat: LocationPicker search + favourites"
```

---

## Task 15: HomeScreen + main.dart wiring

**Files:**
- Create: `lib/ui/home_screen.dart`
- Modify (replace): `lib/main.dart`

- [ ] **Step 1: Implement HomeScreen**

Create `lib/ui/home_screen.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import 'daily_overview.dart';
import 'forecast_graphs.dart';
import 'location_picker.dart';
import 'widgets/attribution.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pointId = ref.watch(selectedPointProvider);
    final pointsAsync = ref.watch(pointsProvider);

    final name = pointsAsync.maybeWhen(
      data: (points) {
        for (final p in points) {
          if (p.id == pointId) return p.name;
        }
        return 'Wien';
      },
      orElse: () => '…',
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: InkWell(
            onTap: () => _openPicker(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                    child: Text(name, overflow: TextOverflow.ellipsis)),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.place_outlined),
              tooltip: 'Ort wählen',
              onPressed: () => _openPicker(context),
            ),
            IconButton(
              icon: const Icon(Icons.info_outline),
              tooltip: 'Über',
              onPressed: () => _openAbout(context),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Übersicht'),
              Tab(text: 'Grafik'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            DailyOverview(pointId),
            ForecastGraphs(pointId),
          ],
        ),
      ),
    );
  }

  void _openPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.85,
        child: const LocationPicker(),
      ),
    );
  }

  void _openAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'Weather Austria',
      applicationVersion: '1.0.0',
      children: const [Attribution()],
    );
  }
}
```

- [ ] **Step 2: Replace main.dart**

Overwrite `lib/main.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'theme.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de');
  runApp(const ProviderScope(child: WeatherAustriaApp()));
}

class WeatherAustriaApp extends StatelessWidget {
  const WeatherAustriaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Weather Austria',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}
```

- [ ] **Step 3: Analyze and run the full suite**

Run:
```bash
flutter analyze
flutter test
```
Expected: analyze clean; every test passes.

- [ ] **Step 4: Commit**

```bash
git add lib/ui/home_screen.dart lib/main.dart
git commit -m "feat: HomeScreen with location app bar + tabs"
```

---

## Task 16: Android setup, manual run, APK build, polish

**Files:**
- Modify: `android/app/src/main/AndroidManifest.xml` (INTERNET permission, app label)
- Modify: `pubspec.yaml` (app name already set by `flutter create`)

- [ ] **Step 1: Install the Android SDK (one-time prerequisite)**

`flutter doctor` currently reports the Android toolchain missing. Install it
(the user must accept the SDK licenses interactively — suggest running these in
the session with the `!` prefix if a prompt blocks the agent):
```bash
# Option A: via Android command-line tools (no full Android Studio)
#   1. download cmdline-tools, set ANDROID_HOME, then:
sdkmanager "platform-tools" "platforms;android-35" "build-tools;35.0.0"
flutter config --android-sdk "$ANDROID_HOME"
yes | flutter doctor --android-licenses
flutter doctor
```
Expected: `[✓] Android toolchain` in `flutter doctor`.

- [ ] **Step 2: Ensure INTERNET permission + app label**

Confirm `android/app/src/main/AndroidManifest.xml` has, inside `<manifest>` (above `<application>`):
```xml
<uses-permission android:name="android.permission.INTERNET"/>
```
And set the visible app name on the `<application>` tag:
```xml
android:label="Weather Austria"
```

- [ ] **Step 3: Run on a device/emulator and sanity-check behaviour**

Run:
```bash
cd /home/luki/code/home/github/weather-austria
flutter devices
flutter run            # pick the connected Android device/emulator
```
Manually verify (this is the real acceptance check):
- App opens on the **Übersicht** tab showing Vienna's daily cards (weekday, icon, label, high/low, rain where >0).
- **Grafik** tab shows a temperature line and a rain bar chart.
- Tapping the title (or place icon) opens the picker; typing "Graz" filters; tapping selects it and both tabs update; the star toggles favourites.
- The GeoSphere attribution is visible (bottom of each tab and in the About dialog).

- [ ] **Step 4: Build the release APK**

Run:
```bash
cd /home/luki/code/home/github/weather-austria
flutter build apk --release
ls -la build/app/outputs/flutter-apk/app-release.apk
```
Expected: APK produced. Install with `flutter install` or copy to the phone.

- [ ] **Step 5: Final analyze + test gate**

Run:
```bash
flutter analyze
flutter test
```
Expected: clean analyze; all tests green.

- [ ] **Step 6: Commit**

```bash
git add android/ pubspec.yaml
git commit -m "chore: android internet permission, app label; release build"
```

---

## Self-Review

**Spec coverage:**
- Daily forecast overview → Tasks 11–12 (DayCard, DailyOverview). ✓
- Detailed temperature + rain graph for coming days → Task 13 (ForecastGraphs). ✓
- Location selection → Task 14 (LocationPicker, full `forecasts/points` catalog search). ✓
- Personal default locations list → Tasks 6, 8, 14 (FavouritesStore + favouritesProvider + star UI), seeded with **Vienna** per the decision. ✓
- Runs on Android → Task 0 (`--platforms=android`), Task 16 (SDK, manifest, APK). ✓
- Visually appealing, minimalist → Task 9 (theme), card-based minimal UI. ✓
- GeoSphere credit → Task 10 + shown in Tasks 12, 13, 15 (Attribution widget + About dialog). ✓

**Placeholder scan:** No TBD/TODO; every code step shows complete code; the one deliberately-invalid icon line in Task 1 Step 3 is immediately corrected in the same step with explicit replacement code.

**Type consistency:** `WeatherSymbol.{labelDe,labelEn,isWet,icon}`, `ForecastPoint.{id,name,bundesland,...}`, `DailyForecast.{pointId,referenceTime,days}` / `DayEntry.{date,high,low,rr,symbol,warning}`, `FlexiForecast.{timestamps,series,t2m,rr,sy}`, `GeosphereApi.{fetchPoints,fetchDaily,fetchFlexi}`, `FavouritesStore.{loadFavourites,saveFavourites,loadSelected,saveSelected}`, `ForecastRepository.{points,lookup,fetchDaily,fetchFlexi}`, providers `{httpClientProvider,apiProvider,repositoryProvider,favouritesStoreProvider,pointsProvider,dailyProvider,flexiProvider,selectedPointProvider,favouritesProvider}` — names are used identically across all tasks.

**Known version-sensitive spots (flagged inline):** `Color.withValues(alpha:)` vs `withOpacity` (Task 13), `CardThemeData` vs `CardTheme` (Task 9) — adjust to whatever the resolved Flutter 3.41 API expects if analyze complains.
