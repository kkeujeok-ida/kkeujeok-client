import 'package:shared_preferences/shared_preferences.dart';

/// The favorites live on this device (spec/favorites.md): ids of notes and
/// folders in SharedPreferences, key `favorites`. Not synced, kept on logout.
class FavoritesStore {
  FavoritesStore(this._prefs);
  final SharedPreferences? _prefs;
  static const _key = 'favorites';

  List<String> read() {
    try {
      return _prefs?.getStringList(_key) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> write(List<String> ids) async {
    try {
      await _prefs?.setStringList(_key, ids);
    } catch (_) {}
  }
}
