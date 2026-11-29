// The tool icon files (spec `tool-icon-svg.md`) loaded from the app assets, and the painter that
// draws a parsed icon. Only parsed numbers are drawn; the file text is never used otherwise.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/tool_icon.dart';

const toolIconDir = 'lib/design_tokens/tool-icons/';

class ToolIcons {
  ToolIcons._();

  static final _icons = <String, ToolIcon>{};

  /// Bumped when icons are loaded, so painters repaint.
  static final version = ValueNotifier<int>(0);
  static Future<void>? _loading;

  /// The icon files the person assigned, by tool id (spec/usericon.md).
  static var _assigned = <String, ToolIcon>{};

  static void assign(Map<String, ToolIcon> icons) {
    if (icons.isEmpty && _assigned.isEmpty) return;
    _assigned = icons;
    version.value++;
  }

  /// What a tool draws: its assigned icon, else [of].
  static ToolIcon? shown(String id) => _assigned[id] ?? of(id);

  /// Reads every `*.svg` of the icon folder; a file that fails the checks is left out.
  static Future<void> load([AssetBundle? bundle]) =>
      _loading ??= _load(bundle ?? rootBundle);

  static Future<void> _load(AssetBundle b) async {
    final manifest = await AssetManifest.loadFromAssetBundle(b);
    for (final key in manifest.listAssets()) {
      if (!key.startsWith(toolIconDir) || !key.endsWith('.svg')) continue;
      final id = key.substring(toolIconDir.length, key.length - 4);
      final icon = parseToolIcon(await b.loadString(key));
      if (icon != null) _icons[id] = icon;
    }
    version.value++;
  }

  /// The icon with this id; an unknown id gives `pen`; `null` before the files are loaded.
  static ToolIcon? of(String id) => _icons[id] ?? _icons['pen'];

  static bool has(String id) => _icons.containsKey(id);
}

const _arity = {
  'M': 2,
  'L': 2,
  'H': 1,
  'V': 1,
  'C': 6,
  'S': 4,
  'Q': 4,
  'T': 2,
  'Z': 0,
};

/// Absolute and relative `M L H V C S Q T Z`, already checked by `toolicon.validate`.
Path svgPathData(String d, double scale) {
  final path = Path();
  var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0;
  double? cx, cy; // last control point, for S and T
  var prev = '';
  var cmd = '';
  final nums = <double>[];

  void run() {
    if (cmd.isEmpty) return;
    final up = cmd.toUpperCase();
    final rel = cmd != up;
    final a = _arity[up]!;
    if (a == 0) {
      path.close();
      x = sx;
      y = sy;
      cx = cy = null;
      prev = 'Z';
      return;
    }
    var first = true;
    for (var i = 0; i + a <= nums.length; i += a) {
      final n = [for (var j = 0; j < a; j++) nums[i + j] * scale];
      final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
      switch (up) {
        case 'M':
          x = ox + n[0];
          y = oy + n[1];
          if (first) {
            path.moveTo(x, y);
            sx = x;
            sy = y;
          } else {
            path.lineTo(x, y);
          }
          cx = cy = null;
        case 'L':
          x = ox + n[0];
          y = oy + n[1];
          path.lineTo(x, y);
          cx = cy = null;
        case 'H':
          x = ox + n[0];
          path.lineTo(x, y);
          cx = cy = null;
        case 'V':
          y = oy + n[0];
          path.lineTo(x, y);
          cx = cy = null;
        case 'C':
          path.cubicTo(
            ox + n[0],
            oy + n[1],
            ox + n[2],
            oy + n[3],
            ox + n[4],
            oy + n[5],
          );
          cx = ox + n[2];
          cy = oy + n[3];
          x = ox + n[4];
          y = oy + n[5];
        case 'S':
          final smooth = (prev == 'C' || prev == 'S') && cx != null;
          final c1x = smooth ? 2 * x - cx! : x;
          final c1y = smooth ? 2 * y - cy! : y;
          path.cubicTo(c1x, c1y, ox + n[0], oy + n[1], ox + n[2], oy + n[3]);
          cx = ox + n[0];
          cy = oy + n[1];
          x = ox + n[2];
          y = oy + n[3];
        case 'Q':
          path.quadraticBezierTo(ox + n[0], oy + n[1], ox + n[2], oy + n[3]);
          cx = ox + n[0];
          cy = oy + n[1];
          x = ox + n[2];
          y = oy + n[3];
        case 'T':
          final smooth = (prev == 'Q' || prev == 'T') && cx != null;
          final qx = smooth ? 2 * x - cx! : x;
          final qy = smooth ? 2 * y - cy! : y;
          path.quadraticBezierTo(qx, qy, ox + n[0], oy + n[1]);
          cx = qx;
          cy = qy;
          x = ox + n[0];
          y = oy + n[1];
      }
      first = false;
      prev = up;
    }
  }

  final tokens = RegExp(r'([A-Za-z])|(-?(?:\d+(?:\.\d*)?|\.\d+))')
      .allMatches(d);
  for (final m in tokens) {
    if (m[1] != null) {
      run();
      cmd = m[1]!;
      nums.clear();
      if (cmd.toUpperCase() == 'Z') {
        run();
        cmd = '';
      }
    } else {
      nums.add(double.parse(m[2]!));
    }
  }
  run();
  return path;
}

/// Draws icon [id] scaled to fit the box, from its viewBox. `body`: the slot color of the `body`
/// shape; `face`: the fill of `face` shapes; `grain`: the
/// texture dots. Repaints when the icon files finish loading.
class ToolIconPainter extends CustomPainter {
  ToolIconPainter(
    this.id,
    this.ink, {
    this.body,
    this.face,
    this.grain = false,
    this.custom,
  }) : super(repaint: ToolIcons.version);

  final String id;
  final Color ink;
  final Color? body, face;
  final bool grain;

  /// A checked icon that is not a file of the app (a received brush).
  final ToolIcon? custom;

  @override
  void paint(Canvas canvas, Size s) {
    // A brush's own icon wins over the assignment.
    final icon = custom ?? ToolIcons.shown(id);
    if (icon == null) return;
    final k = s.width / icon.width;
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75 * k
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = ink;
    for (final sh in icon.shapes) {
      switch (sh.role) {
        case ToolIconRole.grain:
          if (grain && sh is ToolIconCircle) {
            canvas.drawCircle(Offset(sh.cx * k, sh.cy * k), sh.r * k, fill);
          }
        case ToolIconRole.ink:
          _draw(canvas, sh, k, fill, null);
        case ToolIconRole.body:
          if (body != null) _draw(canvas, sh, k, null, body); // fill only
        case ToolIconRole.face:
          _draw(canvas, sh, k, stroke, face);
        case ToolIconRole.outline:
          _draw(canvas, sh, k, stroke, null);
      }
    }
  }

  void _draw(
    Canvas c,
    ToolIconShape sh,
    double k,
    Paint? line,
    Color? fillColor,
  ) {
    final f = fillColor == null ? null : (Paint()..color = fillColor);
    switch (sh) {
      case ToolIconPath():
        final p = svgPathData(sh.d, k);
        if (f != null) c.drawPath(p, f);
        if (line != null) c.drawPath(p, line);
      case ToolIconRect():
        final r = Rect.fromLTWH(
          sh.x * k,
          sh.y * k,
          sh.width * k,
          sh.height * k,
        );
        if (f != null) c.drawRect(r, f);
        if (line != null) c.drawRect(r, line);
      case ToolIconCircle():
        final o = Offset(sh.cx * k, sh.cy * k);
        if (f != null) c.drawCircle(o, sh.r * k, f);
        if (line != null) c.drawCircle(o, sh.r * k, line);
    }
  }

  @override
  bool shouldRepaint(ToolIconPainter old) =>
      old.id != id ||
      old.ink != ink ||
      old.body != body ||
      old.face != face ||
      old.grain != grain ||
      old.custom != custom;
}
