import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_austria/models/forecast_point.dart';
import 'package:weather_austria/providers/providers.dart';
import 'package:weather_austria/ui/location_picker.dart';

void main() {
  testWidgets('filters the catalog by the search text', (tester) async {
    final points = (jsonDecode(
            File('test/fixtures/points.json').readAsStringSync()) as List)
        .map((e) => ForecastPoint.fromJson(e as Map<String, dynamic>))
        .toList();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        pointsProvider.overrideWith((ref) async => points),
      ],
      child: const MaterialApp(home: Scaffold(body: LocationPicker())),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Wien');
    await tester.pumpAndSettle();

    expect(find.textContaining('Wien'), findsWidgets);
    expect(find.text('Innsbruck'), findsNothing);
  });
}
