import 'package:shared_preferences/shared_preferences.dart';

import '../model/smooth.dart';

/// The stroke smoothing level lives on this device in SharedPreferences
/// (default off); not in the note, not synced.
class SmoothStore {
  SmoothStore(this._prefs);

  /// Null when preferences could not be opened: the level then lasts for this
  /// session only.
  final SharedPreferences? _prefs;

  // `smooth` held the old scale (one step = half a pass); `smooth2` holds passes.
  static const _key = 'smooth2', _oldKey = 'smooth';

  /// 0..[smoothMax] (spec stroke.smooth: the level is the number of passes). An
  /// old build stored the old scale or a name: it maps to the same smoothing.
  int read() {
    try {
      final v2 = _prefs?.get(_key);
      if (v2 is int) return v2.clamp(0, smoothMax);
      final v = _prefs?.get(_oldKey);
      if (v is int) return ((v.clamp(0, 10) + 1) ~/ 2);
      return const {'light': 2, 'normal': 3, 'strong': 4}[v] ?? 0;
    } catch (_) {
      return 0; // a value of the wrong type is treated as unset
    }
  }

  Future<void> write(int v) async {
    try {
      await _prefs?.setInt(_key, v);
    } catch (_) {
      // Save failed: the level still applies for this session.
    }
  }
}
