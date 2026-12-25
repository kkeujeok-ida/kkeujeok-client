import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/pen.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/tools_off_store.dart';
import 'package:kkeujeok/ui/note_editor.dart';
import 'package:kkeujeok/ui/pen_toolbar.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/ui/tool_visibility_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';

import 'shell_test.dart' show pumpApp;

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

void main() {
  late Directory docs;
  late NoteData data;

  setUp(() {
    docs = Directory.systemTemp.createTempSync('kkj-tools-');
    data = NoteData(() async => docs);
    final note = createNote(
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
    ).note!;
    File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(encodeKkj(note));
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {
        // cleaned up later
      }
    });
  });

  test('a broken stored value reads as everything on', () async {
    SharedPreferences.setMockInitialValues({'toolsOff': '{nope'});
    final store = ToolsOffStore(await SharedPreferences.getInstance());
    expect(store.read(), isEmpty);
  });

  testWidgets('settings: the only pen kind cannot be turned off', (t) async {
    t.view.physicalSize = const Size(600, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ToolVisibilityScreen(),
        ),
      ),
    );
    expect(find.byType(SwitchListTile), findsNWidgets(21));
    for (final id in penTools.skip(1)) {
      await t.tap(find.byKey(ValueKey(id)));
      await t.pump();
    }
    final pen = t.widget<SwitchListTile>(find.byKey(const ValueKey('pen')));
    expect(pen.value, isTrue);
    expect(pen.onChanged, isNull);
    expect(find.text('At least one pen kind stays on'), findsOneWidget);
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

  testWidgets('editor hides, reselects, adds a slot and restores', (t) async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    await pumpApp(
      t,
      noteData: data,
      overrides: [toolsOffStoreProvider.overrideWithValue(ToolsOffStore(sp))],
    );
    await settle(t);
    await t.tap(find.text('Lecture'));
    await settle(t);
    final box = ProviderScope.containerOf(t.element(find.byType(NoteEditor)));
    PenToolbar bar() => t.widget<PenToolbar>(find.byType(PenToolbar));
    List<Pen> all() => box.read(penSlotsProvider);
    int selected() => box.read(selectedPenSlotProvider);
    Future<void> set(String id, bool off) async {
      box.read(toolsOffProvider.notifier).set(id, off);
      await t.pumpAndSettle();
    }

    // A second non-pen slot, so there is something to reorder.
    box.read(penSlotsProvider.notifier).addDefault('tape');
    box.read(penSlotsProvider.notifier).select(0);
    await t.pumpAndSettle();

    final before = all().map((p) => p.tool).toList();
    expect(before.first, 'pen');
    final others = [
      for (final p in all())
        if (p.tool != 'pen') p,
    ];

    // The ⋯ panel sets the tool area; the toolbar follows at once.
    await t.tap(find.byTooltip('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Show or hide tools'));
    await t.pumpAndSettle();
    await t.tap(find.text('Open on tap'));
    await t.pumpAndSettle();
    expect(box.read(toolbarOptionsProvider)['toolArea']['slots'], 'popup');
    expect(find.byTooltip('Lasso'), findsNothing);
    await t.tap(find.text('Show on toolbar'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(5, 500));
    await t.pumpAndSettle();
    expect(find.byTooltip('Lasso'), findsOneWidget);

    // The current mode is turned off: back to the pen, its button gone.
    await t.tap(find.byTooltip('Lasso'));
    await t.pumpAndSettle();
    await set('lasso', true);
    expect(find.byTooltip('Lasso'), findsNothing);
    expect(bar().lassoSelected, isFalse);
    await t.sendKeyEvent(LogicalKeyboardKey.keyL);
    await t.pumpAndSettle();
    expect(bar().lassoSelected, isFalse);

    // The selected slot's kind is turned off: the first shown slot instead.
    await set('pen', true);
    expect(bar().slots, others);
    expect(selected(), all().indexOf(others.first));
    expect(all().map((p) => p.tool), before);

    // A tap and a drag on the filtered bar reach the right slots.
    bar().onSlotTap!(1);
    await t.pumpAndSettle();
    expect(all()[selected()], same(others[1]));
    bar().onMove!(1, 0);
    await t.pumpAndSettle();
    expect(bar().slots.first, same(others[1]));
    expect(all().length, before.length);

    // Digit 2 is the second shown slot.
    await t.sendKeyEvent(LogicalKeyboardKey.digit2);
    await t.pumpAndSettle();
    expect(all()[selected()], same(bar().slots[1]));

    // Every slot hidden: the first enabled kind's slot is added and picked.
    for (final k in {...before}) {
      await set(k, true);
    }
    expect(all().length, before.length + 1);
    expect(bar().slots.single, same(all().last));
    expect(selected(), before.length);

    // On again: the hidden slots are back.
    for (final k in {...before}) {
      await set(k, false);
    }
    await set('lasso', false);
    expect(bar().slots.length, before.length + 1);
    expect(find.byTooltip('Lasso'), findsOneWidget);
    expect(sp.getString('toolsOff'), '[]');
  });
}
