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
    if (spots.isEmpty) {
      return const Center(child: Text('Keine Daten'));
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
            toY: v,
            color: Colors.blue.shade400,
            width: 3,
            borderRadius: BorderRadius.zero),
      ]));
    }
    if (groups.isEmpty) {
      return const Center(child: Text('Keine Daten'));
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
