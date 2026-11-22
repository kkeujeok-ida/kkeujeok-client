import 'dart:math' as math;
import 'dart:ui';

import '../model/number.dart';
import '../model/pressure_curve.dart';

// spec/stroke-geometry.md parameters.
const _dedupeDistance = 0.01;
const _smoothingPasses = 2;
const _smoothingFactor = 0.5;
const _spacing = 2.0;
const _minRatio = 0.25;
const _maxRatio = 1.75;
const _capSegments = 8;
const _taperMin = 0.25;

/// Where a piece of a live stroke sits on the stroke's arc-length grid
/// (spec/stroke-geometry.md step 4): [base] is the arc length from the
/// stroke's start to the piece's first point (in), [jointAt] an index in the
/// piece's points whose arc length from the piece's first point is returned in
/// [jointCum] (out). A whole stroke needs none (base 0).
class StrokeGrid {
  StrokeGrid(this.base, [this.jointAt]);

  final double base;
  final int? jointAt;
  double jointCum = 0;
}

/// Steps 1-4 of spec/stroke-geometry.md: the resampled `(x, y, q)` of a pen
/// stroke. One kept point gives one sample; no points give empty lists. The
/// pencil texture reads the same samples (spec/pen-kinds.md).
({
  List<double> x,
  List<double> y,
  List<double> q,
  List<double> m,
  List<double> s,
  double length,
})
strokeSamples(
  bool usePressure,
  List points, [
  PressureCurve? curve,
  double Function(List p)? sizeOf,
  int? from,
  int? to,
  StrokeGrid? grid,
]) {
  final useCurve = usePressure && points.any((p) => p.length > 2 && p[2] != 0.5)
      ? (curve ?? pressureCurveInUse)
      : null;
  // 1. Prepare: dedupe against the last kept point.
  final xs = <double>[], ys = <double>[], qs = <double>[], ms = <double>[];
  final src = <int>[]; // index in [points] of each kept point
  var at = -1;
  for (final p in points) {
    at++;
    final x = (p[0] as num).toDouble(), y = (p[1] as num).toDouble();
    if (xs.isNotEmpty) {
      final dx = x - xs.last, dy = y - ys.last;
      if (math.sqrt(dx * dx + dy * dy) < _dedupeDistance) continue;
    }
    xs.add(x);
    ys.add(y);
    src.add(at);
    qs.add(_pressure(usePressure, p, useCurve));
    ms.add(sizeOf == null ? 1.0 : sizeOf(p));
  }
  if (xs.length < 2) {
    return (
      x: xs,
      y: ys,
      q: qs,
      m: ms,
      s: List.filled(xs.length, 0.0),
      length: 0.0,
    );
  }

  // 3. Smooth x, y and q; ends stay.
  for (var pass = 0; pass < _smoothingPasses; pass++) {
    for (final a in [xs, ys, qs, if (sizeOf != null) ms]) {
      final old = List<double>.of(a);
      for (var i = 1; i < a.length - 1; i++) {
        a[i] =
            old[i] +
            _smoothingFactor * ((old[i - 1] + old[i + 1]) / 2 - old[i]);
      }
    }
  }

  // A piece of a live stroke: smoothed with its neighbours, then cut to
  // [from]..[to] (indices in [points]) so its ends match the whole stroke.
  if (from != null || to != null) {
    final a = from == null ? 0 : src.indexWhere((i) => i >= from);
    final b = to == null ? xs.length - 1 : src.lastIndexWhere((i) => i <= to);
    if (a < 0 || b < a) {
      return (
        x: <double>[],
        y: <double>[],
        q: <double>[],
        m: <double>[],
        s: <double>[],
        length: 0.0,
      );
    }
    for (final l in [xs, ys, qs, ms]) {
      l.removeRange(b + 1, l.length);
      l.removeRange(0, a);
    }
    src.removeRange(b + 1, src.length);
    src.removeRange(0, a);
    if (xs.length < 2) {
      return (
        x: xs,
        y: ys,
        q: qs,
        m: ms,
        s: List.filled(xs.length, 0.0),
        length: 0.0,
      );
    }
  }

  // 4. Resample on the stroke's arc-length grid (spacing from its start), so
  // a piece of a live stroke gets the samples the whole stroke gets.
  final cum = <double>[0];
  for (var i = 1; i < xs.length; i++) {
    cum.add(
      cum.last +
          math.sqrt(
            math.pow(xs[i] - xs[i - 1], 2) + math.pow(ys[i] - ys[i - 1], 2),
          ),
    );
  }
  final total = cum.last;
  final jat = grid?.jointAt;
  if (jat != null) {
    final k = src.lastIndexWhere((i) => i <= jat);
    grid!.jointCum = k < 0 ? 0.0 : cum[k];
  }
  final base = grid?.base ?? 0.0;
  final sx = <double>[xs.first], sy = <double>[ys.first];
  final sq = <double>[qs.first], sm = <double>[ms.first], ss = <double>[0.0];
  var seg = 1;
  for (var g = (base / _spacing + 1e-9).floor() + 1; ; g++) {
    final target = g * _spacing - base;
    if (target >= total - 1e-9) break;
    if (target <= 1e-9) continue;
    while (seg < cum.length - 1 && cum[seg] < target) {
      seg++;
    }
    final len = cum[seg] - cum[seg - 1];
    final t = len <= 0 ? 0.0 : ((target - cum[seg - 1]) / len).clamp(0.0, 1.0);
    sx.add(xs[seg - 1] + (xs[seg] - xs[seg - 1]) * t);
    sy.add(ys[seg - 1] + (ys[seg] - ys[seg - 1]) * t);
    sq.add(qs[seg - 1] + (qs[seg] - qs[seg - 1]) * t);
    sm.add(ms[seg - 1] + (ms[seg] - ms[seg - 1]) * t);
    ss.add(target);
  }
  // A grid sample a hair before the end would make a tiny last segment.
  if (ss.length > 1 && total - ss.last < _spacing / 4) {
    for (final l in [sx, sy, sq, sm, ss]) {
      l.removeLast();
    }
  }
  sx.add(xs.last);
  sy.add(ys.last);
  sq.add(qs.last);
  sm.add(ms.last);
  ss.add(total);
  return (x: sx, y: sy, q: sq, m: sm, s: ss, length: total);
}

/// Mean drawing pressure of [points]; the flat alpha of a polygon fallback.
double meanPressure(bool usePressure, List points, [PressureCurve? curve]) {
  if (points.isEmpty) return 0.5;
  final useCurve = usePressure && points.any((p) => p.length > 2 && p[2] != 0.5)
      ? (curve ?? pressureCurveInUse)
      : null;
  var sum = 0.0;
  for (final p in points) {
    sum += _pressure(usePressure, p, useCurve);
  }
  return sum / points.length;
}

/// spec rule `stroke.outline.pen`: the closed polygon of a pen stroke, built
/// from the stored [points] (`[x, y, pressure, t]`) only; never stored.
/// [curve] defaults to the device setting (spec/pen-feel.md). A mouse stores
/// 0.5 for every point: a stroke with no other pressure gets no curve.
/// [minRatio]/[maxRatio] and [taper] are the kind changes of spec/pen-kinds.md
/// (fountain: 0.2, 1.6, taper); the defaults are the pen.
List<List<double>> strokeOutline(
  double width,
  bool usePressure,
  List points, [
  PressureCurve? curve,
  double minRatio = _minRatio,
  double maxRatio = _maxRatio,
  bool taper = false,
  bool flat = false,
  double Function(List p)? sizeOf,
  bool taperHead = true,
  bool taperTail = true,
  int? from,
  int? to,
  StrokeGrid? grid,
]) {
  final smp = strokeSamples(usePressure, points, curve, sizeOf, from, to, grid);
  if (smp.x.isEmpty) return [];
  final sx = smp.x,
      sy = smp.y,
      sq = smp.q,
      sm = smp.m,
      ps = smp.s,
      total = smp.length;

  double radius(double q) {
    if (flat) return width / 2;
    final f = q < 0.5
        ? minRatio + (1 - minRatio) * (q / 0.5)
        : 1 + (maxRatio - 1) * ((q - 0.5) / 0.5);
    return width / 2 * f;
  }

  // 2. One point: a 16-point circle (tape: the square).
  if (sx.length == 1) {
    final r = radius(sq[0]) * sm[0];
    if (flat) {
      return [
        for (final d in [
          [-1, -1],
          [1, -1],
          [1, 1],
          [-1, 1],
        ])
          [round2(sx[0] + d[0] * r), round2(sy[0] + d[1] * r)],
      ];
    }
    return [
      for (var k = 0; k < 16; k++)
        [
          round2(sx[0] + r * math.cos(2 * math.pi * k / 16)),
          round2(sy[0] + r * math.sin(2 * math.pi * k / 16)),
        ],
    ];
  }

  final n = sx.length - 1;

  // Fountain taper: the radius narrows toward both ends (pen-kinds.md).
  final g = List<double>.filled(n + 1, 1);
  // The head taper counts from the stroke's own start (grid base), so a piece
  // that is not the first still tapers when the stroke is short; the tail taper
  // only on the piece that holds the stroke's end ([taperTail]).
  if (taper) {
    final base = grid?.base ?? 0.0;
    final both = taperHead && taperTail;
    final taperLength = both ? math.min(3 * width, total / 2) : 3 * width;
    if (taperLength >= 1e-9) {
      for (var i = 0; i <= n; i++) {
        final s = ps[i];
        final d = taperTail ? math.min(base + s, total - s) : base + s;
        g[i] = _taperMin + (1 - _taperMin) * math.min(1, d / taperLength);
      }
    }
  }

  // 5. Tangents (never NaN).
  final tx = List<double>.filled(n + 1, 1), ty = List<double>.filled(n + 1, 0);
  for (var i = 0; i <= n; i++) {
    final a = math.max(0, i - 1), b = math.min(n, i + 1);
    var dx = sx[b] - sx[a], dy = sy[b] - sy[a];
    var len = math.sqrt(dx * dx + dy * dy);
    if (len < 1e-9 && i > 0) {
      dx = sx[i] - sx[i - 1];
      dy = sy[i] - sy[i - 1];
      len = math.sqrt(dx * dx + dy * dy);
    }
    if (len < 1e-9) {
      if (i > 0) {
        tx[i] = tx[i - 1];
        ty[i] = ty[i - 1];
      }
    } else {
      tx[i] = dx / len;
      ty[i] = dy / len;
    }
  }

  // 6-8. Sides, caps, polygon. Normal N = (-Ty, Tx).
  final left = <List<double>>[], right = <List<double>>[];
  for (var i = 0; i <= n; i++) {
    final r = radius(sq[i]) * g[i] * sm[i];
    left.add([sx[i] - r * ty[i], sy[i] + r * tx[i]]);
    right.add([sx[i] + r * ty[i], sy[i] - r * tx[i]]);
  }
  final rEnd = radius(sq[n]) * g[n] * sm[n],
      rStart = radius(sq[0]) * g[0] * sm[0];
  final endCap = <List<double>>[], startCap = <List<double>>[];
  for (var k = 1; k < (flat ? 0 : _capSegments); k++) {
    final phi = math.pi * k / _capSegments;
    final c = math.cos(phi), s = math.sin(phi);
    endCap.add([
      sx[n] + rEnd * (-ty[n] * c + tx[n] * s),
      sy[n] + rEnd * (tx[n] * c + ty[n] * s),
    ]);
    startCap.add([
      sx[0] - rStart * (-ty[0] * c + tx[0] * s),
      sy[0] - rStart * (tx[0] * c + ty[0] * s),
    ]);
  }
  return [
    for (final p in [...left, ...endCap, ...right.reversed, ...startCap])
      [round2(p[0]), round2(p[1])],
  ];
}

/// The outline of a stroke by its `tool`.
List<List<double>> strokeOutlineFor(
  String? tool,
  double width,
  bool usePressure,
  List points, [
  PressureCurve? curve,
  double Function(List p)? sizeOf,
  bool taperHead = true,
  bool taperTail = true,
  int? from,
  int? to,
  StrokeGrid? grid,
]) => switch (tool) {
  'fountain' => strokeOutline(
    width,
    usePressure,
    points,
    curve,
    0.2,
    1.6,
    true,
    false,
    sizeOf,
    taperHead,
    taperTail,
    from,
    to,
    grid,
  ),
  'pencil' => strokeOutline(
    width,
    usePressure,
    points,
    curve,
    0.6,
    1.3,
    false,
    false,
    sizeOf,
    true,
    true,
    from,
    to,
    grid,
  ),
  'tape' || 'marker' => strokeOutline(
    width,
    usePressure,
    points,
    curve,
    0.5,
    1,
    false,
    true,
    null,
    true,
    true,
    from,
    to,
    grid,
  ),
  _ => strokeOutline(
    width,
    usePressure,
    points,
    curve,
    _minRatio,
    _maxRatio,
    false,
    false,
    sizeOf,
    true,
    true,
    from,
    to,
    grid,
  ),
};

/// spec rule `stroke.outline.highlighter`: the chisel-nib rectangles of a
/// highlighter stroke, in point order; their union is the stroke.
List<List<List<double>>> highlighterPolygons(double width, List points) {
  final xs = <double>[], ys = <double>[];
  for (final p in points) {
    final x = (p[0] as num).toDouble(), y = (p[1] as num).toDouble();
    if (xs.isNotEmpty) {
      final dx = x - xs.last, dy = y - ys.last;
      if (math.sqrt(dx * dx + dy * dy) < _dedupeDistance) continue;
    }
    xs.add(x);
    ys.add(y);
  }
  if (xs.isEmpty) return [];
  // Upright chisel; the 1/16 lean keeps a straight vertical stroke visible.
  final ax = width / 16;
  final ay = -width / 2;
  List<double> pt(double x, double y) => [round2(x), round2(y)];
  if (xs.length == 1) {
    final nx = -ay * 0.25, ny = ax * 0.25;
    return [
      [
        pt(xs[0] + ax, ys[0] + ay),
        pt(xs[0] + nx, ys[0] + ny),
        pt(xs[0] - ax, ys[0] - ay),
        pt(xs[0] - nx, ys[0] - ny),
      ],
    ];
  }
  return [
    for (var i = 0; i + 1 < xs.length; i++)
      [
        pt(xs[i] + ax, ys[i] + ay),
        pt(xs[i + 1] + ax, ys[i + 1] + ay),
        pt(xs[i + 1] - ax, ys[i + 1] - ay),
        pt(xs[i] - ax, ys[i] - ay),
      ],
  ];
}

/// All [highlighterPolygons] as one non-zero path. Each rectangle is turned
/// to the same direction, or opposite ones would cancel where they overlap.
Path highlighterPath(List<List<List<double>>> polygons) {
  final path = Path();
  for (final poly in polygons) {
    var area = 0.0;
    for (var i = 0; i < poly.length; i++) {
      final a = poly[i], b = poly[(i + 1) % poly.length];
      area += a[0] * b[1] - b[0] * a[1];
    }
    final pts = [for (final p in poly) Offset(p[0], p[1])];
    path.addPolygon(area < 0 ? pts.reversed.toList() : pts, true);
  }
  return path;
}

double _pressure(bool usePressure, List p, PressureCurve? curve) {
  if (!usePressure || p.length < 3) return 0.5;
  final v = p[2];
  if (v is! num || !v.isFinite) return 0.5;
  return curve?.q(v.toDouble()) ?? v.toDouble().clamp(0.0, 1.0);
}

/// The polygon as a path; fill it non-zero. Long outlines go through the edge
/// midpoints as quadratic curves, so no corner shows; a 4-point tape square
/// stays square.
///
/// A stroke polygon (left side, end cap, right side reversed, start cap; [flat]:
/// no caps) self-crosses on the inner side of a sharp turn, and non-zero fill
/// then leaves holes. So it is drawn as one same-way quad per segment plus a
/// disc at each end and each sharp joint. A 16-point circle goes the old way.
Path outlinePath(List<List<double>> polygon, {bool flat = false}) {
  final n = polygon.length;
  final cap = flat ? 0 : 7, sides = (n - 2 * cap) ~/ 2;
  if (n >= 8 && sides >= 2 && !(n == 16 && !flat)) {
    List<double> l(int i) => polygon[i];
    List<double> r(int i) => polygon[2 * sides + cap - 1 - i];
    Offset c(int i) =>
        Offset((l(i)[0] + r(i)[0]) / 2, (l(i)[1] + r(i)[1]) / 2);
    double rad(int i) =>
        math.sqrt(math.pow(l(i)[0] - r(i)[0], 2) + math.pow(l(i)[1] - r(i)[1], 2)) /
        2;
    // Side points: one light 1-2-1 pass takes the touch jitter out of the normals
    // (radius would amplify it into a saw edge).
    List<Offset> side(List<double> Function(int) at) {
      final o = [for (var i = 0; i < sides; i++) Offset(at(i)[0], at(i)[1])];
      return [
        for (var i = 0; i < sides; i++)
          i == 0 || i == sides - 1 ? o[i] : (o[i - 1] + o[i] * 2 + o[i + 1]) / 4,
      ];
    }

    final ls = side(l), rs = side(r);
    Offset lm(int i) => (ls[i] + ls[i + 1]) / 2; // midpoint of left i, i+1
    Offset rm(int i) => (rs[i] + rs[i + 1]) / 2;
    final path = Path();
    // One piece per sample: the edges are quadratic curves through the edge
    // midpoints (smooth, no corner), the cross cuts are straight and shared with
    // the next piece. Every piece winds the same way, so non-zero fills the union.
    for (var i = 0; i < sides; i++) {
      final a0 = i == 0 ? ls[0] : lm(i - 1), a1 = i == sides - 1 ? ls[i] : lm(i);
      final b0 = i == 0 ? rs[0] : rm(i - 1), b1 = i == sides - 1 ? rs[i] : rm(i);
      final pts = [a0, ls[i], a1, b1, rs[i], b0];
      var area = 0.0;
      for (var k = 0; k < pts.length; k++) {
        final p = pts[k], q = pts[(k + 1) % pts.length];
        area += p.dx * q.dy - q.dx * p.dy;
      }
      if (area == 0) continue;
      if (area >= 0) {
        path
          ..moveTo(a0.dx, a0.dy)
          ..quadraticBezierTo(ls[i].dx, ls[i].dy, a1.dx, a1.dy)
          ..lineTo(b1.dx, b1.dy)
          ..quadraticBezierTo(rs[i].dx, rs[i].dy, b0.dx, b0.dy)
          ..close();
      } else {
        path
          ..moveTo(a0.dx, a0.dy)
          ..lineTo(b0.dx, b0.dy)
          ..quadraticBezierTo(rs[i].dx, rs[i].dy, b1.dx, b1.dy)
          ..lineTo(a1.dx, a1.dy)
          ..quadraticBezierTo(ls[i].dx, ls[i].dy, a0.dx, a0.dy)
          ..close();
      }
    }
    for (var i = 0; i < sides; i++) {
      var sharp = i == 0 || i == sides - 1;
      if (!sharp) {
        final a = c(i) - c(i - 1), b = c(i + 1) - c(i);
        final d = a.distance * b.distance;
        sharp = d > 1e-9 && (a.dx * b.dx + a.dy * b.dy) / d < 0.98;
      }
      if (sharp && !flat) {
        // A polygon, not addOval: the quads above wind positive-area, and an
        // oval of the opposite winding cancels them to a hole under non-zero.
        final ctr = c(i), rd = rad(i);
        path.addPolygon([
          for (var k = 0; k < 24; k++)
            ctr +
                Offset(
                  rd * math.cos(2 * math.pi * k / 24),
                  rd * math.sin(2 * math.pi * k / 24),
                ),
        ], true);
      }
    }
    // No Path.combine(union) here: on device its result left holes at the
    // sharp joints (not reproducible in the test engine).
    return path..fillType = PathFillType.nonZero;
  }
  if (n < 8) {
    return Path()
      ..addPolygon([for (final p in polygon) Offset(p[0], p[1])], true);
  }
  Offset mid(int i, int j) => Offset(
    (polygon[i][0] + polygon[j][0]) / 2,
    (polygon[i][1] + polygon[j][1]) / 2,
  );
  final path = Path();
  final s = mid(n - 1, 0);
  path.moveTo(s.dx, s.dy);
  for (var i = 0; i < n; i++) {
    final m = mid(i, (i + 1) % n);
    path.quadraticBezierTo(polygon[i][0], polygon[i][1], m.dx, m.dy);
  }
  return path..close();
}
