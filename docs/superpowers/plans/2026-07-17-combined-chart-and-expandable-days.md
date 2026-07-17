# Combined Forecast Chart + Expandable Day Overview Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Merge the Tab-2 temperature and rain charts into one dual-axis chart with a wind strip, and make Tab-1 day cards expand to reveal that same chart scoped to a single day.

**Architecture:** A new stateless `CombinedForecastChart` widget renders a `Stack` of two fl_chart layers (back `BarChart` = rain on the right mm scale, front transparent `LineChart` = temperature on the left °C scale) with matched plot insets and two-color horizontal gridlines, plus a synced wind-arrow strip on top. Tab 2 feeds it the full flexi series (scrollable); Tab-1 `DayCard` becomes stateful/expandable and feeds it a per-day slice (fixed width, not scrollable). Flexi data is loaded once at `DailyOverview` and sliced per card.

**Tech Stack:** Flutter, Dart, `fl_chart`, `flutter_riverpod`, `intl`.

## Global Constraints

- German UI copy (existing convention: "Übersicht", "Grafik", "Keine Daten").
- Wind source unit is **m/s**; display **km/h** via `km/h = round(m/s * 3.6)`.
- Reuse existing chart constants/helpers in `lib/ui/forecast_graphs.dart`
  (`_pxPerStep = 26.0`, `_axisWidth = 44.0`, `_bottomAxisHeight = 26.0`,
  `_plotWidth`, `_tooltipColors`, `_hourTitles`) — do not duplicate them.
- Grid colors: temperature horizontal lines warm/neutral tone, rain horizontal
  lines blue; each keyed to its axis side.
- Tests run with `flutter test`; date formatting needs
  `initializeDateFormatting('de')` in `setUpAll` (existing pattern).
- Commit after each task.

---

### Task 1: FlexiForecast wind getters

**Files:**
- Modify: `lib/models/flexi_forecast.dart`
- Test: `test/models/flexi_forecast_test.dart`

**Interfaces:**
- Produces: `FlexiForecast.ff` → `List<double?>` (wind speed, m/s);
  `FlexiForecast.dd` → `List<double?>` (wind direction, degrees). Both fall back
  to a list of nulls when the parameter is absent (via existing `_get`).

- [ ] **Step 1: Write the failing test**

Add to `test/models/flexi_forecast_test.dart` inside `void main()`:

```dart
  test('exposes wind speed (ff) and direction (dd) series', () {
    final flexi = FlexiForecast.fromJson(jsonDecode(
            File('test/fixtures/flexi_2193.json').readAsStringSync())
        as Map<String, dynamic>);
    expect(flexi.ff.length, flexi.timestamps.length);
    expect(flexi.dd.length, flexi.timestamps.length);
    expect(flexi.ff.any((v) => v != null), isTrue);
    expect(flexi.dd.any((v) => v != null), isTrue);
  });
```

If `dart:convert`/`dart:io` imports are not already at the top of the file, add:

```dart
import 'dart:convert';
import 'dart:io';
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/models/flexi_forecast_test.dart`
Expected: FAIL — `The getter 'ff' isn't defined for the type 'FlexiForecast'`.

- [ ] **Step 3: Add the getters**

In `lib/models/flexi_forecast.dart`, directly after the `sy` getter:

```dart
  List<double?> get ff => _get('ff'); // wind speed, m/s
  List<double?> get dd => _get('dd'); // wind direction, degrees
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/models/flexi_forecast_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/models/flexi_forecast.dart test/models/flexi_forecast_test.dart
git commit -m "feat: expose wind ff/dd series on FlexiForecast"
```

---

### Task 2: chart_axis wind + day-window helpers

**Files:**
- Modify: `lib/ui/chart_axis.dart`
- Test: `test/ui/chart_axis_test.dart`

**Interfaces:**
- Produces:
  - `ChartAxis.windKmh(double? ms)` → `int?` — km/h rounded, null passthrough.
  - `ChartAxis.dayWindowIndices(List<DateTime> ts, DateTime dayStart)`
    → `List<int>` — ascending indices whose LOCAL time is in
    `[dayStart, dayStart + 1 day)`, plus the first index at/after the next
    local midnight (closing `00:00`) when present. `dayStart` must be a local
    midnight.

- [ ] **Step 1: Write the failing tests**

Add to `test/ui/chart_axis_test.dart` inside `void main()`:

```dart
  test('windKmh converts m/s to km/h, rounded, null-safe', () {
    expect(ChartAxis.windKmh(0), 0);
    expect(ChartAxis.windKmh(10), 36);
    expect(ChartAxis.windKmh(4), 14); // 14.4 -> 14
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
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/ui/chart_axis_test.dart`
Expected: FAIL — `The method 'windKmh' isn't defined` / `'dayWindowIndices' isn't defined`.

- [ ] **Step 3: Add the helpers**

In `lib/ui/chart_axis.dart`, before the closing `}` of `class ChartAxis`:

```dart
  /// Wind speed in km/h from m/s, rounded. Null in -> null out.
  static int? windKmh(double? ms) => ms == null ? null : (ms * 3.6).round();

  /// Ascending indices of [ts] whose LOCAL time is in
  /// `[dayStart, dayStart + 1 day)`, plus the first index at/after the next
  /// local midnight (the closing `00:00`) when present, so a plotted line
  /// reaches the day's right edge. [dayStart] must be a local midnight.
  static List<int> dayWindowIndices(List<DateTime> ts, DateTime dayStart) {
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
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/ui/chart_axis_test.dart`
Expected: PASS (all cases, existing tests still green).

- [ ] **Step 5: Commit**

```bash
git add lib/ui/chart_axis.dart test/ui/chart_axis_test.dart
git commit -m "feat: windKmh + dayWindowIndices chart-axis helpers"
```

---

### Task 3: CombinedForecastChart widget + Tab 2 wiring

**Files:**
- Modify: `lib/ui/forecast_graphs.dart` (add `CombinedForecastChart` and
  `_WindStrip`, generalize the sticky value-axis helper, rewrite the `data:`
  branch of `ForecastGraphs`, remove `_TempChartRow` and `_RainChartRow`)
- Test: `test/ui/forecast_graphs_test.dart` (rewrite the single test)

**Interfaces:**
- Consumes: `ChartAxis.windKmh`, `ChartAxis.shouldLabel`, `ChartAxis.tooltipTime`
  (Task 2 / existing); `FlexiForecast.ff`, `.dd`, `.t2m`, `.rr` (Task 1 / existing).
- Produces: `CombinedForecastChart({required List<DateTime> timestamps,
  required List<double?> t2m, required List<double?> rr, required List<double?> ff,
  required List<double?> dd, bool scrollable = true})` — a `StatelessWidget`.

- [ ] **Step 1: Rewrite the widget test (failing)**

Replace the entire body of `test/ui/forecast_graphs_test.dart` with:

```dart
import 'dart:convert';
import 'dart:io';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:weather_austria/models/flexi_forecast.dart';
import 'package:weather_austria/providers/providers.dart';
import 'package:weather_austria/ui/forecast_graphs.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  testWidgets('renders one scrollable combined chart from fixture',
      (tester) async {
    final flexi = FlexiForecast.fromJson(jsonDecode(
            File('test/fixtures/flexi_2193.json').readAsStringSync())
        as Map<String, dynamic>);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        flexiProvider(2193).overrideWith((ref) async => flexi),
      ],
      child: const MaterialApp(home: Scaffold(body: ForecastGraphs(2193))),
    ));
    await tester.pumpAndSettle();

    // Exactly one combined chart, one horizontal scroll region.
    expect(find.byType(CombinedForecastChart), findsOneWidget);
    final hScrolls = find.byWidgetPredicate((w) =>
        w is SingleChildScrollView && w.scrollDirection == Axis.horizontal);
    expect(hScrolls, findsOneWidget);

    // Both chart layers present (bars = rain, line = temp).
    expect(find.byType(BarChart), findsWidgets);
    expect(find.byType(LineChart), findsWidgets);

    expect(tester.takeException(), isNull);
  });

  testWidgets('non-scrollable variant has no horizontal scroll',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 260,
          child: CombinedForecastChart(
            scrollable: false,
            timestamps: [
              DateTime.utc(2026, 5, 30, 0),
              DateTime.utc(2026, 5, 30, 6),
              DateTime.utc(2026, 5, 30, 12),
            ],
            t2m: const [10, 15, 20],
            rr: const [0, 1, 0.5],
            ff: const [2, 5, 3],
            dd: const [90, 180, 270],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final hScrolls = find.byWidgetPredicate((w) =>
        w is SingleChildScrollView && w.scrollDirection == Axis.horizontal);
    expect(hScrolls, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/ui/forecast_graphs_test.dart`
Expected: FAIL — `CombinedForecastChart` is undefined.

- [ ] **Step 3: Generalize the sticky value-axis helper**

In `lib/ui/forecast_graphs.dart`, replace the whole `_leftAxis(...)` function
(the block starting at `Widget _leftAxis(double minY, double maxY, double interval,`
and ending at its closing `}`) with this side-aware version:

```dart
/// Sticky value-axis (numbers only) sharing [minY]/[maxY]/[interval] with the
/// scrolling plot so labels line up with the plot's gridlines. Renders the same
/// chart TYPE as the plot ([bars] = BarChart) so plot-area insets match. [right]
/// puts the labels on the right side (mm axis) instead of the left (°C axis).
Widget _valueAxis(double minY, double maxY, double interval,
    {bool bars = false, bool right = false}) {
  final labels = SideTitles(
    showTitles: true,
    interval: interval,
    reservedSize: _axisWidth - 6,
    getTitlesWidget: (v, meta) => Text(
      v.toInt().toString(),
      style: const TextStyle(fontSize: 10),
    ),
  );
  const hidden = SideTitles(showTitles: false);
  final titlesData = FlTitlesData(
    topTitles: const AxisTitles(sideTitles: hidden),
    leftTitles: AxisTitles(sideTitles: right ? hidden : labels),
    rightTitles: AxisTitles(sideTitles: right ? labels : hidden),
    // Reserve the same bottom strip as the plot so plot areas align vertically.
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: _bottomAxisHeight,
        getTitlesWidget: (v, meta) => const SizedBox.shrink(),
      ),
    ),
  );
  const gridData = FlGridData(show: false);
  final borderData = FlBorderData(show: false);

  if (bars) {
    return BarChart(BarChartData(
      minY: minY,
      maxY: maxY,
      barGroups: const [],
      gridData: gridData,
      borderData: borderData,
      titlesData: titlesData,
    ));
  }
  return LineChart(LineChartData(
    minY: minY,
    maxY: maxY,
    lineBarsData: const [],
    gridData: gridData,
    borderData: borderData,
    titlesData: titlesData,
  ));
}
```

- [ ] **Step 4: Add `CombinedForecastChart` and `_WindStrip`**

In `lib/ui/forecast_graphs.dart`, add these two classes (place them after the
`_valueAxis` helper). The `math` import already exists at the top of the file.

```dart
/// Wind-strip height reserved above the plot so the sticky axes can pad to match.
const double _windStripHeight = 26.0;

/// Combined temperature (line, left °C) + rain (bars, right mm) chart with a
/// wind-arrow strip on top. [scrollable] makes the plot horizontally scrollable
/// (Tab 2 "Grafik"); otherwise it fits the viewport width (Tab 1 per-day).
class CombinedForecastChart extends StatelessWidget {
  final List<DateTime> timestamps;
  final List<double?> t2m;
  final List<double?> rr;
  final List<double?> ff; // wind speed, m/s
  final List<double?> dd; // wind direction, degrees
  final bool scrollable;

  const CombinedForecastChart({
    super.key,
    required this.timestamps,
    required this.t2m,
    required this.rr,
    required this.ff,
    required this.dd,
    this.scrollable = true,
  });

  @override
  Widget build(BuildContext context) {
    final steps = timestamps.length;
    if (steps == 0) {
      return const Center(child: Text('Keine Stundendaten'));
    }

    final tValues = [for (final v in t2m) if (v != null) v];
    final (tMin, tMax) = ChartAxis.niceTempRange(tValues);
    const tInterval = 5.0;

    final rValues = [for (final v in rr) if (v != null) v];
    final rMax = ChartAxis.niceRainMax(rValues);
    final rInterval = ChartAxis.rainInterval(rMax);

    final scheme = Theme.of(context).colorScheme;
    final tempColor = scheme.primary;
    final warmGrid = scheme.tertiary.withValues(alpha: 0.40);
    final rainGrid = Colors.blue.withValues(alpha: 0.30);
    final vGrid = Theme.of(context).dividerColor.withValues(alpha: 0.15);

    Widget plot(double width) => SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _windStripHeight,
                child: _WindStrip(timestamps: timestamps, ff: ff, dd: dd),
              ),
              Expanded(
                child: Stack(
                  children: [
                    _rainLayer(rMax, rInterval, rainGrid),
                    _tempLayer(context, tMin, tMax, tInterval, steps, tempColor,
                        warmGrid, vGrid),
                  ],
                ),
              ),
            ],
          ),
        );

    // Sticky axes pad down by the wind-strip height so their labels align with
    // the plot area (which starts below the strip).
    Widget axis({required bool right}) => Padding(
          padding: const EdgeInsets.only(top: _windStripHeight),
          child: right
              ? _valueAxis(0, rMax, rInterval, bars: true, right: true)
              : _valueAxis(tMin, tMax, tInterval),
        );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: _axisWidth, child: axis(right: false)),
        Expanded(
          child: LayoutBuilder(
            builder: (ctx, cons) {
              if (!scrollable) return plot(cons.maxWidth);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: plot(_plotWidth(cons.maxWidth, steps)),
              );
            },
          ),
        ),
        SizedBox(width: _axisWidth, child: axis(right: true)),
      ],
    );
  }

  Widget _rainLayer(double maxY, double interval, Color grid) {
    final groups = <BarChartGroupData>[];
    for (var i = 0; i < rr.length; i++) {
      groups.add(BarChartGroupData(x: i, barRods: [
        BarChartRodData(
          toY: rr[i] ?? 0,
          color: Colors.blue.shade400,
          width: 6,
          borderRadius: BorderRadius.zero,
        ),
      ]));
    }
    return BarChart(BarChartData(
      minY: 0,
      maxY: maxY,
      alignment: BarChartAlignment.spaceBetween,
      barTouchData: BarTouchData(enabled: false),
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: interval,
        getDrawingHorizontalLine: (v) => FlLine(color: grid, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: _bottomAxisHeight,
            getTitlesWidget: (v, meta) => const SizedBox.shrink(),
          ),
        ),
      ),
      barGroups: groups,
    ));
  }

  Widget _tempLayer(BuildContext context, double minY, double maxY,
      double interval, int steps, Color color, Color hGrid, Color vGrid) {
    final spots = <FlSpot>[];
    for (var i = 0; i < t2m.length; i++) {
      final v = t2m[i];
      if (v != null) spots.add(FlSpot(i.toDouble(), v));
    }
    return LineChart(LineChartData(
      minX: 0,
      maxX: (steps - 1).toDouble(),
      minY: minY,
      maxY: maxY,
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          fitInsideVertically: true,
          fitInsideHorizontally: true,
          getTooltipColor: (_) => _tooltipColors(context).bg,
          getTooltipItems: (touched) => touched.map((s) {
            final i = s.x.toInt();
            final t = timestamps[i].toLocal();
            final rain = rr[i];
            final wind = ChartAxis.windKmh(ff[i]);
            final rainStr =
                (rain != null && rain > 0) ? '\n${rain.toStringAsFixed(1)} mm' : '';
            final windStr = wind != null ? '\n$wind km/h' : '';
            return LineTooltipItem(
              '${ChartAxis.tooltipTime(t)}\n${s.y.round()} °C$rainStr$windStr',
              TextStyle(
                  color: _tooltipColors(context).fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w500),
            );
          }).toList(),
        ),
      ),
      gridData: FlGridData(
        show: true,
        drawVerticalLine: true,
        horizontalInterval: interval,
        getDrawingHorizontalLine: (v) => FlLine(color: hGrid, strokeWidth: 1),
        getDrawingVerticalLine: (v) => FlLine(color: vGrid, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(sideTitles: _hourTitles(timestamps)),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          color: color,
          barWidth: 2,
          dotData: const FlDotData(show: false),
          belowBarData:
              BarAreaData(show: true, color: color.withValues(alpha: 0.12)),
        ),
      ],
    ));
  }
}

/// Row of per-step wind cells (direction arrow + km/h), one Expanded cell per
/// timestamp so it lines up with the rain bars. Renders a cell only at the same
/// cadence as the bottom axis labels ([ChartAxis.shouldLabel]) and only where
/// both speed and direction are present.
class _WindStrip extends StatelessWidget {
  final List<DateTime> timestamps;
  final List<double?> ff;
  final List<double?> dd;
  const _WindStrip(
      {required this.timestamps, required this.ff, required this.dd});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        for (var i = 0; i < timestamps.length; i++)
          Expanded(child: _cell(i, color)),
      ],
    );
  }

  Widget _cell(int i, Color color) {
    final cur = timestamps[i].toLocal();
    final prev = i > 0 ? timestamps[i - 1].toLocal() : null;
    final kmh = ChartAxis.windKmh(ff[i]);
    final dir = dd[i];
    if (kmh == null || dir == null || !ChartAxis.shouldLabel(cur, prev)) {
      return const SizedBox.shrink();
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Transform.rotate(
          angle: dir * math.pi / 180,
          child: Icon(Icons.navigation, size: 11, color: color),
        ),
        Text('$kmh',
            style: TextStyle(fontSize: 8, color: color, height: 1.0)),
      ],
    );
  }
}
```

- [ ] **Step 5: Rewrite the `ForecastGraphs` data branch and delete old rows**

In `lib/ui/forecast_graphs.dart`, replace the `data: (flexi) => ListView(...)`
argument of the `async.when(` call with:

```dart
      data: (flexi) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Temperatur (°C) · Niederschlag (mm) · Wind (km/h)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 240,
            child: CombinedForecastChart(
              timestamps: flexi.timestamps,
              t2m: flexi.t2m,
              rr: flexi.rr,
              ff: flexi.ff,
              dd: flexi.dd,
            ),
          ),
          const SizedBox(height: 8),
          Text('Tipp: seitwärts wischen für mehr Stunden.',
              style: Theme.of(context).textTheme.bodySmall),
          const Attribution(),
        ],
      ),
```

Then delete the now-unused classes `_TempChartRow` and `_RainChartRow` (the two
`class _TempChartRow extends StatelessWidget { ... }` and
`class _RainChartRow extends StatelessWidget { ... }` blocks at the bottom of the
file) entirely.

- [ ] **Step 6: Run analyzer and the widget test**

Run: `flutter analyze lib/ui/forecast_graphs.dart`
Expected: No issues (no "unused element" for `_TempChartRow`/`_RainChartRow`).

Run: `flutter test test/ui/forecast_graphs_test.dart`
Expected: PASS (both test cases).

- [ ] **Step 7: Commit**

```bash
git add lib/ui/forecast_graphs.dart test/ui/forecast_graphs_test.dart
git commit -m "feat: combined dual-axis temp+rain chart with wind strip (Tab 2)"
```

---

### Task 4: Expandable day cards with embedded per-day chart (Tab 1)

**Files:**
- Modify: `lib/ui/widgets/day_card.dart` (make stateful/expandable, embed chart)
- Modify: `lib/ui/daily_overview.dart` (watch flexi, pass it to each `DayCard`)
- Test: `test/ui/daily_overview_test.dart` (add flexi override; add expand test)

**Interfaces:**
- Consumes: `CombinedForecastChart` (Task 3), `ChartAxis.dayWindowIndices`
  (Task 2), `FlexiForecast` fields (Task 1).
- Produces: `DayCard(DayEntry day, {FlexiForecast? flexi})` — tapping toggles an
  expanded region containing a fixed-width `CombinedForecastChart` scoped to the
  card's local day.

- [ ] **Step 1: Write the failing widget test**

Replace the entire body of `test/ui/daily_overview_test.dart` with:

```dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:weather_austria/models/daily_forecast.dart';
import 'package:weather_austria/models/flexi_forecast.dart';
import 'package:weather_austria/providers/providers.dart';
import 'package:weather_austria/ui/daily_overview.dart';
import 'package:weather_austria/ui/forecast_graphs.dart';
import 'package:weather_austria/ui/widgets/day_card.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  DailyForecast loadDaily() => DailyForecast.fromJson(jsonDecode(
          File('test/fixtures/daily_2193.json').readAsStringSync())
      as Map<String, dynamic>);
  FlexiForecast loadFlexi() => FlexiForecast.fromJson(jsonDecode(
          File('test/fixtures/flexi_2193.json').readAsStringSync())
      as Map<String, dynamic>);

  testWidgets('renders a card per forecast day', (tester) async {
    final daily = loadDaily();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        dailyProvider(2193).overrideWith((ref) async => daily),
        flexiProvider(2193).overrideWith((ref) async => loadFlexi()),
      ],
      child: const MaterialApp(home: Scaffold(body: DailyOverview(2193))),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(DayCard), findsNWidgets(daily.days.length));
    // Collapsed by default: no chart shown.
    expect(find.byType(CombinedForecastChart), findsNothing);
  });

  testWidgets('tapping a day expands to reveal its chart', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        dailyProvider(2193).overrideWith((ref) async => loadDaily()),
        flexiProvider(2193).overrideWith((ref) async => loadFlexi()),
      ],
      child: const MaterialApp(home: Scaffold(body: DailyOverview(2193))),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DayCard).first);
    await tester.pumpAndSettle();

    expect(find.byType(CombinedForecastChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/ui/daily_overview_test.dart`
Expected: FAIL — `DayCard` has no named param `flexi` / no `CombinedForecastChart`
appears after tap.

- [ ] **Step 3: Make `DayCard` stateful and expandable**

Replace the entire body of `lib/ui/widgets/day_card.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/daily_forecast.dart';
import '../../models/flexi_forecast.dart';
import '../../models/weather_symbol.dart';
import '../chart_axis.dart';
import '../forecast_graphs.dart';
import 'weather_icon.dart';

/// One row of the daily overview: weekday, icon, label, rain, high/low. Tapping
/// expands the card to reveal a fixed-size combined chart for that day
/// (00:00 -> next 00:00), when hourly [flexi] data is available.
class DayCard extends StatefulWidget {
  final DayEntry day;
  final FlexiForecast? flexi;
  const DayCard(this.day, {this.flexi, super.key});

  @override
  State<DayCard> createState() => _DayCardState();
}

class _DayCardState extends State<DayCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = widget.day;
    final weekday = DateFormat('EEEE', 'de').format(day.date);
    final dayMonth = DateFormat('d.M.').format(day.date);

    return Card(
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                    style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more,
                      color: theme.colorScheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    child: SizedBox(height: 220, child: _dayChart()),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _dayChart() {
    final flexi = widget.flexi;
    if (flexi == null) {
      return const Center(child: Text('Keine Stundendaten'));
    }
    final start = DateTime(
        widget.day.date.year, widget.day.date.month, widget.day.date.day);
    final idx = ChartAxis.dayWindowIndices(flexi.timestamps, start);
    if (idx.isEmpty) {
      return const Center(child: Text('Keine Stundendaten'));
    }
    return CombinedForecastChart(
      scrollable: false,
      timestamps: [for (final i in idx) flexi.timestamps[i]],
      t2m: [for (final i in idx) flexi.t2m[i]],
      rr: [for (final i in idx) flexi.rr[i]],
      ff: [for (final i in idx) flexi.ff[i]],
      dd: [for (final i in idx) flexi.dd[i]],
    );
  }
}
```

- [ ] **Step 4: Pass flexi from `DailyOverview` to each card**

In `lib/ui/daily_overview.dart`, inside `build`, after the existing
`final async = ref.watch(dailyProvider(pointId));` line, add:

```dart
    final flexi = ref.watch(flexiProvider(pointId)).valueOrNull;
```

Then change the cards line in the `ListView` from:

```dart
            for (final day in daily.days) DayCard(day),
```

to:

```dart
            for (final day in daily.days) DayCard(day, flexi: flexi),
```

- [ ] **Step 5: Run analyzer and the widget test**

Run: `flutter analyze lib/ui/widgets/day_card.dart lib/ui/daily_overview.dart`
Expected: No issues.

Run: `flutter test test/ui/daily_overview_test.dart`
Expected: PASS (both cases).

- [ ] **Step 6: Commit**

```bash
git add lib/ui/widgets/day_card.dart lib/ui/daily_overview.dart test/ui/daily_overview_test.dart
git commit -m "feat: expandable day cards revealing per-day combined chart (Tab 1)"
```

---

### Task 5: Full verification

**Files:** none (verification only).

- [ ] **Step 1: Analyze the whole project**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 2: Run the full test suite**

Run: `flutter test`
Expected: All tests pass (models, data, ui — including the rewritten
`forecast_graphs_test` and `daily_overview_test`).

- [ ] **Step 3: Manual smoke check (desktop or device)**

Run: `flutter run -d linux` (or an available device)
Verify:
- Tab "Grafik": one chart, warm horizontal gridlines read against the left °C
  axis, blue horizontal gridlines against the right mm axis; wind arrows + km/h
  appear above the plot; horizontal scroll still works; tooltip shows °C, mm
  (when > 0), km/h.
- Tab "Übersicht": cards look unchanged collapsed; tapping expands a fixed-width,
  non-scrollable chart spanning 00:00→00:00 for that day; later (6-hourly) days
  render blocky without error; tapping again collapses.

- [ ] **Step 4: Confirm the two overlaid layers align vertically**

While the Grafik tab is open, confirm the temperature line sits in the same plot
rectangle as the rain bars (top of bars and the line share the same baseline).
If the two fl_chart layers are visibly offset vertically, adjust by giving the
`BarChart` (rain layer) the same `titlesData` reserved sizes already used by the
`LineChart` (they match in this plan: both reserve only `_bottomAxisHeight` at
the bottom and hide all other sides) — re-verify. No code change expected if
they align.

---

## Notes / accepted limitations

- **X-alignment of bars vs line:** the `LineChart` maps sample `i` to
  `x = i/(steps-1)` across the full width while the `BarChart` uses
  `spaceBetween`; bar centers and line points can differ slightly near the
  edges. Values are read via the full-width horizontal gridlines and the right
  axis, so this is acceptable for v1 (matches the app's prior separate-chart
  behavior).
- **Wind arrow direction:** rotated by the raw `dd` degrees (0 = north, icon
  points up). Not corrected for from/to convention — a later refinement if the
  user wants it.
- **Coarse days:** later days carry only 6-hourly samples; the per-day chart
  renders with few points by design.
