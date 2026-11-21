import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../model/gestures.dart';

/// The gesture bindings live on this device in SharedPreferences, as the whole
/// resolved JSON object (spec/gestures.md).
class GestureStore {
  GestureStore(this._prefs);

  /// Null when preferences could not be opened: bindings then last for this
  /// session only.
  final SharedPreferences? _prefs;

  static const _key = 'gestures';

  Map<String, String> read() {
    try {
      final raw = _prefs?.getString(_key);
      return resolveGestures(raw == null ? null : jsonDecode(raw));
    } catch (_) {
      return resolveGestures(null); // junk or wrong type: defaults
    }
  }

  Future<void> write(Map<String, String> v) async {
    try {
      await _prefs?.setString(_key, jsonEncode(v));
    } catch (_) {
      // Save failed: the bindings still apply for this session.
    }
  }
}
