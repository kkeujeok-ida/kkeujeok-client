// Synthetic handwriting and drawing helpers for the store screenshots.
import 'dart:math' as math;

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
  '',
  'ㄱ',
  'ㄲ',
  'ㄱㅅ',
  'ㄴ',
  'ㄴㅈ',
  'ㄴㅎ',
  'ㄷ',
  'ㄹ',
  'ㄹㄱ',
  'ㄹㅁ',
  'ㄹㅂ',
  'ㄹㅅ',
  'ㄹㅌ',
  'ㄹㅍ',
  'ㄹㅎ',
  'ㅁ',
  'ㅂ',
  'ㅂㅅ',
  'ㅅ',
  'ㅆ',
  'ㅇ',
  'ㅈ',
  'ㅊ',
  'ㅋ',
  'ㅌ',
  'ㅍ',
  'ㅎ',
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
  'ㅘ': ['ㅗ', 'ㅏ'],
  'ㅙ': ['ㅗ', 'ㅐ'],
  'ㅚ': ['ㅗ', 'ㅣ'],
  'ㅝ': ['ㅜ', 'ㅓ'],
  'ㅞ': ['ㅜ', 'ㅔ'],
  'ㅟ': ['ㅜ', 'ㅣ'],
  'ㅢ': ['ㅡ', 'ㅣ'],
};
const _latin = {
  'V': '0.6,0 5,10 9.4,0',
  'h': '2,0 2.2,10/2.2,6 5,3.8 7.6,5 7.8,10',
  'b': '2,0 2.2,10/2.2,5 6,3.8 8.4,7 6.4,10 2.2,8.4',
  'F': '8.6,0 2,0.4 2.2,10/2,4.8 7,4.6',
  'S': '8.6,1.4 5,0 1.6,2.4 3,4.6 7,5.6 8.6,8 5,10 1.2,8.6',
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
  var _tool = 'pen';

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
    final flat = const {'highlighter', 'tape', 'marker'}.contains(tool);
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
          tool: _tool,
          wob: .15,
          smooth: true,
        );
      } else {
        line(
          [
            for (final p in s.split(' '))
              at(double.parse(p.split(',')[0]), double.parse(p.split(',')[1])),
          ],
          c: c,
          w: pw,
          tool: _tool,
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
    String tool = 'pen',
  }) {
    _tool = tool;
    final pw = w ?? s * .088;
    double? script; // '_' lowers the next glyph, '^' raises it
    for (final r in t.runes) {
      final ch = String.fromCharCode(r);
      if (ch == '_' || ch == '^') {
        script = ch == '_' ? s * .5 : -s * .12;
        continue;
      }
      if (script != null) {
        _glyph(
          _latin[ch]!,
          x - s * .06,
          y + script,
          s * .3,
          s * .5,
          c,
          pw * .8,
        );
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
    _tool = 'pen';
    return x;
  }

  void hl(
    double x1,
    double x2,
    double y, [
    String c = '#ffe066',
    double w = 14,
  ]) => line([(x1, y), (x2, y + j(2))], c: c, w: w, tool: 'highlighter');
  void tape(double x1, double x2, double y, [String c = '#ffc078']) =>
      line([(x1, y), (x2, y)], c: c, w: 22, tool: 'tape', wob: 0);
  void under(double x1, double x2, double y, [String c = '#e03131']) =>
      line([(x1, y + 1), ((x1 + x2) / 2, y - 1), (x2, y)], c: c, smooth: true);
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
      line(
        [(x + 2, y + 6), (x + 6, y + 11), (x + 16, y - 3)],
        c: '#2f9e44',
        w: 2.4,
      );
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
    'width': 1100,
    'height': 570,
    'background': bg,
    'paper': paper,
    'elements': els,
  };
}

const red = '#e03131', blue = '#1971c2', green = '#2f9e44';
const orange = '#f76707', brown = '#7f5539', gray = '#495057';
