import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/asset_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/note_store.dart';
import 'package:kkeujeok/ui/note_editor.dart';
import 'package:kkeujeok/ui/page_overview.dart';

import 'shell_test.dart' show pumpApp;

// PDF links in the editor (spec pdf.md "Following a link"), on links.pdf: its
// first page links to the third at x 72..272, y 82..112 pt.

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

// [pdfPages]: the PDF page behind each note page.
Note _note(String asset, List<int> pdfPages) {
  final j = createNote(
    title: 'Planner',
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
    for (var i = 0; i < pdfPages.length; i++)
      {
        ...first,
        'id': _id(1001 + i),
        'width': 612,
        'height': 792,
        'elements': <Object?>[],
        'background': {
          'type': 'pdf',
          'asset': asset,
          'page': pdfPages[i],
          'box': [0, 0, 612, 792],
          'rotate': 0,
          'userUnit': 1,
        },
      },
  ];
  return Note.parse(j).note!;
}

void main() {
  late Directory docs;
  late NoteData data;
  final pdf = File('${Directory.current.parent.path}/test/pdf/links.pdf')
      .readAsBytesSync();

  setUp(() {
    resetStylusSeen();
    docs = Directory.systemTemp.createTempSync('kkj-links-');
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
    for (var i = 0; i < 60; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
    await t.pumpAndSettle();
  }

  PagePainter painter(WidgetTester t) =>
      (find
                      .descendant(
                        of: find.byType(NoteEditor),
                        matching: find.byWidgetPredicate(
                          (w) => w is CustomPaint && w.painter is PagePainter,
                        ),
                      )
                      .evaluate()
                      .first
                      .widget
                  as CustomPaint)
              .painter
          as PagePainter;

  // The screen point of a point of the first page.
  Offset at(WidgetTester t, double x, double y) =>
      t.getTopLeft(
        find
            .descendant(
              of: find.byType(NoteEditor),
              matching: find.byWidgetPredicate(
                (w) => w is CustomPaint && w.painter is PagePainter,
              ),
            )
            .first,
      ) +
      painter(t).viewport!.offset +
      Offset(x, y) * painter(t).viewport!.scale;

  Future<void> open(
    WidgetTester t, {
    List<int> pages = const [0, 1, 2],
    List<int>? bytes,
    Future<bool> Function(Uri)? openUrl,
    bool conflicted = false,
    List<Map<String, Object?>> elements = const [],
  }) async {
    final store = NoteStore(data);
    await t.runAsync(() async {
      final hash = await AssetStore(data)
          .write(Uint8List.fromList(bytes ?? pdf), 'pdf');
      final f = File('${docs.path}/$noteDataDirName/${_id(1)}/working.kkj')
        ..parent.createSync(recursive: true);
      final note = _note(hash, pages);
      (note.pages.first['elements'] as List).addAll(elements);
      f.writeAsBytesSync(encodeKkj(note));
      if (conflicted) {
        await store.updateSync(
          _id(1),
          (s) => s.copyWith(
            conflicts: [
              {
                'pageId': _id(1001),
                'kind': 'bothEdited',
                'rev': _id(1),
                'theirsRev': _id(2),
                'detectedAt': '2026-12-01T00:00:00.000Z',
                'originalIndex': 0,
                'resolvedAt': null,
              },
            ],
          ),
        );
      }
    });
    await pumpApp(t, noteData: data, noteStore: store, openUrl: openUrl);
    await settle(t);
    await t.tap(find.text('Planner'));
    await settle(t);
    await settle(t); // the links are read in an isolate
    await settle(t);
  }

  testWidgets('a finger tap on a link goes there; back returns', (t) async {
    await open(t);
    final start = painter(t).viewport!.offset;
    final g = await t.startGesture(at(t, 150, 97));
    await g.up();
    await settle(t);
    expect(painter(t).viewport!.offset.dy, lessThan(start.dy - 300));
    expect(find.byType(SnackBarAction), findsOneWidget);
    await t.tap(find.byType(SnackBarAction));
    await settle(t);
    expect(painter(t).viewport!.offset.dy, closeTo(start.dy, 1));
    expect(painter(t).page['elements'], isEmpty);
  });

  testWidgets('a stroke from a link is kept; a stylus does not follow', (
    t,
  ) async {
    await open(t);
    final start = painter(t).viewport!.offset;
    final g = await t.startGesture(at(t, 150, 97));
    await g.moveTo(at(t, 220, 97));
    await g.up();
    await settle(t);
    final pen = await t.startGesture(
      at(t, 150, 97),
      kind: PointerDeviceKind.stylus,
    );
    await pen.up();
    await settle(t);
    expect(painter(t).viewport!.offset, start);
    expect(painter(t).page['elements'], hasLength(2));
    expect(find.byType(SnackBarAction), findsNothing);
  });

  // A tap on the link whose middle is [y] pt down the first page.
  Future<void> tapLink(WidgetTester t, [double y = 97]) async {
    final g = await t.startGesture(at(t, 150, y));
    await g.up();
    await settle(t);
  }

  AppLocalizations words(WidgetTester t) =>
      AppLocalizations.of(t.element(find.byType(NoteEditor)));

  testWidgets('a link to the tapped page does nothing', (t) async {
    // One page whose only link points at itself (no xref: PDFium rebuilds it).
    await open(
      t,
      pages: [0],
      bytes:
          ('%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n'
                  '2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n'
                  '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]'
                  '/Annots[4 0 R]>>endobj\n'
                  '4 0 obj<</Type/Annot/Subtype/Link/Rect[72 680 272 710]'
                  '/Dest[3 0 R/Fit]>>endobj\n'
                  'trailer<</Root 1 0 R>>\n%%EOF\n')
              .codeUnits,
    );
    final start = painter(t).viewport!.offset;
    await tapLink(t);
    expect(painter(t).viewport!.offset, start);
    expect(find.byType(SnackBar), findsNothing);
    // It was followed, not drawn.
    expect(painter(t).page['elements'], isEmpty);
  });

  testWidgets('a deleted target: stay and say so', (t) async {
    await open(t, pages: [0, 1]);
    final start = painter(t).viewport!.offset;
    await tapLink(t);
    expect(painter(t).viewport!.offset, start);
    expect(find.text(words(t).linkNotInNote), findsOneWidget);
    expect(find.byType(SnackBarAction), findsNothing);
  });

  for (final moved in [true, false]) {
    testWidgets(
      'back after the tapped page was ${moved ? 'moved' : 'deleted'}',
      (t) async {
        await open(t);
        await tapLink(t);
        final jumped = painter(t).viewport!.offset;
        final back = t.widget<SnackBarAction>(find.byType(SnackBarAction));
        await t.tap(find.byTooltip('Pages'));
        await settle(t);
        // The thumbnail of page n sits above its number.
        Offset thumb(int n) =>
            t.getCenter(
              find.descendant(
                of: find.byType(PageOverview),
                matching: find.byWidgetPredicate(
                  (w) => w is Text && (w.data ?? '').split(' ').first == '$n',
                ),
              ),
            ) -
            const Offset(0, 40);
        if (moved) {
          final g = await t.startGesture(thumb(1));
          await t.pump(const Duration(milliseconds: 700));
          await g.moveTo(thumb(2));
          await t.pump();
          await g.moveTo(thumb(3));
          await t.pump();
          await g.up();
        } else {
          await t.tap(find.byTooltip('Page menu').at(0));
          await settle(t);
          await t.tap(find.text('Delete'));
        }
        await settle(t);
        if (moved) {
          await t.tap(find.byTooltip('Done'));
          await settle(t);
        }
        await t.tap(find.byTooltip('Close'));
        await settle(t);
        final before = painter(t).viewport!.offset;
        back.onPressed();
        await settle(t);
        if (moved) {
          // The tapped page is now the third: where the jump had gone.
          expect(before.dy, isNot(closeTo(jumped.dy, 1)));
          expect(painter(t).viewport!.offset.dy, closeTo(jumped.dy, 1));
        } else {
          expect(painter(t).viewport!.offset, before);
        }
      },
    );
  }

  testWidgets('a web link shows its address and opens only on a yes', (
    t,
  ) async {
    const address = 'https://example.com/kkeujeok';
    final opened = <Uri>[];
    var works = true;
    await open(
      t,
      openUrl: (u) async {
        opened.add(u);
        return works;
      },
    );
    await tapLink(t, 197);
    expect(find.text(address), findsOneWidget);
    await t.tap(find.text(words(t).cancel));
    await settle(t);
    expect(opened, isEmpty);
    expect(find.byType(SnackBar), findsNothing);

    await tapLink(t, 197);
    await t.tap(find.text(words(t).linkOpen));
    await settle(t);
    expect(opened, [Uri.parse(address)]);
    expect(find.byType(SnackBar), findsNothing);

    works = false;
    await tapLink(t, 197);
    await t.tap(find.text(words(t).linkOpen));
    await settle(t);
    expect(find.text(words(t).linkOpenFailed), findsOneWidget);
  });

  testWidgets('a long press on a link does not follow it', (t) async {
    await open(t);
    final start = painter(t).viewport!.offset;
    final g = await t.startGesture(at(t, 150, 97));
    await t.pump(const Duration(milliseconds: 800));
    await g.up(timeStamp: const Duration(milliseconds: 800));
    await settle(t);
    expect(painter(t).viewport!.offset, start);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a conflicted page follows with no blocked notice', (t) async {
    await open(t, conflicted: true);
    final notice = words(t).conflictReadOnlyBlocked;
    final start = painter(t).viewport!.offset;
    t.takeAnnouncements();
    for (final key in [null, LogicalKeyboardKey.keyE]) {
      if (key != null) await t.sendKeyEvent(key);
      await tapLink(t);
      expect(painter(t).viewport!.offset.dy, lessThan(start.dy - 300));
      expect(
        t.takeAnnouncements().map((a) => a.message),
        isNot(contains(notice)),
      );
      await t.tap(find.byType(SnackBarAction));
      await settle(t);
    }
    // The notice itself still comes for a try to write.
    await t.tapAt(at(t, 400, 400), kind: PointerDeviceKind.stylus);
    await settle(t);
    expect(t.takeAnnouncements().map((a) => a.message), contains(notice));
  });

  testWidgets('an answer tape over a link takes the tap', (t) async {
    await open(
      t,
      elements: [
        {
          'id': _id(9),
          'type': 'stroke',
          'tool': 'tape',
          'color': '#FFEB3B',
          'width': 20,
          'usePressure': false,
          'points': [
            [100, 97, 0.5, 0],
            [200, 97, 0.5, 10],
          ],
        },
      ],
    );
    final start = painter(t).viewport!.offset;
    await tapLink(t);
    expect(painter(t).viewport!.offset, start);
    expect(find.byType(SnackBar), findsNothing);
    expect(painter(t).page['elements'], hasLength(1));
  });
}
