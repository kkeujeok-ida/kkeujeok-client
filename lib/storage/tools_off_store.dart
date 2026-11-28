import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../model/tool_visibility.dart';

/// The ids of the tools turned off (spec/tool-visibility.md): a device setting.
class ToolsOffStore {
  ToolsOffStore(this._prefs);

  static const _key = 'toolsOff';

  final SharedPreferences? _prefs;

  /// A missing or broken value reads as "everything on".
  List<String> read() {
    try {
      return readOffList(jsonDecode(_prefs?.getString(_key) ?? '[]'));
    } catch (_) {
      return [];
    }
  }

  Future<void> write(List<String> off) async {
    try {
      await _prefs?.setString(_key, jsonEncode(off));
    } catch (_) {
      // Save failed: the notifier keeps the value for this session.
    }
  }
}
