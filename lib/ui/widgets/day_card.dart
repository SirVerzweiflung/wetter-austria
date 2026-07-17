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
