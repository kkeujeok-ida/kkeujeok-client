import 'package:shared_preferences/shared_preferences.dart';

import '../model/note.dart';

const _orientations = {'portrait', 'landscape'};

/// Background, paper color and orientation of the note created last on this device.
/// A device setting (SharedPreferences), not note data: it survives log out
/// and disconnect.
class NewNoteDefaultsStore {
  NewNoteDefaultsStore(this._prefs);

  /// Null when preferences could not be opened: the values then last for this
  /// session only.
  final SharedPreferences? _prefs;

  static const _bgKey = 'newNoteBackground';
  static const _orKey = 'newNoteOrientation';
  static const _paperKey = 'newNotePaper';

  // Set by write(): this run's choice wins even if persisting it failed.
  ({String background, String orientation, String paper})? _session;

  /// `plain`/`portrait` when nothing valid is stored.
  ({String background, String orientation, String paper}) read() {
    final session = _session;
    if (session != null) return session;
    try {
      final b = _prefs?.getString(_bgKey);
      final o = _prefs?.getString(_orKey);
      final pa = _prefs?.getString(_paperKey);
      if (b != null || o != null || pa != null) {
        return (
          background: backgrounds.contains(b) ? b! : 'plain',
          orientation: _orientations.contains(o) ? o! : 'portrait',
          paper: papers.contains(pa) ? pa! : 'white',
        );
      }
    } catch (_) {
      // A value of the wrong type is treated as nothing stored.
    }
    return (background: 'plain', orientation: 'portrait', paper: 'white');
  }

  Future<void> write({
    required String background,
    required String orientation,
    String paper = 'white',
  }) async {
    _session = (background: background, orientation: orientation, paper: paper);
    try {
      await _prefs?.setString(_bgKey, background);
      await _prefs?.setString(_orKey, orientation);
      await _prefs?.setString(_paperKey, paper);
    } catch (_) {
      // Save failed: the values still apply for this session.
    }
  }

  static const _customKey = 'canvasCustomSizes';
  static const _recentKey = 'canvasRecentSizes';
  final Map<String, List<String>> _sizes = {};

  List<(int, int)> _readSizes(String key) {
    var raw = _sizes[key];
    try {
      raw ??= _prefs?.getStringList(key);
    } catch (_) {}
    return [
      for (final t in raw ?? const <String>[])
        if (t.split('x') case [final w, final h])
          if (int.tryParse(w) case final w? when int.tryParse(h) != null)
            (w, int.parse(h)),
    ];
  }

  Future<void> _writeSizes(String key, List<(int, int)> v) async {
    final raw = [for (final (w, h) in v) '${w}x$h'];
    _sizes[key] = raw;
    try {
      await _prefs?.setStringList(key, raw);
    } catch (_) {}
  }

  /// User-added canvas sizes, in the order added.
  List<(int, int)> customSizes() => _readSizes(_customKey);

  Future<void> addCustomSize(int w, int h) async {
    final v = customSizes();
    if (!v.contains((w, h))) await _writeSizes(_customKey, [...v, (w, h)]);
  }

  Future<void> removeCustomSize(int w, int h) async =>
      _writeSizes(_customKey, [...customSizes()]..remove((w, h)));

  /// The last (up to 3) sizes a canvas was created with, most recent first.
  List<(int, int)> recentSizes() => _readSizes(_recentKey);

  Future<void> pushRecentSize(int w, int h) async =>
      _writeSizes(_recentKey, pushRecent(recentSizes(), (w, h)));
}

/// [s] first, no duplicates, at most [max] entries.
List<T> pushRecent<T>(List<T> list, T s, {int max = 3}) =>
    [s, ...list.where((e) => e != s)].take(max).toList();
