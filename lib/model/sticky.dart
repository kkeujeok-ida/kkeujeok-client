// Sticky note geometry and gestures (spec/sticky.md "Drawing" and "Editing").
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'note.dart' show isValidSticky, stickyMinSize;

const stickySize = 160.0;
const stickyBand = 24.0;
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
Offset stickyMoreCenter(Rect r) => Offset(r.right - 18, r.top + 12);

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
        : p.dy < r.top + stickyBand
        ? StickyPart.band
        : StickyPart.body;
    if (part != null) return (sticky: s, part: part);
  }
  return null;
}

/// True when page point [p] is on a note: what is under it gets no touch.
bool stickyCovers(List elements, Offset p) =>
    elements.any((e) => isValidSticky(e) && stickyRect(e as Map).contains(p));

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
