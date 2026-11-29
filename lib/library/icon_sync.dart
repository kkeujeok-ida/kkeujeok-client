// Puts the user icons and assignments Drive does not have yet there, trashes the
// removed ones and reads them back (spec/usericon.md "Storage", "Assignments").
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import '../drive/drive_client.dart';
import '../drive/duplicates.dart';
import '../model/tool_icon.dart';
import '../model/user_icon.dart';
import '../storage/sync_device_store.dart';
import '../storage/user_icon_store.dart';

const _fields = 'id,createdTime,md5Checksum,appProperties';

class IconSync {
  IconSync({
    required this.store,
    required this.drive,
    required this.device,
    required this.folderId,
    required this.allowed,
    required this.online,
  });

  final UserIconStore store;
  final DriveClient drive;
  final SyncDeviceStore device;

  /// The id of a system folder (`icons`), created when missing.
  final Future<String?> Function(String kid) folderId;

  /// The upload gate (root folder ready, account matches).
  final Future<bool> Function() allowed;
  final Future<bool> Function() online;

  Future<void> _tail = Future<void>.value();

  Future<T> _chained<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  /// Never throws; what fails waits for the next call.
  Future<void> flush() => _chained(() => _flush({}, {}));

  /// [flush], then reads Drive into the device. False when the read did not
  /// finish. Never throws.
  Future<bool> pull() => _chained(() async {
    final sent = <String>{}, gone = <String>{};
    await _flush(sent, gone);
    return _read(sent, gone);
  });

  Future<bool> _may(String? sub) async =>
      sub != null && await allowed() && (await device.read()).sub == sub;

  /// The account of the start is still the one here and Drive can be reached;
  /// else the job stops.
  Future<void> _must(String? sub) async {
    if (!await _may(sub) || !await online()) throw const DriveError('network');
  }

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

  Future<String> _folder() async =>
      await folderId('icons') ?? (throw const DriveError('network'));

  Future<List<DriveFile>> _all(String q) async {
    final out = <DriveFile>[];
    String? token;
    do {
      final page = await drive.list(q, fields: _fields, pageToken: token);
      out.addAll(page.files);
      token = page.nextPageToken;
    } while (token != null);
    return out;
  }

  String _keep(String kid, List<DriveFile> files) =>
      driveDuplicatesRule({
            'kkeujeokId': kid,
            'items': [
              for (final f in files)
                {
                  'id': f.id,
                  'createdTime': f.createdTime ?? '9999-12-31T23:59:59.999Z',
                },
            ],
          })['keep']
          as String;

  Future<void> _trashOthers(
    List<DriveFile> files,
    String keep,
    String? sub,
  ) async {
    for (final f in files) {
      if (f.id == keep) continue;
      await _must(sub);
      await drive.update(f.id, trashed: true);
    }
  }

  /// The text of [f] when its bytes have [hash] and are an icon; [cached] saves
  /// the download.
  Future<String?> _iconIn(DriveFile f, String hash, String? cached) async {
    if (cached != null &&
        f.md5Checksum == crypto.md5.convert(utf8.encode(cached)).toString()) {
      return cached;
    }
    // A BOM stays: such bytes do not have the hash of an icon.
    final text = utf8Text(await drive.downloadFile(f.id));
    return text != null &&
            iconHash(text) == hash &&
            validateToolIcon(text) == null
        ? text
        : null;
  }

  Future<List<DriveFile>> _validFiles(UserIcon icon) async => [
    for (final f in await _all(kkeujeokIdQuery('icon:${icon.sha256}')))
      if (await _iconIn(f, icon.sha256, icon.svg) != null) f,
  ];

  Future<void> _send(UserIcon icon, String? sub) async {
    await _must(sub);
    final parent = await _folder();
    final kid = 'icon:${icon.sha256}';
    await _intent(kid, parent);
    var found = await _validFiles(icon);
    if (found.isEmpty) {
      await _must(sub);
      if (!(await store.read()).pending.contains(icon.sha256)) return;
      await drive.uploadSimple(
        metadata: {
          'name': '${icon.sha256}.svg',
          'mimeType': 'image/svg+xml',
          'parents': [parent],
          'appProperties': {'kkeujeokId': kid},
        },
        bytes: utf8.encode(icon.svg),
      );
      found = await _validFiles(icon);
    }
    if (found.length > 1) await _trashOthers(found, _keep(kid, found), sub);
    await _intent(kid, null);
  }

  /// The assignment files that can be read, with their content.
  Future<List<(DriveFile, Map<String, Object?>)>> _assignFiles() async {
    final out = <(DriveFile, Map<String, Object?>)>[];
    for (final f in await _all(kkeujeokIdQuery('iconassign'))) {
      final bytes = await drive.downloadFile(f.id);
      Object? doc;
      try {
        doc = jsonDecode(utf8.decode(bytes));
      } on FormatException {
        continue;
      }
      if (doc is Map && doc['version'] == 1 && doc['tools'] is Map) {
        out.add((f, doc.cast<String, Object?>()));
      }
    }
    return out;
  }

  /// Merges Drive and this device, and writes whichever lags.
  Future<void> _syncAssign(String? sub) async {
    await _must(sub);
    final files = await _assignFiles();
    if (files.isEmpty && !(await store.read()).dirty) return;
    (DriveFile, Map<String, Object?>)? keep;
    if (files.isNotEmpty) {
      final id = _keep('iconassign', [for (final f in files) f.$1]);
      keep = files.firstWhere((f) => f.$1.id == id);
    }
    await store.merged((local) {
      var tools = local;
      for (final f in [?keep, ...files.where((f) => f.$1.id != keep?.$1.id)]) {
        tools = userIconMerge(tools, f.$2['tools']).tools;
      }
      return tools;
    }, may: () => _may(sub));
    final after = await store.read();
    if (keep == null || userIconMerge(after.tools, keep.$2['tools']).upload) {
      // An icon is uploaded before an assignment that names it.
      if (after.tools.values.any((e) => after.pending.contains(e['icon']))) {
        return;
      }
      final parent = await _folder();
      await _must(sub);
      final bytes = utf8.encode(
        jsonEncode({...?keep?.$2, 'version': 1, 'tools': after.tools}),
      );
      if (keep != null) {
        await drive.uploadSimple(
          fileId: keep.$1.id,
          metadata: {},
          bytes: bytes,
        );
      } else {
        await _intent('iconassign', parent);
        await drive.uploadSimple(
          metadata: {
            'name': 'tools.json',
            'mimeType': 'application/json',
            'parents': [parent],
            'appProperties': {'kkeujeokId': 'iconassign'},
          },
          bytes: bytes,
        );
        await _intent('iconassign', null);
      }
    }
    if (keep != null) {
      await _trashOthers([for (final f in files) f.$1], keep.$1.id, sub);
    }
    await store.assignSent(after.tools);
  }

  Future<void> _flush(Set<String> sent, Set<String> gone) async {
    try {
      final sub = (await device.read()).sub;
      final s = await store.read();
      for (final hash in s.removed) {
        try {
          await _must(sub);
          await _intent('icon:$hash', null);
          var again = false;
          for (final f in await _all(kkeujeokIdQuery('icon:$hash'))) {
            await _must(sub);
            if (!(await store.read()).removed.contains(hash)) {
              again = true; // added again meanwhile
              break;
            }
            await drive.update(f.id, trashed: true);
          }
          if (again) continue;
          await store.removalDone(hash);
          gone.add(hash);
        } catch (_) {
          // stays queued
        }
      }
      for (final icon in s.icons) {
        if (!s.pending.contains(icon.sha256)) continue;
        try {
          await _send(icon, sub);
          await store.uploaded(icon.sha256);
          sent.add(icon.sha256);
        } catch (_) {
          // stays pending
        }
      }
      if ((await store.read()).dirty) await _syncAssign(sub);
    } catch (_) {}
  }

  // shortcut: duplicate `.icons` folders are all read but not merged, like the
  // `.library` ones.
  Future<bool> _read(Set<String> sent, Set<String> gone) async {
    try {
      final sub = (await device.read()).sub;
      await _must(sub);
      final cache = {
        for (final i in (await store.read()).icons) i.sha256: i.svg,
      };
      final byHash = <String, (String, List<DriveFile>)>{};
      for (final dir in await _all(kkeujeokIdQuery('icons'))) {
        for (final f in await _all(childrenQuery(dir.id))) {
          final kid = f.appProperties['kkeujeokId'];
          if (kid == null || !kid.startsWith('icon:')) continue;
          final hash = kid.substring(5);
          final svg = await _iconIn(f, hash, cache[hash]);
          if (svg == null) continue;
          (byHash[hash] ??= (svg, [])).$2.add(f);
        }
      }
      for (final MapEntry(key: hash, value: (_, files)) in byHash.entries) {
        if (files.length > 1) {
          await _trashOthers(files, _keep('icon:$hash', files), sub);
        }
      }
      await _must(sub);
      await store.replace(
        [for (final e in byHash.entries) (sha256: e.key, svg: e.value.$1)],
        may: () => _may(sub),
        sent: sent,
        gone: gone,
      );
      await _syncAssign(sub);
      return true;
    } catch (_) {
      return false;
    }
  }
}
