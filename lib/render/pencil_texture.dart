import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../model/brush_advanced.dart';
import '../model/pressure_curve.dart';
import 'brush_assets.dart';

// spec rules `stroke.texture.pencil` and `stroke.texture.pencilStamps`
// (spec/pen-kinds.md): stamps placed along the stroke from its points and id,
// never stored in a note. The stamp is `assets/pencil_stamp.png`.
const pencilStampAsset = 'assets/pencil_stamp.png';

/// The three stamp image variants of `stroke.texture.stamps` (spec/pen-kinds.md).
const pencilStampAssets = [
  'assets/pencil_stamp_0.png',
  'assets/pencil_stamp_1.png',
  'assets/pencil_stamp_2.png',
];

typedef PencilStamp = ({
  double x,
  double y,
  double size,
  double angle,
  double alpha,
});

/// The murmur3 finalizer: neighbouring stamp seeds give unlike draws.
int _fmix32(int h) {
  h &= 0xFFFFFFFF;
  h ^= h >> 16;
  h = (h * 0x85ebca6b) & 0xFFFFFFFF;
  h ^= h >> 13;
  h = (h * 0xc2b2ae35) & 0xFFFFFFFF;
  h ^= h >> 16;
  return h;
}

double _round2(double v) => (v * 100).roundToDouble() / 100;

/// The stamps of a pencil stroke (`stroke.texture.pencilStamps`). [curve] and
/// [opacityCurve] turn a stored pressure into `q`; null means identity.
List<PencilStamp> pencilStamps({
  required String id,
  required double width,
  required bool usePressure,
  required List points,
  double opacity = 1,
  PressureCurve? curve,
  PressureCurve? opacityCurve,
}) {
  double qOf(List p) {
    if (!usePressure || p.length < 3) return 0.5;
    final v = p[2];
    if (v is! num || !v.isFinite) return 0.5;
    var q = curve?.q(v.toDouble()) ?? v.toDouble().clamp(0.0, 1.0);
    if (opacityCurve != null) q = opacityCurve.q(q);
    return q;
  }

  final xs = <double>[], ys = <double>[], qs = <double>[];
  for (final p in points) {
    final x = (p[0] as num).toDouble(), y = (p[1] as num).toDouble();
    if (xs.isNotEmpty &&
        math.sqrt(math.pow(x - xs.last, 2) + math.pow(y - ys.last, 2)) < 0.01) {
      continue;
    }
    xs.add(x);
    ys.add(y);
    qs.add(qOf(p as List));
  }
  if (xs.isEmpty) return const [];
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
  final seed = _fnv1a(id);
  final out = <PencilStamp>[];
  var seg = 0;
  var s = 0.0;
  for (var k = 0; ; k++) {
    final last = !(s < total - 1e-9);
    if (last) s = total;
    while (seg < xs.length - 2 && cum[seg + 1] <= s) {
      seg++;
    }
    double px, py, q, tx = 1, ty = 0;
    if (xs.length == 1) {
      px = xs[0];
      py = ys[0];
      q = qs[0];
    } else {
      final len = cum[seg + 1] - cum[seg];
      final t = len <= 0 ? 0.0 : ((s - cum[seg]) / len).clamp(0.0, 1.0);
      px = xs[seg] + (xs[seg + 1] - xs[seg]) * t;
      py = ys[seg] + (ys[seg + 1] - ys[seg]) * t;
      q = qs[seg] + (qs[seg + 1] - qs[seg]) * t;
      tx = (xs[seg + 1] - xs[seg]) / len;
      ty = (ys[seg + 1] - ys[seg]) / len;
    }
    final d = (pencilDensity(q).density * opacity).clamp(0.0, 1.0);
    final f = q < 0.5 ? 0.6 + 0.8 * q : 0.7 + 0.6 * q;
    final w = width * f;
    var x = (seed ^ k) & 0xFFFFFFFF;
    if (x == 0) x = 1;
    double draw() {
      x ^= (x << 13) & 0xFFFFFFFF;
      x ^= x >> 17;
      x ^= (x << 5) & 0xFFFFFFFF;
      return x / 4294967296;
    }

    final off = (2 * draw() - 1) * 0.18 * w;
    final ang = draw() * 360;
    out.add((
      x: _round2(px + off * -ty),
      y: _round2(py + off * tx),
      size: _round2(1.6 * w),
      angle: _round2(ang),
      alpha: (0.45 * d * 10000).roundToDouble() / 10000,
    ));
    if (last) break;
    s += math.max(0.3, w * (0.9 - 0.78 * d));
  }
  return out;
}

typedef PencilStampV2 = ({
  double x,
  double y,
  double size,
  double angle,
  double alpha,
  int variant,
});

/// Where a live walk of [pencilStampsV2] stopped: the next stamp number [k],
/// its nominal arc length [s] and the segment that held it.
class PencilWalk {
  int k = 0, seg = 0;
  double s = 0;
}

/// One row of the parameter table of spec/brush-kinds.md (the pencil row is
/// the numbers of `stroke.texture.stamps`).
typedef StampKind = ({
  String tip,
  int v,
  double minR,
  double maxR,
  double sizeMul,
  double sizeJ,
  double off,
  double along,
  bool randomAngle,
  double a,
  double aJ,
  double dBase,
  double dSlope,
  double sp0,
  double sp1,
  int count,
  double scatter,
  double speed,
});

const stampKinds = <String, StampKind>{
  'pencil': (
    tip: 'grain',
    v: 3,
    minR: 0.6,
    maxR: 1.3,
    sizeMul: 1.6,
    sizeJ: 0.3,
    off: 0.25,
    along: 0.3,
    randomAngle: true,
    a: 0.45,
    aJ: 0.6,
    dBase: 0.35,
    dSlope: 0.6,
    sp0: 0.9,
    sp1: 0.12,
    count: 1,
    scatter: 0,
    speed: 0,
  ),
  'airbrush': (
    tip: 'soft',
    v: 1,
    minR: 0.8,
    maxR: 1.2,
    sizeMul: 2,
    sizeJ: 0,
    off: 0,
    along: 0,
    randomAngle: false,
    a: 0.10,
    aJ: 0,
    dBase: 0.5,
    dSlope: 0.5,
    sp0: 0.30,
    sp1: 0.10,
    count: 1,
    scatter: 0,
    speed: 0,
  ),
  'paintbrush': (
    tip: 'disc',
    v: 1,
    minR: 0.2,
    maxR: 1.5,
    sizeMul: 1,
    sizeJ: 0.1,
    off: 0,
    along: 0,
    randomAngle: false,
    a: 0.85,
    aJ: 0.1,
    dBase: 0.6,
    dSlope: 0.4,
    sp0: 0.25,
    sp1: 0.08,
    count: 1,
    scatter: 0,
    speed: 0.35,
  ),
  'watercolor': (
    tip: 'soft',
    v: 1,
    minR: 0.7,
    maxR: 1.3,
    sizeMul: 2.4,
    sizeJ: 0.4,
    off: 0.35,
    along: 0.3,
    randomAngle: true,
    a: 0.06,
    aJ: 0.5,
    dBase: 0.4,
    dSlope: 0.6,
    sp0: 0.35,
    sp1: 0.12,
    count: 1,
    scatter: 0,
    speed: 0,
  ),
  'crayon': (
    tip: 'grain',
    v: 3,
    minR: 0.8,
    maxR: 1.15,
    sizeMul: 1.8,
    sizeJ: 0.3,
    off: 0.3,
    along: 0.3,
    randomAngle: true,
    a: 0.55,
    aJ: 0.5,
    dBase: 0.5,
    dSlope: 0.4,
    sp0: 0.5,
    sp1: 0.2,
    count: 1,
    scatter: 0,
    speed: 0,
  ),
  'charcoal': (
    tip: 'grain',
    v: 3,
    minR: 0.5,
    maxR: 1.6,
    sizeMul: 2.2,
    sizeJ: 0.6,
    off: 0.45,
    along: 0.4,
    randomAngle: true,
    a: 0.35,
    aJ: 0.8,
    dBase: 0.25,
    dSlope: 0.75,
    sp0: 0.8,
    sp1: 0.15,
    count: 1,
    scatter: 0,
    speed: 0,
  ),
  'spray': (
    tip: 'disc',
    v: 1,
    minR: 0.8,
    maxR: 1.2,
    sizeMul: 0.12,
    sizeJ: 0.5,
    off: 0,
    along: 0,
    randomAngle: true,
    a: 0.7,
    aJ: 0.4,
    dBase: 0.5,
    dSlope: 0.5,
    sp0: 0.9,
    sp1: 0.3,
    count: 8,
    scatter: 0.5,
    speed: 0,
  ),
};

/// True for a tool drawn with the stamp engine (pencil and the six stamp kinds).
bool isStampTool(Object? tool) => stampKinds.containsKey(tool);

/// The row of a pen, fountain or pencil stroke with a custom tip
/// (spec/brush-advanced.md "Engine and row").
const customTipKind = (
  tip: 'asset',
  v: 1,
  minR: 0.6,
  maxR: 1.3,
  sizeMul: 1.0,
  sizeJ: 0.0,
  off: 0.0,
  along: 0.0,
  randomAngle: false,
  a: 1.0,
  aJ: 0.0,
  dBase: 0.5,
  dSlope: 0.5,
  sp0: 0.25,
  sp1: 0.1,
  count: 1,
  scatter: 0.0,
  speed: 0.0,
);

/// The row and the overrides a stroke of [tool] walks with
/// (`brush.advanced.stamps`): [row] null is the row of the tool; [tipReady]
/// false drops the custom tip but keeps the other fields.
({StampKind? row, StampAdv adv}) stampPlan(
  Object? tool,
  Object? brush, {
  bool tipReady = true,
}) {
  final a = brushAdvanced(tool, brush);
  final tip = tipReady ? a.tip : null;
  final k = stampKinds[tool];
  final StampKind? row = tip == null
      ? null
      : k == null || tool == 'pencil'
      ? customTipKind
      : (
          tip: k.tip,
          v: 1,
          minR: k.minR,
          maxR: k.maxR,
          sizeMul: k.sizeMul,
          sizeJ: k.sizeJ,
          off: k.off,
          along: k.along,
          randomAngle: k.randomAngle,
          a: k.a,
          aJ: k.aJ,
          dBase: k.dBase,
          dSlope: k.dSlope,
          sp0: k.sp0,
          sp1: k.sp1,
          count: k.count,
          scatter: k.scatter,
          speed: k.speed,
        );
  return (
    row: row,
    adv: (
      spacing: a.spacing,
      scatter: a.scatter,
      sizeJitter: a.sizeJitter,
      opacityJitter: a.opacityJitter,
      angleJitter: a.angleJitter,
      rotation: a.rotation + (tip?.rotation ?? 0),
      tipScale: tip?.scale ?? 1,
    ),
  );
}

/// The advanced overrides of `brush.advanced.stamps`; null fields keep the row.
typedef StampAdv = ({
  double? spacing,
  double? scatter,
  double? sizeJitter,
  double? opacityJitter,
  double? angleJitter,
  double rotation, // brush rotation + tip rotation
  double tipScale,
});

/// spec rule `stroke.texture.stamps` (stamps v2), with the numbers of [tool]
/// (`brush.kinds.stamps`, spec/brush-kinds.md); an unknown tool is the pencil. [curve] and [densityCurve]
/// turn a stored pressure into `q` (size) and `qd` (step); null is the clamped
/// pressure. [alphaOf] gives the alpha factor `O` of a point (brush.alpha);
/// null uses [opacityFactor]. With [live] and a [walk], only the stamps new
/// since the walk's last call are returned (append-only, so the earlier ones
/// stay valid). [nominal] collects the nominal `s` of each returned stamp.
List<PencilStampV2> pencilStampsV2({
  String tool = 'pencil',
  required String id,
  required double width,
  required bool usePressure,
  required List points,
  double density = 1,
  double opacityFactor = 1,
  bool live = false,
  PressureCurve? curve,
  PressureCurve? densityCurve,
  double Function(List p)? alphaOf,
  PencilWalk? walk,
  List<double>? nominal,
  StampKind? row,
  StampAdv? adv,
}) {
  final kd = row ?? stampKinds[tool] ?? stampKinds['pencil']!;
  final sizeJ = adv?.sizeJitter ?? kd.sizeJ;
  final aJ = adv?.opacityJitter ?? kd.aJ;
  final scatter = adv?.scatter ?? kd.scatter;
  final angleJ = adv?.angleJitter ?? (kd.randomAngle ? 1.0 : 0.0);
  final turn = adv?.rotation ?? 0.0, tipScale = adv?.tipScale ?? 1.0;
  double pressure(List p) {
    if (!usePressure || p.length < 3) return 0.5;
    final v = p[2];
    return v is! num || !v.isFinite ? 0.5 : v.toDouble();
  }

  final xs = <double>[], ys = <double>[], qs = <double>[];
  final ds = <double>[], os = <double>[], ts = <double>[];
  var allT = true;
  for (final p in points) {
    final x = (p[0] as num).toDouble(), y = (p[1] as num).toDouble();
    if (xs.isNotEmpty &&
        math.sqrt(math.pow(x - xs.last, 2) + math.pow(y - ys.last, 2)) < 0.01) {
      continue;
    }
    final pr = pressure(p as List);
    xs.add(x);
    ys.add(y);
    qs.add(curve?.q(pr) ?? pr.clamp(0.0, 1.0));
    ds.add(densityCurve?.q(pr) ?? pr.clamp(0.0, 1.0));
    os.add(alphaOf?.call(p) ?? opacityFactor);
    final t = p.length > 3 ? p[3] : null;
    if (t is num && t.isFinite) {
      ts.add(t.toDouble());
    } else {
      allT = false;
    }
  }
  if (xs.isEmpty) return const [];
  final n = xs.length;
  // Speed factor g_i per kept point; 1 when the kind ignores speed or a t is missing.
  final gs = List<double>.filled(n, 1);
  if (kd.speed > 0 && allT && n > 1) {
    final vs = <double>[0];
    for (var i = 1; i < n; i++) {
      vs.add(
        math.sqrt(
              math.pow(xs[i] - xs[i - 1], 2) + math.pow(ys[i] - ys[i - 1], 2),
            ) /
            math.max(1, ts[i] - ts[i - 1]),
      );
    }
    vs[0] = vs[1];
    for (var i = 0; i < n; i++) {
      gs[i] = 1 - kd.speed * math.min(1, vs[i] / 2);
    }
  }
  final cum = <double>[0];
  for (var i = 1; i < n; i++) {
    cum.add(
      cum.last +
          math.sqrt(
            math.pow(xs[i] - xs[i - 1], 2) + math.pow(ys[i] - ys[i - 1], 2),
          ),
    );
  }
  final total = cum.last;
  final seed = _fnv1a(id);
  final w0 = walk ?? PencilWalk();
  var seg = w0.seg, s = w0.s, k = w0.k;
  final out = <PencilStampV2>[];

  // Segment that holds [at]; a vertex belongs to the segment that starts at it.
  int segOf(int from, double at) {
    var g = math.min(math.max(from, 0), math.max(0, n - 2));
    while (g > 0 && cum[g] > at) {
      g--;
    }
    while (g < n - 2 && cum[g + 1] <= at) {
      g++;
    }
    return g;
  }

  double lerp(List<double> v, int g, double at) {
    if (n == 1) return v[0];
    final len = cum[g + 1] - cum[g];
    final t = len <= 0 ? 0.0 : ((at - cum[g]) / len).clamp(0.0, 1.0);
    return v[g] + (v[g + 1] - v[g]) * t;
  }

  while (true) {
    seg = segOf(seg, s);
    final last = !live && !(s < total - 1e-9);
    if (last) s = total;
    final q = lerp(qs, seg, s), qd = lerp(ds, seg, s);
    final f = q < 0.5
        ? kd.minR + (1 - kd.minR) * 2 * q
        : 1 + (kd.maxR - 1) * (2 * q - 1);
    final w = width * f * lerp(gs, seg, s);
    final d = (kd.dBase + kd.dSlope * qd).clamp(0.0, 1.0) * density;
    final step = math.max(
      0.3,
      adv?.spacing != null
          ? w * adv!.spacing!
          : w * (kd.sp0 - (kd.sp0 - kd.sp1) * d),
    );
    if (live && !(s < total - 1e-9 && s + 0.3 * step < total - 1e-9)) break;
    for (var m = 0; m < kd.count; m++) {
      var x = (seed ^ (k * kd.count + m)) & 0xFFFFFFFF;
      if (x == 0) x = 1;
      final x0 = x;
      double draw() {
        x ^= (x << 13) & 0xFFFFFFFF;
        x ^= x >> 17;
        x ^= (x << 5) & 0xFFFFFFFF;
        return x / 4294967296;
      }

      final u1 = draw(), u2 = draw(), u3 = draw();
      final u4 = draw(), u5 = draw(), u6 = draw();
      final sp = (s + (2 * u6 - 1) * kd.along * step).clamp(0.0, total);
      final g = segOf(seg, sp);
      double tx = 1, ty = 0;
      if (n > 1) {
        final len = cum[g + 1] - cum[g];
        tx = (xs[g + 1] - xs[g]) / len;
        ty = (ys[g + 1] - ys[g]) / len;
      }
      final off = (2 * u1 - 1) * kd.off * w;
      var cx = lerp(xs, g, sp) + off * -ty;
      var cy = lerp(ys, g, sp) + off * tx;
      if (scatter > 0) {
        // Own mixed draws: u1/u2 are shared with the offset and angle, which
        // biased the scatter direction.
        final sr = _fmix32(x0 ^ 0x85ebca6b) / 4294967296;
        final st = _fmix32(x0 ^ 0xc2b2ae35) / 4294967296;
        final r = scatter * w * math.sqrt(sr);
        cx += r * math.cos(2 * math.pi * st);
        cy += r * math.sin(2 * math.pi * st);
      }
      out.add((
        x: _round2(cx),
        y: _round2(cy),
        size: _round2(kd.sizeMul * w * (1 - sizeJ / 2 + sizeJ * u4) * tipScale),
        // An explicit angleJitter spreads both ways, from its own mixed draw
        // (spec/brush-advanced.md, Epic 53); a row default keeps its old values.
        angle: _round2(
          adv?.angleJitter != null
              ? (turn +
                        180 *
                            angleJ *
                            (2 * _fmix32(x0 ^ 0x9e3779b9) / 4294967296 - 1)) %
                    360
              : (turn + 360 * angleJ * u2) % 360,
        ),
        alpha:
            (math.min(1.0, kd.a * (1 - aJ / 2 + aJ * u5) * lerp(os, g, sp)) *
                    10000)
                .roundToDouble() /
            10000,
        variant: math.min(kd.v - 1, (u3 * kd.v).floor()),
      ));
      nominal?.add(s);
    }
    if (last) break;
    s += step;
    k++;
  }
  w0
    ..seg = seg
    ..s = s
    ..k = k;
  return out;
}

int _fnv1a(String id) {
  var h = 2166136261;
  for (final b in utf8.encode(id)) {
    h = ((h ^ b) * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

/// `density(q)` and `threshold(q)`; [q] is clamped to 0..1.
({double density, int threshold}) pencilDensity(double q) {
  final c = q.isNaN ? 0.5 : q.clamp(0.0, 1.0);
  final d = 0.35 + 0.6 * c;
  return (density: d, threshold: (d * 65536 + 1e-6).floor());
}

/// The three stamp images, loaded once. [images] is null until all are ready
/// (strokes then show the plain alpha polygon) and stays null if one cannot load.
class PencilTextures extends ChangeNotifier {
  PencilTextures({Future<Uint8List> Function(String asset)? load}) {
    _makeTips();
    BrushAssets.instance.addListener(notifyListeners);
    _ready = _load(
      load ?? (a) async => (await rootBundle.load(a)).buffer.asUint8List(),
    );
  }

  List<ui.Image>? images;
  ui.Image? _disc, _soft; // drawn, not assets (spec/brush-kinds.md "Tips")
  late final Future<void> _ready;
  var _disposed = false;

  /// Tip images of stamp tool [tool], indexed by variant; null when not ready
  /// (the stroke then shows the plain polygon).
  List<ui.Image>? imagesFor(Object? tool) {
    final tip = stampKinds[tool]?.tip;
    if (tip == 'grain' || tip == null) return images;
    final i = tip == 'soft' ? _soft : _disc;
    return i == null ? null : [i];
  }

  void _makeTips() {
    try {
      ui.Image make(ui.Paint p) {
        final rec = ui.PictureRecorder();
        ui.Canvas(rec).drawCircle(const ui.Offset(64, 64), 64, p);
        final pic = rec.endRecording();
        final img = pic.toImageSync(128, 128);
        pic.dispose();
        return img;
      }

      const white = ui.Color(0xFFFFFFFF);
      _disc = make(ui.Paint()..color = white);
      // alpha (1 - r)^2 from the centre to the rim
      _soft = make(
        ui.Paint()
          ..shader = ui.Gradient.radial(
            const ui.Offset(64, 64),
            64,
            [
              for (final a in [1, 0.5625, 0.25, 0.0625, 0])
                white.withValues(alpha: a.toDouble()),
            ],
            const [0, 0.25, 0.5, 0.75, 1],
          ),
      );
    } catch (_) {
      _disc = _soft = null; // plain polygon stays
    }
  }

  /// Completes when the images are loaded (tests, export).
  Future<void> settled() => _ready;

  Future<void> _load(Future<Uint8List> Function(String asset) read) async {
    final got = <ui.Image>[];
    try {
      for (final a in pencilStampAssets) {
        final codec = await ui.instantiateImageCodec(await read(a));
        got.add((await codec.getNextFrame()).image);
        codec.dispose();
      }
    } catch (_) {
      for (final g in got) {
        g.dispose();
      }
      return; // alpha polygon stays
    }
    if (_disposed) {
      for (final g in got) {
        g.dispose();
      }
      return;
    }
    images = got;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    BrushAssets.instance.removeListener(notifyListeners);
    for (final i in images ?? const <ui.Image>[]) {
      i.dispose();
    }
    images = null;
    _disc?.dispose();
    _soft?.dispose();
    _disc = _soft = null;
    super.dispose();
  }
}
