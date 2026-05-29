/// One selectable location from `forecasts/points`.
class ForecastPoint {
  final int id;
  final String name;
  final int? elevation;
  final bool isCapital;
  final String bundesland;
  final int stateId;
  final double lat;
  final double lon;

  const ForecastPoint({
    required this.id,
    required this.name,
    required this.elevation,
    required this.isCapital,
    required this.bundesland,
    required this.stateId,
    required this.lat,
    required this.lon,
  });

  factory ForecastPoint.fromJson(Map<String, dynamic> json) => ForecastPoint(
        id: json['point_id'] as int,
        name: json['name'] as String,
        elevation: (json['elevation'] as num?)?.toInt(),
        isCapital: json['is_capital'] as bool? ?? false,
        bundesland: json['bundesland'] as String? ?? '',
        stateId: (json['state_id'] as num?)?.toInt() ?? 0,
        lat: (json['lat'] as num).toDouble(),
        lon: (json['lon'] as num).toDouble(),
      );
}
