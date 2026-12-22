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

/// The process that last scheduled the task.
const _pidKey = 'uploadTaskPid';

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
  Workmanager().executeTask(
    (task, input) async {
      try {
        // False: WorkManager runs it again, with backoff.
        return await runBackgroundUpload();
      } catch (_) {
        return false;
      }
    },
    onTaskStopped: (_, _) async {
      // The upload stops with this isolate; its notification goes too.
      if (_noticeOn) await LocalConflictNotifier().syncing(false);
    },
  );
}

/// Whether this isolate shows the "syncing" notification.
var _noticeOn = false;

/// The editor opened the note this task was uploading.
class _NoteOpened implements Exception {}

/// WorkManager is Android only; elsewhere nothing is set up.
Future<void> initBackgroundUpload() async {
  if (!Platform.isAndroid) return;
  await Workmanager().initialize(backgroundUploadDispatcher);
}

/// One unique task that waits for a network; asking again replaces it, so a
/// long retry backoff starts over. One that runs now is left to finish its
/// upload, and another follows it.
///
/// It runs as a foreground service: closing the app from the recents list
/// kills a process without one, a running job included. `shortService` needs no
/// Play Console declaration; Android 14+ ends it after about 3 minutes, and the
/// task then runs again as a plain job. A start the system refuses (a retry
/// from the background) also leaves a plain job.
Future<void> scheduleBackgroundUpload() async {
  if (!Platform.isAndroid) return;
  await (await SharedPreferences.getInstance()).setInt(_pidKey, pid);
  final texts = await syncNotificationTexts();
  final now = await Workmanager().getWorkInfo(_uniqueName);
  await Workmanager().registerOneOffTask(
    _uniqueName,
    _taskName,
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: now?.state == WorkState.running
        ? ExistingWorkPolicy.append
        : ExistingWorkPolicy.replace,
    foregroundServiceConfig: ForegroundServiceConfig(
      notificationId: syncNotificationId, // the one [ConflictNotifier] shows
      notificationTitle: texts.title,
      notificationText: '',
      notificationChannelId: syncChannelId,
      notificationChannelName: texts.channel,
      foregroundServiceType: ForegroundServiceType.shortService,
    ),
  );
}

/// Uploads every unsent note except the one the editor has open. Builds its
/// own object graph: no Riverpod, no UI. The arguments exist for tests.
///
/// The gate: this device is signed in, the local data is that account's, the
/// root folder is known and still alive on Drive (a trashed or deleted root
/// is left to the app, which asks the person).
///
/// While the app itself uploads, the task stays and waits: that keeps the
/// process running, and when the app is closed the task takes over.
///
/// False when a note that can still be sent is left, so the task is retried.
Future<bool> runBackgroundUpload({
  SharedPreferences? prefs,
  NoteData? data,
  DriveClient? drive,
  Future<bool> Function()? online,
  ConflictNotifier? notifier,
  Duration poll = const Duration(seconds: 2),
}) async {
  final p = prefs ?? await SharedPreferences.getInstance();
  final tell = notifier ?? LocalConflictNotifier();
  // The process was killed since. WorkManager takes a kill from the recents
  // list for a "force stop" and reschedules the work while this first run
  // starts: the run then has no job behind it, and the system freezes the
  // process after about 10 s. Asked to retry, WorkManager gives it a real job.
  final scheduledBy = p.getInt(_pidKey);
  if (scheduledBy != null && scheduledBy != pid) {
    await p.remove(_pidKey); // once: the next run works
    await tell.syncing(false); // the killed app could not remove it
    return false;
  }
  final hint = SessionHint(p);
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
  final openNote = OpenNote(noteData.rootDir);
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
    // Before every Drive call and merge: an editor that opened the note
    // meanwhile owns it now. The upload stops as in a crash.
    heartbeat: (id) async {
      if (await openNote.read() == id) throw _NoteOpened();
      await lease.renew(id);
    },
    assets: AssetStore(noteData),
  );
  final coordinator = UploadCoordinator(
    store: store,
    uploader: uploader,
    openNote: openNote,
    lease: lease,
    log: log,
    allowed: rootAlive,
    online: probe,
    schedule: () async {}, // already running
    syncNotice: (on) async {
      _noticeOn = on;
      await tell.syncing(on);
    },
  );
  final before = await _unresolved(store);
  try {
    do {
      await coordinator.uploadUnsent();
    } while (!rootGone && await _waitForApp(store, lease, openNote, poll));
    // Also one that a closed app or a killed run left behind.
    await tell.syncing(false);
  } finally {
    // A conflict recorded before a failure is still told.
    await _notifyConflicts(before, store, tell);
  }
  return rootGone || (await _sendable(store)).isEmpty;
}

/// Waits while the app uploads a note this run could send. True when that
/// ended (done, failed, or the app was closed) with notes left: this run looks
/// again. False when nothing changed, so a note that fails is not hammered.
Future<bool> _waitForApp(
  NoteStore store,
  UploadLease lease,
  OpenNote openNote,
  Duration poll,
) async {
  // The app saves the open note first, so its upload may start a bit later.
  var grace = 3;
  var held = false; // the app was seen uploading
  for (var waited = false; ; waited = true) {
    final left = await _sendable(store);
    if (left.isEmpty) return false;
    var now = false;
    for (final id in left) {
      now = now || await lease.heldElsewhere(id);
    }
    held = held || now;
    if (!now) {
      final open = await openNote.read();
      if (!left.contains(open)) return waited;
      if (held && left.length > 1) return true;
      if (grace-- == 0) return false; // it is being edited
    }
    await Future<void>.delayed(poll);
  }
}

/// The notes a later run could send: also the open one this run skipped. An
/// `error` other than a lost network waits for the app.
Future<List<String>> _sendable(NoteStore store) async {
  final out = <String>[];
  for (final id in await store.ids()) {
    try {
      final s = await store.readSync(id);
      if ((s.hasUnsent ||
              s.info.pendingVerify != null ||
              s.info.pendingTrash) &&
          (s.info.state != SyncState.error ||
              s.info.lastError?['class'] == 'backoff')) {
        out.add(id);
      }
    } catch (_) {}
  }
  return out;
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
