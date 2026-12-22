// Story 80.1: a note opens where it was last looked at (spec/page-view.md "Last place").
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/model/page_view_mode.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/last_view_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/note_store.dart';
import 'package:kkeujeok/ui/note_editor.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shell_test.dart' show pumpApp;

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

final _a = _id(1001);
final _b = _id(1002);
final _c = _id(1003);

Note _note(int pages) {
  final j = createNote(
    title: 'Lecture',
    existingTitles: const [],
    background: 'plain',
    orientation: 'portrait',
    noteId: _id(1),
    pageId: _a,
    pageRev: _id(2001),
    metaRev: _id(3001),
    orderRev: _id(4001),
    now: '2000-01-01T12:00:00.000Z',
    editedBy: 'Pixel 8',
  ).note!.copyJson();
  final list = j['pages'] as List;
  for (var i = 1; i < pages; i++) {
    list.add({
      ...(list.first as Map<String, dynamic>),
      'id': [_a, _b, _c][i],
      'rev': _id(2001 + i),
    });
  }
  return Note.trusted(j);
}

class _Turn extends PageViewModeNotifier {
  @override
  PageViewMode build() =>
      const PageViewMode(pagination: PageViewPagination.turn);
}

void main() {
  late Directory docs;
  late NoteData data;
  late NoteStore store;
  late File file;

  setUp(() {
    resetStylusSeen();
    docs = Directory.systemTemp.createTempSync('kkj-multi-');
    data = NoteData(() async => docs);
    store = NoteStore(data);
    file = File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj');
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {
        // The OS cleans temp up later.
      }
    });
  });

  void seed(Note n) {
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(encodeKkj(n));
  }

  Future<void> settle(WidgetTester t) async {
    // The editor saves once the pen has been still for 700 ms.
    await t.pump(const Duration(milliseconds: 800));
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

  late LastViewStore views;

  Future<void> open(WidgetTester t, {bool again = false}) async {
    if (!again) {
      SharedPreferences.setMockInitialValues({});
      views = LastViewStore(await SharedPreferences.getInstance());
    }
    await t.pumpWidget(const SizedBox()); // the app is gone
    await pumpApp(
      t,
      noteData: data,
      noteStore: store,
      overrides: [lastViewStoreProvider.overrideWithValue(views)],
    );
    t.view.physicalSize = const Size(900, 800);
    await settle(t);
    await t.tap(find.text('Lecture'));
    await settle(t);
    expect(find.byType(NoteEditor), findsOneWidget);
  }

  List<PagePainter> painters() => [
    for (final w
        in find
            .descendant(
              of: find.byType(NoteEditor),
              matching: find.byType(CustomPaint),
            )
            .evaluate()
            .map((e) => e.widget as CustomPaint))
      if (w.painter is PagePainter) w.painter as PagePainter,
  ];

  Future<void> scroll(WidgetTester t, double dy) async {
    final p = TestPointer(7, PointerDeviceKind.mouse);
    await t.sendEventToBinding(p.hover(const Offset(450, 400)));
    await t.sendEventToBinding(p.scroll(Offset(0, dy)));
    await t.pump();
  }

  Offset at(int i) => painters()[i].viewport!.offset;

  void reorder(List<int> order) {
    final j = _note(3).copyJson();
    final p = j['pages'] as List;
    j['pages'] = [for (final i in order) p[i]];
    seed(Note.trusted(j));
  }

  testWidgets('reopened in the middle of page 3; the note is not touched', (
    t,
  ) async {
    seed(_note(3));
    await open(t);
    final start = at(0);
    await scroll(t, 3000);
    final left = at(2);
    expect(left.dy, isNot(start.dy));
    final bytes = file.readAsBytesSync();
    await open(t, again: true);
    expect(at(2).dy, closeTo(left.dy, 0.01));
    expect(file.readAsBytesSync(), bytes);

    // Another device moved the page to the front: still that page.
    reorder([1, 2, 0]);
    await open(t, again: true);
    expect(at(1).dy, closeTo(left.dy, 0.01));

    // A new window size before the view is moved keeps the page.
    t.view.physicalSize = const Size(700, 900);
    await settle(t);
    final vp = painters()[1].viewport!;
    expect(vp.scale, closeTo(700 / 595, 0.01));
    expect(vp.offset.dy, lessThan(450));
    expect(vp.offset.dy + 842 * vp.scale, greaterThan(450));
  });

  testWidgets('the page is gone: opens at the start', (t) async {
    seed(_note(3));
    await open(t);
    final start = at(0);
    await scroll(t, 3000);
    reorder([0, 1]);
    await open(t, again: true);
    expect(at(0), start);
  });

  testWidgets('turned pages rest on the page that was left', (t) async {
    seed(_note(3));
    await open(t);
    final start = at(0);
    await t.pumpWidget(const SizedBox());
    await views.write(_id(1), (pageId: _b, x: 300, y: 5));
    await pumpApp(
      t,
      noteData: data,
      noteStore: store,
      overrides: [
        lastViewStoreProvider.overrideWithValue(views),
        pageViewModeProvider.overrideWith(_Turn.new),
      ],
    );
    t.view.physicalSize = const Size(900, 800);
    await settle(t);
    await t.tap(find.text('Lecture'));
    await settle(t);
    // Page 2 is longer than the view: its near edge, not half of page 1.
    expect(at(1).dy, closeTo(start.dy, 0.01));
  });

  test('an invalid stored value is no place', () async {
    SharedPreferences.setMockInitialValues({
      'lastView.a': 'nope',
      'lastView.b': '{"pageId":1,"x":0,"y":0}',
    });
    final s = LastViewStore(await SharedPreferences.getInstance());
    expect(s.read('a'), isNull);
    expect(s.read('b'), isNull);
    expect(s.read('c'), isNull);
  });
}
