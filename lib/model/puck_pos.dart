import 'dart:ui';

/// Drawing puck geometry (spec/toolbar-draw.md "Position"): dp units.
const puckDiameter = 56.0;
const puckRadius = puckDiameter / 2;

/// Clamp margin of the puck centre: the open puck radius (32), so the open
/// menu ring never leaves the viewport.
const puckMargin = 32.0;

double _round4(num v) => (v * 10000).round() / 10000;

/// The stored puck centre as fractions of the viewport (device local).
class PuckPos {
  const PuckPos(this.fx, this.fy);

  final double fx, fy;

  /// Null for anything that is not `{fx, fy}` within 0..1.
  static PuckPos? parse(Object? raw) {
    if (raw is! Map) return null;
    final x = raw['fx'], y = raw['fy'];
    if (x is! num || y is! num) return null;
    if (!(x >= 0 && x <= 1 && y >= 0 && y <= 1)) return null;
    return PuckPos(_round4(x), _round4(y));
  }

  /// The fractions of [centre] in [vp], at 4 decimals.
  factory PuckPos.of(Offset centre, Size vp) => PuckPos(
    _round4((centre.dx / vp.width).clamp(0, 1)),
    _round4((centre.dy / vp.height).clamp(0, 1)),
  );

  Map<String, Object> toJson() => {'fx': fx, 'fy': fy};

  @override
  bool operator ==(Object other) =>
      other is PuckPos && other.fx == fx && other.fy == fy;

  @override
  int get hashCode => Object.hash(fx, fy);
}

/// Keeps the centre inside the viewport minus [puckMargin]; the middle when
/// the viewport is too small on an axis.
Offset puckClamp(Offset c, Size vp) {
  double one(double v, double len) => len < 2 * puckMargin
      ? len / 2
      : v.clamp(puckMargin, len - puckMargin).toDouble();
  return Offset(one(c.dx, vp.width), one(c.dy, vp.height));
}

/// The centre to show: the stored fractions of [vp], else the default (right
/// edge, lower part; mirrored when left-handed), clamped.
Offset puckCenter(PuckPos? pos, Size vp, {required bool leftHanded}) =>
    puckClamp(
      pos == null
          ? Offset(leftHanded ? 48 : vp.width - 48, vp.height - 160)
          : Offset(pos.fx * vp.width, pos.fy * vp.height),
      vp,
    );
