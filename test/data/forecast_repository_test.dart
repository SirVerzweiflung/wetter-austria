import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_austria/data/geosphere_api.dart';
import 'package:weather_austria/data/forecast_repository.dart';

void main() {
  test('points() caches: catalog fetched once across calls', () async {
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      return http.Response(
          File('test/fixtures/points.json').readAsStringSync(), 200);
    });
    final repo = ForecastRepository(
        GeosphereApi(client: client, baseUrl: 'https://x/data'));

    final a = await repo.points();
    final b = await repo.points();

    expect(calls, 1);
    expect(identical(a, b), isTrue);
    expect(a.any((p) => p.id == 2193), isTrue);
  });

  test('lookup finds a point by id', () async {
    final client = MockClient((req) async => http.Response(
        File('test/fixtures/points.json').readAsStringSync(), 200));
    final repo = ForecastRepository(
        GeosphereApi(client: client, baseUrl: 'https://x/data'));
    await repo.points();

    expect(repo.lookup(2193)?.name, isNotNull);
    expect(repo.lookup(-1), isNull);
  });
}
