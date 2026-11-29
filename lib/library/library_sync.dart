// Story 65.6: puts received items on Drive (spec/market.md "Library record",
// spec/drive-layout.md "Idempotent creation"): the assets, then the record.
// Story 65.7: reads the records back and trashes the removed ones.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart' as crypto;

import '../drive/drive_client.dart';
import '../model/market_record.dart';
import '../storage/asset_store.dart';
import '../sync/note_uploader.dart' show resumableChunk;
import '../sync/sync_rules.dart' show simpleUploadLimit;
import '../storage/library_store.dart';
import '../storage/sync_device_store.dart';

// shortcut: pending records are not sent by the background task nor counted by
// the unsent warnings; add both if received items get lost before an upload.
class LibrarySync {
  LibrarySync({
    required this.store,
    required this.drive,
    required this.device,
    required this.assets,
    required this.folderId,
    required this.allowed,
    required this.online,
    this.onAssetConfirmed,
    this.wantAssets,
  });

  final LibraryStore store;
  final DriveClient drive;
  final SyncDeviceStore device;
  final AssetStore assets;

  /// The id of a system folder (`assets`, `library`), created when missing.
  final Future<String?> Function(String kid) folderId;

  /// The upload gate (root folder ready, account matches).
  final Future<bool> Function() allowed;
  final Future<bool> Function() online;
  final void Function(String hash)? onAssetConfirmed;

  /// Fetches the assets of the records after a read.
  final void Function(Iterable<String> hashes)? wantAssets;

  Future<void> _tail = Future<void>.value();

  Future<T> _chained<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  /// Finishes the queued removals and sends every pending record; one that
  /// fails waits for the next call. Never throws. Calls run one after another.
  Future<void> flush() => _chained(() => _flush({}, {}));

  /// [flush], then reads the records of Drive into the device. False when the
  /// read did not finish: the cache is then unchanged. Never throws.
  Future<bool> pull() => _chained(() async {
    final sent = <String>{}, gone = <String>{};
    await _flush(sent, gone);
    return _read(sent, gone);
  });

  /// Gone from this device at once; Drive follows when it can be reached.
  /// Throws when the device cannot be written.
  Future<void> remove(String productId) async {
    await store.remove(productId);
    try {
      await _intent('item:$productId', null);
    } catch (_) {
      // the queued removal clears it again
    }
    unawaited(flush());
  }

  Future<void> _flush(Set<String> sent, Set<String> gone) async {
    try {
      final sub = (await device.read()).sub;
      final l = await store.read();
      for (final id in l.removed) {
        if (!await _may(sub) || !await online()) return;
        try {
          if (await _trash(id, sub)) {
            await store.removalDone(id);
            gone.add(id);
          }
        } catch (_) {
          // stays queued
        }
      }
      for (final r in l.records) {
        final id = r['productId'] as String;
        if (!l.pending.contains(id)) continue;
        if (!await _may(sub) || !await online()) return;
        if (!await _pending(id)) continue; // removed while another was sent
        try {
          if (await _send(r, id, sub)) {
            await store.uploaded(id, r['version'] as num);
            sent.add(id);
          }
        } catch (_) {
          // stays pending
        }
      }
    } catch (_) {}
  }

  /// Every file of the record goes to Drive's trash; the assets stay.
  Future<bool> _trash(String id, String? sub) async {
    final kid = 'item:$id';
    await _intent(kid, null);
    for (final f in await _all(kkeujeokIdQuery(kid), 'id')) {
      if (!await _may(sub)) return false;
      await drive.update(f.id, trashed: true);
    }
    return true;
  }

  // shortcut: every read downloads every record; compare md5Checksum with the
  // cache when someone has so many items that this is slow.
  Future<bool> _read(Set<String> sent, Set<String> gone) async {
    try {
      final sub = (await device.read()).sub;
      if (!await _may(sub) || !await online()) return false;
      final skip = {...(await store.read()).removed, ...gone};
      final byId = <String, List<(String, String?, Map<String, Object?>)>>{};
      // Every `.library` folder, so a duplicate one hides nothing.
      for (final folder in await _all(kkeujeokIdQuery('library'), 'id')) {
        for (final f in await _all(
          childrenQuery(folder.id),
          'id,createdTime,appProperties',
        )) {
          final kid = f.appProperties['kkeujeokId'];
          if (kid == null || !kid.startsWith('item:')) continue;
          final id = kid.substring(5);
          if (skip.contains(id)) continue;
          final record = await _record(f.id, id);
          if (record != null) {
            (byId[id] ??= []).add((f.id, f.createdTime, record));
          }
        }
      }
      final records = <Map<String, Object?>>[];
      final losers = <String>[];
      for (final files in byId.values) {
        final d = marketRecordDuplicates([
          for (final (fileId, created, r) in files)
            _duplicate(fileId, created, r),
        ]);
        records.add(files.firstWhere((f) => f.$1 == d['keep']).$3);
        losers.addAll((d['trash'] as List).cast<String>());
      }
      // Only after everything was read: a failed read changes nothing.
      for (final f in losers) {
        if (!await _may(sub)) return false;
        try {
          await drive.update(f, trashed: true);
        } on DriveError {
          // the next read repeats it
        }
      }
      if (!await store.replace(
        records,
        may: () => _may(sub),
        sent: sent,
        gone: gone,
      )) {
        return false;
      }
      wantAssets?.call({
        for (final r in (await store.read()).records)
          ...(r['assets'] as List).cast<String>(),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<DriveFile>> _all(String q, String fields) async {
    final out = <DriveFile>[];
    String? token;
    do {
      final page = await drive.list(q, fields: fields, pageToken: token);
      out.addAll(page.files);
      token = page.nextPageToken;
    } while (token != null);
    return out;
  }

  Future<bool> _pending(String id) async =>
      (await store.read()).pending.contains(id);

  /// The gate is open and the device is still the account's of the start.
  Future<bool> _may(String? sub) async =>
      sub != null && await allowed() && (await device.read()).sub == sub;

  /// A diary's PDF can pass the simple upload's limit.
  Future<void> _upload(
    Map<String, Object?> metadata,
    List<int> bytes, {
    String? fileId,
  }) async {
    if (bytes.length <= simpleUploadLimit) {
      await drive.uploadSimple(
        fileId: fileId,
        metadata: metadata,
        bytes: bytes,
      );
      return;
    }
    final uri = await drive.startResumable(
      fileId: fileId,
      metadata: metadata,
      size: bytes.length,
    );
    for (var offset = 0; ;) {
      final end = math.min(offset + resumableChunk, bytes.length);
      final r = await drive.putResumable(
        uri,
        bytes.length,
        offset,
        bytes.sublist(offset, end),
      );
      if (r.file != null) return;
      // Stalled: the next flush starts again.
      if (r.received <= offset) throw const DriveError('network');
      offset = r.received;
    }
  }

  Future<bool> _send(
    Map<String, Object?> record,
    String id,
    String? sub,
  ) async {
    for (final h in (record['assets'] as List).cast<String>()) {
      final bytes = await assets.read(h);
      final ext = await assets.extOf(h);
      if (bytes == null || ext == null || !await _may(sub)) return false;
      final folder = await folderId('assets');
      if (folder == null) return false;
      final found = (await drive.list(
        kkeujeokIdQuery('asset:$h'),
        fields: 'id,size,md5Checksum',
      )).files;
      final md5 = crypto.md5.convert(bytes).toString();
      if (!found.any((f) => f.size == bytes.length && f.md5Checksum == md5)) {
        if (!await _may(sub)) return false;
        await _upload({
          'name': '$h.$ext',
          'mimeType': switch (ext) {
            'jpg' => 'image/jpeg',
            'pdf' => 'application/pdf',
            _ => 'image/$ext',
          },
          'parents': [folder],
          'appProperties': {'kkeujeokId': 'asset:$h'},
        }, bytes);
      }
      onAssetConfirmed?.call(h);
    }
    if (!await _may(sub)) return false;
    final folder = await folderId('library');
    if (folder == null) return false;
    final kid = 'item:$id';
    await _intent(kid, folder);
    var found = await _records(kid, id);
    if (found.isEmpty && (await store.read()).rewrites.contains(id)) {
      // Removed on another device: an update creates nothing.
      await store.dropRewrite(id);
      await _intent(kid, null);
      return false;
    }
    // An older record on Drive does not stand for a newer one here.
    final version = record['version'] as num;
    if (!found.any((f) => (f['version'] as num) >= version)) {
      if (!await _may(sub) || !await _pending(id)) return false;
      // An update rewrites the record's file; a PATCH takes no parents.
      final old = found.isEmpty
          ? null
          : marketRecordDuplicates(found)['keep'] as String;
      // An icon pack record can pass the simple upload's limit too.
      await _upload(
        {
          'name': '$id.json',
          'mimeType': 'application/json',
          if (old == null) 'parents': [folder],
          'appProperties': {'kkeujeokId': kid},
        },
        utf8.encode(jsonEncode(record)),
        fileId: old,
      );
      found = await _records(kid, id);
    }
    if (found.length > 1) {
      final trash = marketRecordDuplicates(found)['trash'] as List;
      for (final f in trash.cast<String>()) {
        await drive.update(f, trashed: true);
      }
    }
    await _intent(kid, null);
    return true;
  }

  /// Saves the create intent of [kid]; a null [parent] clears it.
  Future<void> _intent(String kid, String? parent) => device.update(
    (d) => d.copyWith(
      createIntents: [
        for (final i in d.createIntents)
          if (i['kkeujeokId'] != kid) i,
        if (parent != null)
          {'kkeujeokId': kid, 'kind': 'library', 'parentId': parent},
      ],
    ),
  );

  /// The record of [id] in file [fileId]; null for a file that is not one.
  Future<Map<String, Object?>?> _record(String fileId, String id) async {
    final bytes = await drive.downloadFile(fileId);
    Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      return null;
    }
    if (marketRecord(json)['ok'] != true) return null;
    if ((json as Map)['productId'] != id) return null;
    return json.cast<String, Object?>();
  }

  Map<String, Object?> _duplicate(
    String fileId,
    String? createdTime,
    Map<String, Object?> record,
  ) => {
    'id': fileId,
    'version': record['version'],
    'createdTime': createdTime ?? '9999-12-31T23:59:59.999Z',
  };

  /// The files of [kid] that are records of [id]; any other file is left alone.
  Future<List<Map<String, Object?>>> _records(String kid, String id) async {
    final out = <Map<String, Object?>>[];
    for (final f in await _all(kkeujeokIdQuery(kid), 'id,createdTime')) {
      final record = await _record(f.id, id);
      if (record != null) out.add(_duplicate(f.id, f.createdTime, record));
    }
    return out;
  }
}
