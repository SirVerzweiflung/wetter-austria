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
