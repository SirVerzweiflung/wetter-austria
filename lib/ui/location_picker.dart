import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/forecast_point.dart';
import '../providers/providers.dart';

/// Bottom-sheet content: search the catalog, star favourites, pick a location.
class LocationPicker extends ConsumerStatefulWidget {
  const LocationPicker({super.key});

  @override
  ConsumerState<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends ConsumerState<LocationPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final pointsAsync = ref.watch(pointsProvider);
    final favourites = ref.watch(favouritesProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: false,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Ort suchen…',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: pointsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) =>
                    const Center(child: Text('Ortsliste nicht verfügbar.')),
                data: (points) {
                  final results = _query.isEmpty
                      ? _favouritePoints(points, favourites)
                      : points
                          .where((p) => p.name
                              .toLowerCase()
                              .contains(_query.toLowerCase()))
                          .take(50)
                          .toList();
                  return ListView.builder(
                    itemCount: results.length,
                    itemBuilder: (_, i) =>
                        _row(context, ref, results[i], favourites),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<ForecastPoint> _favouritePoints(
      List<ForecastPoint> all, List<int> favIds) {
    final byId = {for (final p in all) p.id: p};
    return [for (final id in favIds) if (byId[id] != null) byId[id]!];
  }

  Widget _row(BuildContext context, WidgetRef ref, ForecastPoint p,
      List<int> favourites) {
    final isFav = favourites.contains(p.id);
    return ListTile(
      title: Text(p.name),
      subtitle: Text(p.bundesland),
      trailing: IconButton(
        icon: Icon(isFav ? Icons.star : Icons.star_border,
            color: isFav ? Colors.amber : null),
        tooltip: isFav ? 'Aus Favoriten entfernen' : 'Zu Favoriten',
        onPressed: () => ref.read(favouritesProvider.notifier).toggle(p.id),
      ),
      onTap: () {
        ref.read(selectedPointProvider.notifier).select(p.id);
        Navigator.of(context).maybePop();
      },
    );
  }
}
