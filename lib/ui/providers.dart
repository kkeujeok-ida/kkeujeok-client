import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../drive/auth_gateway.dart';
import '../drive/drive_client.dart';
import '../drive/google_auth_gateway.dart';
import '../drive/http_drive_client.dart';
import '../drive/root_folder.dart';
import '../library/folder_service.dart';
import '../library/icon_sync.dart';
import '../library/library_sync.dart';
import '../library/trash_service.dart';
import '../library/library_rules.dart' show libraryRenameNote, librarySetCover;
import '../market/diary.dart' show diaryCover;
import '../model/split_pens.dart';
import '../model/toolbar_options.dart';
import '../model/custom_rules.dart' show userCoverPrefix;
import '../model/eraser.dart';
import 'laser.dart' show LaserColor, LaserMode, LaserSettings;
import '../model/gestures.dart';
import '../model/library_view.dart';
import '../model/page_view_mode.dart';
import '../model/ids.dart';
import '../model/note.dart';
import '../render/asset_images.dart' show AssetImages, StoredImages;
import '../model/pdf_rules.dart' show pdfImport;
import '../model/brush_preset.dart';
import '../model/pen.dart';
import '../model/pen_only.dart';
import '../model/pressure_curve.dart';
import '../storage/toolbar_options_store.dart';
import '../storage/pressure_curve_store.dart';
import '../model/puck_pos.dart';
import '../model/toolbar_pos.dart';
import '../ops/history.dart';
import '../ops/ops.dart';
import '../ops/ops.dart' as ops show createCanvas;
import '../storage/asset_store.dart';
import '../storage/image_intake.dart';
import '../storage/language_store.dart';
import '../storage/last_view_store.dart';
import '../storage/library_store.dart';
import '../storage/user_icon_store.dart';
import '../model/user_icon.dart';
import '../render/tool_icons.dart';
import '../model/tool_icon.dart' show ToolIcon;
import '../storage/new_note_defaults_store.dart';
import '../storage/note_data.dart';
import '../storage/note_store.dart';
import '../storage/pdf_intake.dart';
import '../storage/pen_slots_store.dart';
import '../storage/session_hint.dart';
import '../storage/user_assets.dart';
import '../storage/sync_info.dart' show SyncState;
import '../storage/sync_device_store.dart';
import '../sync/asset_sync.dart';
import '../sync/background_upload.dart';
import '../sync/conflict_notifier.dart';
import '../sync/merge_step.dart';
import '../sync/note_chain.dart';
import '../sync/note_receiver.dart';
import '../sync/note_uploader.dart';
import '../sync/open_note.dart';
import '../sync/sync_log.dart';
import '../sync/unsent.dart';
import '../storage/hint_store.dart';
import '../storage/gesture_store.dart';
import '../storage/tool_size_store.dart';
import '../storage/left_handed_store.dart';
import '../storage/favorites_store.dart';
import '../storage/tools_off_store.dart';
import '../model/tool_visibility.dart';
import '../storage/puck_pos_store.dart';
import '../model/favorites.dart';
import '../model/smooth.dart';
import '../storage/smooth_store.dart';
import '../storage/straighten_store.dart';
import '../storage/theme_store.dart';
import '../sync/thumbnail.dart';
import '../sync/upload_coordinator.dart';
import '../sync/version_history.dart';

/// Overridden in main() with the opened preferences.
final languageStoreProvider = Provider<LanguageStore>(
  (ref) => LanguageStore(null),
);

class LanguageNotifier extends Notifier<LanguageChoice> {
  @override
  LanguageChoice build() => ref.read(languageStoreProvider).read();

  Future<void> select(LanguageChoice choice) async {
    state = choice;
    await ref.read(languageStoreProvider).write(choice);
    await applyAppLocale(choice);
  }
}

final languageProvider = NotifierProvider<LanguageNotifier, LanguageChoice>(
  LanguageNotifier.new,
);

/// Overridden in main() with the opened preferences.
final themeStoreProvider = Provider<ThemeStore>((ref) => ThemeStore(null));

class ThemeNotifier extends Notifier<ThemeChoice> {
  @override
  ThemeChoice build() => ref.read(themeStoreProvider).read();

  Future<void> select(ThemeChoice choice) async {
    state = choice;
    await ref.read(themeStoreProvider).write(choice);
  }
}

final themeProvider = NotifierProvider<ThemeNotifier, ThemeChoice>(
  ThemeNotifier.new,
);

/// Overridden in main() with the opened preferences.
final pressureCurveStoreProvider = Provider<PressureCurveStore>(
  (ref) => PressureCurveStore(null),
);

/// The pressure curve (spec/pen-feel.md); drawing reads [pressureCurveInUse].
class PressureCurveNotifier extends Notifier<PressureCurve> {
  @override
  PressureCurve build() =>
      pressureCurveInUse = ref.read(pressureCurveStoreProvider).read();

  Future<void> set(PressureCurve c) async {
    state = pressureCurveInUse = c;
    await ref.read(pressureCurveStoreProvider).write(c);
  }
}

final pressureCurveProvider =
    NotifierProvider<PressureCurveNotifier, PressureCurve>(
      PressureCurveNotifier.new,
    );

/// Overridden in main() with the opened preferences.
final smoothStoreProvider = Provider<SmoothStore>((ref) => SmoothStore(null));

/// Stroke smoothing level (spec/pen-feel.md stroke.smooth); painting reads [smoothInUse].
class SmoothNotifier extends Notifier<int> {
  @override
  int build() => smoothInUse = ref.read(smoothStoreProvider).read();

  Future<void> set(int v) async {
    state = smoothInUse = v;
    await ref.read(smoothStoreProvider).write(v);
  }
}

final smoothProvider = NotifierProvider<SmoothNotifier, int>(
  SmoothNotifier.new,
);

/// Overridden in main() with the opened preferences.
final leftHandedStoreProvider = Provider<LeftHandedStore>(
  (ref) => LeftHandedStore(null),
);

/// Left-handed: popovers and menus open on the opposite side of their anchor.
class LeftHandedNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(leftHandedStoreProvider).read();

  Future<void> set(bool v) async {
    state = v;
    await ref.read(leftHandedStoreProvider).write(v);
  }
}

final leftHandedProvider = NotifierProvider<LeftHandedNotifier, bool>(
  LeftHandedNotifier.new,
);

/// Overridden in main() with the opened preferences.
final lastViewStoreProvider = Provider<LastViewStore>(
  (ref) => LastViewStore(null),
);

/// Overridden in main() with the opened preferences.
final puckPosStoreProvider = Provider<PuckPosStore>(
  (ref) => PuckPosStore(null),
);

/// Where the drawing puck was left; null = the default (spec/toolbar-draw.md).
class PuckPosNotifier extends Notifier<PuckPos?> {
  @override
  PuckPos? build() => ref.read(puckPosStoreProvider).read();

  Future<void> set(PuckPos? pos) async {
    state = pos;
    await ref.read(puckPosStoreProvider).write(pos);
  }
}

final puckPosProvider = NotifierProvider<PuckPosNotifier, PuckPos?>(
  PuckPosNotifier.new,
);

final puckDwellStoreProvider = Provider<PuckDwellStore>(
  (ref) => PuckDwellStore(null),
);

/// Seconds to stay on size / opacity before the edit state (0.3..1.5).
class PuckDwellNotifier extends Notifier<double> {
  @override
  double build() => ref.read(puckDwellStoreProvider).read();

  Future<void> set(double v) async {
    state = puckDwellClamp(v);
    await ref.read(puckDwellStoreProvider).write(state);
  }
}

final puckDwellProvider = NotifierProvider<PuckDwellNotifier, double>(
  PuckDwellNotifier.new,
);

final favoritesStoreProvider = Provider<FavoritesStore>(
  (ref) => FavoritesStore(null),
);

/// The starred note and folder ids of this device (spec/favorites.md).
class FavoritesNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(favoritesStoreProvider).read();

  void toggle(String id) {
    state = favoritesToggle(state, id);
    ref.read(favoritesStoreProvider).write(state);
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, List<String>>(
  FavoritesNotifier.new,
);

/// The sidebar's "Favorites" place: a pseudo folder id of [currentFolderProvider].
const favoritesFolderId = 'favorites!';

final dockStyleStoreProvider = Provider<DockStyleStore>(
  (ref) => DockStyleStore(null),
);

/// True when the puck replaces the toolbar; the family key is "is canvas".
class DockPuckNotifier extends Notifier<bool> {
  DockPuckNotifier(this.canvas);
  final bool canvas;

  @override
  bool build() => ref.read(dockStyleStoreProvider).readPuck(canvas: canvas);

  Future<void> set(bool puck) async {
    state = puck;
    await ref.read(dockStyleStoreProvider).write(canvas: canvas, puck: puck);
  }
}

final notePuckProvider = NotifierProvider<DockPuckNotifier, bool>(
  () => DockPuckNotifier(false),
);
final canvasPuckProvider = NotifierProvider<DockPuckNotifier, bool>(
  () => DockPuckNotifier(true),
);

/// Overridden in main() with the opened preferences.
final toolSizeStoreProvider = Provider<ToolSizeStore>(
  (ref) => ToolSizeStore(null),
);

/// Eraser diameter in pt (device-local, spec/erase.md).
class EraserWidthNotifier extends Notifier<double> {
  @override
  double build() => ref.read(toolSizeStoreProvider).readEraser();

  void set(double v) {
    state = v;
    ref.read(toolSizeStoreProvider).writeEraser(v);
  }
}

final eraserWidthProvider = NotifierProvider<EraserWidthNotifier, double>(
  EraserWidthNotifier.new,
);

/// Default size of NEW text boxes (device-local, spec/text.md).
class TextSizeNotifier extends Notifier<double> {
  @override
  double build() => ref.read(toolSizeStoreProvider).readText();

  void set(double v) {
    state = v;
    ref.read(toolSizeStoreProvider).writeText(v);
  }
}

final textSizeProvider = NotifierProvider<TextSizeNotifier, double>(
  TextSizeNotifier.new,
);

/// Overridden in main() with the opened preferences.
final gestureStoreProvider = Provider<GestureStore>(
  (ref) => GestureStore(null),
);

/// Gesture -> action table (spec/gestures.md), stored whole on every change.
class GestureBindingsNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => ref.read(gestureStoreProvider).read();

  /// Returns the gestures that lost the action (empty when none or invalid).
  List<String> assign(String gesture, String action) {
    final r = assignGesture(state, gesture, action);
    if (r.error != null) return const [];
    state = r.bindings;
    ref.read(gestureStoreProvider).write(state);
    return r.cleared;
  }

  void reset() {
    state = resolveGestures(null);
    ref.read(gestureStoreProvider).write(state);
  }
}

final gestureBindingsProvider =
    NotifierProvider<GestureBindingsNotifier, Map<String, String>>(
      GestureBindingsNotifier.new,
    );

/// Overridden in main() with the opened preferences.
final straightenStoreProvider = Provider<StraightenStore>(
  (ref) => StraightenStore(null),
);

/// Line straightening (spec/pen-feel.md pen.straighten), default on.
class StraightenNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(straightenStoreProvider).read();

  Future<void> set(bool v) async {
    state = v;
    await ref.read(straightenStoreProvider).write(v);
  }
}

final straightenProvider = NotifierProvider<StraightenNotifier, bool>(
  StraightenNotifier.new,
);

/// Overridden in main() with the opened preferences.
final hintStoreProvider = Provider<HintStore>((ref) => HintStore.none());

/// The hints still to show: a hint leaves for good once marked done.
class HintsNotifier extends Notifier<Set<Hint>> {
  @override
  Set<Hint> build() {
    final s = ref.read(hintStoreProvider);
    return {
      for (final h in Hint.values)
        if (!s.done(h)) h,
    };
  }

  void done(Hint h) {
    if (!state.contains(h)) return;
    state = {...state}..remove(h);
    ref.read(hintStoreProvider).markDone(h);
  }

  void replayTutorials() {
    state = {...state, ...tutorialHints};
    ref.read(hintStoreProvider).reset(tutorialHints);
  }
}

final hintsProvider = NotifierProvider<HintsNotifier, Set<Hint>>(
  HintsNotifier.new,
);

/// Web `/privacy` address from `--dart-define-from-file` (PRIVACY_URL).
final privacyUrlProvider = Provider<String>(
  (ref) => const String.fromEnvironment('PRIVACY_URL'),
);

/// Opens an address in the external browser; false when it could not.
final urlOpenerProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// The sign-in plugin behind its interface; widget tests override it.
/// Whether this device was signed in (a flag, never a token).
final sessionHintProvider = Provider<SessionHint>((ref) => SessionHint(null));

final authGatewayProvider = Provider<AuthGateway>(
  (ref) => GoogleAuthGateway(hint: ref.read(sessionHintProvider)),
);

/// The note data directory remover; tests point it at a temp directory.
final noteDataProvider = Provider<NoteData>((ref) => NoteData());

/// Per-device sync record (account tag, cached ids). Lives beside the notes
/// folder, so the log and this survive clearing the notes.
final syncDeviceStoreProvider = Provider<SyncDeviceStore>(
  (ref) => SyncDeviceStore(ref.read(noteDataProvider)),
);

/// The account (sub and e-mail) already written to the device record in this
/// process, so a save does not read the file again. Reset by disconnect.
class _AdoptedAccount {
  String? key;
}

final _adoptedAccountProvider = Provider<_AdoptedAccount>(
  (ref) => _AdoptedAccount(),
);

/// Every saved note tags the device with the signed-in account; a failure
/// never fails the save (NoteStore swallows it).
final noteStoreProvider = Provider<NoteStore>(
  (ref) => NoteStore(
    ref.read(noteDataProvider),
    onWrite: () async {
      final a = ref.read(authGatewayProvider).account;
      if (a == null) return; // also once disconnect has revoked
      final adopted = ref.read(_adoptedAccountProvider);
      final key = '${a.sub}\u0000${a.email}';
      if (adopted.key == key) return;
      final ok = await ref
          .read(syncDeviceStoreProvider)
          .adoptAccount(a.sub, a.email);
      if (ok) adopted.key = key;
    },
  ),
);

/// The local sync log. Kept when notes are cleared.
final syncLogProvider = Provider<SyncLog>(
  (ref) => SyncLog(ref.read(noteDataProvider).rootDir, DateTime.now),
);

/// Drive over HTTP; the token is asked from the gateway for every call.
final driveClientProvider = Provider<DriveClient>(
  (ref) => HttpDriveClient(
    httpClient: () => HttpClient(),
    token: ref.read(authGatewayProvider).accessToken,
  ),
);

final rootFolderServiceProvider = Provider<RootFolderService>(
  (ref) => RootFolderService(
    client: ref.read(driveClientProvider),
    device: ref.read(syncDeviceStoreProvider),
    notes: ref.read(noteStoreProvider),
    log: ref.read(syncLogProvider),
    account: () => ref.read(authGatewayProvider).account,
  ),
);

class RootFolderState {
  const RootFolderState(this.status, {this.errorClass, this.folderId});

  final RootStatus status;
  final String? errorClass;
  final String? folderId;
}

/// State of the Drive root folder for the library and the upload gate.
class RootFolderNotifier extends Notifier<RootFolderState> {
  int _gen = 0;
  DateTime? _lastCheck;

  @override
  RootFolderState build() {
    _gen++; // a run that started before a sign-in change is dropped
    ref.watch(authProvider.select((s) => s.phase == AuthPhase.signedIn));
    return const RootFolderState(RootStatus.idle);
  }

  /// First preparation, [다시 시도], and the foreground check. "Preparing"
  /// shows only when nothing usable is known yet, so a check on a ready
  /// root does not flash.
  Future<void> check() async {
    final s = state.status;
    _lastCheck = DateTime.now();
    return _run(
      (v) => v.checkRoot(),
      show: s == RootStatus.idle || s == RootStatus.failed,
    );
  }

  /// The foreground check: skipped when the last one was less than
  /// [rootCheckThrottleProvider] ago and the root is known (ready or
  /// missing); a ready root stays ready while it runs.
  Future<void> checkForeground() async {
    final s = state.status;
    final last = _lastCheck;
    if ((s == RootStatus.ready || s == RootStatus.missing) &&
        last != null &&
        DateTime.now().difference(last) < ref.read(rootCheckThrottleProvider)) {
      return;
    }
    return check();
  }

  /// [다시 로그인]: asks for the Drive permission again for the account
  /// already chosen, then checks the root once more when it was granted.
  /// True when the permission was granted.
  Future<bool> signInAgain() async {
    var outcome = AuthOutcome.networkError;
    try {
      outcome = await ref.read(authGatewayProvider).requestAccess();
    } catch (_) {}
    final granted = outcome == AuthOutcome.granted;
    if (ref.mounted && granted) await check();
    return granted;
  }

  /// [새로 만들기] of the missing-root dialog.
  Future<void> recreate() => _run((v) => v.recreate(), show: true);

  /// For uploads (Story 3.11) that got 404 or trashed on the root: checks
  /// again before anything is shown.
  Future<void> reportRootGone() => _run((v) => v.checkRoot(), show: false);

  Future<void> _run(
    Future<RootResult> Function(RootFolderService) call, {
    required bool show,
  }) async {
    final gen = _gen;
    if (show) state = const RootFolderState(RootStatus.preparing);
    final r = await call(ref.read(rootFolderServiceProvider));
    if (!ref.mounted || gen != _gen) return;
    state = RootFolderState(
      r.status,
      errorClass: r.errorClass,
      folderId: r.folderId,
    );
  }
}

/// Foreground re-checks closer together than this are skipped.
final rootCheckThrottleProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 30),
);

final rootFolderProvider =
    NotifierProvider<RootFolderNotifier, RootFolderState>(
      RootFolderNotifier.new,
    );

/// Uploads run only while the root is ready.
final uploadsAllowedProvider = Provider<bool>(
  (ref) => ref.watch(rootFolderProvider).status == RootStatus.ready,
);

/// The open editors, which merge a sync result into their own queue.
final mergeHostsProvider = Provider<MergeHosts>((ref) => MergeHosts());

/// Merges a version that is not ours against the queue state at commit time
/// (Story 3.3). A kept undo history forgets the pages a merge replaced.
final mergeStepProvider = Provider<MergeStep>(
  (ref) => QueueMergeStep(
    store: ref.read(noteStoreProvider),
    hosts: ref.read(mergeHostsProvider),
    onApplied: (noteId, merged, undoDrop) =>
        ref.read(noteHistoriesProvider)[noteId]?.adopt(merged, undoDrop),
  ),
);

/// The local notification of a conflict found in the background (Story 3.19).
final conflictNotifierProvider = Provider<ConflictNotifier>(
  (ref) => LocalConflictNotifier(),
);

/// False only while the device is known to be offline.
final networkProbeProvider = Provider<Future<bool> Function()>(
  (ref) => deviceOnline,
);

/// Asks WorkManager for a task that uploads when a network is there.
final backgroundSchedulerProvider = Provider<Future<void> Function()>(
  (ref) => scheduleBackgroundUpload,
);

/// The note the editor has open.
final openNoteProvider = Provider<OpenNote>(
  (ref) => OpenNote(ref.read(noteDataProvider).rootDir),
);

final uploadLeaseProvider = Provider<UploadLease>(
  (ref) => UploadLease(ref.read(noteDataProvider), DateTime.now),
);

/// One run per note at a time, shared by uploads and receives.
final noteChainProvider = Provider<NoteChain>((ref) => NoteChain());

/// Bytes of image assets on this device.
final assetStoreProvider = Provider<AssetStore>(
  (ref) => AssetStore(ref.read(noteDataProvider)),
);

/// Fetches the assets the open note lacks and knows which Drive holds.
final assetSyncProvider = Provider<AssetSync>((ref) {
  final s = AssetSync(
    store: ref.read(assetStoreProvider),
    drive: ref.read(driveClientProvider),
    online: ref.read(networkProbeProvider),
    allowed: () async => ref.read(uploadsAllowedProvider),
    sleep: Future<void>.delayed,
    jitter: Random().nextDouble,
  );
  final grounds = AssetImages.shared = StoredImages(
    ref.read(assetStoreProvider),
    s,
  );
  ref.onDispose(() {
    if (identical(AssetImages.shared, grounds)) AssetImages.shared = null;
    grounds.dispose();
    s.dispose();
  });
  return s;
});

/// The user covers and papers this device lists (Story 32.5).
final userAssetsProvider = Provider<UserAssets>(
  (ref) => UserAssets(ref.read(noteDataProvider), ref.read(assetStoreProvider)),
);

/// The list of one kind; invalidate it after an add or a remove.
final userAssetListProvider =
    FutureProvider.family<List<UserAsset>, CustomKind>(
      (ref, kind) => ref.read(userAssetsProvider).list(kind),
    );

/// The received items of the market (spec/market.md "Library record").
final libraryStoreProvider = Provider<LibraryStore>(
  (ref) => LibraryStore(ref.read(noteDataProvider)),
);

/// The records on this device; invalidate it after a receive.
final libraryRecordsProvider =
    FutureProvider.autoDispose<List<Map<String, Object?>>>(
      (ref) async => (await ref.read(libraryStoreProvider).read()).records,
    );

/// Sends the received items Drive does not have yet.
final librarySyncProvider = Provider<LibrarySync>(
  (ref) => LibrarySync(
    store: ref.read(libraryStoreProvider),
    drive: ref.read(driveClientProvider),
    device: ref.read(syncDeviceStoreProvider),
    assets: ref.read(assetStoreProvider),
    folderId: ref.read(folderServiceProvider).systemFolderId,
    allowed: () async => ref.read(uploadsAllowedProvider),
    online: ref.read(networkProbeProvider),
    onAssetConfirmed: ref.read(assetSyncProvider).markConfirmed,
    wantAssets: ref.read(assetSyncProvider).want,
  ),
);

/// The user icons and assignments on this device (spec/usericon.md).
final userIconStoreProvider = Provider<UserIconStore>(
  (ref) => UserIconStore(ref.read(noteDataProvider)),
);

/// Every icon there is and the assignments; what the tools draw follows it.
/// Invalidate it after a change of the user icons.
final userIconsProvider =
    FutureProvider.autoDispose<
      ({List<CatalogIcon> catalog, Assignments tools})
    >((ref) async {
      final records = await ref.watch(libraryRecordsProvider.future);
      final mine = await ref.read(userIconStoreProvider).read();
      final catalog = iconCatalog(mine.icons, records);
      final assigned = <String, ToolIcon>{};
      for (final MapEntry(key: id, value: e) in mine.tools.entries) {
        final builtIn = ToolIcons.of(id);
        for (final c in catalog) {
          if (c.sha256 == e['icon'] &&
              builtIn != null &&
              fitsViewBox(c.icon, builtIn.viewBox)) {
            assigned[id] = c.icon;
          }
        }
      }
      ToolIcons.assign(assigned);
      return (catalog: catalog, tools: mine.tools);
    });

final iconSyncProvider = Provider<IconSync>(
  (ref) => IconSync(
    store: ref.read(userIconStoreProvider),
    drive: ref.read(driveClientProvider),
    device: ref.read(syncDeviceStoreProvider),
    folderId: ref.read(folderServiceProvider).systemFolderId,
    allowed: () async => ref.read(uploadsAllowedProvider),
    online: ref.read(networkProbeProvider),
  ),
);

/// Tags the device with the signed-in account before account data is saved
/// without a note; false when it is another account's or cannot be written.
final adoptAccountProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    final a = ref.read(authGatewayProvider).account;
    return a == null ||
        await ref.read(syncDeviceStoreProvider).adoptAccount(a.sub, a.email);
  },
);

/// Gallery, camera and the format check of the image insert.
final imageIntakeProvider = Provider<ImageIntake>((ref) => PluginImageIntake());

final noteUploaderProvider = Provider<NoteUploader>(
  (ref) => NoteUploader(
    chain: ref.read(noteChainProvider),
    store: ref.read(noteStoreProvider),
    drive: ref.read(driveClientProvider),
    device: ref.read(syncDeviceStoreProvider),
    log: ref.read(syncLogProvider),
    merge: ref.read(mergeStepProvider),
    allowed: () async => ref.read(uploadsAllowedProvider),
    online: ref.read(networkProbeProvider),
    sleep: Future<void>.delayed,
    jitter: Random().nextDouble,
    thumbnail: (page, w, h) => renderThumbnail(
      page,
      w,
      h,
      readAsset: ref.read(assetStoreProvider).read,
    ),
    heartbeat: ref.read(uploadLeaseProvider).renew,
    assets: ref.read(assetStoreProvider),
    onAssetConfirmed: ref.read(assetSyncProvider).markConfirmed,
    parentFileId: ref.read(folderServiceProvider).parentFileId,
    trashbinFileId: ref.read(folderServiceProvider).trashbinFileId,
    parentIdOf: ref.read(folderServiceProvider).parentIdOf,
    forgetNote: ref.read(folderServiceProvider).forgetNote,
  ),
);

/// The folders of the library (Story 7.5): cache, queue and Drive calls.
final Provider<FolderService> folderServiceProvider = Provider<FolderService>(
  (ref) => FolderService(
    drive: ref.read(driveClientProvider),
    device: ref.read(syncDeviceStoreProvider),
    store: ref.read(noteStoreProvider),
    allowed: () async => ref.read(uploadsAllowedProvider),
    online: ref.read(networkProbeProvider),
    isOpen: (id) async => await ref.read(openNoteProvider).read() == id,
    log: ref.read(syncLogProvider),
    readLocalColors: ref.read(penSlotsStoreProvider).readFolderColors,
    dropLocalColors: ref.read(penSlotsStoreProvider).dropFolderColors,
    upload: (id) async {
      await ref.read(noteUploaderProvider).upload(id);
      final s = await ref.read(noteStoreProvider).readSync(id);
      return !(s.hasUnsent ||
          s.info.pendingVerify != null ||
          s.info.state == SyncState.conflict);
    },
  ),
);

/// The app trash (Story 14.2): Drive-only list, restore and purge.
final trashServiceProvider = Provider<TrashService>(
  (ref) => TrashService(
    drive: ref.read(driveClientProvider),
    device: ref.read(syncDeviceStoreProvider),
    folders: ref.read(folderServiceProvider),
  ),
);

/// The folder the library shows: `root` (the start), a folder id, or null =
/// "모든 노트". A folder that is gone from the tree counts as `root` (see
/// [effectiveFolderProvider]).
class CurrentFolderNotifier extends Notifier<String?> {
  @override
  String? build() => 'root';

  void select(String? id) => state = id;
}

final currentFolderProvider = NotifierProvider<CurrentFolderNotifier, String?>(
  CurrentFolderNotifier.new,
);

/// The visible folder tree. Built from the device record at once; a Drive
/// refresh follows when the root is ready and on every receive.
class FolderTreeNotifier extends AsyncNotifier<FolderView> {
  @override
  Future<FolderView> build() async {
    final ready = ref.watch(
      rootFolderProvider.select((s) => s.status == RootStatus.ready),
    );
    ref.watch(receiveStateProvider.select((r) => r.version));
    if (ready) unawaited(refresh());
    return _view();
  }

  Future<FolderView> _view() async {
    try {
      return await ref.read(folderServiceProvider).view();
    } catch (_) {
      return const FolderView();
    }
  }

  Future<void> _publish() async {
    final v = await _view();
    if (!ref.mounted) return;
    final before = state.value;
    state = AsyncData(v);
    // Which notes show, and in which folder, comes from the same tree. A note
    // list is read from disk again only when the set of hidden notes changed;
    // a plain move just retags the loaded entries.
    final lib = ref.read(libraryProvider.notifier);
    if (before == null ||
        before.hiddenNotes.length != v.hiddenNotes.length ||
        !before.hiddenNotes.containsAll(v.hiddenNotes)) {
      unawaited(lib.reload());
    } else {
      lib.retag(v);
    }
  }

  /// Sends what waits and reads Drive again; the old tree stays on failure.
  Future<void> refresh() async {
    // Received items wait for the same triggers: start, foreground, reconnect.
    unawaited(
      ref.read(librarySyncProvider).pull().then((read) {
        if (read && ref.mounted) ref.invalidate(libraryRecordsProvider);
      }),
    );
    unawaited(
      ref.read(iconSyncProvider).pull().then((read) {
        if (read && ref.mounted) ref.invalidate(userIconsProvider);
      }),
    );
    try {
      final service = ref.read(folderServiceProvider);
      await service.refresh();
      final n = await service.takeRevived();
      if (n > 0 && ref.mounted) ref.read(revivedNoticeProvider.notifier).bump();
    } catch (_) {}
    if (ref.mounted) await _publish();
  }

  Future<FolderResult> _act(
    Future<FolderResult> Function(FolderService s) f,
  ) async {
    final r = await f(ref.read(folderServiceProvider));
    if (ref.mounted) await _publish();
    return r;
  }

  Future<FolderResult> create(String name, String parentId) =>
      _act((s) => s.createFolder(name, parentId));

  Future<FolderResult> rename(String id, String name) =>
      _act((s) => s.renameFolder(id, name));

  Future<FolderResult> setColor(String id, int? color) =>
      _act((s) => s.setFolderColor(id, color));

  Future<FolderResult> move(String id, String parentId) =>
      _act((s) => s.moveFolder(id, parentId));

  Future<FolderResult> delete(String id) => _act((s) => s.deleteFolder(id));

  /// [되돌리기] of a folder delete: the queued move is dropped, or the folder
  /// is restored from the trash when it was sent already.
  Future<void> undoDelete(String id, TrashService trash) async {
    final service = ref.read(folderServiceProvider);
    if (!await service.cancelTrashFolder(id)) {
      try {
        await trash.restoreById(id, folder: true);
      } catch (_) {}
      await refresh();
      return;
    }
    if (ref.mounted) await _publish();
  }

  Future<FolderResult> undo(Map<String, Object?> inverse) =>
      _act((s) => s.undo(inverse));

  Future<FolderResult> moveNote(String noteId, String parentId) =>
      _act((s) => s.moveNote(noteId, parentId));
}

/// Counts notes a refresh revived because another device deleted them while
/// this one had unsent changes (the snackbar listens).
class RevivedNoticeNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final revivedNoticeProvider = NotifierProvider<RevivedNoticeNotifier, int>(
  RevivedNoticeNotifier.new,
);

final folderTreeProvider =
    AsyncNotifierProvider.autoDispose<FolderTreeNotifier, FolderView>(
      FolderTreeNotifier.new,
    );

/// [currentFolderProvider] when that folder still exists, else `root`
/// (null stays "모든 노트").
final effectiveFolderProvider = Provider.autoDispose<String?>((ref) {
  final cur = ref.watch(currentFolderProvider);
  final view = ref.watch(folderTreeProvider).value;
  if (cur == null || cur == 'root' || cur == favoritesFolderId) return cur;
  return view != null && view.has(cur) ? cur : 'root';
});

/// Receives remote changes (Story 3.13): app start, foreground, 20 s poll.
final Provider<NoteReceiver> noteReceiverProvider = Provider<NoteReceiver>((
  ref,
) {
  final r = NoteReceiver(
    store: ref.read(noteStoreProvider),
    drive: ref.read(driveClientProvider),
    device: ref.read(syncDeviceStoreProvider),
    log: ref.read(syncLogProvider),
    merge: ref.read(mergeStepProvider),
    hosts: ref.read(mergeHostsProvider),
    allowed: () async => ref.read(uploadsAllowedProvider),
    online: ref.read(networkProbeProvider),
    account: () => ref.read(authGatewayProvider).account,
    sleep: Future<void>.delayed,
    jitter: Random().nextDouble,
    chain: ref.read(noteChainProvider),
    flushOpen: () async =>
        await ref.read(uploadCoordinatorProvider).flushOpen?.call(),
    uploadNote: (id) => ref.read(uploadCoordinatorProvider).noteClosed(id),
  );
  ref.onDispose(r.dispose);
  return r;
});

/// The receiver's state for the library and the editor.
class ReceiveStateNotifier extends Notifier<ReceiveState> {
  @override
  ReceiveState build() {
    final r = ref.watch(noteReceiverProvider);
    void follow() {
      if (ref.mounted) state = r.state.value;
    }

    r.state.addListener(follow);
    ref.onDispose(() => r.state.removeListener(follow));
    return r.state.value;
  }
}

final receiveStateProvider =
    NotifierProvider<ReceiveStateNotifier, ReceiveState>(
      ReceiveStateNotifier.new,
    );

/// Upload triggers: note closed, background, app start, foreground.
final uploadCoordinatorProvider = Provider<UploadCoordinator>(
  (ref) => UploadCoordinator(
    store: ref.read(noteStoreProvider),
    uploader: ref.read(noteUploaderProvider),
    openNote: ref.read(openNoteProvider),
    lease: ref.read(uploadLeaseProvider),
    log: ref.read(syncLogProvider),
    allowed: () async => ref.read(uploadsAllowedProvider),
    online: ref.read(networkProbeProvider),
    schedule: ref.read(backgroundSchedulerProvider),
    receive: () => ref.read(noteReceiverProvider).check(),
    syncNotice: ref.read(conflictNotifierProvider).syncing,
  ),
);

/// The restore procedure of the version history (Story 3.24).
final versionRestorerProvider = Provider<VersionRestorer>(
  (ref) => VersionRestorer(
    drive: ref.read(driveClientProvider),
    store: ref.read(noteStoreProvider),
    coordinator: ref.read(uploadCoordinatorProvider),
  ),
);

/// Hands an exported log file to the system share sheet.
final logSharerProvider = Provider<Future<void> Function(File)>(
  (ref) =>
      (file) => SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/x-ndjson')],
        ),
      ),
);

final appVersionProvider = Provider<Future<String> Function()>(
  (ref) =>
      () async => (await PackageInfo.fromPlatform()).version,
);

/// The short commit hash of the build, for the sync log header: pass
/// `--dart-define=BUILD_ID=$(git rev-parse --short HEAD)` (spec sync-log).
final buildIdProvider = Provider<Future<String> Function()>(
  (ref) =>
      () async =>
          const String.fromEnvironment('BUILD_ID', defaultValue: 'unknown'),
);

/// The app's build number (pubspec `+N`), for the sync log header.
final buildNumberProvider = Provider<Future<String> Function()>(
  (ref) =>
      () async => (await PackageInfo.fromPlatform()).buildNumber,
);

/// Hands exported note files to the system share sheet (its targets include
/// saving to a chosen place).
final noteFilesSharerProvider = Provider<Future<void> Function(List<File>)>(
  (ref) =>
      (files) => SharePlus.instance.share(
        ShareParams(
          files: [
            for (final f in files)
              XFile(f.path, mimeType: 'application/octet-stream'),
          ],
        ),
      ),
);

/// Saves an exported file on the device (Story 55.2): the system save dialog,
/// in Downloads first. True when saved, false when the person cancelled; throws
/// when the save fails.
final deviceSaverProvider =
    Provider<Future<bool> Function(File file, String mime)>(
      (ref) => (file, mime) async {
        final uri = await FilePicker.saveFile(
          fileName: file.uri.pathSegments.last,
          bytes: await file.readAsBytes(),
          mimeType: mime,
        );
        return uri != null;
      },
    );

/// Hands an exported PDF to the system share sheet (Story 8.2).
final pdfSharerProvider = Provider<Future<void> Function(File)>(
  (ref) =>
      (file) => SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')]),
      ),
);

/// Hands an exported canvas PNG to the system share sheet (Story 33.6).
final pngSharerProvider = Provider<Future<void> Function(File)>(
  (ref) =>
      (file) => SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
      ),
);

/// The notes with changes Drive does not have; null = could not check.
final unsentIdsProvider = Provider<Future<List<String>?> Function()>(
  (ref) =>
      () => unsentNoteIds(ref.read(noteStoreProvider)),
);

/// Erases every local copy of the notes and the device record (account tag,
/// cached ids). False, with the device record kept, when the notes cannot be
/// deleted. The sync log stays.
final discardLocalDataProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    try {
      await ref.read(noteDataProvider).clear();
    } catch (_) {
      return false;
    }
    ToolIcons.assign(const {});
    ref.read(noteHistoriesProvider).clear();
    ref.read(_adoptedAccountProvider).key = null;
    final device = ref.read(syncDeviceStoreProvider);
    await device.clear(); // swallows a failed delete, so look again
    try {
      return (await device.read()).sub == null;
    } catch (_) {
      return false;
    }
  },
);

/// Where the exported log is written before sharing.
final exportDirProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

/// Undo/redo history per note id, for this app process only (never written
/// to disk), so it survives moving between notes.
final noteHistoriesProvider = Provider<Map<String, History>>((ref) => {});

/// Overridden in main() with the opened preferences.
final newNoteDefaultsStoreProvider = Provider<NewNoteDefaultsStore>(
  (ref) => NewNoteDefaultsStore(null),
);

/// Overridden in main() with the opened preferences.
final penSlotsStoreProvider = Provider<PenSlotsStore>(
  (ref) => PenSlotsStore(null),
);

/// Overridden in main() with the opened preferences.
final toolsOffStoreProvider = Provider<ToolsOffStore>(
  (ref) => ToolsOffStore(null),
);

/// The ids of the tools turned off: a device setting, stored at once.
class ToolsOffNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(toolsOffStoreProvider).read();

  void set(String id, bool off) {
    state = setToolOff(state, id, off);
    ref.read(toolsOffStoreProvider).write(state);
  }
}

final toolsOffProvider = NotifierProvider<ToolsOffNotifier, List<String>>(
  ToolsOffNotifier.new,
);

/// Overridden in main() with the opened preferences.
final toolbarOptionsStoreProvider = Provider<ToolbarOptionsStore>(
  (ref) => ToolbarOptionsStore(null),
);

/// Toolbar style and tool area (spec/toolbar-split.md `toolbar.options`).
class ToolbarOptionsNotifier extends Notifier<Map<String, dynamic>> {
  @override
  Map<String, dynamic> build() => ref.read(toolbarOptionsStoreProvider).read();

  void setStyle(String style) => _put({...state, 'style': style});

  /// Sets the tool area of the current style only.
  void setToolArea(String mode) => _put({
    ...state,
    'toolArea': {...state['toolArea'] as Map, state['style']: mode},
  });

  void _put(Map<String, dynamic> next) {
    state = readToolbarOptions(next);
    ref.read(toolbarOptionsStoreProvider).write(state);
  }
}

final toolbarOptionsProvider =
    NotifierProvider<ToolbarOptionsNotifier, Map<String, dynamic>>(
      ToolbarOptionsNotifier.new,
    );

/// The split toolbar's pens, selection and color cells, stored at once.
class SplitPensNotifier extends Notifier<Map<String, dynamic>> {
  @override
  Map<String, dynamic> build() => ref
      .read(penSlotsStoreProvider)
      .readSplitPensState(ref.read(penPaletteProvider));

  void _put(Map<String, dynamic> next) {
    state = next;
    ref.read(penSlotsStoreProvider).writeSplitPensState(next);
  }

  /// A `pen.splitOps` op.
  void apply(Map<String, Object?> op) => _put(applySplitOp(state, op));

  /// A picked color for the current pen; the cells stay as they are.
  void setColor(String hex) {
    final pens = [...state['pens'] as List];
    final i = state['selected'] as int;
    pens[i] = {...pens[i] as Map, 'color': hex.toLowerCase()};
    _put({...state, 'pens': pens});
  }

  /// The settings of pen [index] the pen popover writes; color and widths stay.
  void setSettings(int index, Pen pen) {
    final pens = [...state['pens'] as List];
    if (index < 0 || index >= pens.length) return;
    final next = {...pens[index] as Map, 'usePressure': pen.usePressure};
    for (final (key, value) in [
      ('brush', pen.brush),
      ('lineMode', pen.lineMode ? true : null),
      ('market', pen.market),
    ]) {
      value == null ? next.remove(key) : next[key] = value;
    }
    _put({...state, 'pens': pens..[index] = next});
  }

  /// Undoes a `deletePen`: [pen] back at [index], with the selection it had.
  void restore(int index, Map pen, int selected) {
    final pens = [...state['pens'] as List];
    if (pens.length >= maxSplitPens) return;
    pens.insert(index.clamp(0, pens.length), pen);
    _put({
      ...state,
      'pens': pens,
      'selected': selected.clamp(0, pens.length - 1),
    });
  }
}

final splitPensProvider =
    NotifierProvider<SplitPensNotifier, Map<String, dynamic>>(
      SplitPensNotifier.new,
    );

/// Index of the selected pen slot: session state, never stored.
class SelectedPenSlotNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void set(int i) => state = i;
}

final selectedPenSlotProvider = NotifierProvider<SelectedPenSlotNotifier, int>(
  SelectedPenSlotNotifier.new,
);

/// The pen slots the toolbar and the editor share. Every change is stored at
/// once; a failed save keeps the list for this session.
class PenSlotsNotifier extends Notifier<List<Pen>> {
  @override
  List<Pen> build() => ref.read(penSlotsStoreProvider).read();

  int get _sel => ref.read(selectedPenSlotProvider);

  void _select(int i) => ref.read(selectedPenSlotProvider.notifier).set(i);

  Future<void> _put(List<Pen> next) {
    state = next;
    return ref.read(penSlotsStoreProvider).write(next);
  }

  /// Applies at once; the next stroke uses it.
  Future<void> setUsePressure(int index, bool value) =>
      _edit(index, (p) => p.withUsePressure(value));

  Future<void> setLineMode(int index, bool value) =>
      _edit(index, (p) => p.withLineMode(value));

  Future<void> _edit(int index, Pen Function(Pen) f) async {
    if (index < 0 || index >= state.length) return;
    await _put([...state]..[index] = f(state[index]));
  }

  Future<void> setColor(int index, String hex) =>
      _edit(index, (p) => p.withColor(hex.toLowerCase()));

  Future<void> setWidth(int index, double v) =>
      _edit(index, (p) => p.withWidth(v));

  Future<void> applyPreset(int index, BrushPreset p) =>
      _edit(index, (pen) => applyBrushPreset(pen, p));

  /// A received brush as the slot's tool: its settings, and which one it is.
  Future<void> pickReceived(int index, BrushPreset p) =>
      _edit(index, (pen) => applyBrushPreset(pen, p).withMarket(p.id));

  Future<void> setBrush(int index, Map<String, Object?>? brush) =>
      _edit(index, (p) => p.withBrush(brush));

  Future<void> setTool(int index, String tool) =>
      _edit(index, (p) => p.withTool(tool));

  void select(int i) {
    if (i >= 0 && i < state.length) _select(i);
  }

  /// Appends a copy of the selected slot and selects it. Returns its index.
  int add() {
    final i = state.length;
    // A fresh object: the toolbar keys slots by identity.
    final src = state[_sel.clamp(0, i - 1)];
    _put([...state, src.withUsePressure(src.usePressure)]);
    _select(i);
    return i;
  }

  /// Appends the default slot of [kind] and selects it.
  void addDefault(String kind) {
    final i = state.length, d = defaultPenOf(kind);
    _put([...state, d.withUsePressure(d.usePressure)]);
    _select(i);
  }

  /// [to] is the index the slot ends up at. The same slot stays selected.
  void move(int from, int to) {
    if (from == to || from < 0 || to < 0) return;
    if (from >= state.length || to >= state.length) return;
    final sel = _sel;
    final next = [...state];
    next.insert(to, next.removeAt(from));
    _select(
      sel == from
          ? to
          : (from < sel && to >= sel)
          ? sel - 1
          : (from > sel && to <= sel)
          ? sel + 1
          : sel,
    );
    _put(next);
  }

  /// Removes slot [i] and returns it with the selection it had; null when it
  /// is the last slot. A removed selected slot hands the selection to the next.
  ({Pen pen, int selected})? remove(int i) {
    if (state.length <= 1 || i < 0 || i >= state.length) return null;
    final sel = _sel, pen = state[i];
    final next = [...state]..removeAt(i);
    _select(sel > i ? sel - 1 : sel.clamp(0, next.length - 1));
    _put(next);
    return (pen: pen, selected: sel);
  }

  /// Puts a removed slot back at [i] and restores the selection.
  void restore(int i, Pen pen, int selected) {
    final at = i.clamp(0, state.length);
    _put([...state]..insert(at, pen));
    _select(selected.clamp(0, state.length - 1));
  }
}

/// The split pens seen as slots: overrides [penSlotsProvider] around the pen
/// popover, so it and its side panels edit a split pen (spec/toolbar-split.md).
class SplitPenSlotsNotifier extends PenSlotsNotifier {
  @override
  List<Pen> build() => [
    for (final p in ref.watch(splitPensProvider)['pens'] as List)
      splitPenOf(p as Map),
  ];

  SplitPensNotifier get _split => ref.read(splitPensProvider.notifier);

  Pen _at(int i) =>
      splitPenOf((ref.read(splitPensProvider)['pens'] as List)[i] as Map);

  @override
  Future<void> _edit(int index, Pen Function(Pen) f) async {
    if (index < 0 || index >= state.length) return;
    _split.setSettings(index, f(_at(index)));
  }

  @override
  Future<void> setTool(int index, String tool) async {
    _split
      ..apply({'type': 'selectPen', 'index': index})
      ..apply({'type': 'setKind', 'tool': tool});
  }

  @override
  Future<void> applyPreset(int index, BrushPreset p) => _pick(index, p, null);

  @override
  Future<void> pickReceived(int index, BrushPreset p) => _pick(index, p, p.id);

  Future<void> _pick(int index, BrushPreset p, String? market) async {
    await setTool(index, p.tool);
    await _edit(
      index,
      (pen) => Pen(
        tool: pen.tool,
        color: pen.color,
        width: pen.width,
        usePressure: p.usePressure,
        brush: p.brush,
        lineMode: pen.lineMode,
        market: market,
      ),
    );
  }
}

final penSlotsProvider = NotifierProvider<PenSlotsNotifier, List<Pen>>(
  PenSlotsNotifier.new,
);

/// The shape tool's own pen: color, width and opacity, independent of the pen
/// slots. A device setting, stored at once.
class ShapePenNotifier extends Notifier<Pen> {
  @override
  Pen build() => ref.read(penSlotsStoreProvider).readShapePen();

  void _put(Pen p) {
    state = p;
    ref.read(penSlotsStoreProvider).writeShapePen(p);
  }

  void setColor(String hex) => _put(state.withColor(hex.toLowerCase()));

  void setWidth(double v) => _put(state.withWidth(v));

  void setBrush(Map<String, Object?>? b) => _put(state.withBrush(b));
}

final shapePenProvider = NotifierProvider<ShapePenNotifier, Pen>(
  ShapePenNotifier.new,
);

/// The paint bucket's own color, independent of every pen. A device setting,
/// stored at once.
class FillColorNotifier extends Notifier<String> {
  @override
  String build() => ref.read(penSlotsStoreProvider).readFillColor();

  void set(String hex) {
    state = hex.toLowerCase();
    ref.read(penSlotsStoreProvider).writeFillColor(state);
  }
}

final fillColorProvider = NotifierProvider<FillColorNotifier, String>(
  FillColorNotifier.new,
);

/// Recent pen colors, newest first, at most 6, shared by both tools.
class RecentPenColorsNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(penSlotsStoreProvider).readRecent();

  void useColor(String hex) {
    final h = hex.toLowerCase();
    state = [
      h,
      ...state.where((c) => c != h),
    ].take(PenSlotsStore.maxRecent).toList();
    ref.read(penSlotsStoreProvider).writeRecent(state);
  }
}

final recentPenColorsProvider =
    NotifierProvider<RecentPenColorsNotifier, List<String>>(
      RecentPenColorsNotifier.new,
    );

/// Eraser mode and auto-return: a device setting, stored at once.
class EraserSettingsNotifier extends Notifier<EraserSettings> {
  @override
  EraserSettings build() => ref.read(penSlotsStoreProvider).readEraser();

  void _put(EraserSettings s) {
    state = s;
    ref.read(penSlotsStoreProvider).writeEraser(s);
  }

  void setMode(EraserMode m) => _put(state.copyWith(mode: m));

  void setReturnToPen(bool v) => _put(state.copyWith(returnToPen: v));
}

final eraserSettingsProvider =
    NotifierProvider<EraserSettingsNotifier, EraserSettings>(
      EraserSettingsNotifier.new,
    );

/// Laser mode and color: a device setting, stored at once.
class LaserSettingsNotifier extends Notifier<LaserSettings> {
  @override
  LaserSettings build() => ref.read(penSlotsStoreProvider).readLaser();

  void _put(LaserSettings s) {
    state = s;
    ref.read(penSlotsStoreProvider).writeLaser(s);
  }

  void setMode(LaserMode m) => _put(state.copyWith(mode: m));

  void setColor(LaserColor c) => _put(state.copyWith(color: c));
}

final laserSettingsProvider =
    NotifierProvider<LaserSettingsNotifier, LaserSettings>(
      LaserSettingsNotifier.new,
    );

/// Where the pen toolbar sits: a device setting, stored at once.
class ToolbarPosNotifier extends Notifier<ToolbarPos> {
  @override
  ToolbarPos build() => ref.read(penSlotsStoreProvider).readToolbar();

  void set(ToolbarPos pos) {
    state = pos;
    ref.read(penSlotsStoreProvider).writeToolbar(pos);
  }
}

final toolbarPosProvider = NotifierProvider<ToolbarPosNotifier, ToolbarPos>(
  ToolbarPosNotifier.new,
);

/// How pages are laid out: a device setting, stored at once.
class PageViewModeNotifier extends Notifier<PageViewMode> {
  @override
  PageViewMode build() => ref.read(penSlotsStoreProvider).readViewMode();

  void set(PageViewMode m) {
    state = m;
    ref.read(penSlotsStoreProvider).writeViewMode(m);
  }
}

final pageViewModeProvider =
    NotifierProvider<PageViewModeNotifier, PageViewMode>(
      PageViewModeNotifier.new,
    );

/// "Write with pen only": a device setting, stored at once.
class PenOnlyNotifier extends Notifier<PenOnlyMode> {
  @override
  PenOnlyMode build() => ref.read(penSlotsStoreProvider).readPenOnly();

  void select(PenOnlyMode m) {
    state = m;
    ref.read(penSlotsStoreProvider).writePenOnly(m);
  }
}

final penOnlyProvider = NotifierProvider<PenOnlyNotifier, PenOnlyMode>(
  PenOnlyNotifier.new,
);

/// "One-finger scroll" (spec/gestures.md): a device setting, default on.
class OneFingerScrollNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(penSlotsStoreProvider).readOneFingerScroll();

  void set(bool v) {
    state = v;
    ref.read(penSlotsStoreProvider).writeOneFingerScroll(v);
  }
}

final oneFingerScrollProvider = NotifierProvider<OneFingerScrollNotifier, bool>(
  OneFingerScrollNotifier.new,
);

/// "Tools shown at once" on the toolbar: a device setting, stored at once.
class VisibleToolsNotifier extends Notifier<int> {
  @override
  int build() => ref.read(penSlotsStoreProvider).readVisibleTools();

  void set(int n) {
    state = PenSlotsStore.clampVisibleTools(n);
    ref.read(penSlotsStoreProvider).writeVisibleTools(state);
  }
}

final visibleToolsProvider = NotifierProvider<VisibleToolsNotifier, int>(
  VisibleToolsNotifier.new,
);

/// The note list's layout and size: a device setting, stored at once.
class LibraryViewNotifier extends Notifier<LibraryView> {
  @override
  LibraryView build() => ref.read(penSlotsStoreProvider).readLibraryView();

  void set(LibraryView v) {
    state = v;
    ref.read(penSlotsStoreProvider).writeLibraryView(v);
  }
}

final libraryViewProvider = NotifierProvider<LibraryViewNotifier, LibraryView>(
  LibraryViewNotifier.new,
);

/// The palettes of the pen and the highlighter ([tool] -> `#rrggbb` list): a
/// device setting, stored at once.
class PenPaletteNotifier extends Notifier<Map<String, List<String>>> {
  @override
  Map<String, List<String>> build() {
    final store = ref.read(penSlotsStoreProvider);
    return {
      for (final t in const ['pen', 'highlighter', 'sticky'])
        t: store.readPalette(t),
    };
  }

  /// An invalid list (empty, over 18, duplicates) is ignored.
  void set(String tool, List<String> colors) {
    if (PenSlotsStore.validPalette(colors) == null) return;
    state = {...state, tool: colors};
    ref.read(penSlotsStoreProvider).writePalette(tool, colors);
  }

  void reset(String tool) {
    state = {...state, tool: PenSlotsStore.defaultPalette(tool)};
    ref.read(penSlotsStoreProvider).writePalette(tool, null);
  }
}

final penPaletteProvider =
    NotifierProvider<PenPaletteNotifier, Map<String, List<String>>>(
      PenPaletteNotifier.new,
    );

/// A stylus was seen on this device: kept whatever the setting says.
class StylusSeenNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(penSlotsStoreProvider).readStylusSeen();

  void mark() {
    if (state) return;
    state = true;
    ref.read(penSlotsStoreProvider).writeStylusSeen(true);
  }
}

final stylusSeenProvider = NotifierProvider<StylusSeenNotifier, bool>(
  StylusSeenNotifier.new,
);

/// One row of the library: a readable note, or one that cannot be opened
/// ([note] null).
class LibraryEntry {
  const LibraryEntry(this.noteId, this.note, this.editedAt, {this.folderId});

  final String noteId;
  final Note? note;

  /// The folder of the note (`library.tree`); null = the top level.
  final String? folderId;

  /// Latest page `editedAt`; null when no page has a readable date.
  final DateTime? editedAt;

  bool get readable => note != null;
}

/// Never throws: a missing, non-string or unparseable `editedAt` is skipped.
DateTime? _lastEdited(Note n) {
  DateTime? latest;
  for (final p in n.pages) {
    final v = p['editedAt'];
    final t = v is String ? DateTime.tryParse(v) : null;
    if (t != null && (latest == null || t.isAfter(latest))) latest = t;
  }
  return latest;
}

int _rank(LibraryEntry e) => !e.readable ? 2 : (e.editedAt == null ? 1 : 0);

/// Newest edit first, equal dates by noteId descending; readable notes
/// without a date after those with one; unreadable last.
int _compare(LibraryEntry a, LibraryEntry b) {
  final r = _rank(a).compareTo(_rank(b));
  if (r != 0) return r;
  final c = a.editedAt == null ? 0 : b.editedAt!.compareTo(a.editedAt!);
  return c != 0 ? c : b.noteId.compareTo(a.noteId);
}

class LibraryNotifier extends AsyncNotifier<List<LibraryEntry>> {
  @override
  Future<List<LibraryEntry>> build() => _load();

  Future<List<LibraryEntry>> _load() async {
    final store = ref.read(noteStoreProvider);
    final rows = await store.list();
    // The one point where the library is filtered (spec `library.tree`).
    var tree = const FolderView();
    try {
      tree = await ref.read(folderServiceProvider).view();
    } catch (_) {}
    final shown = [
      for (final r in rows)
        if (!tree.hiddenNotes.contains(r.noteId)) r,
    ];
    final trashed = await Future.wait([
      for (final r in shown)
        store.readInfo(r.noteId).then((i) => i.pendingTrash),
    ]);
    return [
      for (var i = 0; i < shown.length; i++)
        // Story 7.7: a deleted note waiting to be trashed is not shown.
        if (!trashed[i])
          LibraryEntry(
            shown[i].noteId,
            shown[i].result.note,
            shown[i].result.note == null
                ? null
                : _lastEdited(shown[i].result.note!),
            folderId: tree.noteFolder[shown[i].noteId],
          ),
    ]..sort(_compare);
  }

  /// Sets each loaded entry's folder from [tree] without reading any file;
  /// nothing is published when no folder changed.
  void retag(FolderView tree) {
    final cur = state.value;
    if (cur == null) return;
    var changed = false;
    final next = [
      for (final e in cur)
        if (e.folderId == tree.noteFolder[e.noteId])
          e
        else ...[
          () {
            changed = true;
            return LibraryEntry(
              e.noteId,
              e.note,
              e.editedAt,
              folderId: tree.noteFolder[e.noteId],
            );
          }(),
        ],
    ];
    if (changed) state = AsyncData(next);
  }

  /// Reads the folder again; keeps the old list when that fails, and stays
  /// in the error state when there never was one.
  Future<void> reload() async {
    if (!state.hasValue) state = const AsyncLoading();
    try {
      final list = await _load();
      if (ref.mounted) state = AsyncData(list);
    } catch (e, st) {
      if (ref.mounted && !state.hasValue) state = AsyncError(e, st);
    }
  }

  /// Story 7.7 `library.renameNote`: the new title goes into the working
  /// copy (`metaRev`, `metaSeq` renewed), so the note is pending and its
  /// next upload renames the Drive file. Returns false for an unchanged
  /// title; throws [NoteSaveException] when it cannot be saved.
  Future<bool> rename(String noteId, String title) async {
    final store = ref.read(noteStoreProvider);
    final note = (await store.read(noteId))?.note;
    if (note == null) throw NoteSaveException('no such note');
    final current = state.value ?? await _load();
    final r = libraryRenameNote({
      'note': note.copyJson(),
      'op': {'op': 'renameNote', 'title': title},
      'existingTitles': [
        for (final e in current)
          if (e.note != null && e.noteId != noteId) e.note!.title,
      ],
      'ctx': {
        'rev': newId(),
        'lastSeenRemoteSeq': (await store.readSync(noteId))
            .info
            .lastSeenRemoteSeq,
      },
    });
    if (r['error'] != null) throw NoteSaveException('${r['error']}');
    if (r['inverse'] == null) return false;
    await store.write(Note.trusted((r['note'] as Map).cast<String, dynamic>()));
    if (ref.mounted) await reload();
    unawaited(ref.read(uploadCoordinatorProvider).noteClosed(noteId));
    return true;
  }

  /// Story 7.3 `library.setCover`: like [rename], for `meta.coverId` (null
  /// removes it). Returns false when the cover is already that value.
  Future<bool> setCover(String noteId, String? coverId) async {
    final store = ref.read(noteStoreProvider);
    final note = (await store.read(noteId))?.note;
    if (note == null) throw NoteSaveException('no such note');
    final r = librarySetCover({
      'note': note.copyJson(),
      'op': {'op': 'setCover', 'coverId': coverId},
      'ctx': {
        'rev': newId(),
        'lastSeenRemoteSeq': (await store.readSync(noteId))
            .info
            .lastSeenRemoteSeq,
      },
    });
    if (r['error'] != null) throw NoteSaveException('${r['error']}');
    if (r['inverse'] == null) return false;
    await store.write(Note.trusted((r['note'] as Map).cast<String, dynamic>()));
    if (ref.mounted) await reload();
    unawaited(ref.read(uploadCoordinatorProvider).noteClosed(noteId));
    return true;
  }

  /// Creates, saves and lists a one-page note. Throws [NoteSaveException];
  /// nothing is stored and the defaults stay as they were in that case.
  Future<Note> create({
    required String title,
    required String background,
    required String orientation,
    String paper = 'white',
    String? coverId,
    String? customPaper,
  }) async {
    final current = state.value ?? await _load();
    final r = createNote(
      title: title,
      existingTitles: [
        for (final e in current)
          if (e.note != null) e.note!.title,
      ],
      background: background,
      orientation: orientation,
      paper: paper,
      noteId: newId(),
      pageId: newId(),
      pageRev: newId(),
      metaRev: newId(),
      orderRev: newId(),
      now: canonicalNow(DateTime.now()),
      editedBy: deviceEditedBy,
      coverId: coverId,
    );
    var note = r.note;
    if (note == null) throw NoteSaveException(r.error ?? 'could not create');
    if (customPaper != null) {
      // A user paper: the first page's ground is the image (spec/custom.md).
      final json = note.copyJson();
      ((json['pages'] as List).first as Map<String, dynamic>)['background'] = {
        'type': 'custom',
        'asset': customPaper,
      };
      note = Note.trusted(json);
    }
    await ref.read(noteStoreProvider).write(note);
    // A user paper is not a default: the pattern and color stay as chosen.
    await ref
        .read(newNoteDefaultsStoreProvider)
        .write(background: background, orientation: orientation, paper: paper);
    await _place(note, current);
    return note;
  }

  /// Story 33.2: creates, saves and lists a one-page canvas (spec
  /// `canvas.create`). Throws [NoteSaveException].
  Future<Note> createCanvas({
    required String title,
    required int width,
    required int height,
    required Object background,
  }) async {
    final current = state.value ?? await _load();
    final r = ops.createCanvas(
      title: title,
      existingTitles: [
        for (final e in current)
          if (e.note != null) e.note!.title,
      ],
      width: width,
      height: height,
      background: background,
      noteId: newId(),
      pageId: newId(),
      pageRev: newId(),
      metaRev: newId(),
      orderRev: newId(),
      now: canonicalNow(DateTime.now()),
      editedBy: deviceEditedBy,
    );
    final note = r.note;
    if (note == null) throw NoteSaveException(r.error ?? 'could not create');
    await ref.read(noteStoreProvider).write(note);
    await _place(note, current);
    return note;
  }

  /// Story 67.3: a new note from the received diary [record] (spec/market.md
  /// "New note from a diary"). False without the PDF bytes: nothing is made.
  Future<bool> createFromDiary(Map<String, Object?> record) async {
    final hash = (record['assets'] as List).first as String;
    final assets = ref.read(assetStoreProvider);
    var path = await assets.pdfPath(hash);
    if (path == null) {
      try {
        // Not on this device: from `.assets`.
        final drive = ref.read(driveClientProvider);
        final found = (await drive.list(
          kkeujeokIdQuery('asset:$hash'),
          fields: 'id',
        )).files;
        if (found.isEmpty ||
            !await assets.writeVerified(
              hash,
              'pdf',
              await drive.downloadFile(found.first.id),
            )) {
          return false;
        }
      } on DriveError {
        return false;
      }
      path = (await assets.pdfPath(hash))!;
    }
    final note = await createFromPdf(
      path: path,
      fileName: '',
      title: record['name'] as String,
      coverPage: (record['cover'] as num?)?.toInt(),
      cancel: PdfCancel(),
      onProgress: (_, _) {},
    );
    unawaited(ref.read(uploadCoordinatorProvider).noteClosed(note.noteId));
    return true;
  }

  /// Story 9.2: a new note from the PDF at [path] (spec `pdf.import`): one
  /// page per PDF page, no cover, in the open folder. The PDF goes into the
  /// asset store first, the note after it; [cancel] leaves nothing behind.
  /// Throws [PdfImportException], [PdfImportCancelled] or [NoteSaveException].
  Future<Note> createFromPdf({
    required String path,
    required String fileName,
    required PdfCancel cancel,
    required void Function(int done, int total) onProgress,
    // A diary's note: its own title, and the page that becomes the user cover.
    String? title,
    int? coverPage,
  }) async {
    final probe = await probePdf(path, cancel, onProgress);
    final plan = pdfImport(probe.input(fileName));
    if (plan['error'] != null) throw PdfImportException('${plan['error']}');
    final hash = plan['asset'] as String;
    final assets = ref.read(assetStoreProvider);
    final isNew = await assets.writeFile(File(path), hash, 'pdf');
    var wrote = false; // once the note is saved the asset belongs to it
    try {
      if (cancel.cancelled) throw const PdfImportCancelled();
      final current = state.value ?? await _load();
      String? coverId;
      if (coverPage != null) {
        final page = (plan['pages'] as List)[coverPage] as Map;
        final jpeg = await diaryCover(
          path,
          coverPage,
          page['width'] as num,
          page['height'] as num,
        );
        if (jpeg != null) {
          // The note upload sends it before the note.
          final cover = await assets.write(jpeg, 'jpg');
          ref.read(assetSyncProvider).markLocal(cover);
          coverId = '$userCoverPrefix$cover';
        }
      }
      final made = createNote(
        coverId: coverId,
        title: plan['title'] as String,
        existingTitles: const [],
        background: 'plain',
        orientation: 'portrait',
        noteId: newId(),
        pageId: newId(),
        pageRev: newId(),
        metaRev: newId(),
        orderRev: newId(),
        now: canonicalNow(DateTime.now()),
        editedBy: deviceEditedBy,
      );
      final json = made.note!.copyJson();
      if (title != null) (json['meta'] as Map)['title'] = title; // as it is
      final tpl = (json['pages'] as List).first as Map<String, dynamic>;
      json['pages'] = [
        for (final p in plan['pages'] as List)
          {
            ...tpl,
            'id': newId(),
            'rev': newId(),
            'width': (p as Map)['width'],
            'height': p['height'],
            'background': p['background'],
            'elements': <Object?>[],
          },
      ];
      final note = Note.trusted(json);
      if (cancel.cancelled) throw const PdfImportCancelled();
      await ref.read(noteStoreProvider).write(note);
      wrote = true;
      ref.read(assetSyncProvider).markLocal(hash);
      await _place(note, current);
      return note;
    } catch (_) {
      if (isNew && !wrote) await assets.remove(hash, 'pdf');
      rethrow;
    }
  }

  Future<void> _place(Note note, List<LibraryEntry> current) async {
    // A note made while a folder is open goes into it (its upload puts it
    // there); a folder that is gone means the top level.
    String? folder = ref.read(currentFolderProvider);
    if (folder == 'root' || folder == favoritesFolderId) folder = null;
    if (folder != null) {
      try {
        final service = ref.read(folderServiceProvider);
        if ((await service.view()).has(folder)) {
          await service.assignNote(note.noteId, folder);
        } else {
          folder = null;
        }
      } catch (_) {
        folder = null;
      }
    }
    if (ref.mounted) {
      // The list may have changed while the save ran: add to what is there.
      final latest = state.value ?? current;
      state = AsyncData(
        [
          LibraryEntry(note.noteId, note, _lastEdited(note), folderId: folder),
          ...latest,
        ]..sort(_compare),
      );
    }
  }
}

/// Dropped with the shell, so a new session reads the folder again.
final libraryProvider =
    AsyncNotifierProvider.autoDispose<LibraryNotifier, List<LibraryEntry>>(
      LibraryNotifier.new,
    );

/// How long the plugin may take to sign out or revoke before it counts as
/// failed, so a dialog is never busy forever.
const authCallTimeout = Duration(seconds: 10);

enum DisconnectResult { done, revokeFailed, deleteFailed }

enum AuthPhase { checking, signedOut, working, signedIn }

enum AuthProblem { none, denied, network }

class AuthState {
  const AuthState(this.phase, [this.problem = AuthProblem.none]);

  final AuthPhase phase;
  final AuthProblem problem;
}

/// Signed-in state lives in memory only; relaunch asks the gateway again.
class AuthNotifier extends Notifier<AuthState> {
  AuthGateway get _gateway => ref.read(authGatewayProvider);

  @override
  AuthState build() {
    _restore();
    return const AuthState(AuthPhase.checking);
  }

  Future<void> _restore() async {
    var ok = false;
    try {
      // A stalled lightweight sign-in must not leave a blank screen forever.
      ok = await _gateway.restore().timeout(authCallTimeout);
    } catch (_) {}
    if (!ref.mounted) return;
    state = AuthState(ok ? AuthPhase.signedIn : AuthPhase.signedOut);
  }

  Future<void> signIn() => _run(() => _gateway.signIn());

  /// Asks for the Drive permission again, nothing else.
  Future<void> requestAccess() => _run(() => _gateway.requestAccess());

  /// Ends the session without asking; a plugin error still ends it locally.
  /// Notes on the device stay.
  Future<void> signOut() async {
    if (state.phase != AuthPhase.signedIn) return;
    _revoked = false; // a later session, maybe another account, starts clean
    try {
      await _gateway.signOut().timeout(authCallTimeout);
    } catch (_) {}
    if (!ref.mounted) return;
    state = const AuthState(AuthPhase.signedOut);
  }

  // True once the grant is revoked but the local delete has not finished, so a
  // retry does not revoke again.
  bool _revoked = false;

  /// Revokes the grant, then removes the note data directory. A failed
  /// revocation leaves local data alone; a failed delete is retried without
  /// revoking again.
  Future<DisconnectResult> disconnect() async {
    if (state.phase != AuthPhase.signedIn) return DisconnectResult.revokeFailed;
    if (!_revoked) {
      try {
        await _gateway.disconnect().timeout(authCallTimeout);
      } catch (_) {
        return DisconnectResult.revokeFailed;
      }
      _revoked = true;
    }
    // Both deletes are tried, then reported. The gateway has no account any
    // more (revoked above), so a save in flight cannot tag the device again.
    // The log stays.
    var failed = false;
    try {
      await ref.read(noteDataProvider).clear();
    } catch (_) {
      failed = true;
    }
    ref.read(noteHistoriesProvider).clear();
    ref.read(_adoptedAccountProvider).key = null;
    ToolIcons.assign(const {});
    try {
      await ref.read(syncDeviceStoreProvider).clear();
    } catch (_) {
      failed = true;
    }
    if (failed) return DisconnectResult.deleteFailed;
    _revoked = false;
    if (ref.mounted) state = const AuthState(AuthPhase.signedOut);
    return DisconnectResult.done;
  }

  Future<void> _run(Future<AuthOutcome> Function() call) async {
    if (state.phase != AuthPhase.signedOut) return;
    state = const AuthState(AuthPhase.working);
    _revoked = false;
    var outcome = AuthOutcome.networkError;
    try {
      outcome = await call();
    } catch (_) {}
    if (!ref.mounted) return;
    state = switch (outcome) {
      AuthOutcome.granted => const AuthState(AuthPhase.signedIn),
      AuthOutcome.cancelled => const AuthState(AuthPhase.signedOut),
      AuthOutcome.denied => const AuthState(
        AuthPhase.signedOut,
        AuthProblem.denied,
      ),
      AuthOutcome.networkError => const AuthState(
        AuthPhase.signedOut,
        AuthProblem.network,
      ),
    };
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

/// An http(s) address with a host, or null (treated as not configured).
Uri? privacyUri(String url) {
  final u = Uri.tryParse(url.trim());
  return u != null &&
          (u.scheme == 'https' || u.scheme == 'http') &&
          u.host.isNotEmpty
      ? u
      : null;
}
