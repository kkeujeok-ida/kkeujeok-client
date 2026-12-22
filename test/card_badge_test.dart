// Story 80.3: the sync badge sits at the bottom right of a card, clear of the
// canvas badge at the bottom left, in every size of the library.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/library_view.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/note_store.dart';
import 'package:kkeujeok/storage/sync_info.dart';
import 'package:kkeujeok/ui/library.dart';
import 'package:kkeujeok/ui/providers.dart';

import 'shell_test.dart' show pumpApp;
import 'upload_env.dart' show makeNote, noteId;

void main() {
  testWidgets('sync badge at the bottom right, clear of the canvas badge', (
    t,
  ) async {
    final docs = Directory.systemTemp.createTempSync('kkj-badge-');
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {
        // The OS cleans temp up later.
      }
    });
    final data = NoteData(() async => docs);
    final store = NoteStore(data);
    final json = makeNote(title: 'Drawing').copyJson();
    (json['meta'] as Map)['kind'] = 'canvas';
    File('${docs.path}/$noteDataDirName/$noteId/working.kkj')
      ..createSync(recursive: true)
      ..writeAsBytesSync(encodeKkj(Note.trusted(json)));
    await t.runAsync(
      () =>
          store.updateSync(noteId, (s) => s.copyWith(state: SyncState.pending)),
    );

    Future<void> settle() async {
      var idle = 0;
      for (var i = 0; i < 400 && idle < 20; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await t.pump();
        idle = t.binding.hasScheduledFrame ? 0 : idle + 1;
      }
    }

    await pumpApp(t, noteData: data, noteStore: store);
    await settle();
    Rect box(IconData i) => t.getRect(
      find
          .ancestor(of: find.byIcon(i), matching: find.byType(DecoratedBox))
          .first,
    );
    final view = ProviderScope.containerOf(
      t.element(find.byType(LibraryScreen)),
    ).read(libraryViewProvider.notifier);
    for (final layout in LibraryLayout.values) {
      for (final size in LibrarySize.values) {
        view.set(LibraryView(layout, size));
        await settle();
        final canvas = box(Icons.draw_outlined);
        final sync = box(Icons.schedule);
        final why = '$layout $size';
        expect(sync.left, greaterThanOrEqualTo(canvas.right), reason: why);
        expect(sync.bottom, closeTo(canvas.bottom, 0.01), reason: why);
      }
    }
  });
}
