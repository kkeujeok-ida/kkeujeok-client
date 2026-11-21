// Story 48.3: three-finger vertical gesture changes brush size / opacity.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/model/pen.dart';
import 'package:kkeujeok/model/text_metrics.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/storage/gesture_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/note_store.dart';
import 'package:kkeujeok/ui/note_editor.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shell_test.dart' show pumpApp;

const _nid = '01926f3a-0000-7000-8000-000000000001';

void main() {
  late Directory docs;
  late NoteData data;
  late NoteStore store;

  setUpAll(() {
    TextMetrics.install(
      File('assets/fonts/Pretendard-Regular.otf').readAsBytesSync(),
      File('assets/fonts/Pretendard-SemiBold.otf').readAsBytesSync(),
    );
  });

  setUp(() {
    resetStylusSeen();
    docs = Directory.systemTemp.createTempSync('kkj-gv-');
    data = NoteData(() async => docs);
    store = NoteStore(data);
    final n = createNote(
      title: 'Alpha',
      existingTitles: const [],
      background: 'plain',
      orientation: 'portrait',
      noteId: _nid,
      pageId: '01926f3a-0000-7000-8000-0000000003e9',
      pageRev: '01926f3a-0000-7000-8000-0000000007d1',
      metaRev: '01926f3a-0000-7000-8000-000000000bb9',
      orderRev: '01926f3a-0000-7000-8000-000000000fa1',
      now: '2000-01-01T12:00:00.000Z',
      editedBy: 'Pixel 8',
    ).note!;
    File('${docs.path}/$noteDataDirName/$_nid/working.kkj')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(encodeKkj(n));
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {}
    });
  });

  Future<void> settle(WidgetTester t) async {
    var idle = 0;
    for (var i = 0; i < 1000 && idle < 30; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await t.pump();
      idle = t.binding.hasScheduledFrame ? 0 : idle + 1;
    }
    await t.pumpAndSettle();
  }

  Future<ProviderContainer> open(
    WidgetTester t, {
    String gestures = '',
  }) async {
    SharedPreferences.setMockInitialValues({
      if (gestures.isNotEmpty) 'gestures': gestures,
    });
    final sp = await SharedPreferences.getInstance();
    await pumpApp(
      t,
      noteData: data,
      noteStore: store,
      overrides: [gestureStoreProvider.overrideWithValue(GestureStore(sp))],
    );
    await settle(t);
    await t.tap(find.text('Alpha'));
    await settle(t);
    return ProviderScope.containerOf(t.element(find.byType(NoteEditor)));
  }

  var ptr = 500;
  var clock = 50000;

  /// Lands three fingers, moves them by each of [steps] (cumulative),
  /// runs [during] before lifting, then lifts.
  Future<void> drag(
    WidgetTester t,
    List<Offset> steps, {
    Future<void> Function()? during,
  }) async {
    final ids = [for (var i = 0; i < 3; i++) ++ptr];
    clock += 1000;
    final from = [for (var i = 0; i < 3; i++) Offset(350 + i * 60.0, 400)];
    for (var i = 0; i < 3; i++) {
      t.binding.handlePointerEvent(
        PointerDownEvent(
          pointer: ids[i],
          kind: PointerDeviceKind.touch,
          position: from[i],
          timeStamp: Duration(milliseconds: clock + i * 10),
        ),
      );
    }
    for (final s in steps) {
      for (var i = 0; i < 3; i++) {
        t.binding.handlePointerEvent(
          PointerMoveEvent(
            pointer: ids[i],
            kind: PointerDeviceKind.touch,
            position: from[i] + s,
            timeStamp: Duration(milliseconds: clock + 400),
          ),
        );
      }
    }
    await t.pump();
    await during?.call();
    for (var i = 0; i < 3; i++) {
      t.binding.handlePointerEvent(
        PointerUpEvent(
          pointer: ids[i],
          kind: PointerDeviceKind.touch,
          position: from[i] + steps.last,
          timeStamp: Duration(milliseconds: clock + 450),
        ),
      );
    }
    await t.pump();
  }

  testWidgets('pen: three fingers up grows width, text shows then fades', (
    t,
  ) async {
    final c = await open(t);
    final before = c.read(penSlotsProvider)[0];
    final (lo, hi) = penWidthRange(before.tool);
    final depth = c.read(noteHistoriesProvider)[_nid]?.undoDepth ?? 0;
    await drag(
      t,
      const [Offset(0, -20), Offset(0, -80)],
      during: () async {
        // Live: shown, not yet written.
        expect(find.textContaining(' pt'), findsOneWidget);
        expect(c.read(penSlotsProvider)[0].width, before.width);
      },
    );
    final want = before.width + 60 / 300 * (hi - lo);
    expect(c.read(penSlotsProvider)[0].width, closeTo(want, 0.06));
    expect(find.textContaining(' pt'), findsOneWidget); // lingers
    await t.pump(const Duration(milliseconds: 700));
    expect(find.textContaining(' pt'), findsNothing);
    expect(c.read(noteHistoriesProvider)[_nid]?.undoDepth ?? 0, depth);
  });

  testWidgets('opacity bound: percent shown and written; none on highlighter', (
    t,
  ) async {
    final c = await open(
      t,
      gestures: '{"threeVertical":"opacity","fourVertical":"none"}',
    );
    final p0 = c.read(penSlotsProvider)[0];
    expect(p0.tool, isNot('highlighter'));
    await drag(
      t,
      const [Offset(0, 20), Offset(0, 80)],
      during: () async => expect(find.textContaining('%'), findsOneWidget),
    );
    final op = c.read(penSlotsProvider)[0].brush?['opacity'] as double;
    expect(op, closeTo(1 - 60 / 300 * 0.95, 0.011));
    await t.pump(const Duration(milliseconds: 700));
    // Highlighter ignores opacity.
    final hi = c
        .read(penSlotsProvider)
        .indexWhere((p) => p.tool == 'highlighter');
    expect(hi, isNonNegative);
    c.read(penSlotsProvider.notifier).select(hi);
    await settle(t);
    await drag(
      t,
      const [Offset(0, 20), Offset(0, 80)],
      during: () async => expect(find.textContaining('%'), findsNothing),
    );
    expect(c.read(penSlotsProvider)[hi].brush?['opacity'], isNull);
  });

  testWidgets('eraser and text targets; lasso does nothing', (t) async {
    final c = await open(t);
    await t.tap(find.byTooltip(RegExp('^Eraser')));
    await settle(t);
    expect(c.read(eraserWidthProvider), 12);
    await drag(t, const [Offset(0, 20), Offset(0, 80)]);
    expect(c.read(eraserWidthProvider), closeTo(12 - 60 / 300 * 38, 0.06));
    await t.pump(const Duration(milliseconds: 700));

    await t.tap(find.byTooltip('Text'));
    await settle(t);
    await drag(t, const [Offset(0, -20), Offset(0, -80)]);
    expect(c.read(textSizeProvider), 34);
    await t.pump(const Duration(milliseconds: 700));

    await t.tap(find.byTooltip('Lasso'));
    await settle(t);
    await drag(
      t,
      const [Offset(0, -20), Offset(0, -80)],
      during: () async => expect(find.textContaining(' pt'), findsNothing),
    );
    expect(c.read(textSizeProvider), 34);
  });

  testWidgets('no 3-finger gesture bound: nothing arms', (t) async {
    final c = await open(
      t,
      gestures: '{"threeHorizontal":"none","threeVertical":"none"}',
    );
    final w = c.read(penSlotsProvider)[0].width;
    await drag(
      t,
      const [Offset(0, -20), Offset(0, -80)],
      during: () async => expect(find.textContaining(' pt'), findsNothing),
    );
    expect(c.read(penSlotsProvider)[0].width, w);
  });
}
