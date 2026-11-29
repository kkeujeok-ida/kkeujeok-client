// Writing inside a sticky note (spec/sticky.md "Writing").
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/eraser.dart' show Pt;
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/model/sticky.dart';
import 'package:kkeujeok/model/text_metrics.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/note_editor.dart';

import 'shell_test.dart' show pumpApp;

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

Map<String, dynamic> _stroke(int n, List<num> a, List<num> b) => {
  'id': _id(n),
  'type': 'stroke',
  'tool': 'pen',
  'color': '#000000',
  'width': 2,
  'usePressure': false,
  'points': [
    [a[0], a[1], 0.5, 0],
    [b[0], b[1], 0.5, 10],
  ],
};

/// One page with a note at (100, 200) and a page stroke hidden under it.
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
  ((j['pages'] as List).first as Map)['elements'] = [
    _stroke(5002, [150, 300], [200, 300]),
    {
      'id': _id(5001),
      'type': 'sticky',
      'x': 100,
      'y': 200,
      'width': 160,
      'height': 160,
      'color': '#fff3a6',
      'elements': <dynamic>[],
    },
  ];
  return Note.parse(j).note!;
}

void main() {
  setUpAll(() {
    TextMetrics.install(
      File('assets/fonts/Pretendard-Regular.otf').readAsBytesSync(),
      File('assets/fonts/Pretendard-SemiBold.otf').readAsBytesSync(),
    );
  });

  test('the page eraser path is cut where it is over a note', () {
    const note = Rect.fromLTWH(10, 0, 10, 10);
    final List<Pt> across = [(0, 5), (30, 5), (40, 5)];
    expect(outsideRuns(across, const [note]), [
      [(0, 5), (10, 5)],
      [(20, 5), (30, 5), (40, 5)],
    ]);
    const List<Pt> clear = [(0, 50), (30, 50)];
    expect(identical(outsideRuns(clear, const [note]).single, clear), isTrue);
    expect(outsideRuns(const [(15, 5)], const [note]), isEmpty);
    expect(stickyTextBox(10, 160, 300), (10, 150));
    expect(stickyTextBox(150, 160, 300), (80, 80));
  });

  test('a partial erase around a note is one reversible operation', () {
    final stroke = _stroke(5002, [0, 0], [0, 0]);
    stroke['points'] = [
      for (var x = 0; x <= 100; x += 10) [x, 5, 0.5, x],
    ];
    final json = _note().copyJson();
    ((json['pages'] as List).first as Map)['elements'] = [stroke];
    final note = Note.parse(json).note!;
    var n = 0;
    final op = eraseRunsOp(
      _id(1001),
      note.pages.first['elements'] as List,
      const [
        [(30, 0), (30, 10)],
        [(70, 0), (70, 10)],
      ],
      2,
      true,
      () => _id(7000 + n++),
    )!;
    const ctx = Ctx(now: '2000-01-01T12:00:01.000Z', editedBy: 'x', rev: 'r');
    final done = applyOp(note, op, ctx);
    expect((done.note!.pages.first['elements'] as List).length, 3);
    final back = applyOp(done.note!, done.inverse!, ctx);
    expect(back.note!.pages.first['elements'], [stroke]);
  });

  testWidgets('pen, eraser and text write into the note they start in', (
    t,
  ) async {
    resetStylusSeen();
    final docs = Directory.systemTemp.createTempSync('kkj-stickyw-');
    final data = NoteData(() async => docs);
    final file = File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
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

    final pageFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PagePainter,
    );
    PagePainter painter() =>
        t.widget<CustomPaint>(pageFinder.first).painter! as PagePainter;
    List<Map> els() => (painter().page['elements'] as List).cast<Map>();
    Map note() => els().singleWhere((e) => e['type'] == 'sticky');
    List<Map> kids() => (note()['elements'] as List).cast<Map>();
    List<Map> pageStrokes() =>
        els().where((e) => e['type'] == 'stroke').toList();
    Offset at(double x, double y) {
      final v = painter().viewport!;
      return t.getTopLeft(pageFinder.first) + v.offset + Offset(x, y) * v.scale;
    }

    Future<void> drag(Offset from, Offset to) async {
      final g = await t.startGesture(from, kind: PointerDeviceKind.stylus);
      await g.moveTo(Offset.lerp(from, to, 0.5)!);
      await g.moveTo(to);
      await g.up();
      await settle();
    }

    Future<void> undo() async {
      await t.tap(find.widgetWithIcon(IconButton, Icons.undo).first);
      await settle();
    }

    // Pen from the body to outside: the note's, relative to its corner.
    await drag(at(120, 250), at(320, 250));
    expect(pageStrokes().length, 1);
    expect(kids().single['points'].first[0], closeTo(20, 0.1));
    expect(kids().single['points'].first[1], closeTo(50, 0.1));
    expect(kids().single['points'].last[0], closeTo(220, 0.1));
    await undo();
    expect(kids(), isEmpty);
    await drag(at(120, 250), at(320, 250));

    // Pen from outside across the note: the page's.
    await drag(at(50, 280), at(300, 280));
    expect(pageStrokes().length, 2);
    expect(kids().length, 1);

    // Shapes go into the note.
    await t.tap(find.byTooltip('Shapes'));
    await t.pump();
    await drag(at(130, 320), at(200, 340));
    expect(pageStrokes().length, 2);
    expect(kids().length, 2);
    expect(kids().last['shape']['kind'], 'rect');
    await undo();
    expect(kids().length, 1);

    await t.tap(find.byTooltip('Eraser (Stroke)'));
    await t.pump();
    // Page eraser over the note: neither the note's stroke nor the covered
    // one (150..200, 300) goes; the visible (50..300, 280) one does.
    await drag(at(60, 250), at(60, 300));
    expect(pageStrokes().length, 1);
    await undo();
    expect(pageStrokes().length, 2);
    await drag(at(80, 300), at(300, 300));
    expect(pageStrokes().length, 2);
    expect(kids().length, 1);

    // Note eraser: only the note's stroke, though page ink lies under it.
    await drag(at(175, 240), at(175, 320));
    expect(kids(), isEmpty);
    expect(pageStrokes().length, 2);
    await undo();
    expect(kids().length, 1);

    // Text: a box in the note, kept inside it.
    await t.tap(find.byTooltip('Text'));
    await t.pump();
    await t.tapAt(at(130, 320), kind: PointerDeviceKind.stylus);
    await settle();
    await t.enterText(find.byType(TextField), 'hi');
    await t.tapAt(at(400, 500), kind: PointerDeviceKind.stylus);
    await settle();
    final box = kids().singleWhere((e) => e['type'] == 'text');
    expect(box['text'], 'hi');
    expect(box['x'], closeTo(30, 0.1));
    expect(box['width'], closeTo(130, 0.1));
    expect(els().where((e) => e['type'] == 'text'), isEmpty);

    // Moving the note moves only the note; saved and read back the same.
    final before = '${note()['elements']}';
    await drag(at(160, 202), at(200, 222));
    expect(note()['x'], closeTo(140, 0.1));
    expect('${note()['elements']}', before);
    await t.pump(const Duration(seconds: 1)); // the save is debounced
    await settle();
    final saved = await t.runAsync(() async => file.readAsBytesSync());
    final stored = (decodeKkj(saved!).note!.pages.first['elements'] as List)
        .cast<Map>()
        .singleWhere((e) => e['type'] == 'sticky');
    expect((stored['elements'] as List).length, 2);
  });
}
