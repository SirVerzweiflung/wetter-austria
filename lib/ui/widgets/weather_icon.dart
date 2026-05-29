import 'package:flutter/material.dart';
import '../../models/weather_symbol.dart';

/// Icon for a GeoSphere symbol code. Wet codes tinted blue, dry amber.
class WeatherIcon extends StatelessWidget {
  final int code;
  final double size;
  const WeatherIcon(this.code, {super.key, this.size = 28});

  @override
  Widget build(BuildContext context) {
    final wet = WeatherSymbol.isWet(code);
    return Icon(
      WeatherSymbol.icon(code),
      size: size,
      color: wet ? Colors.blue.shade400 : Colors.amber.shade600,
      semanticLabel: WeatherSymbol.labelDe(code),
    );
  }
}
