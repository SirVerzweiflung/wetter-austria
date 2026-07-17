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
