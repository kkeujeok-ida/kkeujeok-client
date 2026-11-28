// Spec rules `brush.advanced.params`, `.stabilize` and `.asset`
// (spec/brush-advanced.md): the advanced brush fields read from `brush`, the
// stabilizer, and the checks of a tip/texture image. Pure.
import 'number.dart';

final _hash = RegExp(r'^[0-9a-f]{64}$');
final _assetTexture = RegExp(r'^asset:([0-9a-f]{64})$');
const _flips = ['none', 'h', 'v', 'hv'];

/// Tools that ignore every advanced shape field (the polygon and band kinds).
const _noAdvanced = {'highlighter', 'tape', 'marker'};

/// The six stamp kinds of spec/brush-kinds.md (they ignore `texture`).
const _stampKindTools = {
  'airbrush',
  'paintbrush',
  'watercolor',
  'crayon',
  'charcoal',
  'spray',
};

typedef BrushTip = ({String asset, double scale, double rotation, String flip});

typedef BrushTexture = ({
  String kind, // none | pencil | asset
  String? asset,
  double scale,
  double strength,
});

typedef BrushAdvanced = ({
  BrushTip? tip,
  BrushTexture texture,
  double? spacing,
  double? scatter,
  double? sizeJitter,
  double? opacityJitter,
  double? angleJitter,
  double rotation,
  int stabilizer,
});

/// `brush.advanced.params`.
BrushAdvanced brushAdvanced(Object? tool, Object? brush) {
  final b = brush is Map ? brush : const {};
  final ignored = _noAdvanced.contains(tool);
  double? num_(String k, double lo, double hi) {
    final v = b[k];
    return !ignored && v is num && v.isFinite && v >= lo && v <= hi
        ? v.toDouble()
        : null;
  }

  BrushTip? tip;
  final t = b['tip'];
  if (!ignored &&
      t is Map &&
      t['asset'] is String &&
      _hash.hasMatch(t['asset'] as String)) {
    final sc = t['scale'], ro = t['rotation'];
    tip = (
      asset: t['asset'] as String,
      scale: sc is num && sc >= 0.25 && sc <= 4 ? sc.toDouble() : 1,
      rotation: ro is num && ro >= 0 && ro <= 360 ? ro.toDouble() : 0,
      flip: _flips.contains(t['flip']) ? t['flip'] as String : 'none',
    );
  }
  final grainTool = !ignored && !_stampKindTools.contains(tool);
  var kind = tool == 'pencil' ? 'pencil' : 'none';
  String? asset;
  if (!grainTool) {
    kind = 'none';
  } else if (b['texture'] is String) {
    final tx = b['texture'] as String;
    final m = _assetTexture.firstMatch(tx);
    if (tx == 'none' || tx == 'pencil') {
      kind = tx;
    } else if (m != null) {
      kind = 'asset';
      asset = m.group(1);
    }
  }
  final ts = b['textureScale'], st = b['textureStrength'];
  final stab = b['stabilizer'];
  return (
    tip: tip,
    texture: (
      kind: kind,
      asset: asset,
      scale: grainTool && ts is num && ts >= 0.25 && ts <= 4
          ? ts.toDouble()
          : 1,
      strength: grainTool && st is num && st >= 0 && st <= 1
          ? st.toDouble()
          : 1,
    ),
    spacing: num_('spacing', 0.01, 2),
    scatter: num_('scatter', 0, 4),
    sizeJitter: num_('sizeJitter', 0, 1),
    opacityJitter: num_('opacityJitter', 0, 1),
    angleJitter: num_('angleJitter', 0, 1),
    rotation: num_('rotation', 0, 360) ?? 0,
    stabilizer: stab is int && stab >= 0 && stab <= 100 ? stab : 0,
  );
}

/// `brush.advanced.stabilize`: the pointer path smoothed with an exponential
/// filter. [live] false replaces the last point by the raw one.
List<List<num>> stabilizePoints(
  Object? stabilizer,
  List<List<num>> points, {
  bool live = true,
}) {
  final s = stabilizer is int && stabilizer >= 0 && stabilizer <= 100
      ? stabilizer
      : 0;
  if (s == 0 || points.length < 2) return points;
  final a = 1 - 0.8 * s / 100;
  var sx = points[0][0].toDouble(), sy = points[0][1].toDouble();
  final out = <List<num>>[
    for (var i = 0; i < points.length; i++)
      () {
        final p = points[i];
        if (i > 0) {
          sx += a * (p[0] - sx);
          sy += a * (p[1] - sy);
        }
        return <num>[round2(sx), round2(sy), ...p.skip(2)];
      }(),
  ];
  if (!live) out[out.length - 1] = points.last;
  return out;
}

const brushAssetMaxBytes = 2097152;
const brushAssetMaxSide = 1024;

/// `brush.advanced.asset` `fn: accept`: `{ext}` or `{error}`.
Map<String, String> brushAssetAccept(
  String head,
  int size,
  int width,
  int height,
) {
  final png = head.startsWith('89504e470d0a1a0a');
  final webp =
      head.length >= 24 &&
      head.substring(0, 8) == '52494646' &&
      head.substring(16, 24) == '57454250';
  if (!png && !webp) return {'error': 'unsupported'};
  if (size > brushAssetMaxBytes) return {'error': 'tooLarge'};
  if (!(width >= 1 && height >= 1)) return {'error': 'unreadable'};
  if (width > brushAssetMaxSide || height > brushAssetMaxSide) {
    return {'error': 'tooManyPixels'};
  }
  return {'ext': png ? 'png' : 'webp'};
}

/// `brush.advanced.asset` `fn: alpha` on straight RGBA bytes: the mask (one
/// value per pixel) and its mode, or null when it is blank.
({String mode, List<int> alpha})? brushAssetAlpha(List<int> rgba) {
  final n = rgba.length ~/ 4;
  var hasAlpha = false;
  for (var i = 0; i < n; i++) {
    if (rgba[i * 4 + 3] < 255) {
      hasAlpha = true;
      break;
    }
  }
  final a = List<int>.filled(n, 0);
  var any = false;
  for (var i = 0; i < n; i++) {
    final v = hasAlpha
        ? rgba[i * 4 + 3]
        : 255 -
              (2126 * rgba[i * 4] +
                      7152 * rgba[i * 4 + 1] +
                      722 * rgba[i * 4 + 2] +
                      5000) ~/
                  10000;
    a[i] = v;
    if (v > 0) any = true;
  }
  return any ? (mode: hasAlpha ? 'alpha' : 'luminance', alpha: a) : null;
}

/// The assets one `brush` names: tip first, then texture (valid hashes only).
List<String> brushAssetRefs(Object? brush) {
  if (brush is! Map) return const [];
  final out = <String>[];
  final t = brush['tip'];
  if (t is Map &&
      t['asset'] is String &&
      _hash.hasMatch(t['asset'] as String)) {
    out.add(t['asset'] as String);
  }
  final tx = brush['texture'];
  final m = tx is String ? _assetTexture.firstMatch(tx) : null;
  if (m != null) out.add(m.group(1)!);
  return out;
}

/// `fn: referenced`: the brush assets of every stroke of [pages], sorted.
List<String> brushReferencedAssets(Iterable<Map> pages) {
  final out = <String>{};
  for (final p in pages) {
    final els = p['elements'];
    if (els is! List) continue;
    // Strokes inside a sticky note refer to assets too.
    final all = [
      for (final e in els)
        if (e is Map && e['type'] == 'sticky' && e['elements'] is List)
          ...e['elements'] as List
        else
          e,
    ];
    for (final e in all) {
      if (e is Map && e['type'] == 'stroke')
        out.addAll(brushAssetRefs(e['brush']));
    }
  }
  return out.toList()..sort();
}

/// `brush.advanced.blend`: name -> (Flutter BlendMode name, canvas operation).
const brushBlends = {
  'normal': ('srcOver', 'source-over'),
  'multiply': ('multiply', 'multiply'),
  'screen': ('screen', 'screen'),
  'overlay': ('overlay', 'overlay'),
  'darken': ('darken', 'darken'),
  'lighten': ('lighten', 'lighten'),
};

// The look kept on a dark ground (spec: multiply <-> screen, darken <-> lighten).
const _darkMirror = {
  'multiply': 'screen',
  'screen': 'multiply',
  'darken': 'lighten',
  'lighten': 'darken',
};

/// `brush.advanced.blend`: the effective blend name of a stroke. An unknown
/// value is `normal` (and stays in the file); [dark] mirrors it.
String brushBlend(Object? tool, Object? brush, {bool dark = false}) {
  if (tool == 'highlighter') return dark ? 'normal' : 'multiply';
  if (tool == 'tape') return 'normal';
  final v = brush is Map ? brush['blend'] : null;
  final n = v is String && brushBlends.containsKey(v) ? v : 'normal';
  return dark ? _darkMirror[n] ?? n : n;
}
