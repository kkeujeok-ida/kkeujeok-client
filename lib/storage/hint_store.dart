import 'package:shared_preferences/shared_preferences.dart';

/// Which hints and screen tutorials are used up on this device
/// (SharedPreferences).
enum Hint { library, editor, market, penEdit }

/// The screen tutorials, cleared by "show again".
const tutorialHints = {Hint.library, Hint.editor, Hint.market};

class HintStore {
  HintStore(this._prefs) : _none = false;

  /// Nothing is left to show: the default until main() opens the preferences.
  HintStore.none() : _prefs = null, _none = true;

  final bool _none;

  /// Null when preferences could not be opened: a hint then lasts for this
  /// session only.
  final SharedPreferences? _prefs;

  String _key(Hint h) => 'hintDone.${h.name}';

  bool done(Hint h) {
    if (_none) return true;
    try {
      return _prefs?.getBool(_key(h)) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> markDone(Hint h) async {
    try {
      await _prefs?.setBool(_key(h), true);
    } catch (_) {
      // Save failed: the hint is gone for this session only.
    }
  }

  Future<void> reset(Iterable<Hint> hints) async {
    try {
      for (final h in hints) {
        await _prefs?.remove(_key(h));
      }
    } catch (_) {
      // Remove failed: they show for this session only.
    }
  }
}
