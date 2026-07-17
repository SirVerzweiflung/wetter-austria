import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import 'widgets/attribution.dart';
import 'widgets/day_card.dart';

/// Scrollable list of daily forecast cards for [pointId].
class DailyOverview extends ConsumerWidget {
  final int pointId;
  const DailyOverview(this.pointId, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dailyProvider(pointId));
    final flexi = ref.watch(flexiProvider(pointId)).value;
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _Error(
        message: 'Vorhersage konnte nicht geladen werden.',
        onRetry: () => ref.invalidate(dailyProvider(pointId)),
      ),
      data: (daily) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(dailyProvider(pointId)),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            for (final day in daily.days) DayCard(day, flexi: flexi),
            const Attribution(),
          ],
        ),
      ),
    );
  }
}

class _Error extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _Error({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 8),
          FilledButton.tonal(
              onPressed: onRetry, child: const Text('Erneut versuchen')),
        ],
      ),
    );
  }
}
