import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'layers.dart' show hiddenLayerIds;
import 'note_title.dart' show isTitleTrim;
import 'number.dart';
import 'pdf_rules.dart' show hasHiddenChar;
import 'select.dart' show selectionBounds;
import 'sticky.dart' show stickyUnder;

// Links the person puts on elements (spec/link.md).

const linkColor = 0xFF3B82F6;
const _urlMax = 2048;
const _tolerance = 6.0;
const _minLine = 12.0;
final _web = RegExp(r'^https?://[^/?#]', caseSensitive: false);

/// `{page}` or `{url}`.
typedef LinkTo = Map<String, String>;
typedef PageLinkBox = ({
  String id,
  LinkTo to,
  List<double> box,
  List<double> line,
});

/// `link.url`: the address to store, or null when it is refused.
String? linkUrl(String text) {
  final r = text.runes.toList();
  var a = 0, b = r.length;
  while (a < b && isTitleTrim(r[a])) {
    a++;
  }
  while (b > a && isTitleTrim(r[b - 1])) {
    b--;
  }
  final cps = r.sublist(a, b);
  if (cps.length > _urlMax || cps.any(isTitleTrim)) return null;
  final t = String.fromCharCodes(cps);
  return hasHiddenChar(t) || !_web.hasMatch(t) ? null : t;
}

/// The target [v] names, or null when it is not exactly one well-formed target.
LinkTo? linkTarget(Object? v) {
  if (v is! Map || v.containsKey('page') == v.containsKey('url')) return null;
  final page = v['page'], url = v['url'];
  if (page is String && page.isNotEmpty) return {'page': page};
  return url is String && linkUrl(url) == url ? {'url': url} : null;
}

/// The link of an element when it is well formed, else null.
({String id, LinkTo to})? linkOf(Object? e) {
  final l = e is Map ? e['link'] : null;
  final to = linkTarget(l);
  final id = to == null ? null : (l as Map)['id'];
  return id is String && id.isNotEmpty ? (id: id, to: to!) : null;
}

/// `link.layout`: the links of a page. [move] maps an element's box (a
/// selection being dragged).
List<PageLinkBox> linkLayout(
  Map<String, dynamic> page, {
  Rect Function(Map<String, dynamic> e, Rect box)? move,
}) {
  final groups = <String, ({LinkTo to, Rect b})>{};
  Set<String>? hidden;
  for (final e in page['elements'] as List) {
    final l = linkOf(e);
    if (l == null) continue;
    final el = (e as Map).cast<String, dynamic>();
    hidden ??= hiddenLayerIds(page);
    if (hidden.contains(el['id'])) continue;
    var b = selectionBounds([el]);
    if (b == null) continue;
    if (el['type'] == 'stroke') b = b.inflate((el['width'] as num? ?? 0) / 2);
    if (move != null) b = move(el, b);
    // Removed first: the order is that of the last element.
    final old = groups.remove(l.id);
    groups[l.id] = (to: l.to, b: old == null ? b : old.b.expandToInclude(b));
  }
  final w = (page['width'] as num).toDouble();
  final h = (page['height'] as num).toDouble();
  return [
    for (final MapEntry(key: id, value: (:to, :b)) in groups.entries)
      if (b.right > 0 && b.bottom > 0 && b.left < w && b.top < h)
        (
          id: id,
          to: to,
          box: [b.left, b.top, b.right, b.bottom].map(round2).toList(),
          line: [
            (b.left + b.right) / 2 - math.max(b.width, _minLine) / 2,
            math.min(b.bottom + 2, h - 1),
            (b.left + b.right) / 2 + math.max(b.width, _minLine) / 2,
          ].map(round2).toList(),
        ),
  ];
}

/// `link.hit`: the link at page point [p], or null.
({String id, LinkTo to})? linkHit(Map<String, dynamic> page, Offset p) {
  final links = linkLayout(page);
  if (links.isEmpty) return null;
  final cover = stickyUnder(page['elements'] as List, p);
  final only = linkOf(cover)?.id;
  for (final by in const [0.0, _tolerance]) {
    for (final l in links.reversed) {
      final [left, top, right, bottom] = l.box;
      final [x1, y, x2] = l.line;
      if ((cover == null || l.id == only) &&
          p.dx >= math.min(left, x1) - by &&
          p.dx <= math.max(right, x2) + by &&
          p.dy >= top - by &&
          p.dy <= math.max(bottom, y) + by) {
        return (id: l.id, to: l.to);
      }
    }
  }
  return null;
}

/// The copies of one link are one new link: its id is the new id of its first
/// copy (`ops.link`). Edits [copies].
void regroupLinks(List<Map<String, dynamic>> copies) {
  final ids = <String, String>{};
  for (final c in copies) {
    final l = linkOf(c);
    if (l == null) continue;
    c['link'] = {
      ...c['link'] as Map,
      'id': ids.putIfAbsent(l.id, () => c['id'] as String),
    };
  }
}
