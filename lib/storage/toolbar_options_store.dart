import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../model/toolbar_options.dart';

/// `toolbarOptions` (spec/toolbar-split.md): a device setting.
class ToolbarOptionsStore {
  ToolbarOptionsStore(this._prefs);

  static const _key = 'toolbarOptions';

  final SharedPreferences? _prefs;

  Map<String, dynamic> read() {
    try {
      return readToolbarOptions(jsonDecode(_prefs?.getString(_key) ?? 'null'));
    } catch (_) {
      return readToolbarOptions(null);
    }
  }

  Future<void> write(Map<String, dynamic> options) async {
    try {
      await _prefs?.setString(_key, jsonEncode(options));
    } catch (_) {
      // Save failed: the notifier keeps the value for this session.
    }
  }
}
