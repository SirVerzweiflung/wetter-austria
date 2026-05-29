/// One day of the daily overview.
class DayEntry {
  final DateTime date;
  final double high;
  final double low;
  final double rr; // total precipitation, mm
  final int symbol;
  final int warning;

  const DayEntry({
    required this.date,
    required this.high,
    required this.low,
    required this.rr,
    required this.symbol,
    required this.warning,
  });

  factory DayEntry.fromJson(Map<String, dynamic> j) => DayEntry(
        date: DateTime.parse(j['time'] as String),
        high: (j['high'] as num).toDouble(),
        low: (j['low'] as num).toDouble(),
        rr: (j['rr'] as num?)?.toDouble() ?? 0,
        symbol: (j['symbol'] as num).toInt(),
        warning: (j['warning'] as num?)?.toInt() ?? 0,
      );
}

/// `forecasts/daily/{id}` — a FeatureCollection with one point.
class DailyForecast {
  final int pointId;
  final DateTime referenceTime;
  final List<DayEntry> days;

  const DailyForecast({
    required this.pointId,
    required this.referenceTime,
    required this.days,
  });

  factory DailyForecast.fromJson(Map<String, dynamic> json) {
    final feature = (json['features'] as List).first as Map<String, dynamic>;
    final props = feature['properties'] as Map<String, dynamic>;
    final list = (props['forecast'] as List)
        .map((e) => DayEntry.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return DailyForecast(
      pointId: (props['point_id'] as num).toInt(),
      referenceTime: DateTime.parse(json['reference_time'] as String),
      days: list,
    );
  }
}
