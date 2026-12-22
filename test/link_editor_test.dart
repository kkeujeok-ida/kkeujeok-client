import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/export/export_rules.dart';
import 'package:kkeujeok/export/pdf_writer.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/model/text_metrics.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/note_editor.dart';

import 'shell_test.dart' show pumpApp;

// Links made in a note (spec/link.md): the lasso menu's dialog, which presses
// follow one, and the underline in an exported PDF.

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

// Its box is 100,100..200,140.
Map<String, Object?> _ink([Map<String, Object?>? to]) => {
  'id': _id(50),
  'type': 'stroke',
  'tool': 'pen',
  'color': '#000000',
  'width': 2,
  'usePressure': true,
  'points': [
    [101, 101, 0.5, 0],
    [199, 139, 0.5, 10],
  ],
  if (to != null) 'link': {'id': _id(60), ...to},
};

// [elements] are on the first page. The test window shows two pages at once.
Note _note(List<Object?> elements) {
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
    now: '2026-12-01T00:00:00.000Z',
    editedBy: 'Pixel 8',
  ).note!.copyJson();
  final first = (j['pages'] as List).first as Map<String, dynamic>;
  j['pages'] = [
    {...first, 'elements': elements},
    for (var i = 2; i <= 5; i++) {...first, 'id': _id(1000 + i)},
  ];
  return Note.parse(j).note!;
}

void main() {
  late Directory docs;
  late NoteData data;

  setUpAll(() {
    TextMetrics.install(
      File('assets/fonts/Pretendard-Regular.otf').readAsBytesSync(),
      File('assets/fonts/Pretendard-SemiBold.otf').readAsBytesSync(),
    );
  });

  setUp(() {
    resetStylusSeen();
    docs = Directory.systemTemp.createTempSync('kkj-link-');
    data = NoteData(() async => docs);
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {
        // cleaned up later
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

  Future<void> open(WidgetTester t, List<Object?> elements) async {
    File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(encodeKkj(_note(elements)));
    await pumpApp(t, noteData: data);
    await settle(t);
    await t.tap(find.text('Lecture'));
    await settle(t);
  }

  final paints = find.descendant(
    of: find.byType(NoteEditor),
    matching: find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PagePainter,
    ),
  );
  PagePainter painter(WidgetTester t) =>
      t.widget<CustomPaint>(paints.first).painter as PagePainter;
  List elements(WidgetTester t) => painter(t).page['elements'] as List;

  Future<void> tapAt(
    WidgetTester t,
    double x,
    double y, [
    PointerDeviceKind kind = PointerDeviceKind.touch,
  ]) async {
    final v = painter(t).viewport!;
    final g = await t.startGesture(
      t.getTopLeft(paints.first) + v.offset + Offset(x, y) * v.scale,
      kind: kind,
    );
    await g.up();
    await settle(t);
  }

  AppLocalizations words(WidgetTester t) =>
      AppLocalizations.of(t.element(find.byType(NoteEditor)));

  testWidgets('a finger tap in the link box goes to the page; back returns', (
    t,
  ) async {
    await open(t, [
      _ink({'page': _id(1005)}),
    ]);
    final start = painter(t).viewport!.offset;
    await tapAt(t, 110, 135); // off the ink
    expect(painter(t).viewport!.offset.dy, lessThan(start.dy - 300));
    await t.tap(find.byType(SnackBarAction));
    await settle(t);
    expect(painter(t).viewport!.offset.dy, closeTo(start.dy, 1));
    expect(elements(t), hasLength(1));

    await tapAt(t, 110, 135, PointerDeviceKind.stylus);
    expect(elements(t), hasLength(2)); // the stylus writes over a link
    expect(find.byType(SnackBarAction), findsNothing);
  });

  testWidgets('a page that is gone is said; a web link asks first', (t) async {
    await open(t, [
      _ink({'page': _id(9)}),
      {
        ..._ink({'url': 'https://example.com'}),
        'id': _id(51),
        'link': {'id': _id(61), 'url': 'https://example.com'},
        'points': [
          [101, 301, 0.5, 0],
          [199, 339, 0.5, 10],
        ],
      },
    ]);
    await tapAt(t, 110, 135);
    expect(find.text(words(t).linkNotInNote), findsOneWidget);
    await tapAt(t, 110, 335);
    expect(find.text('https://example.com'), findsOneWidget);
    expect(find.text(words(t).linkConfirm), findsOneWidget);
  });

  final to = {'id': _id(60), 'page': _id(9)}; // following it shows a message
  final text = {
    'id': _id(80),
    'type': 'text',
    'x': 100,
    'y': 100,
    'width': 100,
    'rotation': 0,
    'text': 'go',
    'runs': <Object?>[],
    'size': 16,
    'color': '#000000',
    'bold': false,
    'italic': false,
  };
  final sticky = {
    'id': _id(81),
    'type': 'sticky',
    'x': 90,
    'y': 70,
    'width': 120,
    'height': 120,
    'color': '#fff3a6',
    'elements': <Object?>[],
  };
  final tape = {
    ..._ink(),
    'id': _id(82),
    'tool': 'tape',
    'width': 20,
    'points': [
      [100, 110, 0.5, 0],
      [200, 110, 0.5, 10],
    ],
  };
  final ink = _ink({'page': _id(9)});
  for (final (name, els, follows) in [
    (
      'a linked text box',
      [
        {...text, 'link': to},
      ],
      true,
    ),
    (
      'a linked sticky',
      [
        {...sticky, 'link': to},
      ],
      true,
    ),
    (
      'a linked sticky over a text box',
      [
        text,
        {...sticky, 'link': to},
      ],
      true,
    ),
    (
      'a linked sticky over a tape',
      [
        tape,
        {...sticky, 'link': to},
      ],
      true,
    ),
    (
      'near a text box',
      [
        ink,
        {...text, 'y': 114},
      ],
      true,
    ),
    ('a text box over a link', [ink, text], false),
    ('a sticky over a link', [ink, sticky], false),
    ('a tape over a link', [ink, tape], false),
  ]) {
    testWidgets('$name: ${follows ? 'followed' : 'not followed'}', (t) async {
      await open(t, els);
      await tapAt(t, 110, 110);
      expect(
        find.text(words(t).linkNotInNote),
        follows ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('the menu puts a link and removes it, one undo step each', (
    t,
  ) async {
    await open(t, [_ink()]);
    final l = words(t);
    Object? link() => (elements(t).first as Map)['link'];
    await t.tap(find.byTooltip('Lasso'));
    await t.pump();
    await tapAt(t, 150, 120, PointerDeviceKind.stylus);

    await t.tap(find.byTooltip(l.linkEdit));
    await settle(t);
    expect(find.text(l.linkRemove), findsNothing);
    await t.enterText(find.byType(TextField), 'example.com');
    await t.tap(find.text(l.linkSetAddress));
    await settle(t);
    expect(find.text(l.linkAddressInvalid), findsOneWidget);
    await t.tap(find.bySemanticsLabel(l.linkPage(2)));
    await settle(t);
    expect(link(), containsPair('page', _id(1002)));

    await t.tap(find.byTooltip(l.linkEdit));
    await settle(t);
    await t.tap(find.text(l.linkRemove));
    await settle(t);
    expect(link(), isNull);
    await t.tap(find.byTooltip(l.undo));
    await settle(t);
    expect(link(), containsPair('page', _id(1002)));
    await t.tap(find.byTooltip(l.undo));
    await settle(t);
    expect(link(), isNull);
  });

  test('an exported PDF has the underline, below a sticky note', () async {
    final note = _note([
      {
        'id': _id(70),
        'type': 'sticky',
        'x': 300,
        'y': 300,
        'width': 120,
        'height': 120,
        'color': '#fff3a6',
        'elements': <Object?>[],
      },
      _ink({'url': 'https://example.com'}),
    ]);
    final pdf = String.fromCharCodes(
      await buildPdf(
        plan: exportPlan(note, {'mode': 'all', 'current': 1}, const []),
        note: note,
        readAsset: (_) async => null,
        regularFont: File('assets/fonts/Pretendard-Regular.ttf')
            .readAsBytesSync(),
        semiBoldFont: File('assets/fonts/Pretendard-SemiBold.ttf')
            .readAsBytesSync(),
        compress: false,
      ),
    );
    final line = pdf.indexOf('100 142 m 200 142 l');
    expect(line, greaterThan(0));
    expect(pdf.indexOf('300 300 120 120 re'), greaterThan(line));
  });
}
