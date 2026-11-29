// Synthetic handwriting and drawing helpers for the store screenshots.
import 'dart:math' as math;

import 'ko.dart';

/// Korean listing: `flutter test --dart-define=KO=true ...`.
const isKorean = bool.fromEnvironment('KO');
const outDir = isKorean ? '../store_assets/ko' : '../store_assets';
String tr(String en) => isKorean ? korean[en] ?? en : en;

// Glyphs: strokes split by '/', points "x,y"; x in 0..10 of the letter width,
// y in tenths of the cap height (x-height starts at 4, descenders reach 13).
// "o cx cy rx ry" is an oval. A stroke starting with '~' is drawn curved.
const _glyphs = {
  'a': '~8,5 5,3.8 2,5.6 1.6,8 3.6,10 6,9.4 8,6.6/~8.2,4 7.8,8 8.4,10 9.8,9.2',
  'b': '2,0 2,10/~2,6 5,4 8.4,5.6 8.4,8.4 5.6,10 2,9',
  'c': '~8.6,5 6,3.9 2.8,5 1.8,7.4 3.4,9.8 6.4,10 8.8,8.6',
  'd': '~8,5.4 5,3.9 2,5.8 1.8,8.4 4,10 8,8.4/8.4,0 8,10',
  'e': '~2,7 8.6,6.6 7.6,4.4 5,3.9 2.2,5.6 2,8.4 4.4,10 8.8,9',
  'f': '~9,0.8 6.6,0 5,1.6 4.6,5 4.4,10/1.6,4.4 8.4,4',
  'g': '~8,5 5,3.9 2,5.6 2,8 4,9.4 8,7.6/~8.4,4 8,11 6,13 2.4,12.2',
  'h': '2,0 2,10/~2,6.4 4.6,4.2 7.4,4.4 8,6.4 8,10',
  'i': '5,4 5.2,10/5,1.6 5.4,2.4',
  'j': '~6.4,4 6.4,11 4.6,13 1.6,12/6.4,1.6 6.8,2.4',
  'k': '2,0 2,10/8,4 2.4,7.6 8.6,10',
  'l': '~4,0 4.4,7 5.4,9.8 7.4,9.4',
  'm': '1,4 1,10/~1,5.8 3,4 4.8,4.8 5,10/~5,6 7,4 9,4.8 9.2,10',
  'n': '2,4 2,10/~2,6 4.8,4 7.4,4.4 8,6.4 8,10',
  'o': 'o 5 7 3.8 3',
  'p': '2,4 2,13.4/~2,5.4 5,4 8.4,5.4 8.4,8.2 5.4,10 2,9',
  'q': '~8,5 5,3.9 2,5.6 2,8.4 4.6,10 8,8.4/8.2,4 8,13 9.8,12',
  'r': '2.4,4 2.6,10/~2.6,6.4 5,4.2 8.4,4.4',
  's': '~8.2,4.8 5.4,3.9 2.4,4.8 3,6.6 7,7.4 8,9 5,10.2 1.8,9.2',
  't': '~4.4,1.4 4.4,8 5.6,10 8,9.2/1.6,4.2 8,3.8',
  'u': '~2,4 2,8.4 4,10 6.6,9.4 8,7.4/8,4 8.2,10',
  'v': '1.4,4 5,10 8.8,3.8',
  'w': '0.6,4 3,10 5,5.4 7,10 9.4,3.8',
  'x': '1.6,4 8.6,10/8.6,4 1.4,10',
  'y': '1.6,4 5,9.6/8.8,3.8 5,10.4 2.8,13',
  'z': '1.8,4.2 8.2,4 1.8,10 8.6,9.8',
  'A': '0.6,10 5,0 9.4,10/2.4,6.4 7.6,6.2',
  'B': '2,0 2,10/~2,0 7,0.6 7.4,3.4 2,4.8/~2,4.8 8,5.6 8.4,8.8 2,10',
  'C': '~8.8,1.8 5.6,0 2.4,1.8 1.4,5 2.4,8.4 5.6,10 8.8,8.4',
  'D': '2,0 2,10/~2,0 7,1.2 9,5 7,8.8 2,10',
  'E': '8.6,0 2,0.2 2,10 8.8,9.8/2,4.8 7,4.6',
  'F': '8.6,0 2,0.4 2.2,10/2,4.8 7,4.6',
  'G': '~8.6,1.6 5.4,0 2,2 1.4,6 3.4,9.6 6.6,10 8.8,8 8.8,5.6/8.8,5.6 5.4,5.8',
  'H': '1.6,0 1.8,10/8.4,0 8.6,10/1.8,5 8.4,4.8',
  'I': '5,0 5,10/2.6,0 7.4,0/2.6,10 7.4,10',
  'J': '~7.4,0 7.4,7.4 5.4,10 2,8.6',
  'K': '2,0 2,10/8.4,0 2.4,5.6 9,10',
  'L': '2,0 2.2,10 8.8,9.6',
  'M': '1,10 1.8,0 5,6.4 8.2,0 9,10',
  'N': '1.8,10 2,0 8,10 8.2,0',
  'O': 'o 5 5 4.4 5',
  'P': '2,0 2,10/~2,0 7.6,0.8 8,3.8 2,5.4',
  'Q': 'o 5 5 4.4 5/6,7 9.6,10.6',
  'R': '2,0 2,10/~2,0 7.6,0.8 7.8,3.8 2,5.2/4,5.2 8.8,10',
  'S': '~8.6,1.4 5,0 1.6,2.2 3.2,4.4 7,5.6 8.6,8 5,10.2 1.4,8.6',
  'T': '0.6,0.4 9.4,0.2/5,0.4 5,10',
  'U': '~1.6,0 1.8,7 4,10 7,9.4 8.4,6.8 8.4,0',
  'V': '0.6,0 5,10 9.4,0',
  'W': '0.4,0 2.8,10 5,3 7.2,10 9.6,0',
  'X': '1.4,0 8.8,10/8.8,0 1.4,10',
  'Y': '1.2,0 5,5 8.8,0/5,5 5,10',
  'Z': '1.4,0.2 8.8,0 1.4,10 9,9.8',
  '0': 'o 5 5 3.6 5',
  '1': '2,2.4 5.6,0 5.4,10',
  '2': '~1.4,2.4 3.6,0.2 7.4,0.4 8.4,2.8 6.6,5.2/6.6,5.2 1,10 9,9.8',
  '3': '~1.4,1 6,0 8.2,2.2 4,4.8/~4,4.8 8.6,6.6 7,9.6 1.2,9',
  '4': '6.8,0 0.6,7 9.6,6.8/7,3 7,10',
  '5': '8,0.2 2,0.4 1.6,4.6/~1.6,4.6 6,4 8.8,6.6 6.6,9.8 1.2,9.2',
  '6': '~7.6,0 3,3.6 1.4,7.4 4,10 8,8.6 7.6,5.6 2,6',
  '7': '1,0.6 9,0.4 4,10',
  '8': 'o 5 2.6 2.8 2.5/o 5 7.4 3.4 2.6',
  '9': '~8,2 5,0 2,2.6 4,5 8,3/8,1 7.4,10',
  '.': '4,9.4 5,10',
  ',': '5,9 3.4,11.6',
  '!': '5,0 4.8,6.6/4.8,9.4 5.2,10',
  '?': '~2,2 5,0 8,2 5,5 5,7/5,9.4 5.4,10',
  ':': '4.6,4.4 5.4,5/4.6,9 5.4,9.6',
  ';': '4.8,4.4 5.4,5/5,9 3.6,11.4',
  '-': '2,6.4 8,6',
  '+': '1,6 9,5.8/5,2.4 5,9.4',
  '=': '1,4.6 9,4.4/1,7.6 9,7.4',
  '/': '8.4,0 1.6,10.4',
  '(': '~7,-0.4 3.6,3 3.6,7.4 7,10.6',
  ')': '~3,-0.4 6.4,3 6.4,7.4 3,10.6',
  '[': '7,0 3,0 3,10 7,10',
  ']': '3,0 7,0 7,10 3,10',
  '~': '~1,6.4 3,4.6 7,7 9,5',
  "'": '5.6,0 4.4,2.8',
  '"': '3.4,0 3,2.8/7,0 6.6,2.8',
  '%': 'o 2.4 2.4 2 2.2/9,0 1,10/o 7.6 7.8 2 2.2',
  '&': '~8.6,10 3,3.4 3.6,0.4 6.4,0.8 6,3.4 2,6.4 2.4,9.4 5.6,10 8.6,6',
  '→': '0,6 10,5.8/6.6,3 10,5.8 6.6,8.6',
  '·': '4.4,5.6 5.6,6',
};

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

// Advance widths in letter heights; the rest are .44 (lower) or .56.
const _widths = {
  'i': .14,
  'l': .2,
  'j': .26,
  'f': .32,
  't': .32,
  'r': .32,
  'm': .68,
  'w': .66,
  'M': .7,
  'W': .78,
  'I': .34,
  '.': .14,
  ',': .16,
  '!': .14,
  ':': .14,
  ';': .16,
  "'": .14,
  '"': .28,
  '(': .24,
  ')': .24,
  '[': .24,
  ']': .24,
  '1': .34,
  '→': .85,
  '·': .2,
  ' ': .3,
};
bool _hangul(String ch) {
  final r = ch.codeUnitAt(0);
  return r >= 0xAC00 && r <= 0xD7A3;
}

double _wd(String ch) => _hangul(ch)
    ? .95
    : _widths[ch] ??
          (ch.toLowerCase() == ch && ch.toUpperCase() != ch ? .44 : .56);

typedef _Spin = ({double a, double x, double y});

class Pg {
  Pg(this.name, this.bg, [this.paper = 'white', int seed = 1])
    : rnd = math.Random(seed);
  final String name, bg, paper;
  final math.Random rnd;
  final els = <Map<String, dynamic>>[];
  List<Map<String, dynamic>>? _into; // sticky children
  var _n = 0;
  _Spin? _spin; // rotation of the line being written
  var _inGlyph = false;
  late final _slant = .1 + j(.05); // one writer, one slant

  double j(double a) => (rnd.nextDouble() * 2 - 1) * a;

  (double, double) turn(double px, double py) {
    final s = _spin;
    if (s == null) return (px, py);
    final c = math.cos(s.a), n = math.sin(s.a);
    return (
      s.x + (px - s.x) * c - (py - s.y) * n,
      s.y + (px - s.x) * n + (py - s.y) * c,
    );
  }

  /// A hand-drawn line through [pts]: resampled, wobbled, pressure shaped.
  void line(
    List<(double, double)> pts, {
    String c = '#222222',
    double w = 1.7,
    String tool = 'pen',
    double wob = .45,
    bool smooth = false,
  }) {
    // Ruled-by-hand lines miss their ends and bow a little.
    if (!_inGlyph && !smooth && wob > 0 && pts.length <= 5) {
      pts = [for (final p in pts) (p.$1 + j(2.2), p.$2 + j(2.2))];
      if (pts.length == 2) {
        final a = pts[0], b = pts[1];
        pts = [a, ((a.$1 + b.$1) / 2 + j(2.5), (a.$2 + b.$2) / 2 + j(2.5)), b];
        smooth = true;
      }
      wob *= 1.7;
    }
    final out = <(double, double)>[];
    for (var i = 0; i + 1 < pts.length; i++) {
      final p0 = pts[i == 0 ? 0 : i - 1], p1 = pts[i], p2 = pts[i + 1];
      final p3 = pts[i + 2 < pts.length ? i + 2 : i + 1];
      final len = math.sqrt(
        math.pow(p2.$1 - p1.$1, 2) + math.pow(p2.$2 - p1.$2, 2),
      );
      final n = math.max(2, (len / 1.4).ceil());
      for (var k = 0; k < n; k++) {
        final t = k / n;
        double f(double a, double b, double d, double e) => !smooth
            ? b + (d - b) * t
            : .5 *
                  (2 * b +
                      (d - a) * t +
                      (2 * a - 5 * b + 4 * d - e) * t * t +
                      (3 * b - a - 3 * d + e) * t * t * t);

        out.add((f(p0.$1, p1.$1, p2.$1, p3.$1), f(p0.$2, p1.$2, p2.$2, p3.$2)));
      }
    }
    out.add(pts.last);
    final ph = rnd.nextDouble() * 6.3;
    final flat = const {'highlighter', 'tape', 'marker'}.contains(tool);
    final points = <List<num>>[];
    for (var i = 0; i < out.length; i++) {
      final (x, y) = turn(
        out[i].$1 + math.sin(i * .23 + ph) * wob,
        out[i].$2 + math.cos(i * .19 + ph) * wob,
      );
      points.add([
        x,
        y,
        flat
            ? .5
            : .36 +
                  .36 * math.sin(math.pi * (i + 1) / (out.length + 1)) +
                  j(.08),
        i * 8,
      ]);
    }
    (_into ?? els).add({
      'id': 's${_n++}',
      'type': 'stroke',
      'tool': tool,
      'color': c,
      'width': w,
      'usePressure': !flat,
      'points': points,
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
    String tool,
  ) {
    final lean = _slant + j(.05), m = tool == 'marker' ? .015 : .035;
    (double, double) at(double u, double v) => (
      x + u / 10 * w + j(h * m) - (v - 8) / 10 * h * lean,
      y + v / 10 * h + j(h * m),
    );
    _inGlyph = true;
    for (var s in g.split('/')) {
      if (s.startsWith('o ')) {
        final a = s.substring(2).split(' ').map(double.parse).toList();
        final start = -math.pi / 2 + j(.5);
        line(
          [
            // overshoots or stops short, as a quick loop does
            for (var i = 0; i <= 12; i++)
              at(
                a[0] + a[2] * math.cos(start - i * (math.pi / 6 + j(.03))),
                a[1] + a[3] * math.sin(start - i * (math.pi / 6 + j(.03))),
              ),
          ],
          c: c,
          w: pw,
          tool: tool,
          wob: .1,
          smooth: true,
        );
        continue;
      }
      final curved = s.startsWith('~');
      if (curved) s = s.substring(1);
      line(
        [
          for (final p in s.split(' '))
            at(double.parse(p.split(',')[0]), double.parse(p.split(',')[1])),
        ],
        c: c,
        w: pw,
        tool: tool,
        wob: .15,
        smooth: curved,
      );
    }
    _inGlyph = false;
  }

  void _consonant(
    String k,
    double x,
    double y,
    double w,
    double h,
    String c,
    double pw,
    String tool,
  ) {
    final d = _double[k];
    if (d == null) return _glyph(_cons[k]!, x, y, w, h, c, pw, tool);
    _glyph(_cons[d]!, x, y, w * .46, h, c, pw, tool);
    _glyph(_cons[d]!, x + w * .54, y, w * .46, h, c, pw, tool);
  }

  void _syllable(
    int code,
    double x,
    double y,
    double s,
    String c,
    double pw,
    String tool,
  ) {
    final i = code - 0xAC00;
    final ini = _initials[i ~/ 588],
        v = _vowels[(i % 588) ~/ 28],
        fin = _finals[i % 28];
    final h = fin.isEmpty ? s : s * .62; // body height above the final
    if (_tall.containsKey(v)) {
      _consonant(ini, x, y + h * .12, s * .5, h * .7, c, pw, tool);
      _glyph(_tall[v]!, x + s * .6, y, s * .4, h * .98, c, pw, tool);
    } else if (_flat.containsKey(v)) {
      _consonant(ini, x + s * .18, y, s * .64, h * .52, c, pw, tool);
      _glyph(
        _flat[v]!,
        x + s * .02,
        y + h * .56,
        s * .94,
        h * .42,
        c,
        pw,
        tool,
      );
    } else {
      final m = _mixed[v]!;
      _consonant(ini, x + s * .04, y, s * .48, h * .5, c, pw, tool);
      _glyph(_flat[m[0]]!, x, y + h * .54, s * .66, h * .4, c, pw, tool);
      _glyph(_tall[m[1]]!, x + s * .68, y, s * .32, h * .98, c, pw, tool);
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
        tool,
      );
    }
  }

  /// Width of [t] at letter height [s].
  double measure(String t, double s) =>
      tr(t)
          .split('')
          .where((ch) => !'{}^_'.contains(ch))
          .fold(0, (a, ch) => a + (_wd(ch) + (ch == ' ' ? 0 : .13)) * s);

  /// Writes [t] with top-left (x, y), letter height [s]; returns the end x.
  /// `^c` and `_c` raise or lower a letter, `{...}` is written then struck out.
  double text(
    String t,
    double x,
    double y, {
    double s = 17,
    String c = '#222222',
    double? w,
    String tool = 'pen',
    double? maxW,
    double? angle,
  }) {
    if (maxW != null && measure(t, s) > maxW) s *= maxW / measure(t, s);
    final pw = w ?? s * .085;
    final outer = _spin;
    _spin = (a: angle ?? j(.026), x: x + measure(t, s) / 2, y: y + s / 2);
    double? script;
    var struck = 0.0, dy = j(s * .05), size = s;
    for (final ch in tr(t).split('')) {
      if (ch == '_' || ch == '^') {
        script = ch == '_' ? s * .45 : -s * .2;
      } else if (ch == '{') {
        struck = x;
      } else if (ch == '}') {
        line(
          [
            (struck - 2, y + s * .65),
            (struck + (x - struck) * .35, y + s * .35),
            (struck + (x - struck) * .3, y + s * .8),
            (struck + (x - struck) * .7, y + s * .3),
            (struck + (x - struck) * .65, y + s * .75),
            (x, y + s * .45),
          ],
          c: c,
          w: pw,
          wob: .6,
        );
      } else if (ch == ' ') {
        x += _wd(ch) * s * (1 + j(.35));
        dy = j(s * .09); // each word sits a bit differently
        size = s * (1 + j(.07));
      } else if (_hangul(ch)) {
        final wd = size * .95 * (1 + j(.05));
        _syllable(
          ch.codeUnitAt(0),
          x,
          y + dy + j(s * .045) + (s - size),
          wd * .92,
          c,
          pw,
          tool,
        );
        x += wd + size * .1;
      } else {
        final g = _glyphs[ch] ?? (throw StateError('no glyph $ch'));
        final k = script == null ? 1.0 : .6;
        final wd = _wd(ch) * size * k * (1 + j(.08));
        _glyph(
          g,
          x,
          y + dy + j(s * .035) + (script ?? 0) + (s - size),
          wd,
          size * .9 * k * (1 + j(.05)),
          c,
          pw * (script == null ? 1 : .8),
          tool,
        );
        x += wd + size * .13 * k;
        script = null;
      }
    }
    _spin = outer;
    return x;
  }

  void hl(
    double x1,
    double x2,
    double y, [
    String c = '#ffe066',
    double w = 14,
  ]) => line(
    [(x1 + j(5), y + j(3)), (x2 + j(8), y + j(4))],
    c: c,
    w: w,
    tool: 'highlighter',
  );
  void under(double x1, double x2, double y, [String c = '#e03131']) => line(
    [(x1, y + 2 + j(2)), ((x1 + x2) / 2, y - 1 + j(2)), (x2, y + j(3))],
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
  }) {
    final a0 = -2 + j(.6);
    line(
      [
        // a circle drawn once and a bit more, spiralling off its start
        for (var i = 0; i <= 19; i++)
          (
            cx + rx * math.cos(a0 + i * math.pi / 8) * (1 + i * .006 + j(.04)),
            cy + ry * math.sin(a0 + i * math.pi / 8) * (1 + i * .006 + j(.04)),
          ),
      ],
      c: c,
      w: w,
      tool: tool,
      smooth: true,
    );
  }

  void box(
    double x,
    double y,
    double w,
    double h, {
    String c = '#222222',
    double pw = 1.7,
  }) {
    line([(x - 1, y), (x + w + 2, y)], c: c, w: pw);
    line([(x + w, y - 1), (x + w, y + h + 2)], c: c, w: pw);
    line([(x + w + 1, y + h), (x - 2, y + h)], c: c, w: pw);
    line([(x, y + h + 1), (x, y - 2)], c: c, w: pw);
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
    line(
      [
        (x2 - 9 * math.cos(a - .5), y2 - 9 * math.sin(a - .5)),
        (x2, y2),
        (x2 - 7 * math.cos(a + .6), y2 - 7 * math.sin(a + .6)),
      ],
      c: c,
      wob: .2,
    );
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
      final a = x + w / 2 * (1 - k) + j(4), b = x + w - w / 2 * (1 - k) + j(4);
      pts.addAll(left ? [(a, yy), (b, yy + j(3))] : [(b, yy), (a, yy + j(3))]);
      left = !left;
    }
    line(pts, c: c, w: pw, tool: tool, wob: 1);
  }

  void check(double x, double y, bool done) {
    final dx = j(4), dy = j(2);
    box(x + dx, y + dy, 12, 12, pw: 1.4);
    if (done) {
      line(
        [
          (x + dx + 2, y + dy + 5),
          (x + dx + 6, y + dy + 11),
          (x + dx + 18, y + dy - 5),
        ],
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
      'x': x + j(5),
      'y': y + j(4),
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
