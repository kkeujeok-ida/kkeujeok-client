// Stories 67.6/67.7: icons and assignments go to Drive and come back; a removal
// is not resurrected.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/library/icon_sync.dart';
import 'package:kkeujeok/model/user_icon.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/sync_device_store.dart';
import 'package:kkeujeok/storage/user_icon_store.dart';

import 'fake_drive.dart';

const _svg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 36">'
    '<path d="M3 0V22Z"/></svg>';

void main() {
  test('offline add and assignment upload later, another device reads them, '
      'a removal trashes the file', () async {
    final drive = FakeDrive();
    final folder = await drive.create({
      'name': '.icons',
      'parents': ['root'],
      'appProperties': {'kkeujeokId': 'icons'},
    });
    var online = false;
    Future<(UserIconStore, IconSync)> device() async {
      final dir = await Directory.systemTemp.createTemp('icons');
      addTearDown(() => dir.delete(recursive: true));
      final data = NoteData(() async => dir);
      final dev = SyncDeviceStore(data);
      await dev.adoptAccount('s1', 'a@b.c');
      final store = UserIconStore(data);
      return (
        store,
        IconSync(
          store: store,
          drive: drive,
          device: dev,
          folderId: (_) async => folder.id,
          allowed: () async => true,
          online: () async => online,
        ),
      );
    }

    int alive(String kid) => drive.items
        .where((i) => i.appProperties['kkeujeokId'] == kid && !i.trashed)
        .length;
    final hash = iconHash(_svg);
    final tools = {
      'pen': <String, Object?>{
        'icon': hash,
        'changedAt': '2026-11-29T00:00:00.000Z',
      },
    };

    final (store, sync) = await device();
    await store.add([(sha256: hash, svg: _svg)]);
    await store.assign((_) => tools);
    await sync.flush();
    expect(alive('icon:$hash'), 0);
    online = true;
    await sync.flush();
    expect(alive('icon:$hash'), 1);
    expect(alive('iconassign'), 1);
    expect((await store.read()).pending, isEmpty);
    expect((await store.read()).dirty, isFalse);

    final (other, otherSync) = await device();
    expect(await otherSync.pull(), isTrue);
    expect((await other.read()).icons.single.svg, _svg);
    expect((await other.read()).tools, tools);

    await other.remove(hash);
    await otherSync.pull();
    expect(alive('icon:$hash'), 0);
    expect((await other.read()).icons, isEmpty);
  });
}
