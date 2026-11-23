import 'dart:math' as math;
import 'dart:ui';

import '../model/number.dart';
import '../model/pressure_curve.dart';

// spec/stroke-geometry.md parameters.
const _dedupeDistance = 0.01;
const _smoothingPasses = 2;
const _smoothingFactor = 0.5;
const _spacing = 2.0;

/// Resample spacing the outline is built with. 2.0 is the spec value (fixtures,
/// brush stamps); the app sets 1.0 for drawing on screen: a small circle is then
/// not a 2 pt polygon, and a live piece meets the next without a step. Shape
/// differs from the spec outline by well under 0.1 pt.
double strokeSpacing = _spacing;

/// App only (the spec and its fixtures interpolate straight): resample along a
/// Catmull-Rom curve through the smoothed points. A small circle has only 8-10
/// input points; joined by straight lines it is an octagon, whatever the spacing.
bool curveResample = false;

/// Averaging passes over the input points (spec value 2). The app sets more: a
/// thin line shows the digitizer's position noise (about 0.3-1 pt) as a ragged
/// edge. Passes beyond the spec ones weigh less where the points lie far apart,
/// so a fast stroke's corners are not rounded off by the index-based averaging.
int strokePasses = _smoothingPasses;

/// Point on segment [k]-1..[k] at [t], straight or on the curve.
List<double> _lerp(List<double> xs, List<double> ys, int k, double t) {
  final x1 = xs[k - 1], y1 = ys[k - 1], x2 = xs[k], y2 = ys[k];
  if (!curveResample) return [x1 + (x2 - x1) * t, y1 + (y2 - y1) * t];
  final a = math.max(k - 2, 0), b = math.min(k + 1, xs.length - 1);
  double cr(double p0, double p1, double p2, double p3) =>
      0.5 *
      (2 * p1 +
          (p2 - p0) * t +
          (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t +
          (3 * p1 - p0 - 3 * p2 + p3) * t * t * t);
  return [cr(xs[a], x1, x2, xs[b]), cr(ys[a], y1, y2, ys[b])];
}

/// Tangent chord: samples i - k .. i + k, about 2 pt either side (k = 1 at 2.0).
int get _tangentReach => math.max(1, (2.0 / strokeSpacing).round());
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
  List<double>? t0,
  List<double>? t1,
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
      t0: null,
      t1: null,
    );
  }

  // 3. Smooth x, y and q; ends stay.
  final wt = List<double>.filled(xs.length, _smoothingFactor);
  for (var pass = 0; pass < strokePasses; pass++) {
    if (pass >= _smoothingPasses) {
      // Full weight at a mean gap of 1.5 pt or less, less as the points spread.
      for (var i = 1; i < xs.length - 1; i++) {
        final g =
            (math.sqrt(math.pow(xs[i] - xs[i - 1], 2) + math.pow(ys[i] - ys[i - 1], 2)) +
                math.sqrt(math.pow(xs[i + 1] - xs[i], 2) + math.pow(ys[i + 1] - ys[i], 2))) /
            2;
        wt[i] = g <= 1.5 ? _smoothingFactor : _smoothingFactor * 1.5 / g;
      }
    }
    for (final a in [xs, ys, qs, if (sizeOf != null) ms]) {
      final old = List<double>.of(a);
      for (var i = 1; i < a.length - 1; i++) {
        a[i] = old[i] + wt[i] * ((old[i - 1] + old[i + 1]) / 2 - old[i]);
      }
    }
  }

  List<double>? t0, t1;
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
        t0: null,
        t1: null,
      );
    }
    // A joint of a live piece takes the tangent the whole stroke has there (the
    // chord from 2 pt before to 2 pt after, along the window), not the one-sided
    // one of the cut end: else the offset ends kink and a tight curve shows facets.
    if (from != null && a > 0 || to != null && b < xs.length - 1) {
      // Measured along the curve the samples lie on (a fine polyline, 8 steps a
      // segment, only around the joint), not along the smoothed corners.
      List<double>? chord(int i) {
        final lo = math.max(0, i - 8), hi = math.min(xs.length - 1, i + 8);
        final dx = <double>[xs[lo]], dy = <double>[ys[lo]], dc = <double>[0];
        for (var j = lo + 1; j <= hi; j++) {
          for (var k = 1; k <= 8; k++) {
            final q = _lerp(xs, ys, j, k / 8);
            dc.add(dc.last + math.sqrt(math.pow(q[0] - dx.last, 2) + math.pow(q[1] - dy.last, 2)));
            dx.add(q[0]);
            dy.add(q[1]);
          }
        }
        final at0 = dc[(i - lo) * 8];
        List<double> at(double d) {
          d = d.clamp(0.0, dc.last);
          var k = 1;
          while (k < dc.length - 1 && dc[k] < d) {
            k++;
          }
          final len = dc[k] - dc[k - 1];
          final t = len <= 0 ? 0.0 : ((d - dc[k - 1]) / len).clamp(0.0, 1.0);
          return [dx[k - 1] + (dx[k] - dx[k - 1]) * t, dy[k - 1] + (dy[k] - dy[k - 1]) * t];
        }

        final p0 = at(at0 - _tangentReach * strokeSpacing), p1 = at(at0 + _tangentReach * strokeSpacing);
        final ex = p1[0] - p0[0], ey = p1[1] - p0[1], len = math.sqrt(ex * ex + ey * ey);
        return len < 1e-9 ? null : [ex / len, ey / len];
      }

      if (from != null && a > 0) t0 = chord(a);
      if (to != null && b < xs.length - 1) t1 = chord(b);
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
        t0: null,
        t1: null,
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
  for (var g = (base / strokeSpacing + 1e-9).floor() + 1; ; g++) {
    final target = g * strokeSpacing - base;
    if (target >= total - 1e-9) break;
    if (target <= 1e-9) continue;
    while (seg < cum.length - 1 && cum[seg] < target) {
      seg++;
    }
    final len = cum[seg] - cum[seg - 1];
    final t = len <= 0 ? 0.0 : ((target - cum[seg - 1]) / len).clamp(0.0, 1.0);
    final pt = _lerp(xs, ys, seg, t);
    sx.add(pt[0]);
    sy.add(pt[1]);
    sq.add(qs[seg - 1] + (qs[seg] - qs[seg - 1]) * t);
    sm.add(ms[seg - 1] + (ms[seg] - ms[seg - 1]) * t);
    ss.add(target);
  }
  // A grid sample a hair before the end would make a tiny last segment.
  if (ss.length > 1 && total - ss.last < strokeSpacing / 4) {
    for (final l in [sx, sy, sq, sm, ss]) {
      l.removeLast();
    }
  }
  sx.add(xs.last);
  sy.add(ys.last);
  sq.add(qs.last);
  sm.add(ms.last);
  ss.add(total);
  return (x: sx, y: sy, q: sq, m: sm, s: ss, length: total, t0: t0, t1: t1);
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
    final a = math.max(0, i - _tangentReach), b = math.min(n, i + _tangentReach);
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

  final j0 = smp.t0, j1 = smp.t1;
  if (j0 != null) {
    tx[0] = j0[0];
    ty[0] = j0[1];
  }
  if (j1 != null) {
    tx[n] = j1[0];
    ty[n] = j1[1];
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
/// The body is one closed curve through the polygon's edge midpoints (smooth,
/// caps included, few path verbs). On the inner side of a sharp turn the offset
/// sides fold over themselves and non-zero then leaves holes, so only there
/// (and at sharp joints) the straight same-way quads and discs are added.
/// [flat] (tape, marker) and a 16-point circle keep the old drawing. [startCap]
/// and [endCap] false: that end is a joint inside a live stroke, no disc there.
Path outlinePath(
  List<List<double>> polygon, {
  bool flat = false,
  bool startCap = true,
  bool endCap = true,
}) {
  final n = polygon.length;
  final cap = flat ? 0 : 7, sides = (n - 2 * cap) ~/ 2;
  if (n >= 8 && sides >= 2 && !(n == 16 && !flat)) {
    List<double> l(int i) => polygon[i];
    List<double> r(int i) => polygon[2 * sides + cap - 1 - i];
    Offset lo(int i) => Offset(l(i)[0], l(i)[1]);
    Offset ro(int i) => Offset(r(i)[0], r(i)[1]);
    Offset c(int i) => (lo(i) + ro(i)) / 2;
    double rad(int i) => (lo(i) - ro(i)).distance / 2;
    final path = Path();
    if (!flat) {
      // Sides only, no cap points: a piece of a live stroke ends inside the stroke,
      // and a cap there would bulge out of a tight curve (a small circle then looks
      // like many lines laid over each other). The ends are discs, added below.
      // Each side is a midpoint quadratic chain; the ends stay straight cross
      // cuts with square corners (a closed chain would round them off, and a
      // short piece would shrink).
      Offset mid(Offset p, Offset q) => (p + q) / 2;
      void chain(Offset Function(int) pt, int from, int to) {
        final step = to > from ? 1 : -1;
        for (var i = from + step; i != to; i += step) {
          final m = mid(pt(i), pt(i + step));
          path.quadraticBezierTo(pt(i).dx, pt(i).dy, m.dx, m.dy);
        }
        path.lineTo(pt(to).dx, pt(to).dy);
      }

      path.moveTo(lo(0).dx, lo(0).dy);
      chain(lo, 0, sides - 1);
      path.lineTo(ro(sides - 1).dx, ro(sides - 1).dy);
      chain(ro, sides - 1, 0);
      path.close();
    }
    // Fix-ups wind the same way as the body (area <= 0 in y-down coordinates),
    // or they would cancel it where they overlap.
    void quad(int j) {
      final q = [lo(j), lo(j + 1), ro(j + 1), ro(j)];
      var area = 0.0;
      for (var k = 0; k < 4; k++) {
        area += q[k].dx * q[(k + 1) % 4].dy - q[(k + 1) % 4].dx * q[k].dy;
      }
      path.addPolygon(area > 0 ? q.reversed.toList() : q, true);
    }

    void discAt(Offset ctr, double rd) => path.addPolygon([
      for (var k = 0; k < 24; k++)
        ctr + Offset(rd * math.cos(-2 * math.pi * k / 24), rd * math.sin(-2 * math.pi * k / 24)),
    ], true);

    // Never wider than a neighbour: a pressure spike must not show as a dot.
    double discR(int i) {
      var rd = rad(i);
      if (i > 0) rd = math.min(rd, rad(i - 1) * 1.1);
      if (i < sides - 1) rd = math.min(rd, rad(i + 1) * 1.1);
      return rd;
    }

    void disc(int i) => discAt(c(i), discR(i));

    // Discs of neighbouring samples are joined by the strip between them: a thin
    // pen has a radius under the sample gap, and bare discs then show as a row of
    // beads at a sharp turn.
    void capsule(int i) {
      final d = c(i + 1) - c(i), len = d.distance;
      if (len < 1e-9) return;
      final nrm = Offset(-d.dy, d.dx) / len, r0 = discR(i), r1 = discR(i + 1);
      final q = [c(i) + nrm * r0, c(i + 1) + nrm * r1, c(i + 1) - nrm * r1, c(i) - nrm * r0];
      var area = 0.0;
      for (var k = 0; k < 4; k++) {
        area += q[k].dx * q[(k + 1) % 4].dy - q[(k + 1) % 4].dx * q[k].dy;
      }
      path.addPolygon(area > 0 ? q.reversed.toList() : q, true);
    }

    if (flat) {
      for (var i = 0; i + 1 < sides; i++) {
        quad(i);
      }
      return path..fillType = PathFillType.nonZero;
    }
    // A disc lies inside the true stroke (the union of discs along the centre
    // line), so it can only fill, never stick out; a quad between samples of
    // different radius draws a straight-edged block.
    final discs = <int>{if (startCap) 0, if (endCap) sides - 1};
    for (var i = 0; i + 1 < sides; i++) {
      final d = c(i + 1) - c(i);
      final folded =
          (lo(i + 1) - lo(i)).dx * d.dx + (lo(i + 1) - lo(i)).dy * d.dy <= 0 ||
          (ro(i + 1) - ro(i)).dx * d.dx + (ro(i + 1) - ro(i)).dy * d.dy <= 0;
      if (folded) {
        // The sides cross: non-zero then leaves holes; fill between the samples too.
        discAt((c(i) + c(i + 1)) / 2, math.min(rad(i), rad(i + 1)));
        discs..add(i)..add(i + 1);
        continue;
      }
      // A cusp (the pen reverses): the outer side is a few far-apart points and
      // the curve through them cuts the tip flat. Gentle curves (< 25 degrees a
      // sample) get no disc.
      final u = lo(i) - ro(i), v = lo(i + 1) - ro(i + 1);
      final lu = u.distance, lv = v.distance;
      if (lu > 1e-9 && lv > 1e-9 && (u.dx * v.dx + u.dy * v.dy) / (lu * lv) < 0.9) {
        discs..add(i)..add(i + 1);
      }
    }
    discs.forEach(disc);
    for (final i in discs) {
      if (discs.contains(i + 1)) capsule(i);
    }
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
