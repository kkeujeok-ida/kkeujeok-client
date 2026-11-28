// Sticky notes in a PDF export and a thumbnail (spec/export.md "Sticky notes").
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/export/export_rules.dart';
import 'package:kkeujeok/export/page_raster.dart';
import 'package:kkeujeok/export/pdf_writer.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/model/text_metrics.dart';
import 'package:kkeujeok/sync/thumbnail.dart';

Map<String, dynamic> _stroke(String id, [String tool = 'pen', num x = 10]) => {
  'id': id,
  'type': 'stroke',
  'tool': tool,
  'color': '#ff0000',
  'width': 4,
  'usePressure': false,
  'points': [
    [x, 30, 0.5, 0],
    [x + 50, 60, 0.5, 10],
  ],
};

Map<String, dynamic> _sticky(List<Map<String, dynamic>> els) => {
  'id': 's',
  'type': 'sticky',
  'x': 100,
  'y': 100,
  'width': 160,
  'height': 160,
  'color': '#fff3a6',
  'elements': els,
};

Map<String, dynamic> _page(List<Map<String, dynamic>> els) => {
  'id': 'p',
  'width': 595,
  'height': 842,
  'background': 'plain',
  'elements': els,
};

Note _note(List<Map<String, dynamic>> els) => Note.trusted({
  'meta': {'title': 'n'},
  'pages': [_page(els)],
});

Note _withSticky() => _note([
  _sticky([
    _stroke('c'),
    _stroke('h', 'highlighter'),
    {
      'id': 't',
      'type': 'text',
      'x': 10,
      'y': 80,
      'width': 100,
      'text': '메모',
      'size': 16,
    },
    _stroke('out', 'pen', 500),
  ]),
  _stroke('a'),
]);

Map<String, dynamic> _plan(Note n) =>
    exportPlan(n, {'mode': 'all', 'current': 1}, <String>{});

Map<String, dynamic> _first(Map<String, dynamic> plan) =>
    (plan['pages'] as List).first as Map<String, dynamic>;

Future<String> _content(Note n) async => latin1.decode(
  await buildPdf(
    plan: _plan(n),
    note: n,
    readAsset: (_) async => null,
    regularFont: File('assets/fonts/Pretendard-Regular.ttf').readAsBytesSync(),
    semiBoldFont: File('assets/fonts/Pretendard-SemiBold.ttf')
        .readAsBytesSync(),
    compress: false,
  ),
);

// The RGB of the pixel at (x, y) of a [w] wide RGBA buffer.
List<int> _pixel(Uint8List b, int w, int x, int y) =>
    b.sublist((y * w + x) * 4, (y * w + x) * 4 + 3);

void main() {
  setUpAll(() {
    TextMetrics.install(
      File('assets/fonts/Pretendard-Regular.otf').readAsBytesSync(),
      File('assets/fonts/Pretendard-SemiBold.otf').readAsBytesSync(),
    );
  });

  test('the plan puts a sticky and its children above the page elements', () {
    final page = _first(_plan(_withSticky()));
    final els = (page['elements'] as List).cast<Map>();
    expect([for (final e in els) e['kind']], ['pen', 'sticky']);
    expect(
      [for (final e in els.last['elements'] as List) (e as Map)['kind']],
      ['pen', 'highlighter', 'text'], // the one outside the note is left out
    );
    expect(_plan(_withSticky())['fonts'], ['Pretendard-Regular']);
    expect(
      (page['shapes'] as Map)['min'],
      ((_first(_plan(_note([_stroke('a')])))['shapes'] as Map)['min'] as int) +
          5,
    );
  });

  test('on: drawn; off: the plan and PDF of a note without it', () async {
    expect(await _content(_withSticky()), contains('100 100 160 160 re'));
    final off = withoutStickies(_withSticky());
    final bare = _note([_stroke('a')]);
    expect(_plan(off), _plan(bare));
    expect(await _content(off), isNot(contains('160 160 re')));
    expect(_withSticky().pages.first['elements'], hasLength(2));
  });

  test('a raster tool inside a sticky makes the page raster only when on', () {
    final n = _note([
      _sticky([_stroke('tape', 'tape')]),
    ]);
    List kinds(Note n) => [
      for (final e in _first(_plan(n))['elements'] as List) (e as Map)['kind'],
    ];
    expect(kinds(n), ['raster']);
    expect(kinds(withoutStickies(n)), isEmpty);
  });

  testWidgets('a file picture has the note without its marks; a thumbnail has '
      'the note', (t) async {
    await t.runAsync(() async {
      final page = _page([_sticky([])]);
      Future<Uint8List> raster(bool marks) async => (await renderPageRaster(
        page,
        595,
        842,
        readAsset: (_) async => null,
        scale: 1,
        stickyMarks: marks,
      ))!;
      // The ⋯ button's middle dot (18 left of the right edge, 12 down).
      final clean = await raster(false), marked = await raster(true);
      final band = _pixel(clean, 595, 200, 112);
      expect(_pixel(clean, 595, 242, 112), band);
      expect(_pixel(marked, 595, 242, 112), isNot(band));
      expect(_pixel(clean, 595, 180, 200), [0xff, 0xf3, 0xa6]);

      final png = (await renderThumbnail(page, 595, 842))!;
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
      final img = (await codec.getNextFrame()).image;
      final data = (await img.toByteData())!;
      expect(_pixel(data.buffer.asUint8List(), 595, 180, 200), [
        0xff,
        0xf3,
        0xa6,
      ]);
      img.dispose();
      codec.dispose();
    });
  });
}
