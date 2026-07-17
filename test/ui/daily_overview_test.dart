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
