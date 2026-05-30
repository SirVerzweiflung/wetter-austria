import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:weather_austria/models/flexi_forecast.dart';
import 'package:weather_austria/providers/providers.dart';
import 'package:weather_austria/ui/forecast_graphs.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  testWidgets('renders scrollable temperature + rain charts from fixture',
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

    expect(find.textContaining('Temperatur'), findsOneWidget);
    expect(find.textContaining('Niederschlag'), findsOneWidget);

    final hScrolls = find.byWidgetPredicate((w) =>
        w is SingleChildScrollView && w.scrollDirection == Axis.horizontal);
    expect(hScrolls, findsNWidgets(2));

    final box = tester.renderObject<RenderBox>(
        find.descendant(of: hScrolls.first, matching: find.byType(SizedBox)).first);
    expect(box.size.width, greaterThan(800));

    expect(tester.takeException(), isNull);
  });
}
