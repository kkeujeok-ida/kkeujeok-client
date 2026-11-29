import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../drive/drive_client.dart';
import '../drive/google_auth_gateway.dart';
import '../drive/http_drive_client.dart';
import '../storage/note_data.dart';
import '../storage/asset_store.dart';
import '../storage/note_store.dart';
import '../storage/session_hint.dart';
import '../storage/sync_info.dart';
import '../storage/sync_device_store.dart';
import 'conflict_notifier.dart';
import 'merge_step.dart';
import 'note_uploader.dart';
import 'open_note.dart';
import 'sync_log.dart';
import 'sync_log_entry.dart' show logWhy;
import 'thumbnail.dart';
import 'upload_coordinator.dart';

const _uniqueName = 'kkeujeok-upload';
const _taskName = 'kkeujeok.upload';

/// False only when the device says it has no network. A probe that fails is
/// "online": the request itself then decides (and backs off).
Future<bool> deviceOnline() async {
  try {
    final r = await Connectivity().checkConnectivity();
    return r.isEmpty || r.any((x) => x != ConnectivityResult.none);
  } catch (_) {
    return true;
  }
}

/// Entry point of the WorkManager task. It may run in a second isolate, or
/// (the plugin's choice) on the running engine.
@pragma('vm:entry-point')
void backgroundUploadDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      // False: WorkManager runs it again, with backoff.
      return await runBackgroundUpload();
    } catch (_) {
      return false;
    }
  });
}

/// WorkManager is Android only; elsewhere nothing is set up.
Future<void> initBackgroundUpload() async {
  if (!Platform.isAndroid) return;
  await Workmanager().initialize(backgroundUploadDispatcher);
}

/// One unique task that waits for a network; asking again replaces it, so a
/// long retry backoff starts over.
Future<void> scheduleBackgroundUpload() async {
  if (!Platform.isAndroid) return;
  await Workmanager().registerOneOffTask(
    _uniqueName,
    _taskName,
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingWorkPolicy.replace,
  );
}

/// Uploads every unsent note except the one the editor has open. Builds its
/// own object graph: no Riverpod, no UI. The arguments exist for tests.
///
/// The gate: this device is signed in, the local data is that account's, the
/// root folder is known and still alive on Drive (a trashed or deleted root
/// is left to the app, which asks the person).
///
/// False when a note that can still be sent is left, so the task is retried.
Future<bool> runBackgroundUpload({
  SharedPreferences? prefs,
  NoteData? data,
  DriveClient? drive,
  Future<bool> Function()? online,
  ConflictNotifier? notifier,
}) async {
  final hint = SessionHint(prefs ?? await SharedPreferences.getInstance());
  final saved = hint.account;
  if (!hint.signedIn || saved == null) return true;

  final noteData = data ?? NoteData();
  final device = SyncDeviceStore(noteData);
  final d = await device.read();
  final rootId = d.rootFolderId;
  if (rootId == null || d.sub != saved.sub) return true;

  final store = NoteStore(noteData);
  final log = SyncLog(noteData.rootDir, DateTime.now);
  final client =
      drive ??
      HttpDriveClient(
        httpClient: HttpClient.new,
        token: GoogleAuthGateway(hint: hint).accessToken,
      );

  bool? alive;
  var rootGone = false;
  Future<bool> rootAlive() async {
    if (alive != null) return alive!;
    try {
      alive = !(await client.get(rootId, fields: 'id,trashed')).trashed;
      rootGone = !alive!;
    } on DriveError catch (e) {
      alive = false;
      if (e.kind == 'http' && e.status == 404) {
        rootGone = true;
        await log.append('error', {
          'class': 'deleted',
          'status': 404,
          'reason': 'rootGone',
          ...logWhy('deleted', status: 404, error: e),
        });
      }
    } catch (_) {
      alive = false;
    }
    return alive!;
  }

  final probe = online ?? deviceOnline;
  final lease = UploadLease(noteData, DateTime.now);
  final tell = notifier ?? LocalConflictNotifier();
  final uploader = NoteUploader(
    store: store,
    drive: client,
    device: device,
    log: log,
    // No editor lives in this isolate: the note is merged under its lock.
    merge: QueueMergeStep(store: store, hosts: MergeHosts()),
    allowed: rootAlive,
    online: probe,
    sleep: Future<void>.delayed,
    jitter: Random().nextDouble,
    thumbnail: (page, w, h) =>
        renderThumbnail(page, w, h, readAsset: AssetStore(noteData).read),
    heartbeat: lease.renew,
    assets: AssetStore(noteData),
  );
  final coordinator = UploadCoordinator(
    store: store,
    uploader: uploader,
    openNote: OpenNote(noteData.rootDir),
    lease: lease,
    log: log,
    allowed: rootAlive,
    online: probe,
    schedule: () async {}, // already running
    syncNotice: tell.syncing,
  );
  final before = await _unresolved(store);
  try {
    await coordinator.uploadUnsent();
  } finally {
    // A conflict recorded before a failure is still told.
    await _notifyConflicts(before, store, tell);
  }
  return rootGone || !await _sendable(store);
}

/// Whether a note is left that a later run could send: also the open one this
/// run skipped. An `error` other than a lost network waits for the app.
Future<bool> _sendable(NoteStore store) async {
  for (final id in await store.ids()) {
    try {
      final s = await store.readSync(id);
      if ((s.hasUnsent ||
              s.info.pendingVerify != null ||
              s.info.pendingTrash) &&
          (s.info.state != SyncState.error ||
              s.info.lastError?['class'] == 'backoff')) {
        return true;
      }
    } catch (_) {}
  }
  return false;
}

/// Unresolved conflict count of every note; a note that cannot be read is
/// left out.
Future<Map<String, int>> _unresolved(NoteStore store) async {
  final out = <String, int>{};
  try {
    for (final id in await store.ids()) {
      try {
        out[id] = (await store.readSync(id)).info.unresolvedConflicts.length;
      } catch (_) {}
    }
  } catch (_) {}
  return out;
}

/// One notification per note whose unresolved count grew (UX-DR66), only
/// when the permission is already there: the background never asks. The
/// notification carries the note id, never note content. Errors are swallowed.
Future<void> _notifyConflicts(
  Map<String, int> before,
  NoteStore store,
  ConflictNotifier notifier,
) async {
  try {
    final grown = [
      for (final e in (await _unresolved(store)).entries)
        if (e.value > (before[e.key] ?? 0)) e.key,
    ];
    if (grown.isEmpty || !await notifier.isGranted()) return;
    for (final id in grown) {
      try {
        await notifier.show(id);
      } catch (_) {}
    }
  } catch (_) {}
}
