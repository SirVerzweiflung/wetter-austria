import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/daily_forecast.dart';
import '../models/flexi_forecast.dart';
import '../models/forecast_point.dart';

class GeosphereApiException implements Exception {
  final String message;
  GeosphereApiException(this.message);
  @override
  String toString() => 'GeosphereApiException: $message';
}

/// Thin client over the GeoSphere frontend forecast API.
class GeosphereApi {
  final http.Client client;
  final String baseUrl;

  GeosphereApi({required this.client, required this.baseUrl});

  Future<dynamic> _getJson(String path) async {
    final uri = Uri.parse('$baseUrl/$path');
    final http.Response res;
    try {
      res = await client.get(uri);
    } catch (e) {
      throw GeosphereApiException('Network error: $e');
    }
    if (res.statusCode != 200) {
      throw GeosphereApiException('HTTP ${res.statusCode} for $uri');
    }
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Future<List<ForecastPoint>> fetchPoints() async {
    final data = await _getJson('forecasts/points') as List;
    return data
        .map((e) => ForecastPoint.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DailyForecast> fetchDaily(int pointId) async {
    final data = await _getJson('forecasts/daily/$pointId');
    return DailyForecast.fromJson(data as Map<String, dynamic>);
  }

  Future<FlexiForecast> fetchFlexi(int pointId) async {
    final data = await _getJson('forecasts/flexi/$pointId');
    return FlexiForecast.fromJson(data as Map<String, dynamic>);
  }
}
