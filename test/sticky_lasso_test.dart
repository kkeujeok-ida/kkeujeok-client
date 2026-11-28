// The lasso and sticky notes (spec/sticky.md "Selection").
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/model/sticky.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/note_editor.dart';
import 'package:kkeujeok/ui/selection_menu.dart';

import 'shell_test.dart' show pumpApp;

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

Map<String, dynamic> _child() => {
  'id': _id(11),
  'type': 'stroke',
  'tool': 'pen',
  'color': '#000000',
  'width': 2,
  'usePressure': false,
  'points': [
    [10, 40, 0.5, 0],
    [50, 40, 0.5, 10],
  ],
};

Map<String, dynamic> _sticky() => {
  'id': _id(10),
  'type': 'sticky',
  'x': 100,
  'y': 200,
  'width': 160,
  'height': 160,
  'color': '#fff3a6',
  'elements': <dynamic>[_child()],
};

Note _note() {
  final j = createNote(
    title: 'Lecture',
    existingTitles: const [],
    background: 'plain',
    orientation: 'portrait',
    noteId: _id(1),
    pageId: _id(1001),
    pageRev: _id(2001),
    metaRev: _id(3001),
    orderRev: _id(4001),
    now: '2000-01-01T12:00:00.000Z',
    editedBy: 'Pixel 8',
  ).note!.copyJson();
  ((j['pages'] as List).first as Map)['elements'] = [_sticky()];
  return Note.parse(j).note!;
}

void main() {
  test('paste needs one id per element and one per sticky child', () {
    expect(
      pasteIdCount([
        _sticky(),
        _child(),
        {..._sticky(), 'width': 1},
      ]),
      4,
    );
  });

  testWidgets('lasso a note, drag it, copy and paste it', (t) async {
    resetStylusSeen();
    final docs = Directory.systemTemp.createTempSync('kkj-sticky-lasso-');
    final data = NoteData(() async => docs);
    File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(encodeKkj(_note()));
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {
        // cleaned up later
      }
    });

    Future<void> settle() async {
      for (var i = 0; i < 40; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await t.pump();
      }
      await t.pumpAndSettle();
    }

    await pumpApp(t, noteData: data, prefs: const {});
    await settle();
    await t.tap(find.text('Lecture'));
    await settle();

    final page = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PagePainter,
    );
    PagePainter painter() =>
        t.widget<CustomPaint>(page.first).painter! as PagePainter;
    List<Map> notes() => (painter().page['elements'] as List).cast<Map>();
    Offset at(double x, double y) {
      final v = painter().viewport!;
      return t.getTopLeft(page.first) + v.offset + Offset(x, y) * v.scale;
    }

    Future<void> path(List<Offset> pts) async {
      final g = await t.startGesture(pts.first, kind: PointerDeviceKind.stylus);
      for (final p in pts.skip(1)) {
        await g.moveTo(p);
      }
      await g.up();
      await settle();
    }

    await t.tap(find.byTooltip('Lasso'));
    await t.pump();
    await path([
      at(80, 180),
      at(280, 180),
      at(280, 380),
      at(80, 380),
      at(80, 180),
    ]);
    expect(find.byType(SelectionMenu), findsOneWidget);
    // A lone sticky: no scale or rotate buttons.
    expect(
      t.widget<SelectionMenu>(find.byType(SelectionMenu)).resizable,
      isFalse,
    );

    // From the corner: no resize handle there, so this moves the note.
    await path([at(100, 200), at(115, 210), at(130, 220)]);
    expect(notes().single['x'], closeTo(130, 0.1));
    expect(notes().single['y'], closeTo(220, 0.1));
    expect(notes().single['width'], 160);
    expect(notes().single['elements'], [_child()]);

    await t.tap(find.byTooltip('Copy'));
    await t.pump();
    // A tap on a blank spot lets go; a long press there offers paste.
    await path([at(450, 600)]);
    final g = await t.startGesture(at(450, 600), kind: PointerDeviceKind.stylus);
    await t.pump(const Duration(milliseconds: 600));
    await g.up();
    await settle();
    await t.tap(find.text('Paste'));
    await settle();
    expect(notes().length, 2);
    final copy = notes()[1], kid = (copy['elements'] as List).single as Map;
    expect(copy['id'], isNot(_id(10)));
    expect(kid['id'], isNot(_id(11)));
    expect(kid['points'], _child()['points']);
    expect(copy.containsKey('layerId'), isFalse);
  });
}
