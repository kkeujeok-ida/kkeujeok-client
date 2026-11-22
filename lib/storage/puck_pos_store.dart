import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../model/puck_pos.dart';

/// The drawing puck position lives on this device in SharedPreferences
/// (spec/toolbar-draw.md: key `puckPos`).
class PuckPosStore {
  PuckPosStore(this._prefs);

  /// Null when preferences could not be opened: the position then lasts for
  /// this session only.
  final SharedPreferences? _prefs;

  static const _key = 'puckPos';

  /// Null for no or an invalid stored value: the default position applies.
  PuckPos? read() {
    try {
      final raw = _prefs?.getString(_key);
      return raw == null ? null : PuckPos.parse(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> write(PuckPos? pos) async {
    try {
      if (pos == null) {
        await _prefs?.remove(_key);
      } else {
        await _prefs?.setString(_key, jsonEncode(pos.toJson()));
      }
    } catch (_) {
      // Save failed: the position still applies for this session.
    }
  }
}
