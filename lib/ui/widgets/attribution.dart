import 'package:flutter/material.dart';

/// Mandatory data-source credit for GeoSphere Austria.
class Attribution extends StatelessWidget {
  const Attribution({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Text(
          'Wetterdaten: GeoSphere Austria (geosphere.at)',
          style: style,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
