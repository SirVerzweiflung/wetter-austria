import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import 'daily_overview.dart';
import 'forecast_graphs.dart';
import 'location_picker.dart';
import 'widgets/attribution.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pointId = ref.watch(selectedPointProvider);
    final pointsAsync = ref.watch(pointsProvider);

    final name = pointsAsync.maybeWhen(
      data: (points) {
        for (final p in points) {
          if (p.id == pointId) return p.name;
        }
        return 'Wien';
      },
      orElse: () => '…',
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: InkWell(
            onTap: () => _openPicker(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                    child: Text(name, overflow: TextOverflow.ellipsis)),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.place_outlined),
              tooltip: 'Ort wählen',
              onPressed: () => _openPicker(context),
            ),
            IconButton(
              icon: const Icon(Icons.info_outline),
              tooltip: 'Über',
              onPressed: () => _openAbout(context),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Übersicht'),
              Tab(text: 'Grafik'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            DailyOverview(pointId),
            ForecastGraphs(pointId),
          ],
        ),
      ),
    );
  }

  void _openPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.85,
        child: const LocationPicker(),
      ),
    );
  }

  void _openAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'Weather Austria',
      applicationVersion: '1.1.1',
      children: const [Attribution()],
    );
  }
}
