# Forecast Graph Polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix four nitpicks on the forecast graphs: (1) tap-tooltip text is dark-on-dark in light mode, (2) date/hour labels vanish in the compressed (6-hourly) region past ~3 days, (3) the rain chart has no vertical gridline backdrop, (4) the tap-tooltip leaves the visible area when the point is near the top.

**Architecture:** Pure label/format logic goes into `lib/ui/chart_axis.dart` (unit-tested); the chart widget (`lib/ui/forecast_graphs.dart`) consumes it. The bottom-axis tick rule is reworked to key off **local day-changes and actual sample gaps** instead of `hour % 3` (which fails once the UTC 6-hourly samples land on non-multiple-of-3 local hours). Tooltips get explicit contrast colors (`colorScheme.inverseSurface`/`onInverseSurface`) and `fitInsideVertically/Horizontally`. The rain chart enables vertical gridlines to match the temperature chart.

**Tech Stack:** Flutter 3.41 / Dart 3.11 · fl_chart 1.2.0 · intl 0.20.

**Context for the implementer:**
- Repo: `/home/luki/code/home/github/weather-austria`. Work on the branch the controller set up (do NOT start on `main`).
- The Grafik tab is `lib/ui/forecast_graphs.dart`; axis helpers are `lib/ui/chart_axis.dart`. Tests: `test/ui/forecast_graphs_test.dart`, `test/ui/chart_axis_test.dart`. Currently 34 tests pass, `flutter analyze` clean.
- **Data cadence (verified against the live API):** `FlexiForecast.timestamps` are **UTC**. Steps ~0–57 are **hourly**; from there on they are **6-hourly** at UTC 00/06/12/18. Labels are drawn in **local** time (Austria = UTC+2 in summer), so the 6-hourly UTC samples map to local hours 02/08/14/20 — none satisfy `hour % 3 == 0`, and local midnight (UTC 22:00) is never sampled there. That is why all ticks disappear in the compressed region. The fix must not depend on clock-modulo alone.
- `FlexiForecast` exposes `List<DateTime> timestamps`, `List<double?> t2m`, `List<double?> rr` (nulls possible). `ChartAxis` already has `niceTempRange`, `niceRainMax`, `rainInterval`, `showTick`, `hourText`, `dayText`.
- fl_chart 1.2.0 tooltip API: `LineTouchData(touchTooltipData: LineTouchTooltipData(...))` and `BarTouchData(touchTooltipData: BarTouchTooltipData(...))`; background via `getTooltipColor`, items via `getTooltipItems` (line) / `getTooltipItem` (bar); both tooltip-data classes have `fitInsideVertically` and `fitInsideHorizontally`. If any signature differs, verify against `~/.pub-cache/hosted/pub.dev/fl_chart-1.2.0/lib/` and adapt minimally.

---

## File Structure

```
lib/ui/chart_axis.dart            MODIFY — add isNewDay, shouldLabel, tooltipTime
lib/ui/forecast_graphs.dart       MODIFY — rework _hourTitles; rain vertical grid; tooltips
test/ui/chart_axis_test.dart      MODIFY — tests for the new helpers
test/ui/forecast_graphs_test.dart MODIFY — keep smoke test green after changes
```

**New `ChartAxis` members (added; existing ones unchanged):**
- `bool isNewDay(DateTime cur, DateTime? prev)` — true when prev is null or the calendar day differs.
- `bool shouldLabel(DateTime cur, DateTime? prev)` — true when `isNewDay`, OR `showTick(cur)` (every 3rd hour, dense region), OR the gap to `prev` is ≥ 3h (sparse region).
- `String tooltipTime(DateTime local)` — e.g. `"Sa. 14:00"`.

---

## Task 1: ChartAxis — day-aware label + tooltip helpers

**Files:**
- Modify: `lib/ui/chart_axis.dart`
- Test: `test/ui/chart_axis_test.dart`

- [ ] **Step 1: Add the failing tests**

Append these tests inside `main()` in `test/ui/chart_axis_test.dart` (keep the existing tests and the `setUpAll(() => initializeDateFormatting('de'))`):
```dart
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
    // hourly cadence (gap 1h)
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
    // 6-hourly cadence, local hour 14 (not a multiple of 3)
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
```

- [ ] **Step 2: Run the tests, verify they fail**

Run: `cd /home/luki/code/home/github/weather-austria && flutter test test/ui/chart_axis_test.dart`
Expected: FAIL — `isNewDay` / `shouldLabel` / `tooltipTime` not defined.

- [ ] **Step 3: Implement the helpers**

In `lib/ui/chart_axis.dart`, add these methods inside the `ChartAxis` class (leave existing members as-is):
```dart
  /// True when [cur] falls on a different calendar day than [prev]
  /// (or [prev] is null — the first sample always starts a day).
  static bool isNewDay(DateTime cur, DateTime? prev) =>
      prev == null ||
      cur.year != prev.year ||
      cur.month != prev.month ||
      cur.day != prev.day;

  /// Whether to draw a bottom-axis label at this sample. Consistent across
  /// the hourly (dense) and 6-hourly (sparse) regions: label day boundaries
  /// always, every 3rd hour in the dense region, and every sample once the
  /// cadence is >= 3h.
  static bool shouldLabel(DateTime cur, DateTime? prev) {
    if (isNewDay(cur, prev)) return true;
    if (showTick(cur)) return true;
    if (prev != null && cur.difference(prev).inHours.abs() >= 3) return true;
    return false;
  }

  /// Tooltip header: short weekday + 24h time, e.g. "Sa. 14:00".
  static String tooltipTime(DateTime local) =>
      DateFormat('E HH:mm', 'de').format(local);
```

- [ ] **Step 4: Run the tests, verify they pass**

Run: `flutter test test/ui/chart_axis_test.dart`
Expected: PASS (all prior tests + the 5 new ones).

- [ ] **Step 5: Commit**

```bash
git add lib/ui/chart_axis.dart test/ui/chart_axis_test.dart
git commit -m "feat: day-aware axis label rule + tooltip time helper"
```

---

## Task 2: forecast_graphs — consistent ticks, rain grid, readable tooltips

**Files:**
- Modify: `lib/ui/forecast_graphs.dart`
- Test: `test/ui/forecast_graphs_test.dart`

- [ ] **Step 1: Confirm the smoke test still expresses the contract**

Open `test/ui/forecast_graphs_test.dart`. It already asserts: both section headers render, two horizontal `SingleChildScrollView`s exist, the plot is wider than 800px, and `tester.takeException()` is null. No change needed yet — run it to confirm the current baseline passes:

Run: `cd /home/luki/code/home/github/weather-austria && flutter test test/ui/forecast_graphs_test.dart`
Expected: PASS (this is the pre-change baseline).

- [ ] **Step 2: Replace `_hourTitles` with the day-aware version (fix #2)**

In `lib/ui/forecast_graphs.dart`, replace the entire `_hourTitles` function (the one with the doc comment "Bottom axis: a tick every 3rd hour; date label (bold) at midnight.") with:
```dart
/// Bottom axis labels. Consistent across the hourly and 6-hourly regions:
/// a bold date at each new local day, otherwise an hour label at a sensible
/// cadence (see [ChartAxis.shouldLabel]).
SideTitles _hourTitles(List<DateTime> ts) => SideTitles(
      showTitles: true,
      interval: 1,
      reservedSize: _bottomAxisHeight,
      getTitlesWidget: (value, meta) {
        final i = value.round();
        if (i < 0 || i >= ts.length) return const SizedBox.shrink();
        final cur = ts[i].toLocal();
        final prev = i > 0 ? ts[i - 1].toLocal() : null;
        if (!ChartAxis.shouldLabel(cur, prev)) return const SizedBox.shrink();
        final day = ChartAxis.isNewDay(cur, prev);
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            day ? ChartAxis.dayText(cur) : ChartAxis.hourText(cur),
            style: TextStyle(
                fontSize: 10,
                fontWeight: day ? FontWeight.bold : FontWeight.normal),
          ),
        );
      },
    );
```

- [ ] **Step 3: Add a shared tooltip-style helper and a tooltip-time formatter call**

Still in `lib/ui/forecast_graphs.dart`, add this small helper function near `_plotWidth` (top-level, after the `_plotWidth` definition):
```dart
/// Tooltip colours that always contrast with the background (fixes dark-on-dark
/// text in light mode): dark bubble + light text in light mode, and vice versa.
({Color bg, Color fg}) _tooltipColors(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return (bg: scheme.inverseSurface, fg: scheme.onInverseSurface);
}
```

- [ ] **Step 4: Give the temperature chart a styled, in-bounds tooltip (fix #1 + #4)**

In `_TempChartRow.build`, the `LineChartData(...)` currently has no `lineTouchData`. Add it as the first argument inside `LineChartData(`. Replace:
```dart
                child: LineChart(LineChartData(
                  minX: 0,
                  maxX: (steps - 1).toDouble(),
```
with:
```dart
                child: LineChart(LineChartData(
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      fitInsideVertically: true,
                      fitInsideHorizontally: true,
                      getTooltipColor: (_) => _tooltipColors(context).bg,
                      getTooltipItems: (spots) => spots.map((s) {
                        final t = flexi.timestamps[s.x.toInt()].toLocal();
                        return LineTooltipItem(
                          '${ChartAxis.tooltipTime(t)}\n${s.y.round()} °C',
                          TextStyle(
                              color: _tooltipColors(context).fg,
                              fontSize: 12,
                              fontWeight: FontWeight.w500),
                        );
                      }).toList(),
                    ),
                  ),
                  minX: 0,
                  maxX: (steps - 1).toDouble(),
```

- [ ] **Step 5: Give the rain chart vertical gridlines + a styled in-bounds tooltip (fix #1 + #3 + #4)**

In `_RainChartRow.build`, do two edits to the `BarChart(BarChartData(...))`.

(a) Enable the vertical grid (fix #3) — replace:
```dart
                  gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: interval),
```
with:
```dart
                  gridData: FlGridData(
                      show: true,
                      drawVerticalLine: true,
                      horizontalInterval: interval),
```

(b) Add the tooltip (fix #1 + #4) — replace:
```dart
                child: BarChart(BarChartData(
                  minY: 0,
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceBetween,
```
with:
```dart
                child: BarChart(BarChartData(
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      fitInsideVertically: true,
                      fitInsideHorizontally: true,
                      getTooltipColor: (_) => _tooltipColors(context).bg,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final t =
                            flexi.timestamps[group.x.toInt()].toLocal();
                        return BarTooltipItem(
                          '${ChartAxis.tooltipTime(t)}\n${rod.toY.toStringAsFixed(1)} mm',
                          TextStyle(
                              color: _tooltipColors(context).fg,
                              fontSize: 12,
                              fontWeight: FontWeight.w500),
                        );
                      },
                    ),
                  ),
                  minY: 0,
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceBetween,
```

- [ ] **Step 6: Update the doc comment for the bottom-axis (housekeeping)**

The class-level behaviour changed; no functional code here, but ensure the file has no stale references to "tick every 3rd hour; date at midnight" outside `_hourTitles` (there are none elsewhere — confirm with a quick grep): 
Run: `grep -n "3rd hour\|midnight" lib/ui/forecast_graphs.dart`
Expected: no matches (the only such comment was inside the replaced `_hourTitles`).

- [ ] **Step 7: Run the smoke test + full gate**

Run:
```bash
flutter test test/ui/forecast_graphs_test.dart
flutter analyze
flutter test
```
Expected: smoke test PASS; "No issues found!"; all tests pass.
If fl_chart 1.2.0 rejects `getTooltipColor`, `getTooltipItems`/`getTooltipItem`, or `fitInsideVertically/Horizontally`, check `~/.pub-cache/hosted/pub.dev/fl_chart-1.2.0/lib/src/chart/{line,bar}_chart/` for the exact names and adapt minimally (e.g. older `tooltipBgColor:`), keeping contrast + in-bounds behaviour. Report any change.

- [ ] **Step 8: Commit**

```bash
git add lib/ui/forecast_graphs.dart test/ui/forecast_graphs_test.dart
git commit -m "fix: consistent axis labels across cadence, rain gridlines, readable in-bounds tooltips"
```

---

## Task 3: Manual verification + final gates

**Files:** none (verification only)

- [ ] **Step 1: Automated gates**

Run:
```bash
cd /home/luki/code/home/github/weather-austria
flutter analyze
flutter test
flutter build linux --debug
```
Expected: clean analyze; all tests pass; Linux build succeeds.

- [ ] **Step 2: Visual check (run on Linux desktop)**

Run `flutter run -d linux`, open the **Grafik** tab, and confirm all four fixes:
1. Tap a point on the temperature line — the tooltip text is **readable** (light text on the dark bubble) in light mode.
2. Scroll past ~3 days into the compressed (6-hourly) region — **hour labels and bold date labels are present** there too, consistent with the dense region.
3. The **rain chart now shows vertical gridlines** as a backdrop, even where there is no rain.
4. Tap a point near the **top** of either chart — the tooltip **stays inside** the visible chart area.

If any fix is visually off, report it; otherwise the work is complete.

---

## Self-Review

**Spec coverage:**
- #1 tooltip dark-on-dark in light mode → Task 2 Steps 3–5 (`_tooltipColors` = `inverseSurface`/`onInverseSurface`, applied to both charts). ✓
- #2 missing labels in compressed region → Task 1 (`isNewDay`/`shouldLabel`, gap-aware + day-aware) + Task 2 Step 2 (`_hourTitles` rewrite). Root cause (UTC 6-hourly → local hours 02/08/14/20, never `%3==0`) is addressed by the gap≥3h and day-change rules. ✓
- #3 rain chart missing grid → Task 2 Step 5(a) (`drawVerticalLine: true`, matching the temperature chart). ✓
- #4 tooltip leaves visible area at top → Task 2 Steps 4–5 (`fitInsideVertically: true`, `fitInsideHorizontally: true`). ✓

**Placeholder scan:** No TBD/TODO. Every code step shows the exact old→new text. The fl_chart API risk in Task 2 Step 7 names the file to consult and a concrete fallback (`tooltipBgColor`).

**Type consistency:** New `ChartAxis.{isNewDay,shouldLabel,tooltipTime}` are defined in Task 1 and consumed in Task 2 with matching signatures. `shouldLabel` reuses the existing `showTick`/`hourText`/`dayText` (no duplication, no dead code — `showTick` remains used). `_tooltipColors` returns a record `({Color bg, Color fg})` used consistently in both charts. `flexi.timestamps[...]` indexing matches the `FlSpot`/`BarChartGroupData` `x` (the sample index) used when the data was built.
