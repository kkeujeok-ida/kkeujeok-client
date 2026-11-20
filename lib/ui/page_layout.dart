import 'dart:math' as math;
import 'dart:ui';

import '../model/page_view_mode.dart';

const pageGap = 12.0;
const spineGap = 4.0;

/// A phone is a screen whose shorter side is under 600dp (no two-page there).
bool isPhone(Size s) => s.shortestSide < 600;

/// Page rectangles in document coordinates; page sizes are never changed.
/// [units] are the page groups (a pair or a lone page) in order; [pages] is
/// the effective pages per unit ([screen] given and a phone shows 1).
({
  List<Rect> rects,
  List<({int first, int last, Rect box})> units,
  int pages,
  double w,
  double h,
})
layoutPages(List<Size> sizes, PageViewMode mode, {Size? screen}) {
  final pages = screen != null && isPhone(screen) ? 1 : mode.pages;
  if (sizes.isEmpty) {
    return (rects: const [], units: const [], pages: pages, w: 0, h: 0);
  }
  final groups = <List<int>>[];
  bool portrait(int i) => sizes[i].width <= sizes[i].height;
  for (var i = 0; i < sizes.length; i++) {
    if (pages == 2 && portrait(i) && i + 1 < sizes.length && portrait(i + 1)) {
      groups.add([i, i + 1]);
      i++; // the partner is taken
    } else {
      groups.add([i]);
    }
  }
  Size boxOf(List<int> g) => Size(
    g.fold(0.0, (a, i) => a + sizes[i].width) + (g.length - 1) * spineGap,
    g.map((i) => sizes[i].height).reduce(math.max),
  );
  final boxes = [for (final g in groups) boxOf(g)];
  final vertical = mode.isVertical;
  final cross = boxes
      .map((b) => vertical ? b.width : b.height)
      .reduce(math.max);
  final rects = List<Rect>.filled(sizes.length, Rect.zero);
  final units = <({int first, int last, Rect box})>[];
  var at = 0.0;
  for (var k = 0; k < groups.length; k++) {
    final g = groups[k], b = boxes[k];
    final off = (cross - (vertical ? b.width : b.height)) / 2;
    final box = vertical
        ? Rect.fromLTWH(off, at, b.width, b.height)
        : Rect.fromLTWH(at, off, b.width, b.height);
    units.add((first: g.first, last: g.last, box: box));
    var x = box.left;
    for (final i in g) {
      final s = sizes[i];
      rects[i] = Rect.fromLTWH(
        x,
        box.top + (b.height - s.height) / 2,
        s.width,
        s.height,
      );
      x += s.width + spineGap;
    }
    at += (vertical ? b.height : b.width) + pageGap;
  }
  final end = at - pageGap;
  return (
    rects: rects,
    units: units,
    pages: pages,
    w: vertical ? cross : end,
    h: vertical ? end : cross,
  );
}

/// The page whose rectangle is nearest [mid] (2-D); ties go to the earlier.
int activeIndexOf(List<Rect> rects, Offset mid) {
  var best = 0;
  var bestD = double.infinity;
  for (var i = 0; i < rects.length; i++) {
    final r = rects[i];
    final dx = math.max(math.max(r.left - mid.dx, mid.dx - r.right), 0.0);
    final dy = math.max(math.max(r.top - mid.dy, mid.dy - r.bottom), 0.0);
    final d = math.sqrt(dx * dx + dy * dy);
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}

/// Index of the unit whose center is nearest to the viewport center; a tie
/// goes to the earlier one (spec pageview.snap rule 3).
int nearestUnit(
  List<({double start, double size})> units,
  double viewport,
  double offset,
) {
  final mid = offset + viewport / 2;
  var best = 0;
  for (var i = 1; i < units.length; i++) {
    final d = (units[i].start + units[i].size / 2 - mid).abs();
    final b = (units[best].start + units[best].size / 2 - mid).abs();
    if (d < b) best = i;
  }
  return best;
}

/// Final offset for [target] (spec pageview.snap rule 4): a unit that fits
/// is centered; a longer one keeps [offset] clamped when it is the current
/// unit, else shows its near edge.
double turnOffset(
  List<({double start, double size})> units,
  double viewport,
  int target,
  int current,
  double offset,
) {
  final u = units[target];
  if (u.size <= viewport) return u.start + u.size / 2 - viewport / 2;
  final last = u.start + u.size - viewport;
  if (target == current) return offset.clamp(u.start, last).toDouble();
  return target > current ? u.start : last;
}

/// Where a `turn` view settles on release (spec pageview.snap).
({int target, double offset}) pageSnap(
  List<({double start, double size})> units,
  double viewport,
  double offset,
  double velocity,
  int current,
) {
  if (units.isEmpty) return (target: 0, offset: offset);
  final c = units[current];
  final zoomedIn =
      c.size > viewport &&
      offset >= c.start &&
      offset <= c.start + c.size - viewport;
  if (zoomedIn) return (target: current, offset: offset);
  final target = velocity.abs() >= 600
      ? (current + (velocity > 0 ? 1 : -1)).clamp(0, units.length - 1)
      : nearestUnit(units, viewport, offset);
  return (
    target: target,
    offset: turnOffset(units, viewport, target, current, offset),
  );
}
