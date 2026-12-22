import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A place in a note: a page and a point of it (page points).
typedef LastView = ({String pageId, double x, double y});

/// Where each note was last looked at, on this device in SharedPreferences
/// (spec/page-view.md "Last place"): key `lastView.<noteId>`.
// shortcut: the key of a deleted note stays (about 100 bytes); clean up if it ever adds up.
class LastViewStore {
  LastViewStore(this._prefs);

  /// Null when preferences could not be opened: every note opens at its start.
  final SharedPreferences? _prefs;

  static String _key(String noteId) => 'lastView.$noteId';

  /// Null for no or an invalid stored value.
  LastView? read(String noteId) {
    try {
      final raw = _prefs?.getString(_key(noteId));
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final x = (j['x'] as num).toDouble(), y = (j['y'] as num).toDouble();
      if (!x.isFinite || !y.isFinite) return null;
      return (pageId: j['pageId'] as String, x: x, y: y);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String noteId, LastView v) async {
    try {
      await _prefs?.setString(
        _key(noteId),
        jsonEncode({'pageId': v.pageId, 'x': v.x, 'y': v.y}),
      );
    } catch (_) {
      // Save failed: the note opens where it did before.
    }
  }
}
