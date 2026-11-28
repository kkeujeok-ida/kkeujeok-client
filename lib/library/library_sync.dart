// Story 65.6: puts received items on Drive (spec/market.md "Library record",
// spec/drive-layout.md "Idempotent creation"): the assets, then the record.
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import '../drive/drive_client.dart';
import '../model/market_record.dart';
import '../storage/asset_store.dart';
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

  Future<void> _tail = Future<void>.value();

  /// Sends every pending record; one that fails waits for the next call.
  /// Never throws. Calls run one after another.
  Future<void> flush() => _tail = _tail.then((_) => _flush());

  Future<void> _flush() async {
    try {
      final sub = (await device.read()).sub;
      final l = await store.read();
      for (final r in l.records) {
        final id = r['productId'] as String;
        if (!l.pending.contains(id)) continue;
        if (!await _may(sub) || !await online()) return;
        try {
          if (await _send(r, id, sub)) await store.uploaded(id);
        } catch (_) {
          // stays pending
        }
      }
    } catch (_) {}
  }

  /// The gate is open and the device is still the account's of the start.
  Future<bool> _may(String? sub) async =>
      sub != null && await allowed() && (await device.read()).sub == sub;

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
        await drive.uploadSimple(
          metadata: {
            'name': '$h.$ext',
            'mimeType': ext == 'jpg' ? 'image/jpeg' : 'image/$ext',
            'parents': [folder],
            'appProperties': {'kkeujeokId': 'asset:$h'},
          },
          bytes: bytes,
        );
      }
      onAssetConfirmed?.call(h);
    }
    if (!await _may(sub)) return false;
    final folder = await folderId('library');
    if (folder == null) return false;
    final kid = 'item:$id';
    await _intent(kid, folder);
    var found = await _records(kid, id);
    if (found.isEmpty) {
      if (!await _may(sub)) return false;
      await drive.uploadSimple(
        metadata: {
          'name': '$id.json',
          'mimeType': 'application/json',
          'parents': [folder],
          'appProperties': {'kkeujeokId': kid},
        },
        bytes: utf8.encode(jsonEncode(record)),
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

  /// The files of [kid] that are records of [id]; any other file is left alone.
  Future<List<Map<String, Object?>>> _records(String kid, String id) async {
    final out = <Map<String, Object?>>[];
    final files = (await drive.list(
      kkeujeokIdQuery(kid),
      fields: 'id,createdTime',
    )).files;
    for (final f in files) {
      final bytes = await drive.downloadFile(f.id);
      Object? json;
      try {
        json = jsonDecode(utf8.decode(bytes));
      } on FormatException {
        continue;
      }
      if (marketRecord(json)['ok'] != true) continue;
      if ((json as Map)['productId'] != id) continue;
      out.add({
        'id': f.id,
        'version': json['version'],
        'createdTime': f.createdTime ?? '9999-12-31T23:59:59.999Z',
      });
    }
    return out;
  }
}
