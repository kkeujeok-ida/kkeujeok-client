import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/ops.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/render/pencil_texture.dart';

Map<String, dynamic> _stroke(String tool, {Object? brush}) => {
  'type': 'stroke',
  'id': 's-$tool',
  'tool': tool,
  'color': '#000000',
  'width': 6,
  'usePressure': false,
  'brush': brush,
  'points': [
    [10, 30, 0.5, 0],
    [80, 30, 0.5, 40],
  ],
};

Map<String, dynamic> _note(Map<String, dynamic> stroke, [int v = 4]) => {
  'formatVersion': v,
  'noteId': 'n',
  'meta': {'title': 't'},
  'metaRev': 'm',
  'metaSeq': 1,
  'orderRev': 'o',
  'orderSeq': 1,
  'pages': [
    {
      'id': 'p',
      'width': 100,
      'height': 60,
      'background': 'plain',
      'rev': 'r',
      'seq': 1,
      'editedAt': '2026-11-20T00:00:00.000Z',
      'editedBy': 'x',
      'elements': [stroke],
    },
  ],
};

void main() {
  test('isStampTool: pencil and the six kinds, not marker or pen', () {
    for (final t in [
      'pencil',
      'airbrush',
      'paintbrush',
      'watercolor',
      'crayon',
      'charcoal',
      'spray',
    ]) {
      expect(isStampTool(t), isTrue, reason: t);
      expect(brushDraw(_stroke(t)).grain, isTrue, reason: t);
    }
    expect(isStampTool('marker'), isFalse);
    expect(isStampTool('pen'), isFalse);
  });

  test('marker is one layer at alpha 0.8; brush.opacity replaces it', () {
    expect(bandAlpha('marker') * brushDraw(_stroke('marker')).alpha, 0.8);
    final o = brushDraw(_stroke('marker', brush: {'opacity': 0.4}));
    expect(bandAlpha('marker') * o.alpha, closeTo(0.4, 1e-9));
    expect(perPointAlpha(_stroke('marker', brush: {'opacity': 0.4})), isFalse);
  });

  test('unknown tool: kept in v4 through a write and read, unreadable in v3', () {
    final j = _note(_stroke('hologram'));
    final r = Note.parse(j);
    expect(r.status, ReadStatus.ok);
    final back = decodeKkj(encodeKkj(r.note!));
    final el = (back.note!.pages.first['elements'] as List).first as Map;
    expect(el['tool'], 'hologram');
    expect(el['width'], 6);
    expect(Note.parse(_note(_stroke('hologram'), 3)).status,
        ReadStatus.unreadable);
    expect(Note.parse(_note(_stroke('spray'), 3)).status, ReadStatus.unreadable);
    expect(Note.parse(_note(_stroke('spray'))).status, ReadStatus.ok);
  });

  test('setStrokeWidth leaves an unknown tool alone, clamps a known one', () {
    double widthAfter(String tool) {
      final note = Note.parse(_note(_stroke(tool))).note!;
      final r = applyOp(
        note,
        {'op': 'setStrokeWidth', 'pageId': 'p', 'ids': ['s-$tool'], 'width': 2},
        const Ctx(now: '2026-11-20T00:00:00.000Z', editedBy: 'x', rev: 'r2'),
      );
      return ((r.note!.pages.first['elements'] as List).first['width'] as num)
          .toDouble();
    }

    expect(widthAfter('spray'), 6); // range 6..80
    expect(widthAfter('hologram'), 6); // unchanged: it was 6, not 2
  });

  test('spray makes 8 stamps per position', () {
    final s = pencilStampsV2(
      tool: 'spray',
      id: 'a',
      width: 24,
      usePressure: false,
      points: [
        [0, 0, 0.5, 0],
        [60, 0, 0.5, 30],
      ],
    );
    expect(s.length % 8, 0);
    expect(s.length, greaterThan(8));
  });

  testWidgets('every new kind paints ink', (t) async {
    await t.runAsync(() async {
      final cache = StrokePathCache();
      await cache.textures.settled();
      for (final k in [
        'airbrush',
        'marker',
        'paintbrush',
        'watercolor',
        'crayon',
        'charcoal',
        'spray',
      ]) {
        final rec = ui.PictureRecorder();
        PagePainter(
          page: {
            'width': 100,
            'height': 60,
            'background': 'plain',
            'elements': [_stroke(k)],
          },
          cache: cache,
          invert: false,
          viewport: const PageViewport(2, Offset.zero),
        ).paint(ui.Canvas(rec), const Size(200, 120));
        final img = await rec.endRecording().toImage(200, 120);
        final px = (await img.toByteData())!.buffer.asUint8List();
        var ink = false;
        for (var i = 0; i < px.length; i += 4) {
          if (px[i] < 200) ink = true;
        }
        expect(ink, isTrue, reason: k);
      }
      cache.dispose();
    });
  });
}
