import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/model/number.dart';
import 'package:kkeujeok/model/smooth.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/render/stroke_outline.dart';
import 'package:kkeujeok/render/pencil_texture.dart';

List<List<num>> _pts(int n) => [
  for (var i = 0; i < n; i++)
    [10 + i * 4.1, 10 + (i.isEven ? 0 : 1.3), 0.5, i * 20],
];

Map<String, dynamic> _stroke(String tool, int n, {Object? brush}) => {
  'id': 'live-1',
  'type': 'stroke',
  'tool': tool,
  'color': '#000000',
  'width': tool == 'pencil' ? 3 : 2,
  'usePressure': true,
  'brush': brush,
  'points': _pts(n),
};

void main() {
  // The app draws with 1.0 (main.dart); the shapes must agree there too.
  setUpAll(() {
    strokeSpacing = 1.0;
    curveResample = true;
    strokePasses = 8;
  });
  tearDownAll(() {
    strokeSpacing = 2.0;
    curveResample = false;
    strokePasses = 2;
  });

  test('stamps: the list for n points is the front of the list for n + m', () {
    final a = stampsOf(_stroke('pencil', 20), live: true);
    final b = stampsOf(_stroke('pencil', 30), live: true);
    expect(b.length, greaterThan(a.length));
    expect(b.sublist(0, a.length), a);
    // resuming a walk gives the same stamps as walking again
    final walk = PencilWalk();
    final first = stampsOf(_stroke('pencil', 20), live: true, walk: walk);
    final more = stampsOf(_stroke('pencil', 30), live: true, walk: walk);
    expect([...first, ...more], b);
  });

  test('pen outline: closed pieces do not change when points are appended', () {
    for (final tool in ['pen', 'fountain', 'highlighter', 'tape']) {
      final c = LiveCache();
      c.pathOf(_stroke(tool, 40));
      final before = [for (final p in c.polygons) p];
      expect(before, isNotEmpty, reason: tool);
      c.pathOf(_stroke(tool, 41));
      c.pathOf(_stroke(tool, 60));
      expect(c.polygons.sublist(0, before.length), before, reason: tool);
      expect(c.polygons.length, greaterThan(before.length), reason: tool);
    }
  });

  test('more passes: a noisy thin line gets a smoother edge', () {
    final rnd = math.Random(1);
    double g() => List.generate(12, (_) => rnd.nextDouble()).reduce((a, b) => a + b) - 6;
    final pts = [
      for (var i = 0; i <= 120; i++)
        [
          100 + 60 * math.cos(i / 120 * 4.7) + g(),
          100 + 60 * math.sin(i / 120 * 4.7) + g(),
          0.5,
          i * 8,
        ],
    ];
    double rough(int passes) {
      strokePasses = passes;
      final poly = strokeOutline(1.5, true, pts);
      final l = poly.sublist(0, (poly.length - 14) ~/ 2);
      var sum = 0.0, c = 0;
      for (var i = 5; i < l.length - 5; i++) {
        var mx = 0.0, my = 0.0;
        for (var k = -4; k <= 4; k++) {
          mx += l[i + k][0] / 9;
          my += l[i + k][1] / 9;
        }
        sum += math.pow(l[i][0] - mx, 2) + math.pow(l[i][1] - my, 2);
        c++;
      }
      return math.sqrt(sum / c);
    }

    final two = rough(2), eight = rough(8);
    strokePasses = 8;
    expect(eight, lessThan(two * 0.6));
  });

  test('density changes the steps only, opacity the alpha only', () {
    final base = stampsOf(_stroke('pencil', 20));
    final dense = stampsOf(_stroke('pencil', 20, brush: {'density': 0.2}));
    expect(dense.length, lessThan(base.length));
    expect(dense.first.alpha, base.first.alpha);
    final half = stampsOf(_stroke('pencil', 20, brush: {'opacity': 0.5}));
    expect(half.length, base.length);
    for (var i = 0; i < base.length; i++) {
      expect(half[i].x, base[i].x);
      expect(half[i].alpha, closeTo(base[i].alpha / 2, 1e-3));
    }
  });

  // Distance from (x, y) to the nearest edge of [polys].
  double edgeDist(List<List<List<double>>> polys, double x, double y) {
    var best = double.infinity;
    for (final poly in polys) {
      for (var i = 0; i < poly.length; i++) {
        final a = poly[i], b = poly[(i + 1) % poly.length];
        final dx = b[0] - a[0], dy = b[1] - a[1];
        final l2 = dx * dx + dy * dy;
        final t = l2 == 0
            ? 0.0
            : (((x - a[0]) * dx + (y - a[1]) * dy) / l2).clamp(0.0, 1.0);
        best = math.min(
          best,
          math.sqrt(
            math.pow(x - a[0] - t * dx, 2) + math.pow(y - a[1] - t * dy, 2),
          ),
        );
      }
    }
    return best;
  }

  Map<String, dynamic> curvy(String tool) => {
    ..._stroke(tool, 0),
    'points': [
      for (var i = 0; i < 70; i++)
        [
          10 + i * 3.0,
          40 + 15 * math.sin(i / 6),
          0.3 + 0.5 * (i % 7) / 7,
          i * 10,
        ],
    ],
  };

  test('live shape (kept pieces + open piece) equals the pen-up shape', () {
    for (final level in [0, 2, 5, 10]) {
      smoothInUse = level;
      for (final tool in ['pen', 'fountain', 'highlighter']) {
        final s = curvy(tool);
        final c = LiveCache()..pathOf(s);
        expect(c.polygons, isNotEmpty);
        final live = [...c.polygons, ...c.openPolygons];
        final done = piecePolygons(s, s['points'] as List);
        final a = tool == 'highlighter'
                ? polygonsPath(tool, live)
                : (Path()..fillType = PathFillType.nonZero),
            b = polygonsPath(tool, done);
        if (tool != 'highlighter') {
          for (var i = 0; i < live.length; i++) {
            // As the app draws it: a cap disc only at the stroke's two ends.
            a.addPath(
              outlinePath(
                live[i],
                startCap: i == 0,
                endCap: i == live.length - 1,
              ),
              ui.Offset.zero,
            );
          }
        }
        final box = b.getBounds().inflate(2);
        var worst = 0.0;
        for (var x = box.left; x < box.right; x += 0.25) {
          for (var y = box.top; y < box.bottom; y += 0.25) {
            if (a.contains(ui.Offset(x, y)) != b.contains(ui.Offset(x, y))) {
              worst = math.max(worst, edgeDist(done, x, y));
            }
          }
        }
        expect(worst, lessThanOrEqualTo(0.5), reason: '$tool smooth $level');
      }
    }
    smoothInUse = 0;
  });

  // A stylus at 240 Hz gives points a fraction of a point apart: a piece is then
  // shorter than the resample spacing and the old per-piece resample drew the
  // line thicker and rougher than the finished stroke.
  test(
    'dense input: live shape equals the pen-up shape (thickness, position)',
    () {
      for (final step in [0.1, 0.3, 1.0]) {
        for (final level in [0, 5]) {
          smoothInUse = level;
          for (final tool in ['pen', 'fountain']) {
            final r = math.Random(7);
            var x = 10.0, y = 40.0, p = 0.5, a = 0.0;
            final s = {
              ..._stroke(tool, 0),
              'width': 2.5,
              'points': [
                for (var i = 0; i < 150; i++)
                  () {
                    a += (r.nextDouble() - 0.5) * 0.08;
                    final v = step * (0.5 + r.nextDouble());
                    x += math.cos(a) * v + (r.nextDouble() - 0.5) * 0.1;
                    y += math.sin(a) * v + (r.nextDouble() - 0.5) * 0.1;
                    p = (p + (r.nextDouble() - 0.5) * 0.1).clamp(0.1, 0.95);
                    return [x, y, p, i * 4];
                  }(),
              ],
            };
            final c = LiveCache();
            final pts = s['points'] as List;
            for (var k = 3; k <= pts.length; k++) {
              c.pathOf({...s, 'points': pts.sublist(0, k)});
            }
            final live = [...c.polygons, ...c.openPolygons];
            final done = piecePolygons(s, pts);
            final a1 = Path()..fillType = PathFillType.nonZero;
            for (var i = 0; i < live.length; i++) {
              a1.addPath(
                outlinePath(
                  live[i],
                  startCap: i == 0,
                  endCap: i == live.length - 1,
                ),
                ui.Offset.zero,
              );
            }
            final b = polygonsPath(tool, done);
            final box = b.getBounds().inflate(2);
            var worst = 0.0;
            for (var px = box.left; px < box.right; px += 0.2) {
              for (var py = box.top; py < box.bottom; py += 0.2) {
                if (a1.contains(ui.Offset(px, py)) !=
                    b.contains(ui.Offset(px, py))) {
                  worst = math.max(worst, edgeDist(done, px, py));
                }
              }
            }
            expect(
              worst,
              lessThanOrEqualTo(0.2),
              reason: '$tool step $step smooth $level',
            );
          }
        }
      }
      smoothInUse = 0;
    },
  );

  test('pen up keeps the live shape: adopt hands it to the saved stroke', () {
    for (final tool in ['pen', 'fountain', 'highlighter']) {
      final s = {..._stroke(tool, 0), 'width': 2.5};
      final pts = [
        for (var i = 0; i < 60; i++)
          [
            round2(10.0 + i * 0.7013),
            round2(40.0 + 8 * math.sin(i / 7)),
            0.6,
            i * 4,
          ],
      ];
      final cache = StrokePathCache();
      for (var k = 3; k <= pts.length; k++) {
        cache.live.pathOf({...s, 'points': pts.sublist(0, k)});
      }
      // What the note stores: the op copies the stroke and rounds it.
      final full = copyJsonValue({...s, 'points': pts}) as Map<String, dynamic>;
      roundStroke(full);
      final lp = cache.live.pathOf(full);
      final liveBounds = Path()
        ..addPath(lp.frozen, ui.Offset.zero)
        ..addPath(lp.open, ui.Offset.zero);
      cache.adopt(full);
      final saved = cache.pathOf(full);
      expect(saved.getBounds(), liveBounds.getBounds(), reason: tool);
      expect(identical(saved, cache.pathOf(full)), isTrue, reason: tool);
    }
  });

  testWidgets('a highlighter drawn in pieces is not darker at overlaps', (
    t,
  ) async {
    final s = {
      ..._stroke('highlighter', 0),
      'width': 12,
      'points': curvy('pen')['points'],
    };
    Future<int> darkest(bool split) async {
      final rec = ui.PictureRecorder();
      final cache = StrokePathCache();
      PagePainter(
        page: {
          'width': 240,
          'height': 100,
          'background': 'plain',
          'elements': split ? [] : [s],
        },
        cache: cache,
        invert: false,
        live: split ? () => s : null,
        viewport: const PageViewport(2, ui.Offset.zero),
      ).paint(ui.Canvas(rec), const ui.Size(480, 200));
      final img = await rec.endRecording().toImage(480, 200);
      final px = (await img.toByteData())!.buffer.asUint8List();
      var m = 255;
      for (var i = 0; i < px.length; i += 4) {
        m = math.min(m, px[i]);
      }
      cache.dispose();
      return m;
    }

    await t.runAsync(() async {
      final live = await darkest(true), done = await darkest(false);
      expect(live, greaterThanOrEqualTo(done));
    });
  });

  testWidgets('base layer + live layer draw what one painter draws', (t) async {
    final stored = {..._stroke('pen', 0), 'id': 'old', 'points': _pts(30)};
    final s = {
      ..._stroke('pen', 0),
      'points': [
        for (final p in _pts(30)) [p[0], p[1] + 20, p[2], p[3]],
      ],
    };
    Future<List<int>> shot(List<PaintPart> parts) async {
      final cache = StrokePathCache();
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      for (final part in parts) {
        PagePainter(
          page: {
            'width': 240,
            'height': 100,
            'background': 'plain',
            'elements': [stored],
          },
          cache: cache,
          invert: false,
          live: () => s,
          part: part,
          viewport: const PageViewport(2, ui.Offset.zero),
        ).paint(c, const ui.Size(480, 200));
      }
      final img = await rec.endRecording().toImage(480, 200);
      final d = (await img.toByteData())!;
      cache.dispose();
      return [for (var i = 0; i < d.lengthInBytes; i++) d.getUint8(i)];
    }

    await t.runAsync(() async {
      final one = await shot([PaintPart.all]);
      final two = await shot([PaintPart.base, PaintPart.live]);
      final liveOnly = await shot([PaintPart.live]);
      expect(two, one);
      // the live layer alone has no paper: transparent where nothing is drawn
      expect(liveOnly.take(4), [0, 0, 0, 0]);
      expect(liveOnly, isNot(one));
    });
  });
}
