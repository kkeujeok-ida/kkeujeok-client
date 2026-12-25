import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/storage/hint_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/toolbar_options_store.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/ui/tutorial.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shell_test.dart' show pumpApp;

const _newNote = 'Create a new note here';
const _folders = 'Organize notes into folders';
const _search = 'Find notes by title';
const _market = 'Get papers, covers and brushes here';

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

void main() {
  late NoteData data;

  // An existing user: one note on the device, no tutorial record.
  setUp(() {
    final docs = Directory.systemTemp.createTempSync('kkj-tut-');
    data = NoteData(() async => docs);
    final n = createNote(
      title: 'Lecture',
      existingTitles: const [],
      background: 'plain',
      orientation: 'portrait',
      noteId: _id(1),
      pageId: _id(2),
      pageRev: _id(3),
      metaRev: _id(4),
      orderRev: _id(5),
      now: '2026-10-10T12:00:00.000Z',
      editedBy: 'Pixel 8',
    ).note!;
    final f = File('${docs.path}/$noteDataDirName/${n.noteId}/working.kkj');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(encodeKkj(n));
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {
        // The OS cleans temp.
      }
    });
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 40; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await t.pump();
    }
    await t.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester t, {
    double width = 900,
    List<dynamic> overrides = const [],
  }) async {
    await pumpApp(
      t,
      width: width,
      noteData: data,
      prefs: {'language': 'en'},
      overrides: [
        hintStoreProvider.overrideWithValue(HintStore(null)),
        ...overrides,
      ],
    );
    await settle(t);
  }

  Future<void> tap(WidgetTester t, String label) async {
    await t.tap(find.text(label));
    await settle(t);
  }

  Future<void> toSettingsAndBack(WidgetTester t, {String? press}) async {
    await t.tap(find.text('Settings'));
    await settle(t);
    if (press != null) {
      await t.ensureVisible(find.text(press));
      await t.pumpAndSettle();
      await tap(t, press);
    }
    await t.pageBack();
    await settle(t);
  }

  Rect holeOf(WidgetTester t) =>
      (t
                      .widget<CustomPaint>(
                        find.byKey(const Key('tutorialHighlight')),
                      )
                      .painter!
                  as dynamic)
              .hole
          as Rect;

  // The + button is round: a circle 4dp outside it.
  void expectHighlights(WidgetTester t, GlobalKey key) {
    expect(holeOf(t), t.getRect(find.byKey(key)).inflate(4));
  }

  Future<void> openNote(WidgetTester t) async {
    await tap(t, 'Skip'); // the library's
    await tap(t, 'Lecture');
  }

  void expectAround(WidgetTester t, Finder target) {
    final paint = t.widget<CustomPaint>(
      find.byKey(const Key('tutorialHighlight')),
    );
    final hole = (paint.painter! as dynamic).hole as Rect;
    expect(hole.contains(t.getCenter(target)), isTrue);
  }

  testWidgets('editor: four steps; the pen draws nothing while open', (
    t,
  ) async {
    await start(t);
    await openNote(t);
    expect(
      find.text('Pick a pen or tool. Tap it again for settings'),
      findsOneWidget,
    );
    final g = await t.startGesture(
      const Offset(450, 1600),
      kind: PointerDeviceKind.stylus,
    );
    await g.moveBy(const Offset(120, 80));
    await g.up();
    await settle(t);
    expect(t.getTopLeft(find.text('Tutorial')).dy, 16);
    await tap(t, 'Next');
    expectAround(t, find.byTooltip('Undo').first);
    // Undo sits in the top left corner: the label steps down.
    expect(t.getTopLeft(find.text('Tutorial')).dy, greaterThan(1000));
    await tap(t, 'Next');
    expectAround(t, find.byTooltip('Pages'));
    await tap(t, 'Next');
    expectAround(t, find.byTooltip('More'));
    await tap(t, 'Done');
    final undo = find.ancestor(
      of: find.byIcon(Icons.undo),
      matching: find.byType(IconButton),
    );
    expect(t.widget<IconButton>(undo.first).onPressed, isNull); // no stroke
  });

  testWidgets('editor: folded tools, step 1 points at the tools button', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'toolbarOptions': '{"toolArea":{"slots":"popup"}}',
    });
    final sp = await SharedPreferences.getInstance();
    await start(
      t,
      overrides: [
        toolbarOptionsStoreProvider.overrideWithValue(ToolbarOptionsStore(sp)),
      ],
    );
    await openNote(t);
    final button = find.ancestor(
      of: find.byIcon(Icons.menu),
      matching: find.byType(IconButton),
    );
    expect(holeOf(t).center, t.getRect(button).center);
    expect(holeOf(t).width, holeOf(t).height); // a circle
  });

  testWidgets('first entry: four steps, then Done', (t) async {
    await start(t);
    expect(find.text(_newNote), findsOneWidget);
    expect(find.text('1/4'), findsOneWidget);
    expectHighlights(t, TutorialKeys.fab);
    await tap(t, 'Next');
    expect(find.text(_folders), findsOneWidget);
    expectHighlights(t, TutorialKeys.fab); // no folders yet: the + button
    await tap(t, 'Next');
    expect(find.text(_search), findsOneWidget);
    await tap(t, 'Next');
    expect(find.text(_market), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(find.text('4/4'), findsOneWidget);
    await tap(t, 'Done');
    expect(find.text(_market), findsNothing);
  });

  testWidgets('Skip closes it; re-entry stays closed; replay opens it', (
    t,
  ) async {
    await start(t);
    await tap(t, 'Skip');
    expect(find.text(_newNote), findsNothing);
    await toSettingsAndBack(t);
    expect(find.text(_newNote), findsNothing);
    await toSettingsAndBack(t, press: 'Show tutorials again');
    expect(find.text(_newNote), findsOneWidget);
    await t.binding.handlePopRoute(); // system back = Skip
    await settle(t);
    expect(find.text(_newNote), findsNothing);
  });

  testWidgets('a step with no target on screen is left out', (t) async {
    await start(t, width: 400); // phone: the market sits in the closed drawer
    await tap(t, 'Next');
    expectHighlights(t, TutorialKeys.fab); // no folder: the + button
    await tap(t, 'Next');
    expect(find.text(_search), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('tall target keeps the card on screen; scrolled-out is absent', (
    t,
  ) async {
    t.view.physicalSize = const Size(800, 360);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final tall = GlobalKey(), above = GlobalKey();
    final scroll = ScrollController(initialScrollOffset: 100);
    addTearDown(scroll.dispose);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Padding(
          padding: const EdgeInsets.only(top: 100),
          child: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                SizedBox(key: above, width: 100, height: 50),
                const SizedBox(height: 50),
                SizedBox(key: tall, width: 100, height: 600),
              ],
            ),
          ),
        ),
      ),
    );
    showTutorial(t.element(find.byKey(tall)), [
      (targets: [above], text: 'scrolled out'),
      (targets: [tall], text: 'tall'),
    ], () {});
    await t.pumpAndSettle();
    expect(find.text('scrolled out'), findsNothing);
    for (final label in ['Skip', 'Done']) {
      final button = t.getRect(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      expect(button.top, greaterThanOrEqualTo(0));
      expect(button.bottom, lessThanOrEqualTo(360));
    }
  });

  testWidgets('rotation: the highlight follows the target', (t) async {
    await start(t);
    for (final size in const [
      Size(700, 1200),
      Size(400, 900),
      Size(1200, 700),
    ]) {
      t.view.physicalSize = size;
      await settle(t);
      expect(find.text(_newNote), findsOneWidget);
      expectHighlights(t, TutorialKeys.fab);
      expect(t.takeException(), isNull);
    }
  });
}
