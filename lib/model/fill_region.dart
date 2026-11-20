import 'dart:math' as math;
import 'dart:typed_data';

import 'number.dart';

// spec rule `fill.region` (spec/fill.md): the outline of the area a paint
// bucket tap fills. Pure; ported from test/tools/fill.js, which is exact.

const fillMaxPoints = 2000;
const _epsilons = <double>[0.5, 1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024];

/// A fill outline in bitmap pixel corners; [simplified] when points were cut.
class FillOutline {
  const FillOutline(this.path, {this.simplified = false});
  final List<List<List<int>>> path;
  final bool simplified;
}

/// [rgba]: `width * height * 4` bytes, straight (not premultiplied).
/// [color] is `#rrggbb`; [start] a pixel; [gap] 0..N pixels.
FillOutline fillRegion({
  required Uint8List rgba,
  required int width,
  required int height,
  required (int, int) start,
  required String color,
  required int tolerance,
  int gap = 0,
  int maxPoints = fillMaxPoints,
}) {
  const none = FillOutline([]);
  final (sx, sy) = start;
  if (sx < 0 || sy < 0 || sx >= width || sy >= height) return none;
  final s = (sy * width + sx) * 4;
  final fr = int.parse(color.substring(1, 3), radix: 16);
  final fg = int.parse(color.substring(3, 5), radix: 16);
  final fb = int.parse(color.substring(5, 7), radix: 16);
  if (rgba[s + 3] == 255 &&
      rgba[s] == fr &&
      rgba[s + 1] == fg &&
      rgba[s + 2] == fb) {
    return none;
  }
  final n = width * height;
  final match = Uint8List(n);
  final r0 = rgba[s], g0 = rgba[s + 1], b0 = rgba[s + 2], a0 = rgba[s + 3];
  for (var i = 0, p = 0; i < n; i++, p += 4) {
    final d = math.max(
      math.max((rgba[p] - r0).abs(), (rgba[p + 1] - g0).abs()),
      math.max((rgba[p + 2] - b0).abs(), (rgba[p + 3] - a0).abs()),
    );
    match[i] = d <= tolerance ? 1 : 0;
  }
  final startIdx = sy * width + sx;
  final mask = _mask(match, width, height, startIdx, gap);
  var loops = _contours(mask, width, height);
  int total(List<List<List<int>>> ls) => ls.fold(0, (a, l) => a + l.length);
  if (total(loops) <= maxPoints) return FillOutline(loops);
  for (final eps in _epsilons) {
    final r = [for (final l in loops) _simplifyLoop(l, eps)]
        .where((l) => l.length >= 3)
        .toList();
    if (r.isNotEmpty && total(r) <= maxPoints) {
      return FillOutline(r, simplified: true);
    }
  }
  loops = [for (final l in loops) _simplifyLoop(l, _epsilons.last)]
      .where((l) => l.length >= 3)
      .toList();
  while (loops.length > 1 && total(loops) > maxPoints) {
    loops.removeLast();
  }
  return FillOutline(loops, simplified: true);
}

Uint8List _flood(Uint8List open, int w, int h, int from) {
  final m = Uint8List(w * h);
  if (open[from] == 0) return m;
  final stack = <int>[from];
  m[from] = 1;
  while (stack.isNotEmpty) {
    final i = stack.removeLast();
    final x = i % w, y = i ~/ w;
    void go(int j) {
      if (open[j] == 1 && m[j] == 0) {
        m[j] = 1;
        stack.add(j);
      }
    }

    if (x + 1 < w) go(i + 1);
    if (x > 0) go(i - 1);
    if (y + 1 < h) go(i + w);
    if (y > 0) go(i - w);
  }
  return m;
}

Uint8List _mask(Uint8List match, int w, int h, int start, int gap) {
  if (gap <= 0) return _flood(match, w, h, start);
  final r = (gap + 1) ~/ 2; // ceil(gap / 2)
  // core: every pixel within Chebyshev distance r matches (the edge is no barrier).
  // Separable: a pixel is core when its whole (2r+1) window in x then y matches.
  final rowOk = Uint8List(w * h); // window in x all match (clipped to bitmap)
  for (var y = 0; y < h; y++) {
    var bad = 0; // non-matching count in the sliding window
    final base = y * w;
    for (var x = 0; x < w && x <= r; x++) {
      if (match[base + x] == 0) bad++;
    }
    for (var x = 0; x < w; x++) {
      rowOk[base + x] = bad == 0 ? 1 : 0;
      final add = x + r + 1, drop = x - r;
      if (add < w && match[base + add] == 0) bad++;
      if (drop >= 0 && match[base + drop] == 0) bad--;
    }
  }
  final core = Uint8List(w * h);
  for (var x = 0; x < w; x++) {
    var bad = 0;
    for (var y = 0; y < h && y <= r; y++) {
      if (rowOk[y * w + x] == 0) bad++;
    }
    for (var y = 0; y < h; y++) {
      core[y * w + x] = bad == 0 && match[y * w + x] == 1 ? 1 : 0;
      final add = y + r + 1, drop = y - r;
      if (add < h && rowOk[add * w + x] == 0) bad++;
      if (drop >= 0 && rowOk[drop * w + x] == 0) bad--;
    }
  }
  if (core[start] == 0) return _flood(match, w, h, start);
  var m = _flood(core, w, h, start);
  for (var k = 0; k < r; k++) {
    final next = Uint8List.fromList(m);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        if (m[i] == 1 || match[i] == 0) continue;
        if ((x > 0 && m[i - 1] == 1) ||
            (x < w - 1 && m[i + 1] == 1) ||
            (y > 0 && m[i - w] == 1) ||
            (y < h - 1 && m[i + w] == 1)) {
          next[i] = 1;
        }
      }
    }
    m = next;
  }
  return m;
}

// Directions: 0 right, 1 down, 2 left, 3 up (y down).
const _dx = [1, 0, -1, 0];
const _dy = [0, 1, 0, -1];

List<List<List<int>>> _contours(Uint8List m, int w, int h) {
  final ex = <int>[], ey = <int>[], ed = <int>[];
  final from = <int, List<int>>{}; // vertex -> edge indices, creation order
  void add(int x, int y, int d) {
    from.putIfAbsent(y * (w + 1) + x, () => []).add(ex.length);
    ex.add(x);
    ey.add(y);
    ed.add(d);
  }

  bool at(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && m[y * w + x] == 1;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!at(x, y)) continue;
      if (!at(x, y - 1)) add(x, y, 0);
      if (!at(x + 1, y)) add(x + 1, y, 1);
      if (!at(x, y + 1)) add(x + 1, y + 1, 2);
      if (!at(x - 1, y)) add(x, y + 1, 3);
    }
  }
  final used = List<bool>.filled(ex.length, false);
  final loops = <List<List<int>>>[];
  for (var first = 0; first < ex.length; first++) {
    if (used[first]) continue;
    final dirs = <int>[], pts = <List<int>>[];
    var e = first;
    for (;;) {
      used[e] = true;
      pts.add([ex[e], ey[e]]);
      dirs.add(ed[e]);
      final nx = ex[e] + _dx[ed[e]], ny = ey[e] + _dy[ed[e]];
      // turn priority: right (d+1), straight, left (d+3)
      var best = -1, bestP = 9;
      for (final c in from[ny * (w + 1) + nx] ?? const <int>[]) {
        if (used[c] && c != first) continue;
        final p = const [1, 0, 3].indexOf((ed[c] - ed[e] + 4) % 4);
        if (p < bestP) {
          bestP = p;
          best = c;
        }
      }
      e = best;
      if (e == first) break;
    }
    final len = pts.length;
    loops.add([
      for (var i = 0; i < len; i++)
        if (dirs[(i + len - 1) % len] != dirs[i]) pts[i],
    ]);
  }
  return loops;
}

void _rdp(List<List<int>> pts, int lo, int hi, double eps, List<bool> keep) {
  var best = -1.0;
  var bi = -1;
  final a = pts[lo], b = pts[hi];
  final dx = b[0] - a[0], dy = b[1] - a[1];
  final l2 = dx * dx + dy * dy;
  for (var i = lo + 1; i < hi; i++) {
    final px = pts[i][0] - a[0], py = pts[i][1] - a[1];
    final cr = dx * py - dy * px;
    final d2 = l2 == 0 ? (px * px + py * py).toDouble() : cr * cr / l2;
    if (d2 > eps * eps && d2 > best) {
      best = d2;
      bi = i;
    }
  }
  if (bi < 0) return;
  keep[bi] = true;
  _rdp(pts, lo, bi, eps, keep);
  _rdp(pts, bi, hi, eps, keep);
}

List<List<int>> _simplifyLoop(List<List<int>> loop, double eps) {
  final n = loop.length;
  if (n <= 3) return loop;
  var far = 1, fd = -1;
  for (var i = 1; i < n; i++) {
    final dx = loop[i][0] - loop[0][0], dy = loop[i][1] - loop[0][1];
    final d = dx * dx + dy * dy;
    if (d > fd) {
      fd = d;
      far = i;
    }
  }
  final keep = List<bool>.filled(n, false);
  keep[0] = keep[far] = true;
  _rdp(loop, 0, far, eps, keep);
  final rot = [...loop.sublist(far), loop[0]];
  final keep2 = List<bool>.filled(rot.length, false);
  keep2[0] = keep2[rot.length - 1] = true;
  _rdp(rot, 0, rot.length - 1, eps, keep2);
  return [
    for (var i = 0; i < n; i++)
      if (keep[i] && i != far) loop[i],
    loop[far],
    for (var i = 1; i < rot.length - 1; i++)
      if (keep2[i]) rot[i],
  ];
}

/// The outline in page pt: `(ox + px / scale, oy + py / scale)` rounded to 2
/// decimals (spec/fill.md "Page pt").
List<List<List<num>>> fillPathToPage(
  List<List<List<int>>> path,
  double scale, [
  double ox = 0,
  double oy = 0,
]) => [
  for (final l in path)
    [
      for (final p in l) [round2(ox + p[0] / scale), round2(oy + p[1] / scale)],
    ],
];

/// spec rule `fill.pick`: the colour of one composite pixel; alpha 0 gives
/// null (the colour stays), else the raw RGB, lower-case.
String? fillPick(int r, int g, int b, int a) => a == 0
    ? null
    : '#${[r, g, b].map((v) => v.toRadixString(16).padLeft(2, '0')).join()}';
