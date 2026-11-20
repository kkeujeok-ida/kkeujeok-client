import '../model/note.dart' show effectivePaper;
import '../model/number.dart';

// spec/page-background.md: paper, line and dot color per paper color.
const _palette = {
  'white': ('#ffffff', '#c5ced8', '#a0aab5'),
  'cream': ('#fbf5df', '#d9d2b8', '#b3ab8e'),
  'black': ('#16171a', '#3a3d44', '#555963'),
};

/// spec rules `page.background` / `page.paper`: colors, lines and dots of a
/// page background. An unknown [background] draws as plain, an unknown
/// [paper] as white.
Map<String, dynamic> pageBackground(
  String background,
  num w,
  num h, [
  Object? paper,
]) {
  final width = round2(w.toDouble()), height = round2(h.toDouble());
  final lines = <List<num>>[], dots = <List<num>>[];
  // Centered positions along [len]: the leftover splits evenly to both edges
  // (spec page.background `ticks`), so the pattern mirrors about the middle.
  List<num> ticks(double len, int step) {
    final n = (len / step).floor(), m = (len - n * step) / 2;
    return [
      for (var k = 0; k <= n; k++)
        if (m + step * k > 0 && m + step * k < len) round2(m + step * k),
    ];
  }

  void grid(int step) {
    for (final x in ticks(width, step)) {
      lines.add([x, 0, x, height]);
    }
    for (final y in ticks(height, step)) {
      lines.add([0, y, width, y]);
    }
  }

  void dotted(int step) {
    for (final y in ticks(height, step)) {
      for (final x in ticks(width, step)) {
        dots.add([x, y]);
      }
    }
  }

  void lined(int step) {
    for (var y = 56; y <= h - step; y += step) {
      lines.add([0, y, width, y]);
    }
  }

  switch (background) {
    case 'lined':
      lined(28);
    case 'lined-wide':
      lined(36);
    case 'grid':
      grid(28);
    case 'grid-s':
      grid(14);
    case 'cornell':
      final s = round2(h - 140);
      if (h > 56) lines.add([0, 56, width, 56]);
      if (s > 56 && w > 140) lines.add([140, 56, 140, s]);
      if (s > 56) lines.add([0, s, width, s]);
    case 'dot':
      dotted(28);
    case 'dot-s':
      dotted(14);
  }
  final c = _palette[effectivePaper(paper)]!;
  return {
    'paper': c.$1,
    'lineColor': c.$2,
    'lineWidth': 0.5,
    'lines': lines,
    'dotColor': c.$3,
    'dotRadius': 0.75,
    'dots': dots,
  };
}
