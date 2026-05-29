import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_austria/data/geosphere_api.dart';

void main() {
  String fixture(String name) =>
      File('test/fixtures/$name.json').readAsStringSync();

  test('fetchPoints hits the right URL and parses the list', () async {
    Uri? seen;
    final client = MockClient((req) async {
      seen = req.url;
      return http.Response(fixture('points'), 200,
          headers: {'content-type': 'application/json'});
    });
    final api = GeosphereApi(client: client, baseUrl: 'https://x/data');

    final points = await api.fetchPoints();

    expect(seen.toString(), 'https://x/data/forecasts/points');
    expect(points, isNotEmpty);
    expect(points.any((p) => p.id == 2193), isTrue);
  });

  test('fetchDaily targets daily/{id}', () async {
    Uri? seen;
    final client = MockClient((req) async {
      seen = req.url;
      return http.Response(fixture('daily_2193'), 200);
    });
    final api = GeosphereApi(client: client, baseUrl: 'https://x/data');

    final daily = await api.fetchDaily(2193);

    expect(seen.toString(), 'https://x/data/forecasts/daily/2193');
    expect(daily.pointId, 2193);
  });

  test('fetchFlexi targets flexi/{id}', () async {
    final client = MockClient((req) async {
      expect(req.url.toString(), 'https://x/data/forecasts/flexi/2193');
      return http.Response(fixture('flexi_2193'), 200);
    });
    final api = GeosphereApi(client: client, baseUrl: 'https://x/data');

    final flexi = await api.fetchFlexi(2193);
    expect(flexi.timestamps, isNotEmpty);
  });

  test('non-200 throws GeosphereApiException', () async {
    final client = MockClient((req) async => http.Response('nope', 500));
    final api = GeosphereApi(client: client, baseUrl: 'https://x/data');

    expect(api.fetchDaily(1), throwsA(isA<GeosphereApiException>()));
  });
}
