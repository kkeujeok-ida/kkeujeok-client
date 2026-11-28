// Sticky notes on screen (spec/sticky.md "Editing").
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/model/sticky.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/note_editor.dart';

import 'shell_test.dart' show pumpApp;

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

Note _note({String? kind}) {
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
  if (kind != null) {
    // An unknown kind is viewed only; it gets a note to look at.
    (j['meta'] as Map)['kind'] = kind;
    ((j['pages'] as List).first as Map)['elements'] = [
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
  }
  return Note.parse(j).note!;
}

void main() {
  test('create position is centred and kept inside the page', () {
    expect(
      stickyCreateAt(const Offset(300, 400), 600, 800),
      const Rect.fromLTWH(220, 320, 160, 160),
    );
    expect(stickyCreateAt(Offset.zero, 600, 800).topLeft, Offset.zero);
    expect(
      stickyCreateAt(const Offset(600, 800), 600, 800).topLeft,
      const Offset(440, 640),
    );
  });

  test('move and resize stay in the page, at least 80', () {
    const r = Rect.fromLTWH(100, 100, 160, 160);
    Rect drag(StickyPart p, Offset d) => stickyDrag(r, p, d, 600, 800);
    expect(
      drag(StickyPart.band, const Offset(-500, 900)),
      const Rect.fromLTWH(0, 640, 160, 160),
    );
    expect(
      drag(StickyPart.bottomRight, const Offset(-500, -500)),
      const Rect.fromLTWH(100, 100, 80, 80),
    );
    expect(
      drag(StickyPart.topLeft, const Offset(500, 500)),
      const Rect.fromLTWH(180, 180, 80, 80),
    );
    expect(
      drag(StickyPart.topRight, const Offset(900, -900)),
      const Rect.fromLTWH(100, 0, 500, 260),
    );
    expect(
      drag(StickyPart.bottomLeft, const Offset(-900, 0)),
      const Rect.fromLTWH(0, 100, 260, 160),
    );
  });

  test('hit test: top note first, ⋯ before a corner, body, malformed', () {
    Map<String, dynamic> s(String id, num x, {num w = 160}) => {
      'id': id,
      'type': 'sticky',
      'x': x,
      'y': 0,
      'width': w,
      'height': 160,
      'color': '#ffffff',
      'elements': <dynamic>[],
    };
    final els = [s('under', 0), s('top', 100), s('bad', 0, w: 10)];
    (String, StickyPart)? at(double x, double y) {
      final h = stickyHit(els, Offset(x, y), 16);
      return h == null ? null : (h.sticky['id'] as String, h.part);
    }

    expect(at(120, 11), ('top', StickyPart.band));
    expect(at(120, 12), ('top', StickyPart.body));
    // 16 pt from the ⋯ centre (242, 3) and from the corner (260, 0).
    expect(at(250, 8), ('top', StickyPart.more));
    expect(at(270, -10), ('top', StickyPart.topRight));
    expect(at(180, 80), ('top', StickyPart.body));
    expect(at(50, 80), ('under', StickyPart.body));
    expect(at(400, 80), isNull);
  });

  group('editor', () {
    late Directory docs;
    late NoteData data;

    void seed({String? kind}) {
      resetStylusSeen();
      docs = Directory.systemTemp.createTempSync('kkj-sticky-');
      data = NoteData(() async => docs);
      File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(encodeKkj(_note(kind: kind)));
      addTearDown(() {
        try {
          docs.deleteSync(recursive: true);
        } on FileSystemException {
          // cleaned up later
        }
      });
    }

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 40; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await t.pump();
      }
      await t.pumpAndSettle();
    }

    Future<void> open(WidgetTester t) async {
      await pumpApp(t, noteData: data, prefs: const {});
      await settle(t);
      await t.tap(find.text('Lecture'));
      await settle(t);
    }

    Finder pageFinder() => find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PagePainter,
    );

    PagePainter painter(WidgetTester t) =>
        t.widget<CustomPaint>(pageFinder().first).painter! as PagePainter;

    List<Map> notes(WidgetTester t) =>
        (painter(t).page['elements'] as List).cast<Map>();

    /// The screen point of a page point.
    Offset at(WidgetTester t, double x, double y) {
      final v = painter(t).viewport!;
      return t.getTopLeft(pageFinder().first) +
          v.offset +
          Offset(x, y) * v.scale;
    }

    Future<void> tapAt(WidgetTester t, Offset p) async {
      await t.tapAt(p, kind: PointerDeviceKind.stylus);
      await settle(t);
    }

    Future<void> drag(WidgetTester t, Offset from, Offset to) async {
      final g = await t.startGesture(from, kind: PointerDeviceKind.stylus);
      await g.moveTo(Offset.lerp(from, to, 0.5)!);
      await g.moveTo(to);
      await g.up();
      await settle(t);
    }

    Future<void> undo(WidgetTester t) async {
      await t.tap(find.widgetWithIcon(IconButton, Icons.undo).first);
      await settle(t);
    }

    (num, num, num, num) place(Map s) =>
        (s['x'] as num, s['y'] as num, s['width'] as num, s['height'] as num);

    testWidgets('create, move with the pen, resize, color, delete, undo', (
      t,
    ) async {
      seed();
      await open(t);
      await t.tap(find.byTooltip('Sticky note'));
      await t.pump();
      await tapAt(t, at(t, 300, 400));
      expect(notes(t).single['color'], stickyDefaultColor);
      expect(place(notes(t).single), (220, 320, 160, 160));

      // A body drag moves nothing and makes nothing.
      await drag(t, at(t, 300, 420), at(t, 340, 460));
      expect(place(notes(t).single), (220, 320, 160, 160));

      // The pen on the band: the note moves, no stroke.
      await t.tap(find.byTooltip('Lasso'));
      await t.tap(find.byTooltip('Sticky note'));
      await t.pump();
      await drag(t, at(t, 260, 322), at(t, 270, 342));
      expect(notes(t).length, 1);
      expect(notes(t).single['x'], closeTo(230, 0.1));
      expect(notes(t).single['y'], closeTo(340, 0.1));
      await undo(t);
      expect(place(notes(t).single), (220, 320, 160, 160));

      await drag(t, at(t, 380, 480), at(t, 200, 300));
      expect(place(notes(t).single), (220, 320, 80, 80));
      await undo(t);

      await tapAt(t, at(t, 362, 323)); // ⋯
      await t.tap(find.bySemanticsLabel('Blue'));
      await settle(t);
      expect(notes(t).single['color'], '#c5e3ff');
      await t.tap(find.text('Delete sticky note'));
      await settle(t);
      expect(notes(t), isEmpty);
      await undo(t);
      await undo(t);
      expect(notes(t).single['color'], stickyDefaultColor);

      // Saved: the note on disk has it.
      final saved = await t.runAsync(
        () async =>
            File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
                .readAsBytesSync(),
      );
      expect(
        (decodeKkj(saved!).note!.pages.first['elements'] as List).length,
        1,
      );
    });

    testWidgets('a pen stroke does not start on the band; cancel is no-op', (
      t,
    ) async {
      seed();
      await open(t);
      await t.tap(find.byTooltip('Sticky note'));
      await t.pump();
      await tapAt(t, at(t, 0, 0));
      expect(place(notes(t).single), (0, 0, 160, 160));
      final g = await t.startGesture(
        at(t, 60, 10),
        kind: PointerDeviceKind.touch,
      );
      await g.moveTo(at(t, 200, 200));
      await g.cancel();
      await settle(t);
      expect(place(notes(t).single), (0, 0, 160, 160));
    });

    testWidgets('read only: shown, never changed', (t) async {
      seed(kind: 'mystery');
      await open(t);
      await drag(t, at(t, 160, 210), at(t, 300, 300));
      expect(place(notes(t).single), (100, 200, 160, 160));
      await tapAt(t, at(t, 242, 212));
      expect(find.text('Delete sticky note'), findsNothing);
    });
  });
}
