import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/asset_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/note_editor.dart';

import 'shell_test.dart' show pumpApp;

// PDF links in the editor (spec pdf.md "Following a link"), on links.pdf: its
// first page links to the third at x 72..272, y 82..112 pt.

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

Note _note(String asset) {
  final j = createNote(
    title: 'Planner',
    existingTitles: const [],
    background: 'plain',
    orientation: 'portrait',
    noteId: _id(1),
    pageId: _id(1001),
    pageRev: _id(2001),
    metaRev: _id(3001),
    orderRev: _id(4001),
    now: '2026-12-01T00:00:00.000Z',
    editedBy: 'Pixel 8',
  ).note!.copyJson();
  final first = (j['pages'] as List).first as Map<String, dynamic>;
  j['pages'] = [
    for (var i = 0; i < 3; i++)
      {
        ...first,
        'id': _id(1001 + i),
        'width': 612,
        'height': 792,
        'elements': <Object?>[],
        'background': {
          'type': 'pdf',
          'asset': asset,
          'page': i,
          'box': [0, 0, 612, 792],
          'rotate': 0,
          'userUnit': 1,
        },
      },
  ];
  return Note.parse(j).note!;
}

void main() {
  late Directory docs;
  late NoteData data;
  final pdf = File('${Directory.current.parent.path}/test/pdf/links.pdf')
      .readAsBytesSync();

  setUp(() async {
    resetStylusSeen();
    docs = Directory.systemTemp.createTempSync('kkj-links-');
    data = NoteData(() async => docs);
    final hash = await AssetStore(data).write(pdf, 'pdf');
    final f = File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
      ..parent.createSync(recursive: true);
    f.writeAsBytesSync(encodeKkj(_note(hash)));
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {
        // cleaned up later
      }
    });
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 60; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
    await t.pumpAndSettle();
  }

  PagePainter painter(WidgetTester t) =>
      (find
                      .descendant(
                        of: find.byType(NoteEditor),
                        matching: find.byWidgetPredicate(
                          (w) => w is CustomPaint && w.painter is PagePainter,
                        ),
                      )
                      .evaluate()
                      .first
                      .widget
                  as CustomPaint)
              .painter
          as PagePainter;

  // The screen point of a point of the first page.
  Offset at(WidgetTester t, double x, double y) =>
      t.getTopLeft(
        find
            .descendant(
              of: find.byType(NoteEditor),
              matching: find.byWidgetPredicate(
                (w) => w is CustomPaint && w.painter is PagePainter,
              ),
            )
            .first,
      ) +
      painter(t).viewport!.offset +
      Offset(x, y) * painter(t).viewport!.scale;

  Future<void> open(WidgetTester t) async {
    await pumpApp(t, noteData: data);
    await settle(t);
    await t.tap(find.text('Planner'));
    await settle(t);
    await settle(t); // the links are read in an isolate
    await settle(t);
  }

  testWidgets('a finger tap on a link goes there; back returns', (t) async {
    await open(t);
    final start = painter(t).viewport!.offset;
    final g = await t.startGesture(at(t, 150, 97));
    await g.up();
    await settle(t);
    expect(painter(t).viewport!.offset.dy, lessThan(start.dy - 300));
    expect(find.byType(SnackBarAction), findsOneWidget);
    await t.tap(find.byType(SnackBarAction));
    await settle(t);
    expect(painter(t).viewport!.offset.dy, closeTo(start.dy, 1));
    expect(painter(t).page['elements'], isEmpty);
  });

  testWidgets('a stroke from a link is kept; a stylus does not follow', (
    t,
  ) async {
    await open(t);
    final start = painter(t).viewport!.offset;
    final g = await t.startGesture(at(t, 150, 97));
    await g.moveTo(at(t, 220, 97));
    await g.up();
    await settle(t);
    final pen = await t.startGesture(
      at(t, 150, 97),
      kind: PointerDeviceKind.stylus,
    );
    await pen.up();
    await settle(t);
    expect(painter(t).viewport!.offset, start);
    expect(painter(t).page['elements'], hasLength(2));
    expect(find.byType(SnackBarAction), findsNothing);
  });
}
