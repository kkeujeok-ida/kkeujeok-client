import 'pen_palette.dart';

/// The stroke tools this client knows (spec `pen.md`, `brush-kinds.md`). A
/// stroke of another `tool` (a newer app's) is kept and drawn as a pen.
const penTools = {
  'pen',
  'highlighter',
  'fountain',
  'pencil',
  'tape',
  'marker',
  'airbrush',
  'paintbrush',
  'watercolor',
  'crayon',
  'charcoal',
  'spray',
};

/// Width range (pt) per tool, spec `pen.palette` / `pen.kinds`.
(double, double) penWidthRange(String tool) => switch (tool) {
  'highlighter' => (4, 30),
  'tape' => (8, 30),
  'fountain' => (0.5, 8),
  'pencil' => (0.5, 6),
  'airbrush' => (4, 60),
  'marker' => (2, 40),
  'paintbrush' => (1, 40),
  'watercolor' => (4, 60),
  'crayon' => (2, 30),
  'charcoal' => (2, 40),
  'spray' => (6, 80),
  _ => (0.5, 10),
};

/// The kind's own starting pen: default width and `usePressure` (spec
/// `pen.kinds`); the color is black, or yellow for the highlighter family.
Pen defaultPenOf(String tool) => switch (tool) {
  'highlighter' => defaultPenSlots[2],
  'tape' => const Pen(
    tool: 'tape',
    color: '#ffe066',
    width: 20,
    usePressure: false,
  ),
  'fountain' ||
  'pencil' => Pen(tool: tool, color: '#000000', width: 1.5, usePressure: true),
  'airbrush' => _kindPen(tool, 20, true),
  'marker' => _kindPen(tool, 10, false),
  'paintbrush' => _kindPen(tool, 6, true),
  'watercolor' => _kindPen(tool, 16, true),
  'crayon' => _kindPen(tool, 8, true),
  'charcoal' => _kindPen(tool, 10, true),
  'spray' => _kindPen(tool, 24, false),
  _ => defaultPen,
};

Pen _kindPen(String tool, double width, bool up) =>
    Pen(tool: tool, color: '#000000', width: width, usePressure: up);

/// Toolbar slot icon facts (spec `pen-icon.md`, rule `pen.icon`).
({String silhouette, String bodyColor, bool grain}) penIcon(
  String tool,
  String color,
  double width, [
  String? texture,
]) {
  final known = penTools.contains(tool);
  final t = known ? tool : 'pen';
  final resolved = texture == 'none' || texture == 'pencil'
      ? texture
      : (t == 'pencil' ? 'pencil' : 'none');
  return (
    silhouette: t,
    bodyColor: color,
    grain:
        resolved == 'pencil' &&
        (t == 'pen' || t == 'fountain' || t == 'pencil'),
  );
}

/// A pen as the toolbar holds it (spec `pen.md` slots).
class Pen {
  const Pen({
    this.tool = 'pen',
    required this.color,
    required this.width,
    required this.usePressure,
    this.brush,
    this.lineMode = false,
    this.market,
  });

  final String tool; // one of [penTools]
  final String color; // `#rrggbb`, written to strokes as is
  final double width; // pt
  final bool usePressure;

  /// Optional brush settings (spec/brush.md), only what differs from the
  /// tool default; copied into each new stroke.
  final Map<String, Object?>? brush;

  /// Line drawing (spec/shape.md): the pen draws only straight lines. A
  /// device slot property, not in the note; it stays when the kind changes.
  final bool lineMode;

  /// The `productId` of the received brush picked into this slot. A device slot
  /// property, never written to strokes.
  final String? market;

  bool get isHighlighter => tool == 'highlighter';

  /// Key of the ko/en color name in the UI.
  String get colorNameKey => colorNameKeyFor(color);

  Pen _with({
    String? tool,
    String? color,
    double? width,
    bool? usePressure,
    Map<String, Object?>? brush,
    bool? lineMode,
    String? market,
    bool dropBrush = false,
    bool dropMarket = false,
  }) => Pen(
    tool: tool ?? this.tool,
    color: color ?? this.color,
    width: width ?? this.width,
    usePressure: usePressure ?? this.usePressure,
    brush: dropBrush ? null : (brush ?? this.brush),
    lineMode: lineMode ?? this.lineMode,
    market: dropMarket ? null : (market ?? this.market),
  );

  Pen withUsePressure(bool v) => _with(usePressure: v);

  Pen withLineMode(bool v) => _with(lineMode: v);

  Pen withBrush(Map<String, Object?>? b) =>
      _with(brush: b, dropBrush: b == null);

  Pen withColor(String hex) => _with(color: hex);

  Pen withMarket(String id) => _with(market: id);

  /// Kept in the tool's range, in steps of 0.1.
  Pen withWidth(double v) {
    if (!penTools.contains(tool)) return this; // unknown tool: width stays
    final (lo, hi) = penWidthRange(tool);
    return _with(width: ((v.clamp(lo, hi) * 10).round() / 10).clamp(lo, hi));
  }

  /// spec `pen.switchKind`: the kind's default width and `usePressure`; the
  /// color stays within a palette family, else when it is in the kind's
  /// default palette, else the palette's first. The same kind resets only the width.
  Pen withTool(String t) {
    final d = defaultPenOf(t);
    // Leaving a received brush drops its settings, also for its own tool.
    if (t == tool && market == null) return _with(width: d.width);
    final c = color.toLowerCase();
    final keep =
        paletteFamily(t) == paletteFamily(tool) ||
        paletteFor(t).any((p) => p.hex == c);
    return _with(
      tool: t,
      color: keep ? color : d.color,
      width: d.width,
      usePressure: d.usePressure,
      dropBrush: true,
      dropMarket: true,
    );
  }

  Map<String, Object> toJson() => {
    'tool': tool,
    'color': color,
    'width': width,
    'usePressure': usePressure,
    if (brush != null) 'brush': brush!,
    if (lineMode) 'lineMode': true,
    if (market != null) 'market': market!,
  };
}

/// Name key of a palette color (`black`, `darkGray`, ...), else `custom`.
String colorNameKeyFor(String hex) {
  final h = hex.toLowerCase();
  for (final c in [...penPalette, ...highlighterPalette, ...stickyPalette]) {
    if (c.hex == h) return c.nameKey;
  }
  return 'custom';
}

/// The shape tool's own pen (spec/shape.md "Shape tool bar"): black, 2.0, no
/// pressure (a shape is one thickness).
const defaultShapePen = Pen(color: '#000000', width: 2.0, usePressure: false);

const defaultPen = Pen(color: '#000000', width: 2.0, usePressure: true);

/// The slots a device starts with: black pen, blue pen, yellow highlighter.
const defaultPenSlots = <Pen>[
  defaultPen,
  Pen(color: '#1971c2', width: 2.0, usePressure: true),
  Pen(tool: 'highlighter', color: '#ffe066', width: 14.0, usePressure: false),
];
