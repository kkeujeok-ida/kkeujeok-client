import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/split_pens.dart';
import 'package:kkeujeok/model/text_metrics.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/note_store.dart';
import 'package:kkeujeok/storage/pen_slots_store.dart';
import 'package:kkeujeok/storage/toolbar_options_store.dart';
import 'package:kkeujeok/ui/note_editor.dart';
import 'package:kkeujeok/ui/pen_toolbar.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/ui/split_controls.dart';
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

  testWidgets('split toolbar: values per pen, edit windows, restart', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'penSlots': 'keep'});
    final sp = await SharedPreferences.getInstance();
    for (final vertical in [false, true]) {
      await sp.remove('splitPens');
      await t.pumpWidget(
        ProviderScope(
          key: ValueKey(vertical),
          overrides: [
            penSlotsStoreProvider.overrideWithValue(PenSlotsStore(sp)),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: Consumer(
                  builder: (context, ref, _) {
                    final s = ref.watch(splitPensProvider);
                    return PenToolbar(
                      slots: [
                        for (final p in s['pens'] as List) splitPenOf(p as Map),
                      ],
                      selectedSlot: s['selected'] as int,
                      onSlotTap: (i) => ref
                          .read(splitPensProvider.notifier)
                          .apply({'type': 'selectPen', 'index': i}),
                      splitExtent: 600,
                      vertical: vertical,
                      toolsPopup: true,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byTooltip('Add pen slot'), findsNothing);

      // A second tap on the picked color opens its editor; delete is there.
      await t.tap(find.bySemanticsLabel('Color: Black'));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete'));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Color: Black'), findsNothing);

      // A second tap on the picked width opens its editor.
      await t.tap(find.bySemanticsLabel('Width 2.0 pt'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Width +'));
      await t.pumpAndSettle();
      await t.tapAt(const Offset(790, 590));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Width 2.1 pt'), findsOneWidget);

      await t.tap(find.bySemanticsLabel('Opacity 100%'));
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(Slider)).height, kMinInteractiveDimension);
      await t.tapAt(t.getCenter(find.byType(Slider)));
      await t.pumpAndSettle();
      await t.tapAt(const Offset(790, 590));
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('Opacity 100%'), findsNothing);

      // Read again from disk, as after a restart.
      final back = PenSlotsStore(sp).readSplitPensState(const {
        'pen': ['#000000'],
        'highlighter': ['#ffe066'],
      });
      final pen = (back['pens'] as List)[0] as Map;
      expect(pen['width'], 2.1);
      expect(pen['color'], isNot('#000000'));
      expect((pen['brush'] as Map)['opacity'], closeTo(0.5, 0.05));
      expect(((back['pens'] as List)[1] as Map)['width'], 1.5);
      expect(sp.getString('penSlots'), 'keep');

      // A highlighter has no opacity to change.
      await t.tap(find.bySemanticsLabel(RegExp('Highlighter')).first);
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel(RegExp('Opacity')));
      await t.pumpAndSettle();
      expect(find.byType(Slider), findsNothing);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('editor: split pen takes strokes and gestures', (t) async {
    SharedPreferences.setMockInitialValues({
      'toolbarOptions': '{"style":"split"}',
    });
    final sp = await SharedPreferences.getInstance();
    await pumpApp(
      t,
      noteData: data,
      noteStore: store,
      prefs: {'toolbarOptions': '{"style":"split"}'},
      overrides: [
        toolbarOptionsStoreProvider.overrideWithValue(ToolbarOptionsStore(sp)),
      ],
    );
    await settle(t);
    await t.tap(find.text('Alpha'));
    await settle(t);
    final c = ProviderScope.containerOf(t.element(find.byType(NoteEditor)));
    expect(find.byType(SplitControls), findsOneWidget);
    Map pen() => (c.read(splitPensProvider)['pens'] as List)[0] as Map;
    final slot = c.read(penSlotsProvider)[0];
    await drag(t, const [Offset(0, -20), Offset(0, -80)]);
    expect(pen()['width'], greaterThan(2));
    expect(pen()['widths'], [1, pen()['width'], 4]);
    expect(c.read(penSlotsProvider)[0].width, slot.width);
    await t.pump(const Duration(milliseconds: 700));

    c.read(splitPensProvider.notifier).apply({
      'type': 'selectColor',
      'index': 2,
    });
    await settle(t);
    PagePainter painter() =>
        t
                .widgetList<CustomPaint>(
                  find.descendant(
                    of: find.byType(NoteEditor),
                    matching: find.byWidgetPredicate(
                      (w) => w is CustomPaint && w.painter is PagePainter,
                    ),
                  ),
                )
                .first
                .painter!
            as PagePainter;
    final view = painter().viewport!;
    final from = view.offset + const Offset(150, 300) * view.scale;
    await t.dragFrom(
      from,
      const Offset(120, 40),
      kind: PointerDeviceKind.stylus,
    );
    await settle(t);
    final stroke = (painter().page['elements'] as List).single as Map;
    expect(stroke['color'], '#1971c2');
    expect(stroke['width'], pen()['width']);

    // A phone: the pen list keeps three cells beside the scrolling controls.
    t.view.physicalSize = const Size(411, 900);
    await settle(t);
    final list = find.descendant(
      of: find.byType(PenToolbar),
      matching: find.byType(ReorderableListView),
    );
    expect(t.getSize(list).width, greaterThanOrEqualTo(3 * 32));
    expect(t.takeException(), isNull);
  });

  testWidgets('editor: add, set up and delete split pens', (t) async {
    SharedPreferences.setMockInitialValues({
      'toolbarOptions': '{"style":"split"}',
    });
    var sp = await SharedPreferences.getInstance();
    await pumpApp(
      t,
      noteData: data,
      noteStore: store,
      prefs: {'toolbarOptions': '{"style":"split"}'},
      overrides: [
        toolbarOptionsStoreProvider.overrideWithValue(ToolbarOptionsStore(sp)),
      ],
    );
    sp = await SharedPreferences.getInstance(); // pumpApp reset the mock
    await settle(t);
    await t.tap(find.text('Alpha'));
    await settle(t);
    final c = ProviderScope.containerOf(t.element(find.byType(NoteEditor)));
    List pens() => c.read(splitPensProvider)['pens'] as List;
    final slots = sp.getString('penSlots');

    Future<void> tapOn(Finder f) async {
      await t.ensureVisible(f);
      await t.tap(f);
      await settle(t);
    }

    Future<void> close() async {
      await t.tapAt(const Offset(10, 590));
      await settle(t);
    }

    await tapOn(find.byTooltip('Add pen'));
    await tapOn(find.bySemanticsLabel('Fountain pen'));
    await tapOn(find.text('Add'));
    expect(pens(), hasLength(4));
    expect(c.read(splitPensProvider)['selected'], 3);

    // Two fountain pens keep their own advanced settings.
    for (final i in [3, 1]) {
      c.read(splitPensProvider.notifier)
        ..apply({'type': 'selectPen', 'index': i})
        ..apply({'type': 'setOpacity', 'value': i == 3 ? 0.4 : 0.6})
        ..apply({'type': 'editWidth', 'value': 1.0 + i});
      await settle(t);
      await tapOn(
        find.bySemanticsLabel(RegExp('^Fountain pen')).at(i == 3 ? 1 : 0),
      );
      expect(find.text('Delete pen'), findsOneWidget);
      expect(find.byType(Slider), findsNothing);
      await tapOn(find.text('Advanced brush settings'));
      await tapOn(find.text('Width pressure curve').first);
      await close();
    }
    final back = PenSlotsStore(sp).readSplitPensState(const {
      'pen': ['#000000'],
      'highlighter': ['#ffe066'],
    });
    for (final i in [1, 3]) {
      final pen = (back['pens'] as List)[i] as Map;
      expect((pen['brush'] as Map)['pressureCurve'], isNotNull);
      expect((pen['brush'] as Map)['opacity'], i == 3 ? 0.4 : 0.6);
      expect((pen['widths'] as List)[1], 1.0 + i);
    }
    expect(sp.getString('penSlots'), slots);

    // The kind icon changes the kind; delete can be undone.
    await tapOn(find.bySemanticsLabel(RegExp('^Fountain pen')).at(0));
    await tapOn(find.bySemanticsLabel('Pencil'));
    expect((pens()[1] as Map)['tool'], 'pencil');
    await tapOn(find.text('Delete pen'));
    expect(pens(), hasLength(3));
    await tapOn(find.text('Undo'));
    expect((pens()[1] as Map)['tool'], 'pencil');

    while (pens().length < maxSplitPens) {
      c.read(splitPensProvider.notifier).apply({
        'type': 'addPen',
        'tool': 'pen',
      });
    }
    await settle(t);
    expect(
      t
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Add pen'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    while (pens().length > 1) {
      c.read(splitPensProvider.notifier).apply({
        'type': 'deletePen',
        'index': 0,
      });
    }
    await settle(t);
    await tapOn(find.bySemanticsLabel(RegExp(r'^Pen,')));
    await t.tap(find.text('Delete pen'), warnIfMissed: false);
    await settle(t);
    expect(pens(), hasLength(1));
    expect(t.takeException(), isNull);
  });
}
