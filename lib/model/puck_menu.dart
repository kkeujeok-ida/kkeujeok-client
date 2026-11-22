import 'dart:math' as math;

/// Radial menu of the drawing puck (spec/toolbar-draw.md `puck.arc`,
/// `puck.hit`, `puck.value`). Angles: degrees, 0 = up, clockwise.

const puckRing1 = 136.0, puckRing2 = 192.0;
const puckItemSize = 48.0;
const puckCancelRadius = 40.0;
const _pitch1 = 22.5, _pitch2 = 16.0, _safe = 32.0, _maxFull = 16;
const _band = 164.0, _outer = 232.0, _hitCap = 30.0, _editPx = 240.0;

double _norm(double a) => ((a % 360) + 360) % 360;
double _rad(double d) => d * math.pi / 180;

/// One ring of the menu: [angles] are in item order.
class PuckRing {
  const PuckRing(this.radius, this.start, this.end, this.angles);
  final double radius, start, end;
  final List<double> angles;
}

class PuckArc {
  const PuckArc(this.mode, this.rings);

  /// `full`, `arc` or `noRoom`.
  final String mode;
  final List<PuckRing> rings;
}

typedef _Run = ({int start, int end, bool full});

bool _free(double w, double h, double cx, double cy, double r, int t) {
  final x = cx + r * math.sin(_rad(t.toDouble()));
  final y = cy - r * math.cos(_rad(t.toDouble()));
  const e = 1e-9;
  return x >= _safe - e &&
      x <= w - _safe + e &&
      y >= _safe - e &&
      y <= h - _safe + e;
}

_Run? _bestArc(double w, double h, double cx, double cy, double r) {
  final f = [for (var t = 0; t < 360; t++) _free(w, h, cx, cy, r, t)];
  if (f.every((v) => v)) return (start: 0, end: 360, full: true);
  if (!f.any((v) => v)) return null;
  final runs = <_Run>[];
  final t0 = [for (var i = 0; i < 360; i++) i]
      .firstWhere((i) => f[i] && !f[(i + 359) % 360]);
  var k = 0;
  while (k < 360) {
    final t = (t0 + k) % 360;
    if (!f[t]) {
      k++;
      continue;
    }
    var len = 0;
    while (k + len < 360 && f[(t0 + k + len) % 360]) {
      len++;
    }
    runs.add((start: t, end: t + len - 1, full: false));
    k += len;
  }
  final dx = w / 2 - cx, dy = h / 2 - cy;
  final toward = dx == 0 && dy == 0
      ? 0.0
      : _norm(math.atan2(dx, -dy) * 180 / math.pi);
  double dist(_Run r) {
    final d = (_norm((r.start + r.end) / 2) - toward).abs();
    return math.min(d, 360 - d);
  }

  runs.sort((a, b) {
    final s = (b.end - b.start) - (a.end - a.start);
    if (s != 0) return s;
    final d = dist(a).compareTo(dist(b));
    return d != 0 ? d : a.start - b.start;
  });
  return runs.first;
}

int _cap(num span, double pitch) => (span / pitch).floor() + 1;

List<double> _spread(_Run a, int m, bool rev) {
  final out = [
    for (var j = 0; j < m; j++)
      _norm(
        m == 1
            ? (a.start + a.end) / 2
            : a.start + j * (a.end - a.start) / (m - 1),
      ),
  ];
  return rev ? out.reversed.toList() : out;
}

/// Where the [count] items go for a puck centred at ([cx], [cy]) in a
/// [width] x [height] viewport.
PuckArc puckArc({
  required double width,
  required double height,
  required double cx,
  required double cy,
  required int count,
  required bool leftHanded,
}) {
  final a1 = _bestArc(width, height, cx, cy, puckRing1);
  if (a1 != null && a1.full && count <= _maxFull) {
    return PuckArc('full', [
      PuckRing(puckRing1, 0, 360, [
        for (var i = 0; i < count; i++)
          _norm((leftHanded ? -1 : 1) * (i * 360 / count)),
      ]),
    ]);
  }
  final a2 = _bestArc(width, height, cx, cy, puckRing2);
  if (a1 == null || a2 == null) return const PuckArc('noRoom', []);
  final s1 = a1.full ? (start: a1.start, end: a1.end - 1, full: false) : a1;
  final s2 = a2.full ? (start: 0, end: 359, full: false) : a2;
  final c1 = _cap(s1.end - s1.start, _pitch1),
      c2 = _cap(s2.end - s2.start, _pitch2);
  var k1 = math.min(c1, count ~/ 2), k2 = count - k1;
  if (k2 > c2) {
    k2 = c2;
    k1 = count - k2;
  }
  if (k1 > c1) return const PuckArc('noRoom', []);
  return PuckArc('arc', [
    PuckRing(
      puckRing1,
      s1.start.toDouble(),
      s1.end.toDouble(),
      _spread(s1, k1, leftHanded),
    ),
    PuckRing(
      puckRing2,
      s2.start.toDouble(),
      s2.end.toDouble(),
      _spread(s2, k2, leftHanded),
    ),
  ]);
}

/// The item the pointer, offset ([dx], [dy]) from the puck centre, is on:
/// its id, else null. [items] are the enabled items with ring and angle.
String? puckHit(
  List<({String id, int ring, double angle})> items,
  double dx,
  double dy,
) {
  final d = math.sqrt(dx * dx + dy * dy);
  if (d <= puckCancelRadius || d > _outer) return null;
  final ring = d <= _band ? 1 : 2;
  final its = [
    for (final i in items)
      if (i.ring == ring) i,
  ];
  if (its.isEmpty) return null;
  final th = _norm(math.atan2(dx, -dy) * 180 / math.pi);
  final angs = [for (final i in its) _norm(i.angle)]..sort();
  var gap = 360.0;
  for (var i = 0; i < angs.length; i++) {
    gap = math.min(
      gap,
      i + 1 < angs.length ? angs[i + 1] - angs[i] : angs[0] + 360 - angs[i],
    );
  }
  final half = angs.length == 1 ? _hitCap : math.min(_hitCap, gap / 2);
  ({String id, int ring, double angle})? best;
  var bd = double.infinity;
  for (final it in its) {
    final df = (_norm(it.angle) - th).abs();
    final e = math.min(df, 360 - df);
    if (e < bd) {
      bd = e;
      best = it;
    }
  }
  return bd <= half ? best!.id : null;
}

/// The value after dragging [dy] (down positive) from [start]; [size] is the
/// log scale, else linear 0..100. Up is bigger.
double puckValue({
  required bool size,
  required double start,
  required double dy,
  required double lo,
  required double hi,
  required double step,
}) {
  double clamp(double x, double a, double b) => math.min(b, math.max(a, x));
  double x;
  if (size) {
    final l = math.log(lo), range = math.log(hi) - l;
    final p = clamp(
      (math.log(clamp(start, lo, hi)) - l) / range - dy / _editPx,
      0,
      1,
    );
    x = math.exp(l + p * range);
  } else {
    x = clamp(clamp(start, 0, 100) - dy / _editPx * 100, 0, 100);
  }
  final q = x / step;
  final r = (q < 0 ? -(-q).round() : q.round()) * step; // half away from zero
  return clamp(r, lo, hi);
}
