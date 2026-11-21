import 'package:shared_preferences/shared_preferences.dart';

import '../model/eraser.dart';
import '../model/text_layout.dart';

/// Device-local eraser diameter and default size of new text boxes (set by the
/// brushSize gesture, spec/gestures.md). Never written to a note.
class ToolSizeStore {
  ToolSizeStore(this._prefs);

  final SharedPreferences? _prefs;

  double readEraser() {
    try {
      return roundEraserWidth(_prefs?.getDouble('eraserWidth')) ??
          eraserDefaultWidth;
    } catch (_) {
      return eraserDefaultWidth;
    }
  }

  double readText() {
    try {
      final v = _prefs?.getDouble('textSize');
      return v != null && v >= sizeMin && v <= sizeMax ? v : sizeDefault;
    } catch (_) {
      return sizeDefault;
    }
  }

  Future<void> writeEraser(double v) async {
    try {
      await _prefs?.setDouble('eraserWidth', v);
    } catch (_) {}
  }

  Future<void> writeText(double v) async {
    try {
      await _prefs?.setDouble('textSize', v);
    } catch (_) {}
  }
}
