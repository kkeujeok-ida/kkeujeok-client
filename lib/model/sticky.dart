// Sticky note geometry and gestures (spec/sticky.md "Drawing" and "Editing").
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'eraser.dart' show Pt, eraseTargets;
import 'note.dart' show isValidSticky, stickyMinSize;

const stickySize = 160.0;
const stickyBand = 6.0;

/// The band is dragged this far down from the top, in screen px (never less
/// than the drawn band).
const stickyBandHitPx = 12.0;
const stickyDefaultColor = '#fff3a6';

/// (color name, stored value), in the order shown.
const stickyColors = [
  ('yellow', stickyDefaultColor),
  ('pink', '#ffc9de'),
  ('blue', '#c5e3ff'),
  ('green', '#cdf0c4'),
  ('white', '#ffffff'),
];

/// Half the side of a corner or ⋯ touch target, in screen px at every zoom.
const stickyHitPx = 16.0;

enum StickyPart { more, topLeft, topRight, bottomLeft, bottomRight, band, body }

Rect stickyRect(Map s) => Rect.fromLTWH(
  (s['x'] as num).toDouble(),
  (s['y'] as num).toDouble(),
  (s['width'] as num).toDouble(),
  (s['height'] as num).toDouble(),
);

/// Centre of the ⋯ button.
Offset stickyMoreCenter(Rect r) => Offset(r.right - 18, r.top + stickyBand / 2);

/// The topmost well-formed sticky of [elements] at page point [p] and the part
/// hit; [slack] is [stickyHitPx] in page pt. Within one note: ⋯, corner, band.
({Map<String, dynamic> sticky, StickyPart part})? stickyHit(
  List elements,
  Offset p,
  double slack,
) {
  bool near(Offset c) =>
      (p.dx - c.dx).abs() <= slack && (p.dy - c.dy).abs() <= slack;
  for (final e in elements.reversed) {
    if (!isValidSticky(e)) continue;
    final s = e as Map<String, dynamic>;
    final r = stickyRect(s);
    final part = near(stickyMoreCenter(r))
        ? StickyPart.more
        : near(r.topLeft)
        ? StickyPart.topLeft
        : near(r.topRight)
        ? StickyPart.topRight
        : near(r.bottomLeft)
        ? StickyPart.bottomLeft
        : near(r.bottomRight)
        ? StickyPart.bottomRight
        : !r.contains(p)
        ? null
        : p.dy <
              r.top +
                  math.max(stickyBand, slack * stickyBandHitPx / stickyHitPx)
        ? StickyPart.band
        : StickyPart.body;
    if (part != null) return (sticky: s, part: part);
  }
  return null;
}

/// How many ids `ops.paste` needs for [elements]: one each, then one for every
/// child of each well-formed sticky.
int pasteIdCount(List elements) => elements.fold(
  elements.length,
  (n, e) => isValidSticky(e) ? n + ((e as Map)['elements'] as List).length : n,
);

/// The topmost well-formed sticky at page point [p], or null.
Map<String, dynamic>? stickyUnder(List elements, Offset p) {
  for (final e in elements.reversed) {
    if (isValidSticky(e) && stickyRect(e as Map).contains(p)) {
      return e as Map<String, dynamic>;
    }
  }
  return null;
}

/// True when page point [p] is on a note: what is under it gets no touch.
bool stickyCovers(List elements, Offset p) => stickyUnder(elements, p) != null;

/// New text box in a note [stickyW] wide, tapped at [x]: left edge and width
/// that keep it inside, at most [widest], at least 80.
(double, double) stickyTextBox(double x, double stickyW, double widest) {
  final w = math.max(stickyMinSize * 1.0, math.min(widest, stickyW - x));
  return (math.max(0, math.min(x, stickyW - w)), w);
}

// The part of a->b inside [r] as a (from, to) fraction, or null.
(double, double)? _span(Pt a, Pt b, Rect r) {
  var from = 0.0, to = 1.0;
  for (final (p, d, lo, hi) in [
    (a.$1, b.$1 - a.$1, r.left, r.right),
    (a.$2, b.$2 - a.$2, r.top, r.bottom),
  ]) {
    if (d == 0) {
      if (p < lo || p >= hi) return null;
      continue;
    }
    final t1 = (lo - p) / d, t2 = (hi - p) / d;
    from = math.max(from, math.min(t1, t2));
    to = math.min(to, math.max(t1, t2));
  }
  return from < to ? (from, to) : null;
}

/// The runs of [path] outside every rect of [rects]: a page eraser does
/// nothing while over a note. [path] itself, alone, when nothing is cut.
List<List<Pt>> outsideRuns(List<Pt> path, List<Rect> rects) {
  if (path.length == 1) {
    final p = Offset(path[0].$1, path[0].$2);
    return rects.any((r) => r.contains(p)) ? [] : [path];
  }
  final out = <List<Pt>>[];
  var open = false, cut = false;
  for (var i = 0; i + 1 < path.length; i++) {
    final a = path[i], b = path[i + 1];
    Pt at(double t) => t == 0
        ? a
        : t == 1
        ? b
        : (a.$1 + (b.$1 - a.$1) * t, a.$2 + (b.$2 - a.$2) * t);
    final inside = [for (final r in rects) ?_span(a, b, r)]
      ..sort((x, y) => x.$1.compareTo(y.$1));
    cut = cut || inside.isNotEmpty;
    final joined = open;
    open = false;
    var from = 0.0;
    for (final (s, e) in [...inside, (1.0, 1.0)]) {
      if (s > from) {
        if (from == 0 && joined) {
          out.last.add(at(s));
        } else {
          out.add([at(from), at(s)]);
        }
        open = s == 1;
      }
      from = math.max(from, e);
    }
  }
  return cut ? out : [path];
}

/// A page erase along several [runs] as one `insertElements` (one undo step),
/// since an eraser op takes one path only; null when nothing is struck.
Map<String, dynamic>? eraseRunsOp(
  String pageId,
  List elements,
  List<List<Pt>> runs,
  double r,
  bool partial,
  String Function() newId, {
  Set<String> skip = const {},
}) {
  if (runs.isEmpty) return null;
  final t = eraseTargets(
    elements,
    runs.first,
    r,
    partial,
    skip: skip,
    also: runs.sublist(1),
  );
  if (t.fade.isEmpty) return null;
  final left = [
    for (final e in t.elements)
      if (!t.fade.contains((e as Map)['id'])) e,
  ];
  bool piece(String id) {
    final i = id.lastIndexOf('~');
    return i > 0 && t.fade.contains(id.substring(0, i));
  }

  return {
    'op': 'insertElements',
    'pageId': pageId,
    'removeIds': t.fade.toList(),
    'items': [
      for (var i = 0; i < left.length; i++)
        if (piece(left[i]['id'] as String))
          {
            'index': i,
            'element': {...left[i], 'id': newId()},
          },
    ],
  };
}

double _clamp(double v, double lo, double hi) => math.max(lo, math.min(v, hi));

/// A new note centred on [p], moved to lie inside the page.
Rect stickyCreateAt(Offset p, double pageW, double pageH) => Rect.fromLTWH(
  _clamp(p.dx - stickySize / 2, 0, pageW - stickySize),
  _clamp(p.dy - stickySize / 2, 0, pageH - stickySize),
  stickySize,
  stickySize,
);

/// [start] after dragging [part] by [d]: the band moves, a corner resizes with
/// the opposite corner fixed. Kept inside the page, at least 80 x 80.
Rect stickyDrag(
  Rect start,
  StickyPart part,
  Offset d,
  double pageW,
  double pageH,
) {
  const min = stickyMinSize * 1.0;
  if (part == StickyPart.band) {
    return Rect.fromLTWH(
      _clamp(start.left + d.dx, 0, pageW - start.width),
      _clamp(start.top + d.dy, 0, pageH - start.height),
      start.width,
      start.height,
    );
  }
  if (part == StickyPart.more || part == StickyPart.body) return start;
  final left = part == StickyPart.topLeft || part == StickyPart.bottomLeft;
  final top = part == StickyPart.topLeft || part == StickyPart.topRight;
  final w = _clamp(
    start.width + (left ? -d.dx : d.dx),
    min,
    left ? start.right : pageW - start.left,
  );
  final h = _clamp(
    start.height + (top ? -d.dy : d.dy),
    min,
    top ? start.bottom : pageH - start.top,
  );
  return Rect.fromLTWH(
    left ? start.right - w : start.left,
    top ? start.bottom - h : start.top,
    w,
    h,
  );
}
