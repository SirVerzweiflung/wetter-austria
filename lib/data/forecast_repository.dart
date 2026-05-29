import '../models/daily_forecast.dart';
import '../models/flexi_forecast.dart';
import '../models/forecast_point.dart';
import 'geosphere_api.dart';

/// High-level access to forecasts; caches the (large) points catalog.
class ForecastRepository {
  final GeosphereApi api;
  ForecastRepository(this.api);

  List<ForecastPoint>? _pointsCache;
  Map<int, ForecastPoint> _byId = const {};

  Future<List<ForecastPoint>> points() async {
    final cached = _pointsCache;
    if (cached != null) return cached;
    final fetched = await api.fetchPoints();
    _pointsCache = fetched;
    _byId = {for (final p in fetched) p.id: p};
    return fetched;
  }

  /// Returns null if [points] has not been loaded or id is unknown.
  ForecastPoint? lookup(int id) => _byId[id];

  Future<DailyForecast> fetchDaily(int pointId) => api.fetchDaily(pointId);
  Future<FlexiForecast> fetchFlexi(int pointId) => api.fetchFlexi(pointId);
}
