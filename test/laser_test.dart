// The laser pointer (spec/laser.md).
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/gestures.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/pen_slots_store.dart';
import 'package:kkeujeok/ui/laser.dart';
import 'package:kkeujeok/ui/note_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  // An unknown kind is viewed only (spec/canvas.md canvas.kind).
  if (kind != null) (j['meta'] as Map)['kind'] = kind;
  return Note.parse(j).note!;
}

void main() {
  test('unknown stored values are tracker and red', () async {
    SharedPreferences.setMockInitialValues({
      'laserMode': 'beam',
      'laserColor': 7,
    });
    final s = PenSlotsStore(await SharedPreferences.getInstance()).readLaser();
    expect(s.mode, LaserMode.tracker);
    expect(s.color, LaserColor.red);
  });

  test('two taps with the laser do not fit width', () {
    expect(
      gestureDoubleTap(
        firstAt: Offset.zero,
        firstUp: 0,
        secondAt: Offset.zero,
        secondDown: 100,
        kind: 'touch',
        fingers: 1,
        fingerWrites: false,
        tool: 'laser',
        onTarget: false,
      ),
      isFalse,
    );
  });

  testWidgets('tracker keeps strokes, then fades them together', (t) async {
    final trail = LaserTrail(const TestVSync());
    addTearDown(trail.dispose);
    void down(int p) => trail.down(
      p,
      'a',
      const Offset(0, 100),
      const Offset(10, 110),
      LaserMode.tracker,
    );
    down(1);
    trail.move(const Offset(20, 120));
    expect(trail.strokes.single.points, const [Offset(10, 10), Offset(20, 20)]);
    trail.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 450));
    expect(trail.opacity, 1); // held
    await t.pump(const Duration(milliseconds: 300));
    expect(trail.opacity, closeTo(0.5, 0.01));
    down(2); // before it is gone: both opaque again
    expect(trail.opacity, 1);
    expect(trail.strokes.length, 2);
    await t.pump(const Duration(seconds: 2)); // pressed: nothing fades
    expect(trail.strokes.length, 2);
    trail.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 999));
    expect(trail.strokes.length, 2);
    await t.pumpAndSettle();
    expect(trail.strokes, isEmpty);
  });

  testWidgets('pointer mode keeps one spot; cancel drops the press', (t) async {
    final trail = LaserTrail(const TestVSync());
    addTearDown(trail.dispose);
    trail.down(1, null, Offset.zero, Offset.zero, LaserMode.pointer);
    trail.move(const Offset(5, 5));
    expect(trail.strokes.single.points, const [Offset(5, 5)]);
    trail.up();
    expect(trail.strokes, isEmpty);

    trail.down(2, null, Offset.zero, Offset.zero, LaserMode.tracker);
    trail.up();
    trail.down(3, null, Offset.zero, Offset.zero, LaserMode.tracker);
    trail.cancel();
    expect(trail.pointer, isNull);
    expect(trail.strokes.length, 1); // the released one still fades out
    await t.pumpAndSettle();
    expect(trail.strokes, isEmpty);
  });

  group('editor', () {
    late Directory docs;
    late NoteData data;
    late File file;

    void seed({String? kind}) {
      resetStylusSeen();
      docs = Directory.systemTemp.createTempSync('kkj-laser-');
      data = NoteData(() async => docs);
      file = File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
        ..parent.createSync(recursive: true);
      file.writeAsBytesSync(encodeKkj(_note(kind: kind)));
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

    Future<void> open(
      WidgetTester t, [
      Map<String, Object> prefs = const {},
    ]) async {
      await pumpApp(t, noteData: data, prefs: prefs);
      await settle(t);
      await t.tap(find.text('Lecture'));
      await settle(t);
    }

    T painter<T extends CustomPainter>(WidgetTester t) => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<T>()
        .first;

    LaserTrail trail(WidgetTester t) => painter<LaserPainter>(t).trail;

    Future<TestGesture> press(
      WidgetTester t,
      PointerDeviceKind kind, [
      int pointer = 7,
    ]) async {
      final g = await t.createGesture(kind: kind, pointer: pointer);
      await g.down(const Offset(400, 500));
      await g.moveBy(const Offset(60, 40));
      await t.pump();
      return g;
    }

    Future<void> pick(WidgetTester t) async {
      await t.tap(find.byTooltip('Laser pointer'));
      await t.pump();
    }

    testWidgets('a drag shows a trail and leaves the note alone', (t) async {
      seed();
      await open(t);
      final before = file.readAsBytesSync();
      await pick(t);
      for (final kind in [PointerDeviceKind.stylus, PointerDeviceKind.touch]) {
        final g = await press(t, kind);
        expect(trail(t).strokes, isNotEmpty);
        await g.up();
        await t.pump();
      }
      await t.pumpAndSettle();
      expect(trail(t).strokes, isEmpty);
      await settle(t);
      expect(painter<PagePainter>(t).page['elements'], isEmpty);
      expect(file.readAsBytesSync(), before);
      expect(
        t
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.undo).first,
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('second finger, cancel and tool change drop the mark', (
      t,
    ) async {
      seed();
      await open(t, {'penOnlyMode': 'on'});
      await pick(t);
      var g = await press(t, PointerDeviceKind.touch);
      await g.cancel();
      await t.pump();
      expect(trail(t).strokes, isEmpty);

      g = await press(t, PointerDeviceKind.touch);
      // Pen only: a late second finger still pinches.
      await t.pump(const Duration(seconds: 1));
      final second = await t.createGesture(pointer: 8);
      await second.down(const Offset(500, 600));
      await t.pump();
      expect(trail(t).strokes, isEmpty);
      await second.up();
      await g.up();
      await t.pump();

      g = await press(t, PointerDeviceKind.stylus);
      await g.up();
      await t.pump();
      await t.tap(find.byTooltip('Lasso'));
      await t.pump();
      expect(trail(t).strokes, isEmpty);
      await t.pumpAndSettle();
    });

    testWidgets('settings are stored; read-only keeps the button', (t) async {
      seed(kind: 'mystery');
      await open(t);
      await pick(t);
      expect(trail(t).strokes, isEmpty);
      final g = await press(t, PointerDeviceKind.stylus);
      expect(trail(t).strokes, isNotEmpty);
      await g.up();
      await t.pumpAndSettle();

      await pick(t); // the picked one: its settings
      await settle(t);
      await t.tap(find.text('Pointer'));
      await t.tap(find.bySemanticsLabel('Blue'));
      await settle(t);
      final p = await SharedPreferences.getInstance();
      expect(p.getString('laserMode'), 'pointer');
      expect(p.getString('laserColor'), 'blue');
    });
  });
}
