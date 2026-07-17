/// `forecasts/flexi/{id}` — parallel time-series for charts.
class FlexiForecast {
  final List<DateTime> timestamps;

  /// Parameter name (e.g. t2m, rr, sy, ff, fx, dd) -> values aligned to
  /// [timestamps]. Missing parameters yield a list of nulls of matching length.
  final Map<String, List<double?>> series;

  const FlexiForecast({required this.timestamps, required this.series});

  List<double?> _get(String key) =>
      series[key] ?? List<double?>.filled(timestamps.length, null);

  List<double?> get t2m => _get('t2m'); // temperature, °C
  List<double?> get rr => _get('rr');   // precipitation, mm
  List<double?> get sy => _get('sy');   // weather symbol code
  List<double?> get ff => _get('ff'); // wind speed, km/h
  List<double?> get dd => _get('dd'); // wind direction, degrees

  factory FlexiForecast.fromJson(Map<String, dynamic> json) {
    final timestamps = (json['timestamps'] as List)
        .map((e) => DateTime.parse(e as String))
        .toList();
    final feature = (json['features'] as List).first as Map<String, dynamic>;
    final props = feature['properties'] as Map<String, dynamic>;
    final params = (props['parameters'] as Map).cast<String, dynamic>();

    final series = <String, List<double?>>{};
    params.forEach((key, value) {
      final data = (value as Map)['data'] as List;
      series[key] =
          data.map((e) => e == null ? null : (e as num).toDouble()).toList();
    });

    return FlexiForecast(timestamps: timestamps, series: series);
  }
}
