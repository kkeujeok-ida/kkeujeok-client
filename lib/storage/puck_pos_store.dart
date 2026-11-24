import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../model/puck_pos.dart';

/// The drawing puck position lives on this device in SharedPreferences
/// (spec/toolbar-draw.md: key `puckPos`).
/// The dwell time before the edit state (spec/settings.md `puckDwell`): key
/// `puckDwell`, seconds, 0.3..1.5 in steps of 0.1, default 0.5.
double puckDwellClamp(Object? v) =>
    v is num && v.isFinite ? (v.clamp(0.3, 1.5) * 10).round() / 10 : 0.5;

class PuckDwellStore {
  PuckDwellStore(this._prefs);
  final SharedPreferences? _prefs;
  static const _key = 'puckDwell';

  double read() {
    try {
      return puckDwellClamp(_prefs?.getDouble(_key));
    } catch (_) {
      return 0.5;
    }
  }

  Future<void> write(double v) async {
    try {
      await _prefs?.setDouble(_key, puckDwellClamp(v));
    } catch (_) {}
  }
}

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

/// What draws the tools of a note or a canvas (spec/toolbar-draw.md): keys
/// `noteDock` and `canvasDock`, `toolbar` (default, also for anything invalid)
/// or `puck`.
class DockStyleStore {
  DockStyleStore(this._prefs);
  final SharedPreferences? _prefs;

  /// [canvas] picks the key.
  bool readPuck({required bool canvas}) {
    try {
      return _prefs?.getString(_key(canvas)) == 'puck';
    } catch (_) {
      return false;
    }
  }

  Future<void> write({required bool canvas, required bool puck}) async {
    try {
      await _prefs?.setString(_key(canvas), puck ? 'puck' : 'toolbar');
    } catch (_) {}
  }

  static String _key(bool canvas) => canvas ? 'canvasDock' : 'noteDock';
}
