import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';

/// Persists the user's favourite point ids and the currently selected point.
class FavouritesStore {
  static const _kFavourites = 'favourite_point_ids';
  static const _kSelected = 'selected_point_id';

  Future<List<int>> loadFavourites() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kFavourites);
    if (raw == null || raw.isEmpty) return [kViennaPointId];
    return raw.map(int.parse).toList();
  }

  Future<void> saveFavourites(List<int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kFavourites, ids.map((e) => '$e').toList());
  }

  Future<int> loadSelected() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kSelected) ?? kViennaPointId;
  }

  Future<void> saveSelected(int id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kSelected, id);
  }
}
