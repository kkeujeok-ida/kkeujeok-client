// Play Store sample pages: synthetic handwriting drawn by the app's renderer.
// Run: flutter test tool/store_pages_test.dart   (writes ../store_assets/*.png)
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/export/page_raster.dart';

// ---- glyphs: strokes split by '/', points "x,y" in a 0..10 box.
// "o cx cy rx ry" is an oval.
const _cons = {
  'ㄱ': '0,1 9,0.6 8.6,4 6,10',
  'ㄴ': '1,0 1,8.6 3,9.4 10,9',
  'ㄷ': '1,1 9,0.6/1.6,1 1.4,9 10,9',
  'ㄹ': '1,0.5 9,0.4 9,4.6 1.4,5 1.2,9.4 10,9',
  'ㅁ': '1,1 1.4,9.4/1,1 9,0.8 8.8,9/1.4,9 9,8.8',
  'ㅂ': '1,0 1.4,9.4/9,0 8.8,9.4/1,4.8 9,4.6/1.4,9.2 8.8,9',
  'ㅅ': '5.4,0 4,5 0,10/4.4,4 6.5,7 10,9.6',
  'ㅇ': 'o 5 5 4.6 4.8',
  'ㅈ': '0.8,1 9,0.8 6,5.5 0,10/4.8,5 10,9.8',
  'ㅊ': '4,0 6,1/0.8,3 9,2.8 6,6.5 0,10/4.8,6 10,9.8',
  'ㅋ': '0,1 9,0.6 8.6,4 6,10/1,5 8.4,4.6',
  'ㅌ': '9,0.4 1.4,0.8 1.6,9 10,9/1.6,4.8 8.6,4.6',
  'ㅍ': '0.4,1 9.6,0.8/3,1.4 3.2,8.6/7,1.4 6.8,8.6/0,9 10,8.8',
  'ㅎ': '4,0 6,1/1,2.8 9,2.6/o 5 7 3.2 2.9',
};
const _double = {'ㄲ': 'ㄱ', 'ㄸ': 'ㄷ', 'ㅃ': 'ㅂ', 'ㅆ': 'ㅅ', 'ㅉ': 'ㅈ'};
const _initials = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
const _vowels = 'ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ';
const _finals = [
  '', 'ㄱ', 'ㄲ', 'ㄱㅅ', 'ㄴ', 'ㄴㅈ', 'ㄴㅎ', 'ㄷ', 'ㄹ', 'ㄹㄱ', 'ㄹㅁ', 'ㄹㅂ',
  'ㄹㅅ', 'ㄹㅌ', 'ㄹㅍ', 'ㄹㅎ', 'ㅁ', 'ㅂ', 'ㅂㅅ', 'ㅅ', 'ㅆ', 'ㅇ', 'ㅈ', 'ㅊ',
  'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
];
// upright vowels (box: the right column) and flat ones (box: the bottom row)
const _tall = {
  'ㅏ': '3,0 3.2,10/3,4.6 9,4.4',
  'ㅐ': '2,0.5 2.2,9.5/2,4.8 8,4.6/8,0 8.2,10',
  'ㅑ': '3,0 3.2,10/3,3.2 9,3/3,6.6 9,6.4',
  'ㅒ': '2,0.5 2.2,9.5/2,3.4 8,3.2/2,6.4 8,6.2/8,0 8.2,10',
  'ㅓ': '0,4.8 6,4.6/6,0 6.2,10',
  'ㅔ': '0,4.8 4,4.6/4,0.5 4.2,9.5/9,0 9.2,10',
  'ㅕ': '0,3.4 6,3.2/0,6.6 6,6.4/6,0 6.2,10',
  'ㅖ': '0,3.4 4,3.2/0,6.4 4,6.2/4,0.5 4.2,9.5/9,0 9.2,10',
  'ㅣ': '5,0 5.2,10',
};
const _flat = {
  'ㅗ': '5,0 5,7/0,7.6 10,7.2',
  'ㅛ': '3,0 3,7/7,0 7,7/0,7.6 10,7.2',
  'ㅜ': '0,2.4 10,2/5,2.4 5,10',
  'ㅠ': '0,2.4 10,2/3,2.4 2.6,10/7,2.4 7,10',
  'ㅡ': '0,5.4 10,5',
};
const _mixed = {
  'ㅘ': ['ㅗ', 'ㅏ'], 'ㅙ': ['ㅗ', 'ㅐ'], 'ㅚ': ['ㅗ', 'ㅣ'], 'ㅝ': ['ㅜ', 'ㅓ'],
  'ㅞ': ['ㅜ', 'ㅔ'], 'ㅟ': ['ㅜ', 'ㅣ'], 'ㅢ': ['ㅡ', 'ㅣ'],
};
const _latin = {
  '0': 'o 5 5 3.6 5',
  '1': '2,2.4 5.6,0 5.4,10',
  '2': '1,2.4 3,0.2 7,0.2 8.6,2.6 7,5 1,10 9,9.8',
  '3': '1,1 6,0 8.4,2.2 4,4.8 8.6,6.8 7,9.6 1,9',
  '4': '6.8,0 0.6,7 9.6,6.8/7,3 7,10',
  '5': '8,0.2 2,0.4 1.6,4.6 6,4 8.8,6.6 6.6,9.8 1,9.2',
  '6': '7.6,0 3,3.6 1.4,7.4 4,10 8,8.6 7.6,5.6 2,6',
  '7': '1,0.6 9,0.4 4,10',
  '8': 'o 5 2.6 2.8 2.5/o 5 7.4 3.4 2.6',
  '9': '8,2 5,0 2,2.6 4,5 8,3 8,1 7.4,10',
  '.': '4,9.4 4.8,10',
  ',': '5,8.8 3.6,11.4',
  '!': '5,0 4.8,6.6/4.8,9.4 5,10',
  '?': '2,2 5,0 8,2 5,5 5,7/5,9.4 5.2,10',
  ':': '4.6,3 5.2,3.6/4.6,8 5.2,8.6',
  '-': '2,5.4 8,5',
  '+': '1,5.2 9,5/5,1.4 5,9',
  '=': '1,3.6 9,3.4/1,6.8 9,6.6',
  '/': '8,0 2,10',
  '(': '6.5,0 3.5,3 3.5,7 6.5,10',
  ')': '3.5,0 6.5,3 6.5,7 3.5,10',
  '~': '1,6 3,4 7,6.4 9,4.4',
  "'": '5.4,0 4.4,2.6',
  '%': 'o 2.4 2.4 2 2.2/9,0 1,10/o 7.6 7.8 2 2.2',
  '→': '0,5 10,5/6.6,2 10,5 6.6,8',
  'x': '1.4,3.6 8.6,10/8.6,3.6 1.4,10',
  'y': '1.4,3.6 5,8/8.8,3.6 3,12.6',
  'f': '8,0.4 5.6,0.4 4.8,3 4.4,10/2,4 7.6,3.8',
  'd': '8,0 7.8,10/7.8,5 4,3.8 1.6,7 3.6,10 7.8,8.4',
  'n': '2,4 2.2,10/2.2,6 5,3.8 7.6,5 7.8,10',
  'a': '7.6,5 4,3.8 1.6,7 3.6,10 7.6,8/7.8,4 8,10',
  'C': '8.6,1.6 5,0 1.6,3 1.4,7 4.6,10 8.6,8.6',
  'H': '1.6,0 1.8,10/8.4,0 8.6,10/1.8,5 8.4,4.8',
  'O': 'o 5 5 4.4 5',
  'A': '0.6,10 5,0 9.4,10/2.4,6.4 7.6,6.2',
  'B': '2,0 2,10/2,0 7,0.6 7.4,3.6 2,4.8 8,6 8,9 2,10',
  'P': '2,0 2,10/2,0 7.6,0.8 8,3.8 2,5.4',
  'U': '1.6,0 1.8,7 4,10 7,9.4 8.4,6.8 8.4,0',
  'I': '5,0 5,10/2.6,0 7.4,0/2.6,10 7.4,10',
  'T': '0.6,0.4 9.4,0.2/5,0.4 5,10',
  'D': '2,0 2,10/2,0 7,1.4 8.8,5 7,8.8 2,10',
};

// ---- page builder
class Pg {
  Pg(this.name, this.bg, [this.paper = 'white', int seed = 1])
    : rnd = math.Random(seed);
  final String name, bg, paper;
  final math.Random rnd;
  final els = <Map<String, dynamic>>[];
  List<Map<String, dynamic>>? _into; // sticky children
  var _n = 0;

  double j(double a) => (rnd.nextDouble() * 2 - 1) * a;

  /// A hand-drawn line through [pts]: resampled, wobbled, pressure shaped.
  void line(
    List<(double, double)> pts, {
    String c = '#222222',
    double w = 1.7,
    String tool = 'pen',
    double wob = .45,
    bool smooth = false,
  }) {
    final out = <(double, double)>[];
    for (var i = 0; i + 1 < pts.length; i++) {
      final p0 = pts[i == 0 ? 0 : i - 1], p1 = pts[i], p2 = pts[i + 1];
      final p3 = pts[i + 2 < pts.length ? i + 2 : i + 1];
      final len = math.sqrt(
        math.pow(p2.$1 - p1.$1, 2) + math.pow(p2.$2 - p1.$2, 2),
      );
      final n = math.max(2, (len / 1.6).ceil());
      for (var k = 0; k < n; k++) {
        final t = k / n;
        double f(double a, double b, double d, double e) {
          final lin = b + (d - b) * t;
          if (!smooth) return lin;
          final cr =
              .5 *
              (2 * b +
                  (d - a) * t +
                  (2 * a - 5 * b + 4 * d - e) * t * t +
                  (3 * b - a - 3 * d + e) * t * t * t);
          return cr;
        }

        out.add((f(p0.$1, p1.$1, p2.$1, p3.$1), f(p0.$2, p1.$2, p2.$2, p3.$2)));
      }
    }
    out.add(pts.last);
    final ph = rnd.nextDouble() * 6.3;
    final flat = tool == 'highlighter' || tool == 'tape';
    (_into ?? els).add({
      'id': 's${_n++}',
      'type': 'stroke',
      'tool': tool,
      'color': c,
      'width': w,
      'usePressure': !flat,
      'points': [
        for (var i = 0; i < out.length; i++)
          [
            out[i].$1 + math.sin(i * .23 + ph) * wob,
            out[i].$2 + math.cos(i * .19 + ph) * wob,
            flat
                ? .5
                : .38 +
                      .34 * math.sin(math.pi * (i + 1) / (out.length + 1)) +
                      j(.05),
            i * 8,
          ],
      ],
    });
  }

  void _glyph(
    String g,
    double x,
    double y,
    double w,
    double h,
    String c,
    double pw,
  ) {
    (double, double) at(double u, double v) => (
      x + u / 10 * w + j(h * .018) - (v - 5) / 10 * w * .07, // slight slant
      y + v / 10 * h + j(h * .018),
    );
    for (final s in g.split('/')) {
      if (s.startsWith('o ')) {
        final a = s.substring(2).split(' ').map(double.parse).toList();
        final start = -math.pi / 2 + j(.3);
        line(
          [
            for (var i = 0; i <= 13; i++)
              at(
                a[0] + a[2] * math.cos(start - i * math.pi / 6),
                a[1] + a[3] * math.sin(start - i * math.pi / 6),
              ),
          ],
          c: c,
          w: pw,
          wob: .15,
          smooth: true,
        );
      } else {
        line(
          [
            for (final p in s.split(' '))
              at(
                double.parse(p.split(',')[0]),
                double.parse(p.split(',')[1]),
              ),
          ],
          c: c,
          w: pw,
          wob: .18,
        );
      }
    }
  }

  void _consonant(
    String k,
    double x,
    double y,
    double w,
    double h,
    String c,
    double pw,
  ) {
    final d = _double[k];
    if (d == null) return _glyph(_cons[k]!, x, y, w, h, c, pw);
    _glyph(_cons[d]!, x, y, w * .46, h, c, pw);
    _glyph(_cons[d]!, x + w * .54, y, w * .46, h, c, pw);
  }

  void _syllable(int code, double x, double y, double s, String c, double pw) {
    final i = code - 0xAC00;
    final ini = _initials[i ~/ 588],
        v = _vowels[(i % 588) ~/ 28],
        fin = _finals[i % 28];
    final h = fin.isEmpty ? s : s * .62; // body height above the final
    if (_tall.containsKey(v)) {
      _consonant(ini, x, y + h * .12, s * .5, h * .7, c, pw);
      _glyph(_tall[v]!, x + s * .6, y, s * .4, h * .98, c, pw);
    } else if (_flat.containsKey(v)) {
      _consonant(ini, x + s * .18, y, s * .64, h * .52, c, pw);
      _glyph(_flat[v]!, x + s * .02, y + h * .56, s * .94, h * .42, c, pw);
    } else {
      final m = _mixed[v]!;
      _consonant(ini, x + s * .04, y, s * .48, h * .5, c, pw);
      _glyph(_flat[m[0]]!, x, y + h * .54, s * .66, h * .4, c, pw);
      _glyph(_tall[m[1]]!, x + s * .68, y, s * .32, h * .98, c, pw);
    }
    if (fin.isEmpty) return;
    final fw = s * .68 / fin.length;
    for (var k = 0; k < fin.length; k++) {
      _consonant(
        fin[k],
        x + s * .2 + k * fw,
        y + s * .68,
        fw * .9,
        s * .32,
        c,
        pw,
      );
    }
  }

  /// Writes [t] with top-left (x, y), letter height [s]; returns the end x.
  double text(
    String t,
    double x,
    double y, {
    double s = 17,
    String c = '#222222',
    double? w,
  }) {
    final pw = w ?? s * .088;
    double? script; // '_' lowers the next glyph, '^' raises it
    for (final r in t.runes) {
      final ch = String.fromCharCode(r);
      if (ch == '_' || ch == '^') {
        script = ch == '_' ? s * .5 : -s * .12;
        continue;
      }
      if (script != null) {
        _glyph(_latin[ch]!, x - s * .06, y + script, s * .3, s * .5, c, pw * .8);
        x += s * .38;
        script = null;
        continue;
      }
      final dy = y + j(s * .035);
      if (r >= 0xAC00 && r <= 0xD7A3) {
        _syllable(r, x, dy, s * .92, c, pw);
        x += s * 1.08;
      } else if (ch == ' ') {
        x += s * .45;
      } else {
        final g = _latin[ch] ?? (throw StateError('no glyph $ch'));
        final narrow = '.,!:\'()'.contains(ch);
        final wd = ch == '→' ? s : s * (narrow ? .25 : .52);
        _glyph(g, x, dy, wd, s * .9, c, pw);
        x += wd + s * .18;
      }
    }
    return x;
  }

  void hl(double x1, double x2, double y, [String c = '#ffe066', double w = 14]) =>
      line([(x1, y), (x2, y + j(2))], c: c, w: w, tool: 'highlighter');
  void tape(double x1, double x2, double y, [String c = '#ffc078']) =>
      line([(x1, y), (x2, y)], c: c, w: 22, tool: 'tape', wob: 0);
  void under(double x1, double x2, double y, [String c = '#e03131']) => line(
    [(x1, y + 1), ((x1 + x2) / 2, y - 1), (x2, y)],
    c: c,
    smooth: true,
  );
  void oval(
    double cx,
    double cy,
    double rx,
    double ry, {
    String c = '#222222',
    double w = 1.7,
    String tool = 'pen',
  }) => line(
    [
      for (var i = 0; i <= 17; i++)
        (
          cx + rx * math.cos(-2 + i * math.pi / 8) * (1 + j(.025)),
          cy + ry * math.sin(-2 + i * math.pi / 8) * (1 + j(.025)),
        ),
    ],
    c: c,
    w: w,
    tool: tool,
    smooth: true,
  );
  void box(
    double x,
    double y,
    double w,
    double h, {
    String c = '#222222',
    double pw = 1.7,
  }) {
    line([(x, y), (x + w, y + j(1.5))], c: c, w: pw);
    line([(x + w, y), (x + w + j(1.5), y + h)], c: c, w: pw);
    line([(x + w, y + h), (x, y + h + j(1.5))], c: c, w: pw);
    line([(x, y + h), (x + j(1.5), y)], c: c, w: pw);
  }

  void arrow(
    double x1,
    double y1,
    double x2,
    double y2, {
    String c = '#222222',
  }) {
    line([(x1, y1), (x2, y2)], c: c);
    final a = math.atan2(y2 - y1, x2 - x1);
    line([
      (x2 - 8 * math.cos(a - .5), y2 - 8 * math.sin(a - .5)),
      (x2, y2),
      (x2 - 8 * math.cos(a + .5), y2 - 8 * math.sin(a + .5)),
    ], c: c);
  }

  /// Colour in an oval or box by scribbling with a wide soft brush.
  void shade(
    double x,
    double y,
    double w,
    double h,
    String c, {
    String tool = 'crayon',
    double pw = 8,
    bool round = true,
  }) {
    final pts = <(double, double)>[];
    var left = true;
    for (var yy = y + pw / 2; yy <= y + h - pw / 3; yy += pw * .7) {
      final k = round
          ? math.sqrt(math.max(0, 1 - math.pow((yy - y) / h * 2 - 1, 2)))
          : 1.0;
      final a = x + w / 2 * (1 - k), b = x + w - w / 2 * (1 - k);
      pts.addAll(left ? [(a, yy), (b, yy + j(2))] : [(b, yy), (a, yy + j(2))]);
      left = !left;
    }
    line(pts, c: c, w: pw, tool: tool, wob: 1);
  }

  void check(double x, double y, bool done) {
    box(x, y, 13, 13, pw: 1.4);
    if (done) {
      line([(x + 2, y + 6), (x + 6, y + 11), (x + 16, y - 3)],
          c: '#2f9e44', w: 2.4);
    }
  }

  void sticky(
    double x,
    double y,
    double w,
    double h,
    String color,
    void Function() draw,
  ) {
    final kids = <Map<String, dynamic>>[];
    _into = kids;
    draw();
    _into = null;
    els.add({
      'id': 's${_n++}',
      'type': 'sticky',
      'x': x,
      'y': y,
      'width': w,
      'height': h,
      'color': color,
      'elements': kids,
    });
  }

  Map<String, dynamic> get page => {
    'width': 595,
    'height': 842,
    'background': bg,
    'paper': paper,
    'elements': els,
  };
}

const red = '#e03131', blue = '#1971c2', green = '#2f9e44';
const orange = '#f76707', brown = '#7f5539', gray = '#495057';

// ---- pages
Pg lecture1() {
  final p = Pg('lecture-1-biology', 'cornell');
  p.hl(30, 150, 36, '#8ce99a', 18);
  p.text('광합성', 34, 16, s: 30);
  p.text('생명과학 3주차', 380, 24, s: 15, c: gray);
  p.text('핵심 질문', 24, 76, s: 16, c: blue);
  p.text('어디에서', 24, 120, s: 15);
  p.text('일어날까?', 24, 144, s: 15);
  p.text('필요한', 24, 372, s: 15);
  p.text('재료는?', 24, 396, s: 15);

  p.text('1. 정의', 156, 76, s: 19, c: blue);
  p.text('식물이 빛에너지를 이용해', 164, 112);
  p.hl(162, 286, 150);
  p.text('양분을 만드는 과정', 164, 140);
  p.text('→ 장소: ', 164, 174);
  p.text('엽록체', 262, 174, c: red);
  p.tape(256, 330, 183);

  p.text('2. 구조', 156, 212, s: 19, c: blue);
  // leaf
  p.shade(236, 258, 190, 90, '#8ce99a', tool: 'watercolor', pw: 22);
  p.line([(220, 306), (270, 256), (350, 246), (448, 296), (370, 352),
    (280, 354), (220, 306)], c: green, w: 2.4, smooth: true);
  p.line([(200, 318), (290, 306), (440, 296)], c: green, w: 2, smooth: true);
  for (final x in [270.0, 312.0, 354.0]) {
    p.line([(x, 306), (x + 26, 274)], c: green);
    p.line([(x + 10, 305), (x + 34, 332)], c: green);
  }
  // sun
  p.shade(480, 218, 46, 46, '#f59f00', pw: 7);
  p.oval(503, 241, 24, 24, c: orange, w: 2.2);
  for (var i = 0; i < 9; i++) {
    final a = i * math.pi * 2 / 9;
    p.line([(503 + 30 * math.cos(a), 241 + 30 * math.sin(a)),
      (503 + 42 * math.cos(a), 241 + 42 * math.sin(a))], c: orange, w: 2);
  }
  p.arrow(478, 262, 432, 284, c: orange);
  p.text('빛', 548, 236, s: 17, c: orange);

  p.text('3. 반응식', 156, 380, s: 19, c: blue);
  p.text('이산화 탄소 + 물', 172, 420);
  p.arrow(250, 450, 250, 482, c: red);
  p.text('빛에너지', 268, 456, s: 14, c: red);
  p.text('포도당 + 산소', 172, 496);
  p.text('6CO_2 + 6H_2O', 360, 420, s: 15, c: gray);
  p.text('→ C_6H_1_2O_6 + 6O_2', 360, 496, s: 14, c: gray);
  p.box(160, 410, 410, 118, c: blue, pw: 1.4);

  p.text('4. 영향을 주는 요인', 156, 550, s: 19, c: blue);
  for (final (i, t) in ['빛의 세기', '이산화 탄소 농도', '온도'].indexed) {
    p.oval(172, 593 + i * 30, 3, 3, w: 3);
    p.text(t, 186, 584 + i * 30);
  }
  p.hl(184, 232, 662, '#faa2c1');
  p.text('시험!', 252, 640, s: 20, c: red);
  p.oval(274, 650, 36, 20, c: red);

  p.text('요약', 24, 714, s: 18, c: blue);
  p.text('엽록체에서 빛을 받아 물과 이산화 탄소로', 40, 750);
  p.text('포도당을 만들고 산소를 내보낸다.', 40, 782);
  p.under(40, 350, 806);
  return p;
}

Pg lecture2() {
  final p = Pg('lecture-2-math-dark', 'grid', 'black', 2);
  const w = '#ffffff', y = '#ffe066', s = '#74c0fc', k = '#faa2c1';
  p.text('미분의 기초', 40, 36, s: 32, c: y);
  p.under(40, 250, 76, y);
  p.text('수학 2 - 5강', 430, 46, s: 15, c: s);
  p.text('1. 순간 변화율', 40, 110, s: 21, c: s);
  p.text("f'(a) = 접선의 기울기", 56, 156, s: 21, c: w);
  p.box(44, 142, 300, 48, c: y);

  // graph
  p.arrow(90, 500, 500, 500, c: w);
  p.arrow(140, 540, 140, 230, c: w);
  p.text('x', 510, 488, s: 18, c: w);
  p.text('y', 120, 228, s: 18, c: w);
  double f(double x) => 480 - math.pow(x - 150, 2) / 340;
  p.line([for (var x = 142.0; x <= 440; x += 20) (x, f(x))],
      c: s, w: 3, smooth: true);
  const a = 320.0;
  final m = -(a - 150) / 170;
  p.line([(a - 90, f(a) - 90 * m), (a + 110, f(a) + 110 * m)], c: k, w: 2.4);
  p.oval(a, f(a), 4, 4, c: y, w: 4);
  for (var yy = f(a) + 8; yy < 496; yy += 12) {
    p.line([(a, yy), (a, yy + 5)], c: w, w: 1.2);
  }
  p.text('a', a - 4, 510, s: 18, c: y);
  p.text('접선', 436, 300, s: 18, c: k);
  p.arrow(434, 312, 404, 332, c: k);
  p.text('y = x^2', 400, 220, s: 20, c: s);

  p.text('2. 공식', 40, 570, s: 21, c: s);
  p.text('y = x^n → dy/dx = nx^n^-^1', 56, 614, s: 18, c: w);
  p.text('y = x^2 → dy/dx = 2x', 56, 652, s: 20, c: w);
  p.oval(290, 662, 32, 21, c: k);
  p.text('예제', 40, 712, s: 21, c: s);
  p.text('f(x) = x^2 + 3x', 56, 754, s: 20, c: w);
  p.text("f'(2) = ?", 56, 792, s: 20, c: w);
  p.text('답: 7', 220, 792, s: 20, c: y);
  p.tape(212, 292, 801, '#d0bfff');
  p.sticky(400, 690, 160, 120, '#fff3a6', () {
    p.text('꼭 기억!', 20, 22, s: 21, c: red);
    p.text('기울기가 0이면', 12, 62, s: 15);
    p.text('극값 후보', 12, 88, s: 15);
  });
  return p;
}

Pg meeting1() {
  final p = Pg('meeting-1-weekly', 'lined', 'cream', 3);
  p.hl(36, 232, 46, '#74c0fc', 20);
  p.text('주간 팀 회의', 40, 22, s: 30);
  p.text('11/23 (월) 10:00 / 참석: 5명', 40, 66, s: 15, c: gray);
  p.text('안건', 40, 118, s: 21, c: blue);
  p.under(40, 88, 144, blue);
  for (final (i, t) in ['출시 일정 확인', '디자인 시안 선택', '고객 의견 정리'].indexed) {
    p.text('${i + 1}. $t', 52, 154 + i * 28);
  }
  p.text('논의 내용', 40, 258, s: 21, c: blue);
  p.under(40, 132, 284, blue);
  p.text('- 출시는 12/14 로 확정', 52, 294);
  p.hl(134, 194, 307);
  p.text('- 시안 B안 반응이 가장 좋음', 52, 322);
  p.text('- 첫 화면을 더 단순하게!', 52, 350);
  p.text('- 로그인 오류 문의 증가', 52, 378);
  p.text('→ 원인 파악 필요', 74, 406, c: red);
  p.under(100, 230, 428);

  p.text('할 일', 40, 462, s: 21, c: blue);
  p.under(40, 88, 488, blue);
  final todos = [
    ('시안 B안 수정', '민지', true),
    ('오류 원인 분석', '준호', true),
    ('안내 문구 작성', '서연', false),
    ('테스트 일정 공유', '지훈', false),
    ('설문 결과 정리', '하늘', false),
  ];
  for (final (i, t) in todos.indexed) {
    final y = 502.0 + i * 32;
    p.check(54, y + 2, t.$3);
    p.text(t.$1, 80, y);
    p.text('(${t.$2})', 270, y, s: 15, c: gray);
  }

  p.text('다음 회의', 40, 700, s: 21, c: blue);
  p.text('11/30 (월) 10:00', 52, 738, s: 19);
  p.oval(141, 748, 108, 25, c: red, w: 2);

  p.sticky(392, 130, 165, 130, '#ffc9de', () {
    p.text('중요!', 16, 18, s: 22, c: red);
    p.text('12/7 까지', 16, 58, s: 17);
    p.text('최종 점검', 16, 86, s: 17);
  });
  p.sticky(405, 480, 155, 125, '#c5e3ff', () {
    p.text('아이디어', 16, 16, s: 19, c: blue);
    p.text('첫 실행 때', 16, 56, s: 16);
    p.text('안내 3장', 16, 84, s: 16);
  });
  return p;
}

Pg meeting2() {
  final p = Pg('meeting-2-planning', 'dot', 'white', 4);
  p.hl(36, 262, 52, '#d0bfff', 20);
  p.text('신제품 기획 회의', 40, 28, s: 28);
  p.text('목표: 처음 쓰는 사람도 쉽게', 40, 80, s: 18, c: blue);

  p.text('사용자 흐름', 40, 128, s: 20);
  const steps = [('설치', '#c5e3ff'), ('로그인', '#cdf0c4'),
    ('첫 노트', '#fff3a6'), ('공유', '#ffc9de')];
  for (final (i, st) in steps.indexed) {
    final x = 40.0 + i * 136;
    p.shade(x + 3, 166, 98, 50, st.$2, tool: 'marker', pw: 14, round: false);
    p.box(x, 162, 104, 58, pw: 2);
    p.text(st.$1, x + (104 - st.$1.length * 18) / 2, 182);
    if (i < 3) p.arrow(x + 108, 191, x + 132, 191);
  }
  p.arrow(228, 262, 228, 228, c: red);
  p.text('여기서 이탈이 많다!', 150, 274, s: 18, c: red);

  p.text('우선순위', 40, 326, s: 20);
  p.arrow(100, 610, 520, 610);
  p.arrow(100, 610, 100, 356);
  p.line([(305, 364), (305, 606)], c: gray, w: 1.2);
  p.line([(106, 486), (510, 486)], c: gray, w: 1.2);
  p.text('효과', 48, 362, s: 16, c: gray);
  p.text('노력', 530, 600, s: 16, c: gray);
  p.text('바로 하기', 128, 384, c: green);
  p.text('- 간편 로그인', 122, 420, s: 15);
  p.text('- 예시 노트', 122, 448, s: 15);
  p.oval(185, 395, 76, 22, c: green, w: 2.2);
  p.text('계획 세우기', 340, 384, c: blue);
  p.text('- 함께 쓰기', 330, 420, s: 15);
  p.text('나중에', 164, 510, c: gray);
  p.text('- 테마 추가', 122, 546, s: 15);
  p.text('보류', 384, 510, c: red);
  p.text('- 음성 녹음', 330, 546, s: 15);

  p.text('결정 사항', 40, 640, s: 20);
  p.under(40, 126, 665);
  for (final (i, t) in [
    '간편 로그인 먼저 개발',
    '예시 노트 3개 제공',
    '12월 2주 시험 출시',
  ].indexed) {
    p.check(50, 683.0 + i * 34, i < 2);
    p.text(t, 76, 682.0 + i * 34);
  }
  p.sticky(394, 660, 165, 130, '#cdf0c4', () {
    p.text('다음까지', 16, 18, s: 19, c: green);
    p.text('화면 초안', 16, 58, s: 17);
    p.text('2종 준비', 16, 88, s: 17);
  });
  return p;
}

Pg diary1() {
  final p = Pg('diary-1-autumn', 'lined-wide', 'cream', 5);
  p.text('11월 21일 토요일', 40, 24, s: 24, c: brown);
  p.text('날씨: 맑음', 40, 66, s: 17, c: gray);
  p.shade(462, 28, 56, 56, '#f59f00', pw: 8);
  p.oval(490, 56, 28, 28, c: orange, w: 2);
  p.line([(478, 50), (482, 46), (486, 50)], c: brown);
  p.line([(496, 50), (500, 46), (504, 50)], c: brown);
  p.line([(480, 64), (490, 72), (501, 63)], c: brown, smooth: true);

  p.hl(40, 214, 134, '#ffc078', 18);
  p.text('가을 산책한 날', 44, 112, s: 24);
  for (final (i, t) in [
    '오늘은 늦잠을 자고 일어나',
    '공원까지 천천히 걸었다.',
    '노란 은행잎이 길에 가득해서',
    '발밑에서 바스락 소리가 났다.',
    '따뜻한 커피를 마시며',
    '벤치에 한참 앉아 있었다.',
  ].indexed) {
    p.text(t, 46, 168 + i * 36, s: 19);
  }

  void leaf(double x, double y, double r, String fill, String edge, double a) {
    (double, double) at(double u, double v) => (
      x + r * (u * math.cos(a) - v * math.sin(a)),
      y + r * (u * math.sin(a) + v * math.cos(a)),
    );
    p.shade(x - r * .6, y - r * .6, r * 1.2, r * 1.2, fill, pw: 8);
    p.line([at(0, 1), at(-.9, .3), at(-.6, -.6), at(0, -1), at(.6, -.6),
      at(.9, .3), at(0, 1)], c: edge, w: 1.8, smooth: true);
    p.line([at(0, 1.45), at(0, -.7)], c: edge);
  }

  leaf(472, 160, 30, '#ffe066', orange, .5);
  leaf(524, 226, 24, '#ffc078', red, -.6);
  leaf(466, 292, 22, '#ffe066', brown, -.2);
  leaf(100, 470, 34, '#f76707', red, -.5);
  leaf(180, 506, 26, '#ffe066', orange, .7);

  // coffee cup
  p.shade(364, 452, 92, 80, '#d6a577', pw: 10, round: false);
  p.line([(356, 442), (366, 540), (454, 540), (464, 442), (356, 442)],
      c: brown, w: 2.4);
  p.line([(462, 458), (494, 466), (490, 496), (458, 506)],
      c: brown, w: 2.4, smooth: true);
  p.line([(340, 548), (410, 556), (482, 548)], c: brown, w: 2, smooth: true);
  for (final x in [386.0, 410.0, 434.0]) {
    p.line([(x, 432), (x - 8, 416), (x + 6, 400), (x - 2, 384)],
        c: gray, w: 1.4, smooth: true);
  }

  p.text('오늘의 행복', 46, 600, s: 22, c: brown);
  p.under(46, 178, 628, orange);
  p.text('1. 바람이 시원했다', 56, 648, s: 18);
  p.text('2. 고양이를 만났다', 56, 684, s: 18);
  p.text('3. 저녁은 따뜻한 국수', 56, 720, s: 18);

  // cat
  p.shade(400, 672, 100, 84, '#ffc078', pw: 10);
  p.oval(450, 712, 54, 46, c: brown, w: 2.2);
  p.line([(406, 686), (404, 644), (436, 668)], c: brown, w: 2.2);
  p.line([(464, 668), (496, 644), (494, 686)], c: brown, w: 2.2);
  p.oval(432, 702, 2.5, 3.5, w: 3);
  p.oval(468, 702, 2.5, 3.5, w: 3);
  p.line([(442, 720), (450, 726), (458, 720)], c: brown, smooth: true);
  for (final d in [-1.0, 1.0]) {
    for (final dy in [-8.0, 2.0, 12.0]) {
      p.line([(450 + d * 30, 722 + dy / 3), (450 + d * 74, 720 + dy)],
          c: brown, w: 1.1);
    }
  }
  p.text('야옹~', 506, 770, s: 17, c: brown);
  return p;
}

Pg diary2() {
  final p = Pg('diary-2-sea', 'plain', 'white', 6);
  p.text('바다 여행', 40, 30, s: 36, c: blue);
  p.text('11월 28일 / 강릉', 44, 84, s: 17, c: gray);

  // picture
  p.shade(52, 128, 490, 150, '#a5d8ff', tool: 'watercolor', pw: 30,
      round: false);
  p.shade(52, 282, 490, 90, '#228be6', tool: 'watercolor', pw: 26,
      round: false);
  p.shade(52, 372, 490, 58, '#ffd8a8', tool: 'crayon', pw: 14, round: false);
  p.shade(420, 150, 62, 62, '#fa5252', pw: 9);
  p.oval(451, 181, 31, 31, c: red, w: 2.2);
  for (final y in [298.0, 326.0, 352.0]) {
    for (var x = 76.0 + p.rnd.nextDouble() * 40; x < 480; x += 92) {
      p.line([(x, y), (x + 14, y - 7), (x + 28, y), (x + 42, y - 6)],
          c: '#ffffff', w: 2.4, smooth: true);
    }
  }
  // boat
  p.shade(196, 262, 92, 26, '#c92a2a', tool: 'marker', pw: 9, round: false);
  p.line([(186, 260), (206, 290), (280, 290), (300, 260), (186, 260)],
      w: 2.2);
  p.line([(240, 260), (240, 182)], w: 2.2);
  p.line([(244, 186), (290, 244), (244, 244), (244, 186)], w: 2);
  for (final (x, y) in [(130.0, 176.0), (168.0, 156.0), (336.0, 188.0)]) {
    p.line([(x, y), (x + 10, y - 7), (x + 18, y), (x + 26, y - 7),
      (x + 36, y)], w: 1.8, smooth: true);
  }
  p.box(44, 120, 506, 318, pw: 2.4);
  p.line([(24, 134), (76, 106)], c: '#ffe066', w: 24, tool: 'highlighter');
  p.line([(520, 108), (570, 138)], c: '#ffe066', w: 24, tool: 'highlighter');

  for (final (i, t) in [
    '아침 일찍 기차를 타고 바다에 갔다.',
    '파도 소리를 듣고 있으니',
    '복잡하던 마음이 조용해졌다.',
    '모래에 이름도 쓰고',
    '조개도 두 개 주웠다.',
  ].indexed) {
    p.text(t, 48, 478 + i * 40, s: 20);
  }
  p.hl(48, 332, 575, '#74c0fc');
  p.text('다음엔 여름에 또 오자!', 48, 700, s: 23, c: blue);
  p.under(48, 300, 732, blue);

  // shell
  for (var i = 0; i <= 6; i++) {
    final a = math.pi + i * math.pi / 6;
    p.line([(470, 650), (470 + 62 * math.cos(a), 650 + 56 * math.sin(a))],
        c: orange, w: 1.8);
  }
  p.line([for (var i = 0; i <= 12; i++)
    (470 + 62 * math.cos(math.pi + i * math.pi / 12),
      650 + (56 + (i.isOdd ? 6 : 0)) * math.sin(math.pi + i * math.pi / 12))],
      c: orange, w: 2.2, smooth: true);
  p.line([(448, 650), (470, 668), (492, 650)], c: orange, w: 2.2);
  // heart
  p.line([(482, 790), (446, 758), (452, 736), (470, 734), (482, 750),
    (494, 734), (514, 736), (518, 758), (482, 790)],
      c: red, w: 2.8, smooth: true);
  p.text('기분: 최고', 300, 770, s: 18, c: red);
  return p;
}

void main() {
  testWidgets('store pages', (tester) async {
    await tester.runAsync(() async {
      final dir = Directory('../store_assets')..createSync(recursive: true);
      for (final p in [
        lecture1(), lecture2(), meeting1(), meeting2(), diary1(), diary2(),
      ]) {
        final bytes = await renderPageRaster(
          p.page,
          1488,
          2105,
          readAsset: (_) async => null,
          png: true,
          stickyMarks: false,
        );
        expect(bytes, isNotNull, reason: p.name);
        File('${dir.path}/${p.name}.png').writeAsBytesSync(bytes!);
      }
    });
  });
}
