// The sample brushes, covers and papers uploaded to the market, checked with
// the market rules. Everything is drawn here; no outside images.
// Run: flutter test -j 1 tool/store_market_assets_test.dart
// Writes store_assets/market/: the files, promo photos, items.json, sheet.png.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kkeujeok/export/page_raster.dart';
import 'package:kkeujeok/market/upload_sources.dart';
import 'package:kkeujeok/model/brush_package.dart';
import 'package:kkeujeok/render/brush_assets.dart';
import 'package:kkeujeok/storage/asset_store.dart';

import 'handwriting.dart';
import 'store_pages_test.dart' show loadFonts;

const _out = '../store_assets/market';
const _ink = ui.Color(0xFF2F3140);

// ---------- drawing helpers ----------

ui.Paint _fill(int color) => ui.Paint()..color = ui.Color(color);

ui.Paint _pen(int color, double w) => ui.Paint()
  ..color = ui.Color(color)
  ..style = ui.PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = ui.StrokeCap.round
  ..strokeJoin = ui.StrokeJoin.round;

void _text(
  ui.Canvas c,
  String s,
  double x,
  double y,
  double size, {
  int color = 0xFF2F3140,
  ui.FontWeight weight = ui.FontWeight.w600,
  bool center = false,
}) {
  final b =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            fontFamily: 'Pretendard',
            fontSize: size,
            fontWeight: weight,
          ),
        )
        ..pushStyle(
          ui.TextStyle(
            color: ui.Color(color),
            fontFamily: 'Pretendard',
            fontSize: size,
            fontWeight: weight,
          ),
        )
        ..addText(s);
  final p = b.build()..layout(const ui.ParagraphConstraints(width: 4000));
  c.drawParagraph(p, ui.Offset(center ? x - p.longestLine / 2 : x, y));
}

Future<Uint8List> _png(int w, int h, void Function(ui.Canvas) draw) async {
  final rec = ui.PictureRecorder();
  draw(ui.Canvas(rec));
  final image = await rec.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Uint8List _jpg(Uint8List png, {int? width, int quality = 90}) {
  var i = img.decodePng(png)!;
  if (width != null) i = img.copyResize(i, width: width);
  return img.encodeJpg(i, quality: quality);
}

Future<ui.Image> _image(Uint8List bytes) async =>
    (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;

void _draw(ui.Canvas c, ui.Image i, ui.Rect to) => c.drawImageRect(
  i,
  ui.Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()),
  to,
  ui.Paint()..filterQuality = ui.FilterQuality.high,
);

void _shadow(ui.Canvas c, ui.RRect r) => c.drawRRect(
  r.shift(const ui.Offset(0, 14)),
  ui.Paint()
    ..color = const ui.Color(0x40000000)
    ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 18),
);

// ---------- brushes ----------

/// A 128 px tip mask: only the alpha matters.
Future<Uint8List> _tip(void Function(ui.Canvas, math.Random) draw) =>
    _png(128, 128, (c) => draw(c, math.Random(7)));

ui.Paint _mask(double alpha) =>
    ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, alpha);

void _dots(
  ui.Canvas c,
  math.Random r,
  int n,
  double spread,
  double min,
  double max,
  double alpha,
) {
  for (var i = 0; i < n; i++) {
    final a = r.nextDouble() * math.pi * 2;
    final d = math.sqrt(r.nextDouble()) * spread;
    c.drawCircle(
      ui.Offset(64 + d * math.cos(a), 64 + d * math.sin(a)),
      min + r.nextDouble() * (max - min),
      _mask(alpha * (.5 + r.nextDouble() * .5)),
    );
  }
}

typedef _Brush = ({
  String file,
  String title,
  String description,
  String tool,
  String color,
  double width,
  Map<String, Object?> brush,
  void Function(ui.Canvas, math.Random) tip,
});

final _brushes = <_Brush>[
  (
    file: '1-chalk',
    title: '분필 Chalk',
    description: '칠판에 긋는 듯한 거친 분필 질감. 제목이나 낙서에 좋아요.',
    tool: 'pen',
    color: '#2f6f8f',
    width: 14,
    brush: {
      'spacing': .2,
      'angleJitter': 1,
      'opacityJitter': .35,
      'sizeJitter': .15,
    },
    tip: (c, r) => _dots(c, r, 190, 60, 1, 3.4, .85),
  ),
  (
    file: '2-dry-ink',
    title: '갈필 Dry Ink',
    description: '먹이 마른 붓처럼 결이 갈라지는 브러쉬. 캘리그라피용.',
    tool: 'pen',
    color: '#1f1f26',
    width: 20,
    brush: {'spacing': .04, 'angleJitter': 0, 'sizeJitter': .08},
    tip: (c, r) {
      for (var i = 0; i < 26; i++) {
        c.drawCircle(
          ui.Offset(64 + r.nextDouble() * 22 - 11, 6 + r.nextDouble() * 116),
          1.5 + r.nextDouble() * 4.5,
          _mask(.55 + r.nextDouble() * .45),
        );
      }
    },
  ),
  (
    file: '3-speckle-spray',
    title: '점묘 스프레이 Speckle',
    description: '크고 작은 점이 흩뿌려지는 스프레이. 배경 꾸미기에 좋아요.',
    tool: 'pen',
    color: '#c2477f',
    width: 16,
    brush: {
      'spacing': .35,
      'scatter': 1.1,
      'sizeJitter': .8,
      'opacityJitter': .5,
      'angleJitter': 1,
    },
    tip: (c, r) => _dots(c, r, 16, 52, 3, 11, 1),
  ),
  (
    file: '4-soft-watercolor',
    title: '수채 번짐 Watercolor',
    description: '겹칠수록 진해지는 부드러운 수채 브러쉬.',
    tool: 'pen',
    color: '#2f8f83',
    width: 30,
    brush: {
      'spacing': .14,
      'angleJitter': 1,
      'opacityJitter': .4,
      'sizeJitter': .25,
      'scatter': .08,
      'blend': 'multiply',
    },
    tip: (c, r) {
      c.drawCircle(
        const ui.Offset(64, 64),
        50,
        _mask(.10)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 7),
      );
      // the darker, uneven rim of a drying wash
      c.drawCircle(
        const ui.Offset(64, 64),
        46,
        _mask(.13)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 8
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3),
      );
      _dots(c, r, 30, 46, 2, 6, .08);
    },
  ),
  (
    file: '5-flat-nib',
    title: '납작펜 Calligraphy',
    description: '40도로 기울인 납작펜. 방향에 따라 굵기가 달라져요.',
    tool: 'pen',
    color: '#5b3fa8',
    width: 18,
    brush: {'spacing': .03, 'angleJitter': 0, 'rotation': 320, 'sizeJitter': 0},
    tip: (c, r) => c.drawRRect(
      ui.RRect.fromRectAndRadius(
        const ui.Rect.fromLTWH(4, 54, 120, 20),
        const ui.Radius.circular(9),
      ),
      _mask(1),
    ),
  ),
];

/// One promo photo, composed the way a different uploader might: its own size,
/// ground, subject, stroke count and direction. Strokes are in page points
/// (half the photo's pixels).
typedef _Shot = ({
  int w,
  int h,
  String ground,
  void Function(Pg p, void Function(List<(double, double)>, String, double) s)
  strokes,
  void Function(ui.Canvas) over,
});

List<(double, double)> _arc(
  double cx,
  double cy,
  double rx,
  double ry,
  double from,
  double to, [
  int n = 16,
]) => [
  for (var i = 0; i <= n; i++)
    (
      cx + rx * math.cos(from + (to - from) * i / n),
      cy + ry * math.sin(from + (to - from) * i / n),
    ),
];

/// Handwriting drawn with the brush at [width].
void _write(
  Pg p,
  void Function() text,
  Map<String, Object?> brush,
  double width,
) {
  final from = p.els.length;
  text();
  for (final e in p.els.sublist(from)) {
    e['brush'] = brush;
    e['width'] = width;
  }
}

final _shots = <String, _Shot Function(Map<String, Object?> brush)>{
  // a chalkboard doodle
  '1-chalk': (brush) => (
    w: 1200,
    h: 900,
    ground: '#2f4a3c',
    strokes: (p, s) {
      _write(p, () => p.text('hello!', 70, 50, s: 74, c: '#f5f2e8'), brush, 7);
      s(_arc(470, 120, 46, 46, 0, 6.5), '#ffe27a', 9);
      for (var i = 0; i < 9; i++) {
        final a = i * .7;
        s(
          [
            (470 + 62 * math.cos(a), 120 + 62 * math.sin(a)),
            (470 + 92 * math.cos(a), 120 + 92 * math.sin(a)),
          ],
          '#ffe27a',
          7,
        );
      }
      // a little house and a fence
      s(
        [(90, 370), (92, 270), (190, 268), (192, 372), (90, 370)],
        '#f5f2e8',
        8,
      );
      s([(78, 275), (140, 205), (204, 272)], '#ff9d8a', 10);
      s([(125, 370), (126, 318), (156, 318), (157, 370)], '#9fd8ff', 7);
      for (var x = 240.0; x < 540; x += 38) {
        s([(x, 380), (x + 3, 330 + p.j(8))], '#f5f2e8', 6);
      }
      s([(228, 350), (545, 345)], '#f5f2e8', 5);
      s([(50, 395), (200, 388), (380, 400), (550, 390)], '#b8e39a', 11);
    },
    over: (c) => c.drawRect(
      const ui.Rect.fromLTWH(14, 14, 1172, 872),
      _pen(0xFF8A6A45, 28),
    ),
  ),
  // sparse ink painting: an enso, two bamboo stalks, a red seal
  '2-dry-ink': (brush) => (
    w: 1000,
    h: 1000,
    ground: '#efe6d2',
    strokes: (p, s) {
      s(_arc(210, 245, 138, 150, -1.1, 4.5, 28), '#1d1c20', 38);
      s([(414, 470), (418, 392), (412, 318)], '#26252a', 17);
      s([(416, 305), (421, 232), (418, 160)], '#26252a', 15);
      s([(420, 188), (452, 160), (484, 152)], '#26252a', 9);
      s([(414, 322), (388, 296), (372, 292)], '#26252a', 8);
    },
    over: (c) {
      c.drawRRect(
        ui.RRect.fromLTRBR(90, 750, 170, 830, const ui.Radius.circular(8)),
        _fill(0xFFB23A2E),
      );
      _text(c, '끄', 130, 762, 48, color: 0xFFF6E9DA, center: true);
    },
  ),
  // dense: a night full of dots, many colours, edge to edge
  '3-speckle-spray': (brush) => (
    w: 1280,
    h: 860,
    ground: '#14132b',
    strokes: (p, s) {
      const colors = ['#ff7ac8', '#8f7bff', '#58d0ff', '#ffd86b', '#ffffff'];
      for (var k = 0; k < 5; k++) {
        for (var i = 0; i < 3; i++) {
          final dy = k * 34.0 + i * 16 + p.j(8);
          s(
            [
              (-10, 330 - dy * .6 + p.j(20)),
              (170, 310 - dy + p.j(26)),
              (340, 190 + dy * .5 + p.j(26)),
              (500, 120 + dy + p.j(30)),
              (660, 60 + dy + p.j(20)),
            ],
            colors[(k + i) % 4],
            14 + p.rnd.nextDouble() * 16,
          );
        }
      }
      for (var i = 0; i < 34; i++) {
        final x = p.rnd.nextDouble() * 640, y = p.rnd.nextDouble() * 430;
        s([(x, y), (x + 3, y + 2)], colors[4], 6 + p.rnd.nextDouble() * 9);
      }
    },
    over: (c) => _text(c, 'galaxy spray', 130, 770, 46, color: 0xCCFFFFFF),
  ),
  // washes: overlapping hills and a few blooms
  '4-soft-watercolor': (brush) => (
    w: 1200,
    h: 900,
    ground: '#fbf9f3',
    strokes: (p, s) {
      for (final (y, color) in [
        (285.0, '#8fc7e8'),
        (335.0, '#79b98f'),
        (385.0, '#3f8f7a'),
      ]) {
        for (var i = 0; i < 2; i++) {
          s(
            [
              (20, y + 30 + i * 18),
              (160, y - 40 + i * 20 + p.j(14)),
              (330, y + 20 + i * 18),
              (470, y - 30 + i * 22 + p.j(14)),
              (585, y + 10 + i * 20),
            ],
            color,
            44,
          );
        }
      }
      for (final (x, y, color) in [
        (130.0, 105.0, '#f08a7a'),
        (255.0, 165.0, '#f2b45c'),
        (455.0, 90.0, '#d98ac0'),
      ]) {
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3 + p.j(.2);
          s(
            [
              (x + 8 * math.cos(a), y + 8 * math.sin(a)),
              (x + 36 * math.cos(a), y + 36 * math.sin(a)),
            ],
            color,
            30,
          );
        }
      }
    },
    over: (c) => _text(
      c,
      '수채화 느낌 :)',
      880,
      40,
      40,
      color: 0xFF6F7F7A,
      weight: ui.FontWeight.w400,
      center: false,
    ),
  ),
  // lettering practice on ruled paper, written on a slant
  '5-flat-nib': (brush) => (
    w: 1000,
    h: 1000,
    ground: '#ffffff',
    strokes: (p, s) {
      _write(p, () => p.text('Good', 90, 80, s: 92, c: '#23306b'), brush, 13);
      _write(
        p,
        () => p.text('morning', 120, 200, s: 80, c: '#23306b'),
        brush,
        11,
      );
      s(
        [(90, 330), (170, 305), (250, 340), (340, 300), (440, 318)],
        '#b3541e',
        20,
      );
      for (var i = 0; i < 7; i++) {
        final x = 95.0 + i * 48;
        s([(x, 420), (x + 26, 368)], '#23306b', 16);
      }
    },
    over: (c) {
      for (var y = 120.0; y < 1000; y += 96) {
        c.drawLine(
          ui.Offset(0, y),
          ui.Offset(1000, y),
          _pen(0xFFD3DDEE, 2)..blendMode = ui.BlendMode.multiply,
        );
      }
      c.drawLine(
        const ui.Offset(110, 0),
        const ui.Offset(110, 1000),
        _pen(0xFFF0B3B3, 3)..blendMode = ui.BlendMode.multiply,
      );
    },
  ),
};

Future<Uint8List> _photo(
  _Brush b,
  Map<String, Object?> brush,
  Future<Uint8List?> Function(String) tip,
) async {
  final shot = _shots[b.file]!(brush);
  final p = Pg(b.file, 'plain', 'white', b.file.codeUnitAt(0));
  shot.strokes(p, (pts, color, width) {
    p.line(pts, c: color, w: width, tool: b.tool, smooth: true, wob: .8);
    p.els.last['brush'] = brush;
  });
  final raster = await renderPageRaster(
    {
      ...p.page,
      'width': shot.w / 2,
      'height': shot.h / 2,
      'background': {'type': 'color', 'value': shot.ground},
    }..remove('paper'),
    shot.w,
    shot.h,
    scale: 2,
    png: true,
    readAsset: tip,
  );
  final strokes = await _image(raster!);
  final photo = await _png(shot.w, shot.h, (c) {
    final all = ui.Rect.fromLTWH(0, 0, shot.w.toDouble(), shot.h.toDouble());
    _draw(c, strokes, all);
    shot.over(c);
  });
  return _jpg(photo, quality: 86);
}

// ---------- covers, 900 x 1200 ----------

const _cw = 900.0, _ch = 1200.0;

void _sunset(ui.Canvas c) {
  c.drawRect(
    const ui.Rect.fromLTWH(0, 0, _cw, _ch),
    ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset.zero,
        const ui.Offset(0, 820),
        const [
          ui.Color(0xFF2B2D6E),
          ui.Color(0xFF8A52A0),
          ui.Color(0xFFF07A74),
          ui.Color(0xFFFFD37A),
        ],
        const [0, .4, .72, 1],
      ),
  );
  c.drawCircle(const ui.Offset(450, 640), 150, _fill(0xFFFFF0BF));
  final r = math.Random(3);
  for (var i = 0; i < 70; i++) {
    c.drawCircle(
      ui.Offset(r.nextDouble() * _cw, r.nextDouble() * 300),
      1 + r.nextDouble() * 2.5,
      _fill(0xCCFFFFFF),
    );
  }
  void ridge(List<(double, double)> pts, int color) {
    final path = ui.Path()..moveTo(0, 820);
    for (final (x, y) in pts) {
      path.lineTo(x, y);
    }
    c.drawPath(
      path
        ..lineTo(_cw, 820)
        ..close(),
      _fill(color),
    );
  }

  ridge([
    (0, 660),
    (160, 540),
    (330, 720),
    (520, 790),
    (720, 560),
    (900, 700),
  ], 0xFF7A4A8C);
  ridge([
    (0, 760),
    (110, 690),
    (300, 800),
    (600, 810),
    (780, 700),
    (900, 750),
  ], 0xFF473068);
  c.drawRect(
    const ui.Rect.fromLTWH(0, 818, _cw, 382),
    ui.Paint()
      ..shader = ui.Gradient.linear(
        const ui.Offset(0, 818),
        const ui.Offset(0, _ch),
        const [ui.Color(0xFFB75F80), ui.Color(0xFF232552)],
      ),
  );
  for (var i = 0; i < 60; i++) {
    final y = 835 + r.nextDouble() * 340;
    final x = 450 + (r.nextDouble() - .5) * (80 + (y - 820));
    final w = 20 + r.nextDouble() * 60;
    c.drawLine(
      ui.Offset(x - w / 2, y),
      ui.Offset(x + w / 2, y),
      _pen(0xB3FFE3A0, 5),
    );
  }
}

void _leaf(ui.Canvas c, ui.Offset at, double angle, double len, int color) {
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(angle);
  final path = ui.Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(len * .45, -len * .36, len, 0)
    ..quadraticBezierTo(len * .45, len * .36, 0, 0);
  c.drawPath(path, _fill(color));
  c.drawLine(ui.Offset.zero, ui.Offset(len * .8, 0), _pen(0x66FFFFFF, 3));
  c.restore();
}

void _botanical(ui.Canvas c) {
  c.drawRect(const ui.Rect.fromLTWH(0, 0, _cw, _ch), _fill(0xFFF4EEDF));
  const greens = [0xFF3F6B4F, 0xFF5C8A5B, 0xFF87A96B, 0xFF2E5245];
  void sprig(ui.Offset base, ui.Offset tip, ui.Offset bend, int seed) {
    final r = math.Random(seed);
    final path = ui.Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(bend.dx, bend.dy, tip.dx, tip.dy);
    c.drawPath(path, _pen(0xFF5A6B3F, 7));
    final m = path.computeMetrics().first;
    for (var i = 1; i < 9; i++) {
      final t = m.getTangentForOffset(m.length * i / 9)!;
      final a = math.atan2(t.vector.dy, t.vector.dx);
      final len = 130 - i * 7 + r.nextDouble() * 25;
      _leaf(c, t.position, a - .9, len, greens[(i + seed) % 4]);
      _leaf(c, t.position, a + .9, len, greens[(i + seed + 1) % 4]);
    }
  }

  sprig(
    const ui.Offset(120, 1220),
    const ui.Offset(250, 520),
    const ui.Offset(60, 820),
    1,
  );
  sprig(
    const ui.Offset(800, 1220),
    const ui.Offset(640, 640),
    const ui.Offset(880, 880),
    2,
  );
  sprig(
    const ui.Offset(930, -20),
    const ui.Offset(660, 260),
    const ui.Offset(720, 40),
    3,
  );
  final r = math.Random(9);
  for (final (x, y, s) in [
    (450.0, 900.0, 1.0),
    (330.0, 470.0, .6),
    (700.0, 520.0, .75),
  ]) {
    for (var i = 0; i < 7; i++) {
      final a = i * math.pi * 2 / 7 + r.nextDouble() * .2;
      c.drawCircle(
        ui.Offset(x + math.cos(a) * 52 * s, y + math.sin(a) * 52 * s),
        38 * s,
        _fill(0xE6E4896F),
      );
    }
    c.drawCircle(ui.Offset(x, y), 28 * s, _fill(0xFFF2C14E));
  }
  final label = ui.RRect.fromRectAndRadius(
    const ui.Rect.fromLTWH(230, 150, 440, 170),
    const ui.Radius.circular(10),
  );
  c.drawRRect(label, _fill(0xFFFFFDF6));
  c.drawRRect(label.deflate(12), _pen(0xFF5A6B3F, 3));
  _text(c, 'BOTANICAL', 450, 185, 58, color: 0xFF3F5A3F, center: true);
  _text(
    c,
    'field notes',
    450,
    255,
    32,
    color: 0xFF7A8560,
    weight: ui.FontWeight.w400,
    center: true,
  );
}

void _night(ui.Canvas c) {
  c.drawRect(
    const ui.Rect.fromLTWH(0, 0, _cw, _ch),
    ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset.zero,
        const ui.Offset(0, _ch),
        const [ui.Color(0xFF0D1030), ui.Color(0xFF2A2F6B)],
      ),
  );
  final r = math.Random(4);
  for (var i = 0; i < 420; i++) {
    c.drawCircle(
      ui.Offset(r.nextDouble() * _cw, r.nextDouble() * _ch),
      .6 + r.nextDouble() * r.nextDouble() * 3.4,
      _fill(r.nextBool() ? 0xCCFFFFFF : 0x99BFD4FF),
    );
  }
  const stars = [
    ui.Offset(190, 300),
    ui.Offset(300, 380),
    ui.Offset(420, 350),
    ui.Offset(540, 440),
    ui.Offset(690, 400),
    ui.Offset(720, 540),
    ui.Offset(570, 580),
  ];
  c.drawPoints(ui.PointMode.polygon, [...stars, stars[3]], _pen(0x66FFE9A8, 3));
  for (final s in stars) {
    c.drawCircle(s, 18, _fill(0x33FFE9A8));
    c.drawCircle(s, 7, _fill(0xFFFFF4CF));
  }
  // a crescent moon and a quiet hill
  final moon = ui.Path.combine(
    ui.PathOperation.difference,
    ui.Path()..addOval(
      ui.Rect.fromCircle(center: const ui.Offset(640, 800), radius: 110),
    ),
    ui.Path()..addOval(
      ui.Rect.fromCircle(center: const ui.Offset(690, 765), radius: 100),
    ),
  );
  c.drawPath(moon, _fill(0xFFFFE9A8));
  c.drawPath(
    ui.Path()
      ..moveTo(0, 1060)
      ..quadraticBezierTo(300, 920, 580, 1060)
      ..quadraticBezierTo(740, 1130, 900, 1040)
      ..lineTo(900, _ch)
      ..lineTo(0, _ch)
      ..close(),
    _fill(0xFF090B22),
  );
}

void _stripes(ui.Canvas c) {
  c.drawRect(const ui.Rect.fromLTWH(0, 0, _cw, _ch), _fill(0xFFF3E6CC));
  const colors = [0xFF2E4A62, 0xFF3E7C79, 0xFFE9B44C, 0xFFE07A3F, 0xFFB8432F];
  for (final (i, color) in colors.indexed) {
    final r = 640.0 - i * 105;
    c.drawPath(
      ui.Path()
        ..moveTo(450 - r, _ch)
        ..lineTo(450 - r, 760)
        ..arcToPoint(ui.Offset(450 + r, 760), radius: ui.Radius.circular(r))
        ..lineTo(450 + r, _ch)
        ..close(),
      _fill(color),
    );
  }
  c.drawCircle(const ui.Offset(450, 860), 70, _fill(0xFFF3E6CC));
  c.drawRect(const ui.Rect.fromLTWH(380, 860, 140, 340), _fill(0xFFF3E6CC));
}

void _cat(ui.Canvas c) {
  c.drawRect(const ui.Rect.fromLTWH(0, 0, _cw, _ch), _fill(0xFFFFD9C7));
  final r = math.Random(8);
  for (var y = 80.0; y < _ch; y += 170) {
    for (var x = 70.0 + (y ~/ 170 % 2) * 90; x < _cw; x += 190) {
      // paw prints
      final p = ui.Offset(x + r.nextDouble() * 20, y + r.nextDouble() * 20);
      c.drawOval(
        ui.Rect.fromCenter(center: p, width: 36, height: 30),
        _fill(0x55FFFFFF),
      );
      for (var k = -1; k <= 2; k++) {
        c.drawCircle(
          p + ui.Offset(k * 15.0 - 7, k == 0 || k == 1 ? -27 : -18),
          8,
          _fill(0x55FFFFFF),
        );
      }
    }
  }
  final body = ui.Path()
    ..moveTo(240, 1010)
    ..cubicTo(190, 780, 250, 680, 300, 640)
    ..cubicTo(230, 560, 240, 480, 262, 360)
    ..lineTo(360, 440)
    ..cubicTo(420, 420, 480, 420, 540, 440)
    ..lineTo(638, 360)
    ..cubicTo(660, 480, 670, 560, 600, 640)
    ..cubicTo(650, 680, 710, 780, 660, 1010)
    ..close();
  c.drawPath(body, _fill(0xFFFFFBF4));
  c.drawPath(body, _pen(0xFF4A3B39, 12));
  final line = _pen(0xFF4A3B39, 10);
  for (final x in [370.0, 530.0]) {
    c.drawArc(
      ui.Rect.fromCircle(center: ui.Offset(x, 545), radius: 30),
      math.pi,
      math.pi,
      false,
      line,
    );
    c.drawOval(
      ui.Rect.fromCenter(
        center: ui.Offset(x + (x < 450 ? -38 : 38), 590),
        width: 56,
        height: 32,
      ),
      _fill(0x80FF9C8C),
    );
  }
  c.drawPath(
    ui.Path()
      ..moveTo(420, 585)
      ..quadraticBezierTo(435, 612, 450, 585)
      ..quadraticBezierTo(465, 612, 480, 585),
    line,
  );
  for (final d in [-1.0, 1.0]) {
    for (var k = 0; k < 3; k++) {
      c.drawLine(
        ui.Offset(450 + d * 170, 565 + k * 28),
        ui.Offset(450 + d * 270, 545 + k * 40),
        _pen(0xFF4A3B39, 6),
      );
    }
  }
  for (final x in [370.0, 470.0]) {
    c.drawArc(ui.Rect.fromLTWH(x, 940, 60, 80), math.pi, math.pi, false, line);
  }
  c.drawPath(
    ui.Path()
      ..moveTo(662, 960)
      ..cubicTo(800, 960, 800, 800, 730, 790),
    _pen(0xFF4A3B39, 12),
  );
  _text(c, 'meow note', 450, 160, 84, color: 0xFF4A3B39, center: true);
}

typedef _Art = ({
  String file,
  String title,
  String description,
  void Function(ui.Canvas) draw,
});

final _covers = <_Art>[
  (
    file: '1-sunset-lake',
    title: '노을 호수 Sunset Lake',
    description: '보랏빛 노을이 비치는 호수 표지.',
    draw: _sunset,
  ),
  (
    file: '2-botanical',
    title: '식물 도감 Botanical',
    description: '잎과 꽃을 모은 식물 도감 느낌의 표지.',
    draw: _botanical,
  ),
  (
    file: '3-night-sky',
    title: '밤하늘 Night Sky',
    description: '별자리와 초승달이 있는 밤하늘 표지.',
    draw: _night,
  ),
  (
    file: '4-retro-stripes',
    title: '레트로 줄무늬 Retro',
    description: '따뜻한 색의 레트로 아치 줄무늬 표지.',
    draw: _stripes,
  ),
  (
    file: '5-cat-doodle',
    title: '고양이 낙서 Meow',
    description: '손그림 고양이와 발자국 표지.',
    draw: _cat,
  ),
];

// ---------- papers, A4 at 2x (595 x 842 pt) ----------

const _pw = 1190.0, _ph = 1684.0;

void _ground(ui.Canvas c, [int color = 0xFFFFFFFF]) =>
    c.drawRect(const ui.Rect.fromLTWH(0, 0, _pw, _ph), _fill(color));

void _rule(
  ui.Canvas c,
  double x1,
  double y1,
  double x2,
  double y2, [
  int color = 0xFFC9D3E3,
  double w = 2,
]) => c.drawLine(ui.Offset(x1, y1), ui.Offset(x2, y2), _pen(color, w));

void _cornell(ui.Canvas c) {
  _ground(c);
  _text(c, 'Title', 80, 62, 30, color: 0xFF8A93A8);
  _text(c, 'Date', 880, 62, 30, color: 0xFF8A93A8);
  _rule(c, 70, 150, 1120, 150, 0xFF5B6B8C, 4);
  for (var y = 220.0; y < 1300; y += 64) {
    _rule(c, 372, y, 1120, y);
  }
  _rule(c, 340, 150, 340, 1330, 0xFFD98B8B, 3);
  _text(c, 'Cue', 80, 168, 30, color: 0xFF8A93A8);
  _text(c, 'Notes', 372, 160, 30, color: 0xFF8A93A8);
  _rule(c, 70, 1330, 1120, 1330, 0xFF5B6B8C, 4);
  _text(c, 'Summary', 80, 1350, 30, color: 0xFF8A93A8);
  for (var y = 1460.0; y < 1620; y += 64) {
    _rule(c, 70, y, 1120, y);
  }
}

void _weekly(ui.Canvas c) {
  _ground(c, 0xFFFFFDF8);
  _text(c, 'WEEKLY PLAN', 70, 60, 56, color: 0xFF3E5C59);
  _text(c, 'week of', 800, 88, 28, color: 0xFF8A9A96);
  _rule(c, 920, 122, 1120, 122, 0xFF8A9A96);
  const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN', 'MEMO'];
  for (final (i, d) in days.indexed) {
    final x = 70.0 + (i % 2) * 535, y = 170.0 + (i ~/ 2) * 368;
    final box = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(x, y, 515, 348),
      const ui.Radius.circular(18),
    );
    c.drawRRect(box, _pen(0xFFB9CFC9, 3));
    c.drawRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(x + 16, y + 16, 118, 46),
        const ui.Radius.circular(23),
      ),
      _fill(i > 4 && i < 7 ? 0xFFF6D6C9 : 0xFFD5E8E2),
    );
    _text(c, d, x + 75, y + 24, 26, color: 0xFF3E5C59, center: true);
    for (var k = y + 120; k < y + 340; k += 54) {
      _rule(c, x + 24, k, x + 491, k, 0xFFE1E9E6);
    }
  }
}

void _dotGrid(ui.Canvas c) {
  _ground(c, 0xFFFBF5E6);
  for (var y = 70.0; y < _ph - 40; y += 40) {
    for (var x = 55.0; x < _pw - 30; x += 40) {
      c.drawCircle(ui.Offset(x, y), 2.6, _fill(0xFFC2B49A));
    }
  }
}

void _staff(ui.Canvas c) {
  _ground(c, 0xFFFFFEFA);
  _text(c, 'Title', 595, 70, 40, color: 0xFF9A9A9A, center: true);
  _rule(c, 360, 140, 830, 140, 0xFFBBBBBB);
  for (var s = 0; s < 10; s++) {
    final top = 230.0 + s * 142;
    for (var k = 0; k < 5; k++) {
      _rule(c, 70, top + k * 18, 1120, top + k * 18, 0xFF55555F, 1.8);
    }
    _rule(c, 70, top, 70, top + 72, 0xFF55555F, 2.5);
    _rule(c, 1120, top, 1120, top + 72, 0xFF55555F, 2.5);
  }
}

void _habit(ui.Canvas c) {
  _ground(c);
  _text(c, 'HABIT TRACKER', 70, 60, 56, color: 0xFF5B4B8A);
  _text(c, 'month', 850, 88, 28, color: 0xFF9C93B8);
  _rule(c, 940, 122, 1120, 122, 0xFF9C93B8);
  const left = 70.0, name = 240.0, cell = 26.0, top = 210.0;
  const right = left + name + cell * 31;
  _text(c, 'habit', left + 12, top - 44, 26, color: 0xFF9C93B8);
  for (var d = 1; d <= 31; d++) {
    _text(
      c,
      '$d',
      left + name + (d - .5) * cell,
      top - 34,
      15,
      color: 0xFF9C93B8,
      center: true,
    );
  }
  for (var i = 0; i < 14; i++) {
    final y = top + i * 64;
    if (i.isOdd) {
      c.drawRect(
        ui.Rect.fromLTWH(left, y, right - left, 64),
        _fill(0xFFF5F2FC),
      );
    }
    for (var d = 0; d < 31; d++) {
      c.drawCircle(
        ui.Offset(left + name + (d + .5) * cell, y + 32),
        9,
        _pen(0xFFC7BEE6, 2),
      );
    }
  }
  for (var i = 0; i <= 14; i++) {
    _rule(c, left, top + i * 64, right, top + i * 64, 0xFFDDD7F0);
  }
  _text(c, 'notes', 70, 1150, 28, color: 0xFF9C93B8);
  for (var y = 1240.0; y < 1640; y += 64) {
    _rule(c, 70, y, 1120, y, 0xFFE4DFF4);
  }
}

final _papers = <_Art>[
  (
    file: '1-cornell',
    title: '코넬 노트 Cornell',
    description: '단서·필기·요약 칸으로 나눈 A4 코넬 속지.',
    draw: _cornell,
  ),
  (
    file: '2-weekly',
    title: '주간 계획 Weekly',
    description: '요일별 칸과 메모 칸이 있는 A4 주간 계획 속지.',
    draw: _weekly,
  ),
  (
    file: '3-cream-dot',
    title: '크림 도트 Dot Grid',
    description: '눈이 편한 크림색 A4 도트 속지.',
    draw: _dotGrid,
  ),
  (
    file: '4-music-staff',
    title: '오선지 Music Staff',
    description: '열 줄 오선이 있는 A4 악보 속지.',
    draw: _staff,
  ),
  (
    file: '5-habit-tracker',
    title: '습관 기록 Habit',
    description: '14개 습관을 한 달 동안 표시하는 A4 속지.',
    draw: _habit,
  ),
];

// ---------- output ----------

void main() {
  testWidgets('market assets', (t) async {
    await t.runAsync(() async {
      await loadFonts();
      final items = <Map<String, Object?>>[];
      final thumbs = <Uint8List>[];

      Future<void> save(
        MarketKind kind,
        String file,
        String ext,
        Uint8List bytes,
        List<Uint8List> photos,
        String title,
        String description,
      ) async {
        final checked = await checkItem(kind, (
          name: '$file.$ext',
          bytes: bytes,
        ));
        expect(checked.error, isNull, reason: '$file ${checked.reason}');
        final dir = '$_out/${kind.name}';
        Directory(dir).createSync(recursive: true);
        File('$dir/$file.$ext').writeAsBytesSync(bytes);
        final names = <String>[];
        for (final (i, p) in photos.indexed) {
          expect(p.length, lessThanOrEqualTo(512000), reason: file);
          names.add('${kind.name}/$file-photo${i + 1}.jpg');
          File('$_out/${names.last}').writeAsBytesSync(p);
        }
        expect(title.runes.length, lessThanOrEqualTo(60));
        items.add({
          'kind': kind.name,
          'title': title,
          'description': description,
          'file': '${kind.name}/$file.$ext',
          'photos': names,
        });
        thumbs.add(photos.first);
      }

      // brushes: drawn by the app's own stroke renderer
      for (final b in _brushes) {
        final tip = await _tip(b.tip);
        final hash = AssetStore.sha256Hex(tip);
        final brush = <String, Object?>{
          'tip': {'asset': hash},
          ...b.brush,
        };
        final built = brushPackageBuild(
          name: b.title,
          tool: b.tool,
          brush: brush,
          assets: {hash: base64.encode(tip)},
        );
        final file = Uint8List.fromList(
          gzip.encode(utf8.encode(jsonEncode(built['json']))),
        );
        // the renderer keeps its first reader: give it this brush's tip
        // ignore: invalid_use_of_visible_for_testing_member
        BrushAssets.instance.use((h) async => h == hash ? tip : null);
        final photo = await _photo(
          b,
          brush,
          (h) async => h == hash ? tip : null,
        );
        await save(
          MarketKind.brush,
          b.file,
          'kkjbrush',
          file,
          [photo],
          b.title,
          b.description,
        );
      }

      for (final a in _covers) {
        final png = await _png(_cw.toInt(), _ch.toInt(), a.draw);
        final art = await _image(png);
        final onNote = await _png(1200, 1200, (c) {
          c.drawRect(
            const ui.Rect.fromLTWH(0, 0, 1200, 1200),
            _fill(0xFFF1EFEA),
          );
          final r = ui.RRect.fromLTRBR(
            228,
            100,
            972,
            1092,
            const ui.Radius.circular(34),
          );
          _shadow(c, r);
          c.save();
          c.clipRRect(r);
          _draw(c, art, r.outerRect);
          c.drawRect(
            ui.Rect.fromLTWH(r.left, r.top, 46, r.height),
            _fill(0x33000000),
          );
          c.restore();
        });
        await save(
          MarketKind.cover,
          a.file,
          'jpg',
          _jpg(png, quality: 92),
          [_jpg(onNote), _jpg(png, quality: 85)],
          a.title,
          a.description,
        );
      }

      for (final (i, a) in _papers.indexed) {
        final png = await _png(_pw.toInt(), _ph.toInt(), a.draw);
        // in use: the paper under some handwriting
        final w = Pg(a.file, 'plain', 'white', 30 + i);
        switch (i) {
          case 0:
            w.text('Cell division', 130, 28, s: 22, c: '#1f3a5f');
            w.text('Mitosis?', 36, 112, s: 15, c: '#b03a3a');
            w.text('one cell becomes two', 196, 106, s: 15);
            w.text('same DNA in both', 196, 138, s: 15);
            w.text('PMAT  4 steps', 196, 170, s: 15);
            w.text('Copy first, then split.', 130, 678, s: 16, c: '#1f3a5f');
          case 1:
            w.text('team sync 10am', 48, 148, s: 15);
            w.text('gym!', 316, 148, s: 17, c: '#2f7a5f');
            w.text('draft report', 48, 332, s: 15);
            w.text('call mom', 316, 332, s: 15, c: '#b03a3a');
            w.text('movie night', 48, 700, s: 16, c: '#5b3fa8');
          case 2:
            w.text('ideas', 60, 62, s: 30, c: '#7a5230');
            w.text('a small shop for', 62, 130, s: 17);
            w.text('handmade stickers', 62, 162, s: 17);
            w.line([(62, 192), (250, 188)], c: '#e07a3f', w: 3);
            w.text('open on weekends?', 90, 240, s: 16, c: '#2f6f8f');
          case 3:
            w.text('Little Waltz', 230, 8, s: 20);
            for (var k = 0; k < 14; k++) {
              final x = 70.0 + k * 33, y = 115.0 + 36 - (k % 5) * 6;
              w.line(
                [
                  (x, y),
                  (x + 6, y - 3),
                  (x + 9, y + 1),
                  (x + 3, y + 4),
                  (x, y),
                ],
                w: 3.2,
                smooth: true,
              );
              w.line([(x + 9, y), (x + 10, y - 26)], w: 1.4);
            }
          case 4:
            w.text('water', 46, 112, s: 15);
            w.text('read', 46, 144, s: 15);
            w.text('walk', 46, 176, s: 15);
            for (var row = 0; row < 3; row++) {
              for (var d = 0; d < 18; d++) {
                if ((d * 7 + row * 3) % 5 == 0) continue;
                final x = 155 + d * 13.0 + 6.5, y = 121 + row * 32.0;
                w.line(
                  [(x - 4, y), (x - 1, y + 3), (x + 5, y - 5)],
                  c: '#5b4b8a',
                  w: 2.2,
                );
              }
            }
        }
        final raster = await renderPageRaster(
          {
            ...w.page,
            'width': 595,
            'height': 842,
            'background': {'type': 'plain'},
          },
          1190,
          1684,
          scale: 2,
          keepAlpha: false,
          png: true,
          readAsset: (_) async => null,
        );
        final art = await _image(png);
        final used = await _png(1190, 1684, (c) {
          _draw(c, art, const ui.Rect.fromLTWH(0, 0, _pw, _ph));
        });
        // ink over the paper: the page raster keeps alpha where nothing is drawn
        final ink = await _image(raster!);
        final usedArt = await _image(used);
        final inUse = await _png(1190, 1684, (c) {
          _draw(c, usedArt, const ui.Rect.fromLTWH(0, 0, _pw, _ph));
          c.drawImageRect(
            ink,
            const ui.Rect.fromLTWH(0, 0, _pw, _ph),
            const ui.Rect.fromLTWH(0, 0, _pw, _ph),
            ui.Paint()..blendMode = ui.BlendMode.multiply,
          );
        });
        await save(
          MarketKind.paper,
          a.file,
          'png',
          png,
          [_jpg(inUse, width: 900), _jpg(png, width: 900)],
          a.title,
          a.description,
        );
      }

      File('$_out/items.json')
          .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(items));

      // contact sheet: one row per kind
      final shots = [for (final b in thumbs) await _image(b)];
      File('$_out/sheet.png').writeAsBytesSync(
        await _png(2200, 1560, (c) {
          c.drawRect(
            const ui.Rect.fromLTWH(0, 0, 2200, 1560),
            _fill(0xFFE4E2DD),
          );
          for (final (i, s) in shots.indexed) {
            final row = i ~/ 5, col = i % 5;
            const cellW = 420.0;
            final top = [40.0, 400.0, 915.0][row];
            final h = cellW * s.height / s.width;
            final to = ui.Rect.fromLTWH(
              20 + col * (cellW + 15),
              top,
              cellW,
              math.min(h, 595),
            );
            _draw(c, s, to);
            _text(
              c,
              items[i]['title'] as String,
              to.center.dx,
              to.bottom + 6,
              24,
              color: _ink.toARGB32(),
              center: true,
            );
          }
        }),
      );
    });
  });
}
