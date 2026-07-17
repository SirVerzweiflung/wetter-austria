# Combined Forecast Chart + Expandable Day Overview — Design

Date: 2026-07-17

## Goal

1. **Tab 2 (Grafik):** merge the separate temperature line chart and rain bar
   chart into one combined chart. Temperature (°C) on the **left** axis, rain
   (mm) on the **right** axis. Two-color horizontal gridlines (each keyed to its
   axis) so both °C and mm values are readable off the grid. Add per-hour wind.
2. **Tab 1 (Übersicht):** each day card becomes expandable. Collapsed look is
   unchanged. Tapping a card expands it to reveal the same combined chart,
   scoped to that day (`00:00` → next day `00:00`, local), **fixed size, not
   scrollable**.

## Data facts (verified against the live API)

- `flexiProvider` (`forecasts/flexi/{id}`) returns parallel series aligned to
  `timestamps`:
  - `t2m` — temperature, °C
  - `rr` — precipitation, mm
  - `sy` — weather symbol code
  - `ff` — wind speed, **m/s** (source confirmed via GeoSphere NWP metadata:
    `u10m`/`v10m` are `m s-1`)
  - `fx` — wind gust, m/s
  - `dd` — wind direction, degrees (meteorological: direction wind comes FROM)
- Cadence is mixed: first ~3 days hourly, remainder 6-hourly. 91 steps over
  ~8 days for Vienna.
- `dailyProvider` (`forecasts/daily/{id}`) returns 8 days. Every daily day falls
  inside the flexi range, but later days only have 6-hourly resolution
  (~4 points/day).

## Decisions (from clarifying questions)

- **Wind display:** arrow strip + speed. A thin row above the plot, one
  direction arrow (rotated by `dd`) plus speed in km/h, at a readable cadence.
  Does not touch either value axis.
- **Wind unit:** km/h. Source is m/s → convert `km/h = m/s * 3.6`.
- **Coarse later days (Tab 1):** render the graph anyway; blocky is acceptable.
  Expand works on all 8 days.
- **Grid colors:** temperature gridlines warm/neutral tone, rain gridlines blue.
  Each color keys to its axis side.

## Architecture

### New shared widget: `CombinedForecastChart`

A single reusable widget that both tabs render. It owns the dual-axis overlay,
the gridlines, and the wind strip. It is data-in, layout-out — no provider
access inside it (callers pass the already-sliced data).

Constructor (conceptual):

```
CombinedForecastChart({
  required List<DateTime> timestamps, // already sliced to the desired window
  required List<double?> t2m,
  required List<double?> rr,
  required List<double?> ff,          // m/s
  required List<double?> dd,          // degrees
  required bool scrollable,           // Tab 2 = true, Tab 1 = false
})
```

Behavior:

- `scrollable == true`: plot width = `max(viewport, steps * _pxPerStep)`, wrapped
  in a horizontal `SingleChildScrollView`. (Current Tab 2 behavior.)
- `scrollable == false`: plot width = viewport (`LayoutBuilder` `maxWidth`), no
  scroll view. Points spread across the fixed width.

### Dual-axis overlay

fl_chart cannot mix a line and bars in one chart, so use a `Stack` of two charts
with identical `minX`/`maxX` and matched plot insets:

- **Back layer — `BarChart`**: rain (`rr`), right **mm** scale, blue bars. Draws
  the blue horizontal gridlines at the mm interval. Transparent elsewhere.
- **Front layer — `LineChart`**: temperature (`t2m`), left **°C** scale, warm
  line + soft fill. Draws the warm horizontal gridlines at the °C interval.
  Transparent background so the bars show through.

Geometry match: both charts reserve the **same** left and right axis widths and
the same bottom-axis height, so their plot areas occupy the exact same rectangle
and the two gridline sets are read against the correct axis. Only ONE layer
renders the bottom (time) titles to avoid double-drawing; the other reserves the
same height with empty titles.

Both value axes are **sticky** (outside the horizontal scroll on Tab 2):

```
Row(
  [ left °C axis (sticky) ]
  [ Expanded: scroll/fixed -> Column( wind strip, chart Stack ) ]
  [ right mm axis (sticky) ]
)
```

The sticky left/right axis widgets mirror the existing `_leftAxis` helper
pattern (numbers-only, sharing min/max/interval with the plot). A new right-axis
helper renders mm labels on the right side.

### Wind strip

A thin fixed-height row (e.g. 22px) directly above the chart Stack, at the SAME
width as the plot so it scrolls in sync (Tab 2) or fits the fixed width (Tab 1).
Per readable step (reuse `ChartAxis.shouldLabel` cadence): a small arrow icon
rotated to `dd` with the speed in km/h beside it. Steps where `ff` or `dd` is
null render nothing.

Convention: arrow shows the direction the wind blows **toward** (rotate icon by
`(dd + 180) mod 360`), which reads naturally as "where the wind is going". Speed
label = `(ff * 3.6).round()` km/h.

### Axis helpers (`chart_axis.dart`)

Add:
- `windKmh(double? ffMs)` → `int?` km/h, null-safe.
- Reuse `niceTempRange`, `niceRainMax`, `rainInterval` unchanged.
- Right-axis mm label formatting reuses the existing integer formatting.

No change to `shouldLabel` / `dayText` / `hourText` / `tooltipTime`.

### Tab 2 wiring (`forecast_graphs.dart`)

Replace the two `SizedBox`/`_TempChartRow`/`_RainChartRow` blocks with a single
`CombinedForecastChart(scrollable: true, ...)` fed the full flexi series. Keep
the "seitwärts wischen" hint and `Attribution`. The old `_TempChartRow` and
`_RainChartRow` classes are removed (their logic moves into the shared widget).

### Tab 1 wiring (`daily_overview.dart` + `day_card.dart`)

- `DailyOverview` additionally watches `flexiProvider(pointId)` and passes the
  resolved `FlexiForecast` (nullable while loading) down to each `DayCard`.
- `DayCard` becomes a `StatefulWidget` with an `_expanded` bool. The existing row
  is wrapped so the whole card is tappable (`InkWell`). Below the row, an
  `AnimatedSize` reveals the chart when expanded.
- On expand, slice the flexi series to `[dayStart, dayStart + 24h)` where
  `dayStart` = that card's date at local `00:00`. The slice includes indices `i`
  where `dayStart <= timestamps[i].toLocal() < nextDayStart`. To draw the line to
  the day's right edge, also include the first sample at/after `nextDayStart` as
  the closing `00:00` point if present.
- Render `CombinedForecastChart(scrollable: false, ...)` with the slice, at a
  fixed height (e.g. 200px chart + wind strip). If the slice is empty (no flexi
  coverage — shouldn't happen for the 8 daily days but guard anyway), show a
  small "Keine Stundendaten" placeholder.

## Data flow

```
flexiProvider(pointId) ──┬─> Tab 2: full series ──> CombinedForecastChart(scrollable:true)
                         └─> Tab 1: DailyOverview holds it ──> DayCard slices per day
                                                              └─> CombinedForecastChart(scrollable:false)
dailyProvider(pointId) ────> Tab 1: DayCard collapsed summary (unchanged)
```

## Error / edge handling

- Missing wind (`ff`/`dd` null) at a step → no arrow/label that step.
- Empty temp spots → "Keine Daten" (existing behavior preserved).
- Empty rain series → bars simply absent; temp still draws.
- Tab 1 slice empty → "Keine Stundendaten" placeholder in the expanded area.
- Coarse (6-hourly) day → few points; renders blocky, acceptable per decision.
- Dark/light theme → gridline colors chosen with alpha so both remain legible;
  tooltip colors reuse existing `_tooltipColors` inverse-surface trick.

## Testing

- `chart_axis` unit tests: add `windKmh` (m/s→km/h rounding, null passthrough).
- Existing `niceTempRange` / `niceRainMax` / `rainInterval` tests stay green.
- Widget-level: a slice helper (pure function) for "samples within a local day
  window" is unit-tested independently of the widget (given timestamps + a day,
  returns the right index range incl. closing midnight).
- Manual verification: `flutter analyze` clean; run app, check Tab 2 combined
  chart reads correctly on both axes with wind strip; Tab 1 expand/collapse and
  fixed-width per-day graph.

## Out of scope (YAGNI)

- Gust (`fx`) display — only mean wind `ff` shown.
- Per-day rain axis shared scaling — each per-day graph auto-scales its own mm.
- Changing Tab 2's horizontal-scroll behavior.
- Animations beyond the expand/collapse `AnimatedSize`.

## Files touched

- `lib/ui/forecast_graphs.dart` — new `CombinedForecastChart`; Tab 2 uses it;
  remove old split chart rows.
- `lib/ui/widgets/day_card.dart` — expandable, embeds chart, slices per day.
- `lib/ui/daily_overview.dart` — watch flexi, pass down.
- `lib/ui/chart_axis.dart` — `windKmh` helper (+ optional day-window slice
  helper, or place the slice helper alongside the chart).
- `test/` — tests for `windKmh` and the day-window slice helper.
