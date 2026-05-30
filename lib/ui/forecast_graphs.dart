import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/flexi_forecast.dart';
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
          Text('Temperatur (°C)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(height: 200, child: _TempChartRow(flexi)),
          const SizedBox(height: 32),
          Text('Niederschlag (mm)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          SizedBox(height: 170, child: _RainChartRow(flexi)),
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

/// Sticky left value-axis (numbers only) sharing [minY]/[maxY]/[interval]
/// with the scrolling plot so the labels line up with the plot's gridlines.
/// Renders the same chart TYPE as the plot ([bars] = BarChart) so internal
/// plot-area insets match and the labels align.
Widget _leftAxis(double minY, double maxY, double interval,
    {bool bars = false}) {
  final titlesData = FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        interval: interval,
        reservedSize: _axisWidth - 6,
        getTitlesWidget: (v, meta) => Text(
          v.toInt().toString(),
          style: const TextStyle(fontSize: 10),
        ),
      ),
    ),
    // Reserve the same bottom strip as the plot so plot areas align vertically.
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: _bottomAxisHeight,
        getTitlesWidget: (v, meta) => const SizedBox.shrink(),
      ),
    ),
  );
  final gridData = const FlGridData(show: false);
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

class _TempChartRow extends StatelessWidget {
  final FlexiForecast flexi;
  const _TempChartRow(this.flexi);

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final spots = <FlSpot>[];
    for (var i = 0; i < flexi.t2m.length; i++) {
      final v = flexi.t2m[i];
      if (v != null) spots.add(FlSpot(i.toDouble(), v));
    }
    if (spots.isEmpty) return const Center(child: Text('Keine Daten'));

    final values = [for (final v in flexi.t2m) ?v];
    final (minY, maxY) = ChartAxis.niceTempRange(values);
    const interval = 5.0;
    final steps = flexi.timestamps.length;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: _axisWidth, child: _leftAxis(minY, maxY, interval)),
        Expanded(
          child: LayoutBuilder(
            builder: (ctx, cons) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: _plotWidth(cons.maxWidth, steps),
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
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                      show: true,
                      drawVerticalLine: true,
                      horizontalInterval: interval),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles:
                        AxisTitles(sideTitles: _hourTitles(flexi.timestamps)),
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
                )),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RainChartRow extends StatelessWidget {
  final FlexiForecast flexi;
  const _RainChartRow(this.flexi);

  @override
  Widget build(BuildContext context) {
    if (!flexi.rr.any((v) => v != null)) {
      return const Center(child: Text('Keine Daten'));
    }

    final values = [for (final v in flexi.rr) ?v];
    final maxY = ChartAxis.niceRainMax(values);
    final interval = ChartAxis.rainInterval(maxY);
    final steps = flexi.timestamps.length;

    final groups = <BarChartGroupData>[];
    for (var i = 0; i < flexi.rr.length; i++) {
      groups.add(BarChartGroupData(x: i, barRods: [
        BarChartRodData(
          toY: flexi.rr[i] ?? 0,
          color: Colors.blue.shade400,
          width: 6,
          borderRadius: BorderRadius.zero,
        ),
      ]));
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
            width: _axisWidth, child: _leftAxis(0, maxY, interval, bars: true)),
        Expanded(
          child: LayoutBuilder(
            builder: (ctx, cons) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: _plotWidth(cons.maxWidth, steps),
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
                  gridData: FlGridData(
                      show: true,
                      drawVerticalLine: true,
                      horizontalInterval: interval),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles:
                        AxisTitles(sideTitles: _hourTitles(flexi.timestamps)),
                  ),
                  barGroups: groups,
                )),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
