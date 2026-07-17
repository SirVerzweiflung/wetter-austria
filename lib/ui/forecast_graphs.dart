import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import 'chart_axis.dart';
import 'widgets/attribution.dart';

/// Horizontal pixels per time step — makes the plot wider than the screen so
/// hourly detail is visible by scrolling sideways.
const double _pxPerStep = 26.0;
const double _axisWidth = 44.0;
const double _bottomAxisHeight = 26.0;

/// Temperature (line) + rain (bars) charts, fine-grained and scrollable.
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
    );
  }
}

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

/// Plot width: at least the viewport, otherwise steps × pixels-per-step.
double _plotWidth(double viewport, int steps) =>
    math.max(viewport, steps * _pxPerStep);

/// Tooltip colours that always contrast with the background (fixes dark-on-dark
/// text in light mode): dark bubble + light text in light mode, and vice versa.
({Color bg, Color fg}) _tooltipColors(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return (bg: scheme.inverseSurface, fg: scheme.onInverseSurface);
}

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
  }) : assert(
          t2m.length == timestamps.length &&
              rr.length == timestamps.length &&
              ff.length == timestamps.length &&
              dd.length == timestamps.length,
          'All series must match timestamps length',
        );

  @override
  Widget build(BuildContext context) {
    final steps = timestamps.length;
    if (steps == 0) {
      return const Center(child: Text('Keine Stundendaten'));
    }

    final tValues = [for (final v in t2m) ?v];
    final (tMin, tMax) = ChartAxis.niceTempRange(tValues);
    const tInterval = 5.0;

    final rValues = [for (final v in rr) ?v];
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
        // Arrow points where the wind blows TO (dd is the direction it comes FROM).
        Transform.rotate(
          angle: (dir + 180) * math.pi / 180,
          child: Icon(Icons.navigation, size: 11, color: color),
        ),
        Text('$kmh',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(fontSize: 8, color: color, height: 1.0)),
      ],
    );
  }
}
