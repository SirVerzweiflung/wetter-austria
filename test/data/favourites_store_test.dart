import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_austria/constants.dart';
import 'package:weather_austria/data/favourites_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults to Vienna when nothing stored', () async {
    final store = FavouritesStore();
    expect(await store.loadFavourites(), [kViennaPointId]);
    expect(await store.loadSelected(), kViennaPointId);
  });

  test('round-trips favourites', () async {
    final store = FavouritesStore();
    await store.saveFavourites([2193, 101, 5925]);
    expect(await store.loadFavourites(), [2193, 101, 5925]);
  });

  test('round-trips selected location', () async {
    final store = FavouritesStore();
    await store.saveSelected(101);
    expect(await store.loadSelected(), 101);
  });
}
