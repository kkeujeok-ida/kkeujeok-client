import 'dart:math';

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
  // Dots keep more than [margin] free at both edges (`dotTicks`).
  List<num> ticks(double len, int step, [int margin = 0]) {
    final n = margin > 0
            ? max(0, ((len - 2 * margin) / step).ceil() - 1)
            : (len / step).floor(),
        m = (len - n * step) / 2;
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
    for (final y in ticks(height, step, 14)) {
      for (final x in ticks(width, step, 14)) {
        dots.add([x, y]);
      }
    }
  }

  void lined(int step, num bottom) {
    for (var y = 56; y <= bottom - step; y += step) {
      lines.add([0, y, width, y]);
    }
  }

  switch (background) {
    case 'lined':
      lined(28, h);
    case 'lined-wide':
      lined(36, h);
    case 'grid':
      grid(28);
    case 'grid-s':
      grid(14);
    case 'cornell' || 'cornell-lined':
      final s = round2(h - 84);
      if (h > 28) lines.add([0, 28, width, 28]);
      if (s > 28 && w > 140) lines.add([140, 28, 140, s]);
      if (s > 28) lines.add([0, s, width, s]);
      if (background == 'cornell-lined') lined(28, s);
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
