import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'storage/language_store.dart';
import 'storage/hint_store.dart';
import 'storage/gesture_store.dart';
import 'storage/tool_size_store.dart';
import 'storage/left_handed_store.dart';
import 'storage/favorites_store.dart';
import 'storage/puck_pos_store.dart';
import 'storage/smooth_store.dart';
import 'storage/straighten_store.dart';
import 'storage/theme_store.dart';
import 'storage/toolbar_options_store.dart';
import 'storage/tools_off_store.dart';
import 'storage/new_note_defaults_store.dart';
import 'model/text_metrics.dart';
import 'storage/pen_slots_store.dart';
import 'storage/pressure_curve_store.dart';
import 'storage/last_view_store.dart';
import 'storage/session_hint.dart';
import 'sync/background_upload.dart';
import 'ui/account_gate.dart' show cleanStaleExports;
import 'render/tool_icons.dart';
import 'ui/app.dart';
import 'ui/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TextMetrics.load(); // advance widths for the text box layout
  await ToolIcons.load(); // the tool icon files (spec/tool-icon-svg.md)
  // Full screen by default: no status bar or navigation bar over the page. A
  // swipe from an edge shows them for a moment and they hide again.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    // Falls back to "follow system" for this session.
  }
  try {
    // The task that uploads when a network returns (Android WorkManager).
    await initBackgroundUpload();
  } catch (_) {
    // Uploads still run from the app's own triggers.
  }
  final container = ProviderContainer(
    overrides: [
      languageStoreProvider.overrideWithValue(LanguageStore(prefs)),
      themeStoreProvider.overrideWithValue(ThemeStore(prefs)),
      hintStoreProvider.overrideWithValue(HintStore(prefs)),
      leftHandedStoreProvider.overrideWithValue(LeftHandedStore(prefs)),
      puckPosStoreProvider.overrideWithValue(PuckPosStore(prefs)),
      lastViewStoreProvider.overrideWithValue(LastViewStore(prefs)),
      puckDwellStoreProvider.overrideWithValue(PuckDwellStore(prefs)),
      dockStyleStoreProvider.overrideWithValue(DockStyleStore(prefs)),
      favoritesStoreProvider.overrideWithValue(FavoritesStore(prefs)),
      gestureStoreProvider.overrideWithValue(GestureStore(prefs)),
      toolSizeStoreProvider.overrideWithValue(ToolSizeStore(prefs)),
      straightenStoreProvider.overrideWithValue(StraightenStore(prefs)),
      pressureCurveStoreProvider.overrideWithValue(PressureCurveStore(prefs)),
      smoothStoreProvider.overrideWithValue(SmoothStore(prefs)),
      newNoteDefaultsStoreProvider.overrideWithValue(
        NewNoteDefaultsStore(prefs),
      ),
      penSlotsStoreProvider.overrideWithValue(PenSlotsStore(prefs)),
      toolsOffStoreProvider.overrideWithValue(ToolsOffStore(prefs)),
      toolbarOptionsStoreProvider.overrideWithValue(ToolbarOptionsStore(prefs)),
      sessionHintProvider.overrideWithValue(SessionHint(prefs)),
    ],
  );
  container.read(pressureCurveProvider); // sets the curve drawing uses
  container.read(smoothProvider); // sets the smoothing drawing uses
  // Nothing is open when the process starts: the mark of a dead process goes
  // here, once, never at a later upload trigger.
  try {
    await container.read(openNoteProvider).clear();
  } catch (_) {
    // Not fatal: a stale mark only keeps one note from the background task.
  }
  // Exports of unsent notes a dead process left behind.
  try {
    await cleanStaleExports(await container.read(exportDirProvider)());
  } catch (_) {}
  runApp(UncontrolledProviderScope(container: container, child: const App()));
}
