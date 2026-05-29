import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:weather_austria/models/daily_forecast.dart';
import 'package:weather_austria/providers/providers.dart';
import 'package:weather_austria/ui/daily_overview.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  testWidgets('renders a card per forecast day', (tester) async {
    final daily = DailyForecast.fromJson(jsonDecode(
        File('test/fixtures/daily_2193.json').readAsStringSync())
        as Map<String, dynamic>);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        dailyProvider(2193).overrideWith((ref) async => daily),
      ],
      child: const MaterialApp(home: Scaffold(body: DailyOverview(2193))),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(Card), findsNWidgets(daily.days.length));
  });
}
