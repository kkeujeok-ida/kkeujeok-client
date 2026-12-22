import 'dart:convert' show jsonEncode;
import 'dart:math' as math;
import 'dart:typed_data' show Float64List;
import 'dart:ui' as ui show ClipOp, Gradient, Image, ImageShader;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../model/brush.dart';
import '../model/brush_advanced.dart';
import '../model/curve.dart' show opacityPressureCurve;
import '../model/invert.dart';
import '../model/layers.dart';
import '../model/link.dart';
import '../model/note.dart'
    show effectivePaper, isCustomBackground, isValidSticky;
import '../model/pressure_curve.dart';
import '../model/shape.dart' show shapeRings;
import '../model/smooth.dart';
import '../model/sticky.dart';
import '../ui/kk.dart';
import 'asset_images.dart';
import 'brush_assets.dart';
import 'pdf_pages.dart';
import '../model/pdf_rules.dart' show isPdfBackground, patternOf;
import 'page_background.dart';
import 'live_stroke.dart';
import 'pencil_texture.dart';
import 'stroke_outline.dart';
import 'text_painter.dart';

/// How the page sits in its widget: page point = (local - offset) / scale.
class PageViewport {
  const PageViewport(this.scale, this.offset);

  final double scale;
  final Offset offset;

  Offset toPage(Offset local) => (local - offset) / scale;

  static const zoomMin = 0.5;
  static const zoomMax = 8.0;

  static bool _ok(Size size, double w, double h, EdgeInsets pad) {
    final aw = size.width - pad.horizontal, ah = size.height - pad.vertical;
    return w.isFinite &&
        h.isFinite &&
        w > 0 &&
        h > 0 &&
        aw.isFinite &&
        ah.isFinite &&
        aw > 0 &&
        ah > 0;
  }

  /// The page fitted whole and centered in [size] with [pad] on every side.
  factory PageViewport.fit(Size size, double w, double h, EdgeInsets pad) {
    if (!_ok(size, w, h, pad)) {
      return PageViewport(1, Offset(pad.left, pad.top));
    }
    final aw = size.width - pad.horizontal, ah = size.height - pad.vertical;
    final scale = (aw / w < ah / h ? aw / w : ah / h).clamp(0.01, 1e6);
    return PageViewport(
      scale,
      Offset(pad.left + (aw - w * scale) / 2, pad.top + (ah - h * scale) / 2),
    );
  }

  /// The page as wide as the padded area (scale kept in the zoom range),
  /// centered across and with its top at the padded area's top.
  factory PageViewport.fitWidth(Size size, double w, double h, EdgeInsets pad) {
    if (!_ok(size, w, h, pad)) {
      return PageViewport(1, Offset(pad.left, pad.top));
    }
    final aw = size.width - pad.horizontal;
    final scale = (aw / w).clamp(zoomMin, zoomMax);
    return PageViewport(
      scale,
      Offset(pad.left + (aw - w * scale) / 2, pad.top),
    );
  }

  /// This scale with the offset moved into range. An axis where the page is
  /// no larger than the padded area is centered; on a larger one the page
  /// edge may not pass the padded area's edge. [extraBottom] is added below.
  PageViewport clamped(
    Size size,
    double w,
    double h,
    EdgeInsets pad, {
    double extraBottom = 0,
  }) {
    if (!_ok(size, w, h, pad)) return this;
    double axis(double o, double len, double lo, double hi, double extra) {
      final area = hi - lo;
      if (len <= area) return lo + (area - len) / 2;
      return o.clamp(hi - extra - len, lo);
    }

    return PageViewport(
      scale,
      Offset(
        axis(offset.dx, w * scale, pad.left, size.width - pad.right, 0),
        axis(
          offset.dy,
          h * scale,
          pad.top,
          size.height - pad.bottom,
          extraBottom,
        ),
      ),
    );
  }

  /// [newScale] (kept in the zoom range) with the page point under [focal]
  /// staying under it. Not clamped to the page: call [clamped] after.
  PageViewport zoomAbout(
    Offset focal,
    double newScale, {
    double min = zoomMin,
  }) {
    final s = newScale.clamp(min, zoomMax);
    return PageViewport(s, focal - toPage(focal) * s);
  }
}

/// True for an element [StrokePathCache] and the painter can draw.
bool drawableStroke(Object? e) =>
    e is Map<String, dynamic> &&
    e['type'] == 'stroke' &&
    e['id'] is String &&
    e['points'] is List &&
    e['width'] is num &&
    e['usePressure'] is bool;

/// True for a `fill` element the painter can draw (spec/fill.md).
bool drawableFill(Object? e) =>
    e is Map<String, dynamic> &&
    e['type'] == 'fill' &&
    e['color'] is String &&
    e['path'] is List;

/// The even-odd polygon of a fill; a malformed loop is skipped.
Path fillPath(Map<String, dynamic> f) {
  final p = Path()..fillType = PathFillType.evenOdd;
  for (final l in f['path'] as List) {
    if (l is! List || l.length < 3) continue;
    final pts = [
      for (final q in l)
        if (q is List && q.length >= 2 && q[0] is num && q[1] is num)
          Offset((q[0] as num).toDouble(), (q[1] as num).toDouble()),
    ];
    if (pts.length >= 3) p.addPolygon(pts, true);
  }
  return p;
}

/// The fill path of a stroke: pen outline, or the highlighter's rectangles.
/// The smoothing level is applied here, on screen only (export calls
/// [strokeOutline] directly).
Path strokePath(Map<String, dynamic> s) {
  // A shape is a closed ring of one width, whatever the pen (spec/shape.md).
  final rings = shapeRings(s['shape'], (s['width'] as num).toDouble());
  if (rings != null) {
    final path = Path();
    for (final r in rings) {
      path.addPolygon([for (final p in r) Offset(p[0], p[1])], true);
    }
    return path;
  }
  return polygonsPath(s['tool'], piecePolygons(s, s['points'] as List));
}

/// The polygons of [points] of stroke [s] (all its points, or a piece of a
/// live stroke). [head]/[tail]: the piece starts/ends at the stroke's own
/// start/end, which only matters for the fountain taper.
List<List<List<double>>> piecePolygons(
  Map<String, dynamic> s,
  List points, {
  bool head = true,
  bool tail = true,
  int? cutFrom,
  int? cutTo,
  StrokeGrid? grid,
}) {
  final pts = smoothPoints(points, smoothInUse);
  // [cutFrom]/[cutTo] are indices in [points]; smoothing doubles them.
  final dense = smoothInUse > 0 && points.length >= 3 ? 2 : 1;
  final from = cutFrom == null ? null : cutFrom * dense;
  final to = cutTo == null ? null : cutTo * dense;
  // The grid's joint index is in [points]; the outline counts smoothed points.
  final g = grid == null
      ? null
      : StrokeGrid(
          grid.base,
          grid.jointAt == null ? null : grid.jointAt! * dense,
        );
  final w = (s['width'] as num).toDouble();
  if (s['tool'] == 'highlighter') {
    return highlighterPolygons(
      w,
      pts.sublist(from ?? 0, to == null ? null : to + 1),
    );
  }
  final tool = s['tool'] as String?, up = s['usePressure'] as bool? ?? true;
  List<List<double>> out;
  if (s['brush'] == null) {
    out = strokeOutlineFor(
      tool,
      w,
      up,
      pts,
      null,
      null,
      head,
      tail,
      from,
      to,
      g,
    );
  } else {
    final b = brushResolve(tool, s['brush']);
    out = strokeOutlineFor(
      tool,
      w,
      up,
      pts,
      b.pressureCurve == null ? null : PressureCurve.fromCurve(b.pressureCurve),
      b.sizeTiltCurve == null
          ? null
          : (p) => tiltSizeFactor(p, PressureCurve.fromCurve(b.sizeTiltCurve)),
      head,
      tail,
      from,
      to,
      g,
    );
  }
  if (g != null) grid!.jointCum = g.jointCum;
  return [out];
}

/// True when stroke [s] is drawn with an alpha per point: a pen or fountain
/// stroke (no stamps, no shape) with an opacity pressure or tilt curve
/// (spec/brush.md "Drawing per-point alpha"). Other strokes keep one layer alpha.
bool perPointAlpha(Map<String, dynamic> s) {
  final t = s['tool'];
  if (t == 'highlighter' || t == 'tape' || t == 'marker' || isStampTool(t)) {
    return false;
  }
  if (s['brush'] == null || s['shape'] != null || brushDraw(s).grain) {
    return false;
  }
  final b = brushResolve(t, s['brush']);
  return b.opacityTiltCurve != null ||
      (!b.curvesOff.contains('opacityPressure') &&
          opacityPressureCurve(s['brush']) != null);
}

/// [fromA]..[toA]: a piece's alpha runs along [from]->[to] as a gradient (null:
/// the flat [alpha]), so a pressure change reads as a ramp, not a step.
typedef AlphaPiece = ({
  Path path,
  double alpha,
  Offset? from,
  Offset? to,
  double fromA,
  double toA,
});

AlphaPiece _flat(Path path, double alpha) =>
    (path: path, alpha: alpha, from: null, to: null, fromA: alpha, toA: alpha);

/// The pieces of a [perPointAlpha] stroke: one quad per gap between outline
/// samples, each starting half a gap early so neighbours overlap, plus the two
/// round caps. Draw them in order with [fillAlphaPieces]. Arguments as
/// [piecePolygons].
List<AlphaPiece> alphaPieces(
  Map<String, dynamic> s,
  List points, {
  bool head = true,
  bool tail = true,
  int? cutFrom,
  int? cutTo,
  StrokeGrid? grid,
}) {
  final pts = smoothPoints(points, smoothInUse);
  final dense = smoothInUse > 0 && points.length >= 3 ? 2 : 1;
  final from = cutFrom == null ? null : cutFrom * dense;
  final to = cutTo == null ? null : cutTo * dense;
  final g = grid == null
      ? null
      : StrokeGrid(
          grid.base,
          grid.jointAt == null ? null : grid.jointAt! * dense,
        );
  final w = (s['width'] as num).toDouble();
  final tool = s['tool'] as String?, up = s['usePressure'] as bool? ?? true;
  final b = brushResolve(tool, s['brush']);
  final curve = b.pressureCurve == null
      ? null
      : PressureCurve.fromCurve(b.pressureCurve);
  final sizeOf = b.sizeTiltCurve == null
      ? null
      : (List p) => tiltSizeFactor(p, PressureCurve.fromCurve(b.sizeTiltCurve));
  final oc = b.curvesOff.contains('opacityPressure')
      ? null
      : opacityPressureCurve(s['brush']);
  double? at(List p, int i) =>
      p.length > i && p[i] is num ? (p[i] as num).toDouble() : null;
  double alphaOf(List p) => brushAlpha(
    opacity: b.opacity,
    opacityPressureCurve: oc,
    opacityTiltCurve: b.opacityTiltCurve,
    pressure: at(p, 2),
    tilt: at(p, 4),
    usePressure: up,
  );
  final poly = strokeOutlineFor(
    tool,
    w,
    up,
    pts,
    curve,
    sizeOf,
    head,
    tail,
    from,
    to,
    g,
  );
  if (g != null) grid!.jointCum = g.jointCum;
  // Same samples as the outline; the size channel carries the alpha instead.
  final a = strokeSamples(up, pts, curve, alphaOf, from, to, g).m;
  if (poly.isEmpty || a.isEmpty) return [];
  Path ring(Iterable<List<double>> ps) =>
      Path()..addPolygon([for (final p in ps) Offset(p[0], p[1])], true);
  if (a.length == 1) return [_flat(ring(poly), a[0])];
  // polygon = left(N), end cap(7), right reversed(N), start cap(7)
  final n = a.length;
  List<double> l(int i) => poly[i];
  List<double> r(int i) => poly[n + 7 + (n - 1 - i)];
  List<double> back(List<double> p, List<double> q) {
    // A piece starts a pixel early so it overlaps its neighbour: no seam.
    final d = math.sqrt(math.pow(q[0] - p[0], 2) + math.pow(q[1] - p[1], 2));
    final f = d <= 1 ? 1.0 : 1 / d;
    return [p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f];
  }

  Offset centre(int i) =>
      Offset((l(i)[0] + r(i)[0]) / 2, (l(i)[1] + r(i)[1]) / 2);
  return [
    _flat(ring([r(0), ...poly.sublist(2 * n + 7), l(0)]), a.first),
    for (var i = 0; i < n - 1; i++)
      (
        path: ring([
          i == 0 ? l(0) : back(l(i), l(i - 1)),
          l(i + 1),
          r(i + 1),
          i == 0 ? r(0) : back(r(i), r(i - 1)),
        ]),
        alpha: (a[i] + a[i + 1]) / 2,
        from: centre(i),
        to: centre(i + 1),
        fromA: a[i],
        toA: a[i + 1],
      ),
    _flat(ring([l(n - 1), ...poly.sublist(n, n + 7), r(n - 1)]), a.last),
  ];
}

/// Draws [pieces] in one layer, each with `BlendMode.src` so a later piece
/// replaces an earlier one: seams and self-crossings do not get darker.
void fillAlphaPieces(
  Canvas c,
  Iterable<AlphaPiece> pieces,
  Object? color, {
  double fade = 1,
  bool invert = false,
}) {
  if (pieces.isEmpty) return;
  final base = parseColor(invert && color is String ? inkHex(color) : color);
  var box = pieces.first.path.getBounds();
  for (final p in pieces) {
    box = box.expandToInclude(p.path.getBounds());
  }
  c.saveLayer(box.inflate(1), Paint());
  for (final p in pieces) {
    p.path.fillType = PathFillType.nonZero;
    Color at(double a) =>
        base.withValues(alpha: (base.a * a * fade).clamp(0.0, 1.0));
    final from = p.from, to = p.to;
    final ramp = from != null && to != null && (to - from).distance > 1e-6;
    c.drawPath(
      p.path,
      Paint()
        ..blendMode = BlendMode.src
        ..isAntiAlias = true
        // A shader is scaled by the paint alpha, so the paint stays opaque.
        ..color = ramp ? const Color(0xFF000000) : at(p.alpha)
        ..shader = ramp
            ? ui.Gradient.linear(from, to, [at(p.fromA), at(p.toA)])
            : null,
    );
  }
  c.restore();
}

Path polygonsPath(Object? tool, List<List<List<double>>> polys) =>
    tool == 'highlighter'
    ? highlighterPath(polys)
    : outlinePath(polys.first, flat: tool == 'tape' || tool == 'marker');

/// The default layer alpha of a one-layer pen-like band: the marker's 0.8
/// (spec/brush-kinds.md); [brushDraw] alpha is relative to it.
double bandAlpha(Object? tool) => tool == 'marker' ? 0.8 : 1.0;

/// The custom tip of [s] when it is used: valid and its image is ready
/// (spec/brush-advanced.md "When the asset is not there").
BrushTip? usedTip(Map<String, dynamic> s) {
  final b = s['brush'];
  if (b is! Map) return null;
  final t = brushAdvanced(s['tool'], b).tip;
  return t != null && BrushAssets.instance.tipReady(t.asset) ? t : null;
}

/// The custom texture of [s] drawn as a grain over its polygon, when ready.
({String hash, double scale, double strength})? customGrain(
  Map<String, dynamic> s,
) {
  final b = s['brush'];
  if (b is! Map) return null;
  final a = brushAdvanced(s['tool'], b);
  final h = a.texture.asset;
  if (a.texture.kind != 'asset' ||
      h == null ||
      a.tip != null && BrushAssets.instance.tipReady(a.tip!.asset) ||
      !BrushAssets.instance.grainReady(h)) {
    return null;
  }
  return (hash: h, scale: a.texture.scale, strength: a.texture.strength);
}

/// Opens the layer that composes the stroke with its blend mode
/// (spec/brush-advanced.md `brush.advanced.blend`); true when one was opened
/// and the caller must `restore()`. [dark]: All Dark or a black paper.
bool beginBlend(Canvas c, Map<String, dynamic> s, bool dark) {
  final tool = s['tool'];
  if (tool == 'highlighter' || tool == 'tape') return false; // their own rule
  final n = brushBlend(tool, s['brush'], dark: dark);
  if (n == 'normal') return false;
  c.saveLayer(
    strokeBox(s).inflate((s['width'] as num).toDouble() * 8),
    Paint()..blendMode = BlendMode.values.byName(brushBlends[n]!.$1),
  );
  return true;
}

/// A box around the stroke's points, for the layer of a grain.
Rect strokeBox(Map<String, dynamic> s) {
  var l = double.infinity, t = double.infinity;
  var r = -double.infinity, b = -double.infinity;
  for (final p in s['points'] as List) {
    final x = (p[0] as num).toDouble(), y = (p[1] as num).toDouble();
    l = math.min(l, x);
    r = math.max(r, x);
    t = math.min(t, y);
    b = math.max(b, y);
  }
  if (l > r) return Rect.zero;
  return Rect.fromLTRB(
    l,
    t,
    r,
    b,
  ).inflate((s['width'] as num).toDouble() * 2 + 2);
}

/// Multiplies the alpha of the layer in [box] by `1 - strength * (1 - G)`, G
/// the tiled texture alpha (spec/brush-advanced.md "Grain"): one image pixel
/// is `scale` pt, tiled from the page's top-left corner.
void applyGrain(
  Canvas c,
  Rect box,
  ({String hash, double scale, double strength}) g,
) {
  final img = BrushAssets.instance.grain(g.hash);
  if (img == null) return;
  final sh = ui.ImageShader(
    img,
    TileMode.repeated,
    TileMode.repeated,
    Float64List.fromList([
      g.scale, 0, 0, 0, //
      0, g.scale, 0, 0,
      0, 0, 1, 0,
      0, 0, 0, 1,
    ]),
    filterQuality: FilterQuality.medium,
  );
  c.drawRect(
    box,
    Paint()
      ..shader = sh
      ..blendMode = BlendMode.dstIn
      ..colorFilter = ColorFilter.matrix([
        1, 0, 0, 0, 0, //
        0, 1, 0, 0, 0,
        0, 0, 1, 0, 0,
        0, 0, 0, g.strength, 255 * (1 - g.strength),
      ]),
  );
  sh.dispose();
}

/// Layer alpha of a stroke from its brush, and whether it is drawn through
/// the pencil grain (spec/brush.md).
({double alpha, bool grain}) brushDraw(Map<String, dynamic> s) {
  final tool = s['tool'];
  // The six stamp kinds ignore `texture`: the kind is the look (spec/brush-kinds.md).
  // A ready custom tip is stamps; a ready custom texture is a grain over the polygon.
  final grain = tool == 'highlighter' || tool == 'tape'
      ? false
      : isStampTool(tool) && tool != 'pencil'
      ? true
      : usedTip(s) != null
      ? true
      : customGrain(s) != null
      ? false
      : s['brush'] == null
      ? tool == 'pencil'
      : brushResolve(tool, s['brush']).texture == 'pencil';
  return (
    // grain: the stamps carry the pressure opacity (paintPencil adds it back
    // for the plain fallback)
    alpha: brushAlphaFactor(
      tool,
      s['brush'],
      s['points'] as List,
      s['usePressure'] as bool? ?? true,
      !grain,
    ),
    grain: grain,
  );
}

/// Fills [p] with [color]. A highlighter is one layer in the opaque color,
/// composited once at 0.4 with multiply, so it never darkens on itself.
/// [invert] (All Dark): a pen color is shown as `invert.ink`; a highlighter
/// keeps its color and composites source-over at 0.4 (spec/invert.md).
void fillStroke(
  Canvas c,
  Path p,
  Object? color, {
  bool highlighter = false,
  double alpha = 1,
  bool invert = false,
  bool darkPaper = false,
  Path? extra,
}) {
  p.fillType = PathFillType.nonZero;
  extra?.fillType = PathFillType.nonZero;
  final base = parseColor(
    invert && !highlighter && color is String ? inkHex(color) : color,
  );
  // [extra] (a live stroke's open piece) joins [p] in one layer when the layer
  // alpha or the multiply blend would show their overlap twice.
  final layered = highlighter || (extra != null && alpha != 1);
  final fill = Paint()
    ..color = layered || alpha == 1
        ? base
        : base.withValues(alpha: base.a * alpha)
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;
  if (!layered) {
    c.drawPath(p, fill);
    if (extra != null) c.drawPath(extra, fill);
    return;
  }
  c.saveLayer(
    (extra == null
            ? p.getBounds()
            : p.getBounds().expandToInclude(extra.getBounds()))
        .inflate(1),
    Paint()
      ..blendMode = highlighter && !invert && !darkPaper
          ? BlendMode.multiply
          : BlendMode.srcOver
      ..color = Color.fromRGBO(
        255,
        255,
        255,
        highlighter ? 0.4 * alpha : alpha,
      ),
  );
  c.drawPath(p, fill);
  if (extra != null) c.drawPath(extra, fill);
  c.restore();
}

/// Fills the plain pencil polygon [p] at the pencil density (texture `none`,
/// or the stamp image is not loaded).
void fillPencil(
  Canvas c,
  Path p,
  Object? color,
  double density, {
  double alpha = 1,
  bool invert = false,
}) {
  final base = parseColor(invert && color is String ? inkHex(color) : color);
  c.drawPath(
    p,
    Paint()..color = base.withValues(alpha: base.a * alpha * density),
  );
}

/// The stamps of a stroke ready for `drawAtlas` (one call per image variant).
/// [add] appends, so a live stroke keeps its earlier stamps.
class StampBatch {
  StampBatch(this.base, this.factor);

  final Color base;
  final double factor;
  static const _stampPx = 128.0;
  final _layers = [for (var i = 0; i < 3; i++) _Layer()];

  int get length => _layers.fold(0, (n, l) => n + l.colors.length);

  void add(List<PencilStampV2> stamps) {
    for (final t in stamps) {
      final l = _layers[t.variant.clamp(0, 2)];
      final sc = t.size / _stampPx;
      final r = t.angle * math.pi / 180;
      // RSTransform.fromComponents with the anchor at the stamp centre.
      final scos = math.cos(r) * sc, ssin = math.sin(r) * sc;
      l.transforms.add(
        RSTransform(
          scos,
          ssin,
          t.x - scos * _stampPx / 2 + ssin * _stampPx / 2,
          t.y - ssin * _stampPx / 2 - scos * _stampPx / 2,
        ),
      );
      l.rects.add(const Rect.fromLTWH(0, 0, _stampPx, _stampPx));
      l.colors.add(
        base.withValues(alpha: (base.a * t.alpha * factor).clamp(0.0, 1.0)),
      );
    }
  }

  void paint(Canvas c, List<ui.Image> images) {
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (var v = 0; v < math.min(3, images.length); v++) {
      final l = _layers[v];
      if (l.colors.isEmpty) continue;
      c.drawAtlas(
        images[v],
        l.transforms,
        l.rects,
        l.colors,
        BlendMode.modulate, // the stamp is white: colour x its alpha
        null,
        paint,
      );
    }
  }
}

class _Layer {
  final transforms = <RSTransform>[], rects = <Rect>[], colors = <Color>[];
}

/// Stamps of a stroke (spec stroke.texture.stamps) from its id, points and
/// brush. The device pressure curve applies unless the brush has its own.
/// [live] with a [walk]: only the stamps new since the walk's last call.
List<PencilStampV2> stampsOf(
  Map<String, dynamic> s, {
  bool live = false,
  PencilWalk? walk,
}) {
  final b = brushResolve(s['tool'], s['brush']);
  final up = s['usePressure'] as bool? ?? true;
  final oc = b.curvesOff.contains('opacityPressure')
      ? null
      : opacityPressureCurve(s['brush']);
  double? at(List p, int i) =>
      p.length > i && p[i] is num ? (p[i] as num).toDouble() : null;
  final plan = stampPlan(s['tool'], s['brush'], tipReady: usedTip(s) != null);
  return pencilStampsV2(
    tool: s['tool'] as String? ?? 'pencil',
    row: plan.row,
    adv: plan.adv,
    id: s['id'] as String,
    width: (s['width'] as num).toDouble(),
    usePressure: up,
    points: s['points'] as List,
    density: b.density,
    opacityFactor: b.opacity,
    live: live,
    walk: walk,
    curve: !up
        ? null
        : b.pressureCurve == null || b.curvesOff.contains('pressure')
        ? pressureCurveInUse
        : PressureCurve.fromCurve(b.pressureCurve),
    densityCurve: !up || b.densityPressureCurve == null
        ? null
        : PressureCurve.fromCurve(b.densityPressureCurve),
    // shortcut: with no opacity curve the alpha is the constant brush opacity;
    // upgrade with a per-point cache if curves make live frames slow.
    alphaOf: oc == null && b.opacityTiltCurve == null
        ? null
        : (p) => brushAlpha(
            opacity: b.opacity,
            opacityPressureCurve: oc,
            opacityTiltCurve: b.opacityTiltCurve,
            pressure: at(p, 2),
            tilt: at(p, 4),
            usePressure: up,
          ),
  );
}

/// Draws a stroke's pencil look: stamps along its path, or the plain polygon
/// when [stamp] is null (texture `none`, image not loaded). [batch] is the
/// stamp batch to reuse, built on demand.
void paintPencil(
  Canvas c,
  Map<String, dynamic> s,
  List<ui.Image>? stamp,
  Path Function() polygon, {
  required double fade,
  required bool invert,
  StampBatch? batch,
}) {
  final bd = brushDraw(s);
  if (stamp == null || !bd.grain) {
    return fillPencil(
      c,
      polygon(),
      s['color'],
      pencilAlpha(s),
      alpha:
          fade *
          (bd.grain
              ? brushAlphaFactor(
                  s['tool'],
                  s['brush'],
                  s['points'] as List,
                  s['usePressure'] as bool? ?? true,
                )
              : bd.alpha),
      invert: invert,
    );
  }
  (batch ?? buildBatch(s, fade, invert)).paint(c, stamp);
}

StampBatch buildBatch(Map<String, dynamic> s, double fade, bool invert) {
  final color = s['color'];
  final base = parseColor(invert && color is String ? inkHex(color) : color);
  // The stamps carry the whole brush alpha (opacity, pressure, tilt).
  return StampBatch(base, fade)..add(stampsOf(s));
}

/// Mean-pressure density of a pencil stroke: how dark it is overall.
double pencilAlpha(Map<String, dynamic> s) => pencilDensity(
  meanPressure(s['usePressure'] as bool? ?? true, s['points'] as List),
).density;

/// What is kept of the stroke being drawn (spec rule `stroke.liveFreeze`).
/// Pens: the points are cut into pieces of [chunk] kept points that share
/// their joint; a piece that ends inside the frozen part (all but the last
/// three points) is built once and kept. Resampling and smoothing look at the
/// whole stroke, so one outline of it would shift every frame; only the open
/// piece at the end is built again. Pencil stamps: the live list is
/// append-only, so each frame adds the new stamps only.
class LiveCache {
  static const chunk = 8;

  /// Points a piece is built beyond its own: Catmull-Rom 2, one per two
  /// averaging passes (level = passes), 1 for the sample smoothing; never under 6.
  static int get margin =>
      math.max(6, 2 + strokeSmoothingPasses + (smoothInUse + 1) ~/ 2);

  List<Object?>? _key;
  Path _frozen = Path();

  /// The polygons of the closed pieces, in order.
  final polygons = <List<List<double>>>[];
  int _start = 0, _kept = 0;

  /// Arc length of the smoothed stroke up to its point [_start] (the grid
  /// anchor of the next piece, spec/stroke-geometry.md step 4).
  double _cum = 0;
  List<num>? _first, _joint;

  PencilWalk _walk = PencilWalk();
  StampBatch? _batch;
  int _stampKept = 0;
  List<num>? _stampLast;

  /// Per-point alpha stroke ([perPointAlpha]): the closed pieces (their alpha
  /// is fixed once made) and the open piece of the last [pathOf].
  final frozenAlpha = <AlphaPiece>[];
  List<AlphaPiece> openAlpha = [];

  void _reset() {
    _frozen = Path();
    frozenAlpha.clear();
    openAlpha = [];
    polygons.clear();
    _start = _kept = _stampKept = 0;
    _cum = 0;
    _first = _joint = _stampLast = null;
    _walk = PencilWalk();
    _batch = null;
  }

  // Plain equality, but maps and lists by content (the brush is rebuilt per frame).
  static bool _sameJson(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.keys.every((k) => b.containsKey(k) && _sameJson(a[k], b[k]));
    }
    if (a is List && b is List) {
      return a.length == b.length &&
          [for (var i = 0; i < a.length; i++) _sameJson(a[i], b[i])]
              .every((e) => e);
    }
    return a == b;
  }

  static List<num> _xy(List p) => [p[0] as num, p[1] as num];

  static bool _eq(List<num>? a, List p) =>
      a != null && a[0] == p[0] && a[1] == p[1];

  void _sync(Map<String, dynamic> s, Object? extra) {
    final key = [
      s['id'],
      s['tool'],
      s['width'],
      s['usePressure'],
      s['brush'],
      s['color'],
      extra,
      smoothInUse,
      ...pressureCurveInUse.values,
    ];
    if (_key == null || !_sameJson(_key, key)) {
      _reset();
      _key = key;
    }
  }

  /// The polygons of the open piece built by the last [pathOf].
  List<List<List<double>>> openPolygons = [];

  /// Whether this cache holds the live stroke [id].
  bool owns(Object? id) => _key != null && _key![0] == id;

  /// Forgets the stroke (pen up or cancel; the next pen down starts clean).
  void clear() {
    if (_key == null) return;
    _reset();
    _key = null;
  }

  /// Length of the raw polyline from kept point [i] to the tip.
  static double _tailLength(List kept, int i) {
    var len = 0.0;
    for (var k = kept.length - 1; k > i; k--) {
      final dx = (kept[k][0] as num) - (kept[k - 1][0] as num);
      final dy = (kept[k][1] as num) - (kept[k - 1][1] as num);
      len += math.sqrt(dx * dx + dy * dy);
    }
    return len;
  }

  /// The live pen stroke [s] as its kept [frozen] part and the [open] piece.
  ({Path frozen, Path open}) pathOf(Map<String, dynamic> s) {
    _sync(s, 'path');
    final kept = keptPoints(s['points'] as List);
    if (kept.length < _kept ||
        (kept.isNotEmpty && _first != null && !_eq(_first, kept.first)) ||
        (_joint != null && !_eq(_joint, kept[_start]))) {
      _reset();
      _key = null;
      return pathOf(s);
    }
    _kept = kept.length;
    if (kept.isNotEmpty) _first ??= _xy(kept.first);
    final frozen = math.max(0, kept.length - 3);
    final pp = perPointAlpha(s);
    // Smoothing and resampling reach [margin] points beyond a piece, so a piece
    // is built from a window around it and cut back to its own points: its
    // ends then match what the whole stroke gives at pen up.
    while (true) {
      var e = _start + chunk - 1;
      // A joint inside a hairpin turn shows as a notch (the cross cut does not
      // fit a tight curve): move it past the turn. The cap keeps a scribble from
      // growing the open piece (rebuilt every frame) without end.
      while (e - _start < 4 * chunk && _sharpTurn(kept, e - 4, e + 4)) {
        e++;
      }
      if (e > frozen - 1 || e + margin > kept.length - 1) break;
      // The fountain taper reaches back from the tip: keep that part open.
      // (the closed piece reaches e + 2; a stroke under 6 widths tapers over L / 2)
      if (s['tool'] == 'fountain') {
        final w = (s['width'] as num).toDouble();
        if (_tailLength(kept, math.min(e + 2, kept.length - 1)) < 4 * w ||
            (_start == 0 && _tailLength(kept, 0) < 6 * w)) {
          break;
        }
      }
      final ws = math.max(0, _start - margin);
      // The next piece starts at point [e]: its arc length is the new anchor.
      final grid = StrokeGrid(_cum, e - ws);
      if (pp) {
        frozenAlpha.addAll(
          alphaPieces(
            s,
            kept.sublist(ws, e + margin + 1),
            head: _start == 0,
            tail: false,
            cutFrom: _start - ws,
            cutTo: e - ws,
            grid: grid,
          ),
        );
      } else {
        final polys = piecePolygons(
          s,
          kept.sublist(ws, e + margin + 1),
          head: _start == 0,
          tail: false,
          grid: grid,
          cutFrom: _start - ws,
          // Two points into the next piece: its flat end corners are rounded
          // by [outlinePath], and the next piece covers the notch.
          cutTo: e + 2 - ws,
        );
        polygons.addAll(polys);
        _frozen.addPath(polygonsPath(s['tool'], polys), Offset.zero);
      }
      _cum += grid.jointCum;
      _start = e;
      _joint = _xy(kept[_start]);
    }
    final ws = math.max(0, _start - margin);
    if (pp) {
      openAlpha = alphaPieces(
        s,
        kept.sublist(ws),
        head: _start == 0,
        cutFrom: _start - ws,
        grid: StrokeGrid(_cum),
      );
      return (frozen: _frozen, open: Path());
    }
    openPolygons = piecePolygons(
      s,
      kept.sublist(ws),
      head: _start == 0,
      cutFrom: _start - ws,
      grid: StrokeGrid(_cum),
    );
    return (frozen: _frozen, open: polygonsPath(s['tool'], openPolygons));
  }

  /// True when the path of [kept] turns by more than about 70 degrees between
  /// points [a] and [b] (the step into [a + 1] against the step out of [b - 1]).
  static bool _sharpTurn(List kept, int a, int b) {
    a = math.max(a, 0);
    b = math.min(b, kept.length - 1);
    if (b - a < 2) return false;
    double d(int i, int k) =>
        ((kept[i][k] as num) - (kept[i - 1][k] as num)).toDouble();
    final ax = d(a + 1, 0), ay = d(a + 1, 1), bx = d(b, 0), by = d(b, 1);
    final la = math.sqrt(ax * ax + ay * ay), lb = math.sqrt(bx * bx + by * by);
    return la > 1e-9 && lb > 1e-9 && (ax * bx + ay * by) / (la * lb) < 0.35;
  }

  /// The stamps of the live pencil stroke [s], with the new ones added.
  StampBatch batchOf(Map<String, dynamic> s, bool invert) {
    _sync(s, [invert, usedTip(s)?.asset]);
    final kept = keptPoints(s['points'] as List);
    if (kept.length < _stampKept ||
        (_stampKept > 0 && !_eq(_stampLast, kept[_stampKept - 1]))) {
      _reset();
      _key = null;
      return batchOf(s, invert);
    }
    final color = s['color'];
    final b = _batch ??= StampBatch(
      parseColor(invert && color is String ? inkHex(color) : color),
      1,
    );
    b.add(stampsOf(s, live: true, walk: _walk));
    _stampKept = kept.length;
    _stampLast = kept.isEmpty ? null : _xy(kept.last);
    return b;
  }
}

/// Finished-stroke outlines by stroke id, so a repaint does not rebuild them.
/// The key holds what an edit could change: count, ends, width, pressure.
class StrokePathCache {
  /// The pencil stamp image (spec/pen-kinds.md); notifies the painter when loaded.
  final textures = PencilTextures();

  /// The stroke being drawn: its frozen part is kept between frames.
  final live = LiveCache();
  final _byId = <String, (List<Object?>, Path)>{};
  final _batches = <String, (List<Object?>, StampBatch)>{};

  static List<Object?> _key(Map<String, dynamic> s) {
    final pts = s['points'] as List;
    List<num> xy(int i) =>
        i < 0 || i >= pts.length ? const [0, 0] : [pts[i][0], pts[i][1]];
    return [
      s['tool'],
      pts.length,
      (s['width'] as num),
      (s['usePressure'] as bool? ?? true) ? 1 : 0,
      ...pressureCurveInUse.values,
      jsonEncode(s['brush']),
      jsonEncode(s['shape']),
      smoothInUse,
      ...xy(0),
      ...xy(pts.length - 1),
    ];
  }

  Path pathOf(Map<String, dynamic> s) {
    final id = s['id'] as String;
    final key = _key(s);
    final hit = _byId[id];
    if (hit != null && _same(hit.$1, key)) return hit.$2;
    final path = strokePath(s);
    _byId[id] = (key, path);
    return path;
  }

  /// Pen up: the stroke just drawn keeps the shape it had live, so nothing is
  /// rebuilt (and nothing shifts) when the pen leaves. [s] is the saved
  /// stroke; only the open end is built again, with its last point.
  void adopt(Map<String, dynamic> s) {
    if (s['shape'] != null || !live.owns(s['id'])) return;
    final bd = brushDraw(s);
    if (s['tool'] == 'pencil' || bd.grain) return;
    final id = s['id'] as String;
    final lp = live.pathOf(s);
    if (perPointAlpha(s)) {
      _alpha[id] = (_key(s), [...live.frozenAlpha, ...live.openAlpha]);
    } else {
      _byId[id] = (
        _key(s),
        Path()
          ..addPath(lp.frozen, Offset.zero)
          ..addPath(lp.open, Offset.zero),
      );
    }
  }

  final _alpha = <String, (List<Object?>, List<AlphaPiece>)>{};

  /// Finished per-point alpha stroke ([perPointAlpha]) as its pieces.
  List<AlphaPiece> alphaOf(Map<String, dynamic> s) {
    final id = s['id'] as String;
    final key = _key(s);
    final hit = _alpha[id];
    if (hit != null && _same(hit.$1, key)) return hit.$2;
    final p = alphaPieces(s, s['points'] as List);
    _alpha[id] = (key, p);
    return p;
  }

  /// The stamp images of [s]: its custom tip when ready, else its kind's own.
  List<ui.Image>? stampImages(Map<String, dynamic> s) {
    final t = usedTip(s);
    if (t == null) return textures.imagesFor(s['tool']);
    final i = BrushAssets.instance.tip(t.asset, t.flip);
    return i == null ? null : [i];
  }

  /// Finished-stroke stamp batch, rebuilt only when the stroke or its look changes.
  StampBatch batchOf(Map<String, dynamic> s, double fade, bool invert) {
    final id = s['id'] as String;
    final key = [..._key(s), s['color'], fade, invert, usedTip(s)?.asset];
    final hit = _batches[id];
    if (hit != null && _same(hit.$1, key)) return hit.$2;
    final b = buildBatch(s, fade, invert);
    _batches[id] = (key, b);
    return b;
  }

  static bool _same(List<Object?> a, List<Object?> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Releases the texture images; call when the owner is done with the cache.
  void dispose() => textures.dispose();

  /// Forgets strokes that are no longer on the page.
  void keepOnly(Set<String> ids) {
    _byId.removeWhere((k, _) => !ids.contains(k));
    _batches.removeWhere((k, _) => !ids.contains(k));
    _alpha.removeWhere((k, _) => !ids.contains(k));
  }
}

Color parseColor(Object? hex) {
  final m = RegExp(r'^#([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$').firstMatch('$hex');
  if (m == null) return const Color(0xFF000000);
  final rgb = int.parse(m.group(1)!, radix: 16);
  final a = m.group(2) == null ? 0xFF : int.parse(m.group(2)!, radix: 16);
  return Color((a << 24) | rgb);
}

/// A page is drawn whole, or in two stacked layers: [base] (paper and every
/// stored element, repainted only when the page changes) and [live] (only the
/// stroke being drawn, repainted on every pointer move), so a pen move does
/// not redraw the paper and the strokes.
enum PaintPart { all, base, live }

/// The [PaintPart.live] layer of [inner] as its own painter type, so a page
/// still has exactly one [PagePainter] in the tree.
class LiveLayerPainter extends CustomPainter {
  LiveLayerPainter(this.inner, Listenable repaint)
    : super(repaint: Listenable.merge([repaint, inner.cache.textures]));

  final PagePainter inner;

  @override
  void paint(Canvas canvas, Size size) => inner.paint(canvas, size);

  @override
  bool shouldRepaint(LiveLayerPainter old) => inner.shouldRepaint(old.inner);
}

/// Paper, background, strokes (clipped to the page) and the stroke being
/// drawn. [viewport] null fits the page to the widget (thumbnails).
class PagePainter extends CustomPainter {
  PagePainter({
    required this.page,
    required this.cache,
    this.viewport,
    this.live,
    this.hidden,
    this.draft,
    this.images,
    this.pdf,
    this.pdfImage,
    this.erasePreview,
    this.selPreview,
    this.openTapes = const {},
    this.part = PaintPart.all,
    this.tapeLabels,
    this.onTapeTap,
    this.stickyDraft,
    this.strokeSticky,
    this.draftSticky,
    this.stickyMenuLabel,
    this.onStickyMenu,
    this.stickyMarks = true,
    this.linkLines = true,
    bool? invert,
    Listenable? repaint,
  }) : invert = invert ?? Kk.allDark,
       super(
         repaint: Listenable.merge([
           repaint,
           cache.textures,
           // A thumbnail's custom paper arrives later.
           if (images == null && isCustomBackground(page['background']))
             AssetImages.shared,
         ]),
       );

  /// All Dark: paper, pattern, pen, highlighter and text are drawn inverted
  /// (display only). Defaults to the current theme; a PDF page never inverts.
  final bool invert;

  final Map<String, dynamic> page;
  final StrokePathCache cache;
  final PageViewport? viewport;

  /// The in-progress stroke (same shape as a stored one); rebuilt per paint.
  final Map<String, dynamic>? Function()? live;

  /// Id of a text box that is being edited and so not drawn.
  final String? Function()? hidden;

  /// The text box being edited as it reads now: drawn here, so the box looks the same in edit and after it. The field over it draws no glyphs.
  final Map<String, dynamic>? Function()? draft;

  /// Decoded assets for image elements; null draws grey placeholders.
  final PageImages? images;

  /// Renders the PDF ground of a PDF page; null draws it as plain paper.
  final PdfPages? pdf;

  /// A ready picture of the PDF ground, drawn over the whole page (export
  /// raster); wins over [pdf].
  final ui.Image? pdfImage;

  /// While the eraser is down: the elements to draw instead of the page's, and
  /// the stroke ids drawn at [alpha] (the ones the erase would remove).
  final ({List<Object?> elements, Set<String> fade, double alpha})? Function()?
  erasePreview;

  /// While a selection is dragged: the selected elements, drawn through `m`
  /// (page coordinates) instead of at their place. Display only.
  final ({Set<String> ids, Matrix4 m})? Function()? selPreview;

  /// Ids of the answer tapes that are open (screen state, spec/pen-kinds.md):
  /// drawn as an outline only. Replace the set to change it.
  final Set<String> openTapes;

  /// Which part this painter draws (see [PaintPart]).
  final PaintPart part;

  /// Semantics labels `(closed, open)` of a tape and its toggle; null gives
  /// tapes no node (thumbnails, history).
  final ({String closed, String open})? tapeLabels;
  final void Function(String id)? onTapeTap;

  /// The sticky being moved or resized as it reads now: drawn in its place.
  final Map<String, dynamic>? Function()? stickyDraft;

  /// The sticky that [live] and [erasePreview] are in, or null for the page.
  /// With it, their elements are relative to the sticky.
  final String? Function()? strokeSticky;

  /// The sticky that [draft] is in, or null for the page.
  final String? Function()? draftSticky;

  /// Semantics of a sticky's ⋯ button; null gives it no node.
  final String? stickyMenuLabel;
  final void Function(String id)? onStickyMenu;

  /// False leaves out a sticky's ⋯ button and resize marks (exported files).
  final bool stickyMarks;

  /// False leaves out link underlines (what the fill tool and eyedropper read).
  final bool linkLines;

  Map<String, dynamic>? _bg; // page is fixed for this painter

  @override
  void paint(Canvas canvas, Size size) {
    final w = (page['width'] as num).toDouble();
    final h = (page['height'] as num).toDouble();
    if (!(w.isFinite && h.isFinite && w > 0 && h > 0)) return;
    final vp = viewport ?? PageViewport.fit(size, w, h, EdgeInsets.zero);
    // A page of a long note that is off screen draws nothing.
    if (!(Offset.zero & size).overlaps(
      Rect.fromLTWH(vp.offset.dx, vp.offset.dy, w * vp.scale, h * vp.scale),
    )) {
      return;
    }
    canvas
      ..save()
      ..translate(vp.offset.dx, vp.offset.dy)
      ..scale(vp.scale)
      ..clipRect(Rect.fromLTWH(0, 0, w, h));

    final custom = isCustomBackground(page['background']);
    final customImg = custom
        ? (images ?? AssetImages.shared)?.image(
            page['background'] as Map<String, dynamic>,
          )
        : null;
    // Null for an opaque or missing paper, which is drawn as before.
    final inverted = invertedGround(customImg);
    final transparent = inverted != null;
    var inv = invert && pageInverts(page, transparent: transparent);
    _darkPaper =
        !isPdfBackground(page['background']) &&
        (!custom || transparent) &&
        effectivePaper(page['paper']) == 'black';
    if (part == PaintPart.live) {
      _paintLiveClipped(canvas, inv);
      canvas.restore();
      return;
    }
    Color shown(Object? hex) => inv
        ? Color.fromARGB(
            255,
            invertColor('$hex')[0],
            invertColor('$hex')[1],
            invertColor('$hex')[2],
          )
        : parseColor(hex);
    // Not cached for a custom page: its paper shows once the image is known.
    final bg = custom
        ? pageBackground('plain', w, h, transparent ? page['paper'] : 'white')
        : _bg ??= pageBackground(
            patternOf(page['background']),
            w,
            h,
            page['paper'],
          );
    final raw = page['background'];
    if (raw != 'transparent') {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..color = raw is Map && raw['type'] == 'color'
              ? parseColor(raw['value'])
              : inv
              ? Color.fromARGB(255, paperRgb[0], paperRgb[1], paperRgb[2])
              : parseColor(bg['paper']),
      );
    }
    final line = Paint()
      ..color = shown(bg['lineColor'])
      ..strokeWidth = (bg['lineWidth'] as num).toDouble()
      ..style = PaintingStyle.stroke;
    for (final l in bg['lines'] as List) {
      final n = (l as List).cast<num>();
      canvas.drawLine(
        Offset(n[0].toDouble(), n[1].toDouble()),
        Offset(n[2].toDouble(), n[3].toDouble()),
        line,
      );
    }
    final dot = Paint()..color = shown(bg['dotColor']);
    final r = (bg['dotRadius'] as num).toDouble();
    for (final d in bg['dots'] as List) {
      final n = (d as List).cast<num>();
      canvas.drawCircle(Offset(n[0].toDouble(), n[1].toDouble()), r, dot);
    }
    if (customImg != null) {
      // Cover fit, centered, overflow clipped (spec/custom.md); a transparent
      // one is inverted on a dark ground.
      final iw = customImg.width.toDouble(), ih = customImg.height.toDouble();
      final k = math.max(w / iw, h / ih);
      final src = Rect.fromCenter(
        center: Offset(iw / 2, ih / 2),
        width: w / k,
        height: h / k,
      );
      canvas.drawImageRect(
        transparent && (inv || _darkPaper) ? inverted : customImg,
        src,
        Rect.fromLTWH(0, 0, w, h),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }

    final pdfPages = pdf;
    final pi = pdfImage;
    if (pi != null && isPdfBackground(page['background'])) {
      canvas.drawImageRect(
        pi,
        Rect.fromLTWH(0, 0, pi.width.toDouble(), pi.height.toDouble()),
        Rect.fromLTWH(0, 0, w, h),
        Paint()..filterQuality = FilterQuality.medium,
      );
    } else if (pdfPages != null && isPdfBackground(page['background'])) {
      final sc = vp.scale;
      Rect? vis;
      if (viewport != null) {
        final r = (Offset.zero & size).shift(-vp.offset);
        vis = Rect.fromLTRB(
          r.left / sc,
          r.top / sc,
          r.right / sc,
          r.bottom / sc,
        ).intersect(Rect.fromLTWH(0, 0, w, h));
      }
      paintPdfBackground(canvas, page, pdfPages, vis, sc);
    }

    final ids = <String>{};
    final skip = hidden?.call();
    final ep = erasePreview?.call();
    final epSticky = ep == null ? null : strokeSticky?.call();
    final els = ep == null || epSticky != null
        ? page['elements'] as List
        : ep.elements;
    // Partial erase: the pieces of a faded stroke, so its faded copy skips them.
    final pieces = <String, List<Map<String, dynamic>>>{};
    if (ep != null) {
      for (final e in ep.elements) {
        if (!drawableStroke(e)) continue;
        final id = (e as Map)['id'] as String;
        final i = id.lastIndexOf('~');
        if (i > 0 && ep.fade.contains(id.substring(0, i))) {
          pieces
              .putIfAbsent(id.substring(0, i), () => [])
              .add(e as Map<String, dynamic>);
        }
      }
    }
    void paintOne(Object? e) {
      if (drawableImage(e)) {
        paintImageElement(
          canvas,
          e as Map<String, dynamic>,
          images,
          vp.scale,
          underlay: inv,
        );
        return;
      }
      if (drawableText(e)) {
        final t = e as Map<String, dynamic>;
        if (t['id'] != skip) paintTextBox(canvas, t, invert: inv);
        return;
      }
      if (drawableFill(e)) {
        // Opaque, even-odd, no outline; its colour is ink in All Dark.
        final f = e as Map<String, dynamic>;
        final fade = ep != null && ep.fade.contains(f['id']) ? ep.alpha : 1.0;
        final c = parseColor(inv ? inkHex(f['color'] as String) : f['color']);
        canvas.drawPath(
          fillPath(f),
          Paint()
            ..style = PaintingStyle.fill
            ..isAntiAlias = true
            ..color = fade == 1 ? c : c.withValues(alpha: c.a * fade),
        );
        return;
      }
      if (!drawableStroke(e)) return;
      final s = e as Map<String, dynamic>;
      ids.add(s['id'] as String);
      final pcs = pieces[s['id']];
      if (pcs != null) {
        // shortcut: even-odd clip, so a self-overlapping piece leaks a sliver of the faded copy.
        final hole = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(const Rect.fromLTWH(-1e5, -1e5, 2e5, 2e5));
        for (final p in pcs) {
          hole.addPath(cache.pathOf(p), Offset.zero);
        }
        canvas.save();
        canvas.clipPath(hole);
      }
      final fade = ep != null && ep.fade.contains(s['id']) ? ep.alpha : 1.0;
      final bd = brushDraw(s);
      final blended = beginBlend(canvas, s, inv || _darkPaper);
      final gr = customGrain(s);
      final grBox = gr == null ? null : strokeBox(s);
      if (grBox != null) canvas.saveLayer(grBox, Paint());
      if ((s['tool'] == 'pencil' && gr == null) || bd.grain) {
        final st = bd.grain ? cache.stampImages(s) : null;
        paintPencil(
          canvas,
          s,
          st,
          () => cache.pathOf(s),
          fade: fade,
          invert: inv,
          batch: st == null ? null : cache.batchOf(s, fade, inv),
        );
      } else if (s['tool'] == 'tape' && openTapes.contains(s['id'])) {
        canvas.drawPath(
          cache.pathOf(s),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 / vp.scale
            ..color = parseColor(s['color']).withValues(alpha: 0.6 * fade),
        );
      } else if (perPointAlpha(s)) {
        fillAlphaPieces(
          canvas,
          cache.alphaOf(s),
          s['color'],
          fade: fade,
          invert: inv,
        );
      } else {
        fillStroke(
          canvas,
          cache.pathOf(s),
          s['color'],
          highlighter: s['tool'] == 'highlighter',
          alpha: fade * bd.alpha * bandAlpha(s['tool']),
          invert: inv && s['tool'] != 'tape',
          darkPaper: _darkPaper,
        );
      }
      if (grBox != null) {
        applyGrain(canvas, grBox, gr!);
        canvas.restore();
      }
      if (blended) canvas.restore();
      if (pcs != null) canvas.restore();
    }

    final sp = selPreview?.call();
    void paintEls(Iterable<Object?> list) {
      for (final e in list) {
        final moved = sp != null && e is Map && sp.ids.contains(e['id']);
        if (moved) {
          canvas
            ..save()
            ..transform(sp.m.storage);
        }
        paintOne(e);
        if (moved) canvas.restore();
      }
    }

    if (layersTrivial(page)) {
      paintEls(els);
    } else {
      // spec/layers.md `layers.composite`: each layer is drawn as one group,
      // then composed once with its opacity and blend. Hidden layers draw nothing.
      for (final g in compositeGroups(page, els)) {
        final plain = g.opacity == 1 && g.blend == 'normal';
        if (!plain) {
          canvas.saveLayer(
            Rect.fromLTWH(0, 0, w, h),
            Paint()
              ..color = Color.fromRGBO(0, 0, 0, g.opacity)
              ..blendMode = BlendMode.values.byName(brushBlends[g.blend]!.$1),
          );
        }
        paintEls(g.elements);
        if (!plain) canvas.restore();
      }
    }
    final d = draft?.call();
    final dSticky = d == null ? null : draftSticky?.call();
    if (d != null && dSticky == null && drawableText(d)) {
      paintTextBox(canvas, d, invert: inv);
    }
    // Link underlines (spec/link.md): derived, so they follow a dragged
    // selection. Never inverted.
    final underline = Paint()..color = const Color(linkColor);
    final shownStickies = _stickies();
    for (final l
        in !linkLines
            ? const <PageLinkBox>[]
            : linkLayout(
                identical(els, page['elements'])
                    ? page
                    : {...page, 'elements': els},
                move: (e, box) {
                  for (final s in shownStickies) {
                    if (s['id'] == e['id']) return stickyRect(s);
                  }
                  return sp != null && sp.ids.contains(e['id'])
                      ? MatrixUtils.transformRect(sp.m, box)
                      : box;
                },
              )) {
      final [x1, y, x2] = l.line;
      canvas.drawRect(Rect.fromLTRB(x1, y - 0.5, x2, y + 0.5), underline);
    }
    // Above every layer, in array order. A sticky is never inverted, so its
    // content is not either.
    final pageInv = inv, pageDark = _darkPaper;
    inv = false;
    _darkPaper = false;
    for (final s in shownStickies) {
      final r = stickyRect(s);
      _paintStickyBase(canvas, r, parseColor(s['color']));
      canvas
        ..save()
        ..clipRect(r)
        ..translate(r.left, r.top);
      for (final k
          in s['id'] == epSticky ? ep!.elements : s['elements'] as List) {
        if (drawableStroke(k) || drawableText(k)) paintOne(k);
      }
      if (d != null && s['id'] == dSticky && drawableText(d)) {
        paintTextBox(canvas, d, invert: false);
      }
      canvas.restore();
      _paintStickyControls(canvas, r, stickyMarks);
    }
    inv = pageInv;
    _darkPaper = pageDark;
    cache.keepOnly(ids);
    if (part != PaintPart.base) _paintLiveClipped(canvas, inv);
    canvas.restore();
  }

  /// The well-formed stickies as shown now.
  List<Map<String, dynamic>> _stickies() {
    final d = stickyDraft?.call();
    final sp = selPreview?.call();
    // A dragged selection moves a sticky's centre only, as the ops do.
    Map<String, dynamic> dragged(Map<String, dynamic> s) {
      if (sp == null || !sp.ids.contains(s['id'])) return s;
      final c = stickyRect(s).center;
      final by = MatrixUtils.transformPoint(sp.m, c) - c;
      return {...s, 'x': (s['x'] as num) + by.dx, 'y': (s['y'] as num) + by.dy};
    }

    return [
      for (final e in page['elements'] as List)
        if (isValidSticky(e))
          d != null && d['id'] == (e as Map)['id']
              ? d
              : dragged(e as Map<String, dynamic>),
    ];
  }

  // The stroke being drawn lies as the stored one will: a page stroke under
  // every sticky, a sticky's stroke inside it and under those above it.
  void _paintLiveClipped(Canvas canvas, bool inv) {
    final id = strokeSticky?.call();
    final all = _stickies();
    final at = id == null ? -1 : all.indexWhere((s) => s['id'] == id);
    if (id != null && at < 0) return cache.live.clear();
    canvas.save();
    for (final s in all.skip(at + 1)) {
      canvas.clipRect(stickyRect(s), clipOp: ui.ClipOp.difference);
    }
    final dark = _darkPaper;
    if (at >= 0) {
      final r = stickyRect(all[at]);
      canvas
        ..clipRect(r)
        ..translate(r.left, r.top);
      _darkPaper = false;
    }
    _paintLive(canvas, at < 0 && inv);
    _darkPaper = dark;
    canvas.restore();
  }

  static void _paintStickyBase(Canvas c, Rect r, Color color) {
    c
      ..drawRect(r, Paint()..color = color)
      ..drawRect(
        Rect.fromLTWH(r.left, r.top, r.width, stickyBand),
        Paint()..color = const Color(0x14000000),
      );
  }

  static void _paintStickyEdge(Canvas c, Rect r) => c.drawRect(
    r,
    Paint()
      ..color = const Color(0x33000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1,
  );

  static void _paintStickyControls(Canvas c, Rect r, bool marks) {
    if (!marks) return _paintStickyEdge(c, r);
    final more = stickyMoreCenter(r);
    final dot = Paint()..color = const Color(0x8C000000);
    for (final dx in const [-4.0, 0.0, 4.0]) {
      c.drawCircle(more.translate(dx, 0), 1.2, dot);
    }
    final mark = Paint()
      ..color = const Color(0x59000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    // Resize mark, bottom right only.
    final x = r.right - 3, y = r.bottom - 3;
    c.drawPath(
      Path()
        ..moveTo(x - 8, y)
        ..lineTo(x, y)
        ..lineTo(x, y - 8),
      mark,
    );
    _paintStickyEdge(c, r);
  }

  /// The stroke being drawn, built from [LiveCache]; clears the cache when
  /// there is none.
  // Black paper: a highlighter composites source-over, not multiply.
  bool _darkPaper = false;

  void _paintLive(Canvas canvas, bool inv) {
    final s = live?.call();
    if (s != null && drawableStroke(s)) {
      final bd = brushDraw(s);
      // A shape has no pen points to freeze: it is built each frame.
      final cached = s['shape'] == null;
      final blended = beginBlend(canvas, s, inv || _darkPaper);
      final gr = customGrain(s);
      final grBox = gr == null ? null : strokeBox(s);
      if (grBox != null) canvas.saveLayer(grBox, Paint());
      if ((s['tool'] == 'pencil' && gr == null) || bd.grain) {
        final st = bd.grain ? cache.stampImages(s) : null;
        paintPencil(
          canvas,
          s,
          st,
          () => strokePath(s),
          fade: 1,
          invert: inv,
          batch: st == null
              ? null
              : cached
              ? cache.live.batchOf(s, inv)
              : null,
        );
      } else if (cached && perPointAlpha(s)) {
        cache.live.pathOf(s);
        fillAlphaPieces(
          canvas,
          [...cache.live.frozenAlpha, ...cache.live.openAlpha],
          s['color'],
          invert: inv,
        );
      } else {
        final lp = cached ? cache.live.pathOf(s) : null;
        fillStroke(
          canvas,
          lp?.frozen ?? strokePath(s),
          s['color'],
          highlighter: s['tool'] == 'highlighter',
          alpha: bd.alpha * bandAlpha(s['tool']),
          invert: inv && s['tool'] != 'tape',
          darkPaper: _darkPaper,
          extra: lp?.open,
        );
      }
      if (grBox != null) {
        applyGrain(canvas, grBox, gr!);
        canvas.restore();
      }
      if (blended) canvas.restore();
    } else {
      cache.live.clear();
    }
  }

  // Text boxes are readable: each is a node with its text as label.
  @override
  SemanticsBuilderCallback? get semanticsBuilder => part == PaintPart.live
      ? null
      : (size) {
          final w = (page['width'] as num).toDouble();
          final h = (page['height'] as num).toDouble();
          if (!(w.isFinite && h.isFinite && w > 0 && h > 0)) return const [];
          final vp = viewport ?? PageViewport.fit(size, w, h, EdgeInsets.zero);
          CustomPainterSemantics textNode(
            Map<String, dynamic> t, [
            Offset at = Offset.zero,
          ]) {
            final r = textBounds(t).shift(at);
            return CustomPainterSemantics(
              key: ValueKey(t['id']),
              rect: Rect.fromPoints(
                vp.offset + r.topLeft * vp.scale,
                vp.offset + r.bottomRight * vp.scale,
              ),
              properties: SemanticsProperties(
                label: t['text'] as String,
                textDirection: TextDirection.ltr,
              ),
            );
          }

          return [
            for (final s in _stickies())
              for (final k in s['elements'] as List)
                if (drawableText(k) &&
                    (k as Map)['text'].toString().trim().isNotEmpty)
                  textNode(k as Map<String, dynamic>, stickyRect(s).topLeft),
            if (onStickyMenu != null)
              for (final s in _stickies())
                CustomPainterSemantics(
                  key: ValueKey(s['id']),
                  rect: Rect.fromCircle(
                    center:
                        vp.offset + stickyMoreCenter(stickyRect(s)) * vp.scale,
                    radius: stickyHitPx,
                  ),
                  properties: SemanticsProperties(
                    button: true,
                    label: stickyMenuLabel,
                    textDirection: TextDirection.ltr,
                    onTap: () => onStickyMenu!(s['id'] as String),
                  ),
                ),
            for (final e in page['elements'] as List)
              if (drawableImage(e))
                () {
                  final m = e as Map<String, dynamic>;
                  final w = (m['width'] as num).toDouble();
                  final h = (m['height'] as num).toDouble();
                  final x = (m['x'] as num).toDouble(),
                      y = (m['y'] as num).toDouble();
                  final r = _rotatedBounds(x, y, w, h, m['rotation']);
                  final src = images;
                  return CustomPainterSemantics(
                    key: ValueKey(m['id']),
                    rect: Rect.fromPoints(
                      vp.offset + r.topLeft * vp.scale,
                      vp.offset + r.bottomRight * vp.scale,
                    ),
                    properties: SemanticsProperties(
                      label: src == null
                          ? null
                          : src.pending('${m['asset']}')
                          ? '${src.imageLabel}, ${src.pendingLabel}'
                          : src.imageLabel,
                      image: true,
                      textDirection: TextDirection.ltr,
                    ),
                  );
                }()
              else if (drawableText(e) &&
                  (e as Map)['text'].toString().trim().isNotEmpty)
                textNode(e as Map<String, dynamic>)
              else if (tapeLabels != null &&
                  drawableStroke(e) &&
                  (e as Map)['tool'] == 'tape')
                () {
                  final t = e as Map<String, dynamic>;
                  final id = t['id'] as String;
                  final r = cache.pathOf(t).getBounds();
                  return CustomPainterSemantics(
                    key: ValueKey(id),
                    rect: Rect.fromPoints(
                      vp.offset + r.topLeft * vp.scale,
                      vp.offset + r.bottomRight * vp.scale,
                    ),
                    properties: SemanticsProperties(
                      button: true,
                      label: openTapes.contains(id)
                          ? tapeLabels!.open
                          : tapeLabels!.closed,
                      textDirection: TextDirection.ltr,
                      onTap: onTapeTap == null ? null : () => onTapeTap!(id),
                    ),
                  );
                }(),
          ];
        };

  static Rect _rotatedBounds(
    double x,
    double y,
    double w,
    double h,
    Object? r,
  ) {
    final a = ((r as num?) ?? 0).toDouble() * math.pi / 180;
    final c = Offset(x + w / 2, y + h / 2);
    final dx = (w / 2) * math.cos(a).abs() + (h / 2) * math.sin(a).abs();
    final dy = (w / 2) * math.sin(a).abs() + (h / 2) * math.cos(a).abs();
    return Rect.fromLTRB(c.dx - dx, c.dy - dy, c.dx + dx, c.dy + dy);
  }

  @override
  bool shouldRebuildSemantics(PagePainter oldDelegate) =>
      shouldRepaint(oldDelegate);

  // The page map and the live stroke change by identity or by repaint tick.
  @override
  bool shouldRepaint(PagePainter old) =>
      !identical(old.page, page) ||
      !identical(old.openTapes, openTapes) ||
      old.invert != invert ||
      old.viewport?.scale != viewport?.scale ||
      old.viewport?.offset != viewport?.offset ||
      old.part != part;
}

/// The canvas matrix of a selection drag, in page coordinates: scale `sx`,`sy`
/// about [anchor], then turn by [turn] radians about [pivot], then move by [d]
/// (the order the ops are made in; only one or two of them occur at a time).
Matrix4 selectionMatrix({
  Offset d = Offset.zero,
  double sx = 1,
  double sy = 1,
  Offset anchor = Offset.zero,
  double turn = 0,
  Offset pivot = Offset.zero,
}) => Matrix4.identity()
  ..translateByDouble(pivot.dx, pivot.dy, 0, 1)
  ..rotateZ(turn)
  ..translateByDouble(-pivot.dx, -pivot.dy, 0, 1)
  ..translateByDouble(anchor.dx, anchor.dy, 0, 1)
  ..scaleByDouble(sx, sy, 1, 1)
  ..translateByDouble(-anchor.dx, -anchor.dy, 0, 1)
  ..translateByDouble(d.dx, d.dy, 0, 1);
