import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../constants.dart';
import '../data/favourites_store.dart';
import '../data/forecast_repository.dart';
import '../data/geosphere_api.dart';
import '../models/daily_forecast.dart';
import '../models/flexi_forecast.dart';
import '../models/forecast_point.dart';

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final apiProvider = Provider<GeosphereApi>((ref) => GeosphereApi(
      client: ref.watch(httpClientProvider),
      baseUrl: kBaseUrl,
    ));

final repositoryProvider = Provider<ForecastRepository>(
    (ref) => ForecastRepository(ref.watch(apiProvider)));

final favouritesStoreProvider =
    Provider<FavouritesStore>((ref) => FavouritesStore());

/// All selectable locations (loaded once, cached in the repository).
final pointsProvider = FutureProvider<List<ForecastPoint>>(
    (ref) => ref.watch(repositoryProvider).points());

/// Daily overview for one point.
final dailyProvider = FutureProvider.family<DailyForecast, int>(
    (ref, pointId) => ref.watch(repositoryProvider).fetchDaily(pointId));

/// Time-series for charts for one point.
final flexiProvider = FutureProvider.family<FlexiForecast, int>(
    (ref, pointId) => ref.watch(repositoryProvider).fetchFlexi(pointId));

/// Currently displayed location id (persisted). Modern Riverpod 3 Notifier.
class SelectedPointNotifier extends Notifier<int> {
  // True once the user has acted, so the async load of the persisted value
  // never clobbers a fresh user choice (avoids a load-vs-select race).
  bool _touched = false;

  @override
  int build() {
    final store = ref.read(favouritesStoreProvider);
    store.loadSelected().then((v) {
      if (!_touched && v != state) state = v;
    }).catchError((_) {});
    return kViennaPointId;
  }

  void select(int id) {
    _touched = true;
    state = id;
    ref.read(favouritesStoreProvider).saveSelected(id);
  }
}

final selectedPointProvider =
    NotifierProvider<SelectedPointNotifier, int>(SelectedPointNotifier.new);

/// Favourite location ids (persisted). Modern Riverpod 3 Notifier.
class FavouritesNotifier extends Notifier<List<int>> {
  // True once the user has acted, so the async load of the persisted list
  // never clobbers a fresh toggle made before the load resolves.
  bool _touched = false;

  @override
  List<int> build() {
    final store = ref.read(favouritesStoreProvider);
    store.loadFavourites().then((v) {
      if (!_touched) state = v;
    }).catchError((_) {});
    return [kViennaPointId];
  }

  void toggle(int id) {
    _touched = true;
    state = state.contains(id)
        ? (List.of(state)..remove(id))
        : [...state, id];
    ref.read(favouritesStoreProvider).saveFavourites(state);
  }

  bool contains(int id) => state.contains(id);
}

final favouritesProvider =
    NotifierProvider<FavouritesNotifier, List<int>>(FavouritesNotifier.new);
