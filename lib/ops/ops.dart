import 'dart:collection';
import 'dart:math' as math;

import '../model/canvas_rules.dart';
import '../model/eraser.dart';
import '../model/image_rules.dart';
import '../model/layers.dart';
import '../model/link.dart';
import '../model/note.dart';
import '../model/note_title.dart';
import '../model/number.dart';
import '../model/pen.dart';
import '../model/select.dart';
import '../model/shape.dart';
import '../model/text_layout.dart';
import 'page_ops.dart';

/// Values the caller injects so results are deterministic.
class Ctx {
  const Ctx({
    this.rev = '',
    required this.now,
    required this.editedBy,
    this.lastSeenRemoteSeq = 0,
    this.ids = const [],
    this.revs = const [],
    this.pageIds = const [],
    this.elementIds = const [],
    this.orderRev = '',
  });

  factory Ctx.fromJson(Map<String, dynamic> j) {
    List<String> list(String k) => [
      for (final i in (j[k] as List? ?? const [])) i as String,
    ];
    final revs = list('revs');
    return Ctx(
      rev: j['rev'] as String? ?? (revs.isEmpty ? '' : revs.first),
      now: j['now'] as String,
      editedBy: j['editedBy'] as String,
      lastSeenRemoteSeq: (j['lastSeenRemoteSeq'] as num?)?.toInt() ?? 0,
      ids: list('ids'),
      revs: revs,
      pageIds: list('pageIds'),
      elementIds: list('elementIds'),
      orderRev: j['orderRev'] as String? ?? '',
    );
  }

  final String rev, now, editedBy;
  final int lastSeenRemoteSeq;

  /// New element ids for `paste`, one per pasted element.
  final List<String> ids;

  /// Page operations (spec/ops.md "Page operations"): UUIDv7 lists the caller
  /// makes long enough, and the note's new `orderRev`.
  final List<String> revs, pageIds, elementIds;
  final String orderRev;
}

/// Ids made when first asked for, for a [Ctx] whose operation needs an
/// unknown number of them (undo of a page deletion inserts as many pages).
class LazyIds extends ListBase<String> {
  LazyIds(this._make);
  final String Function() _make;
  final _ids = <String>[];

  @override
  int get length => _ids.length;
  @override
  set length(int _) => throw UnsupportedError('LazyIds');
  @override
  String operator [](int i) {
    while (_ids.length <= i) {
      _ids.add(_make());
    }
    return _ids[i];
  }

  @override
  void operator []=(int i, String v) => throw UnsupportedError('LazyIds');
}

/// Either a new note plus its inverse, or an error code.
class OpResult {
  const OpResult.ok(Note this.note, this.inverse, {this.warning})
    : error = null;
  const OpResult.error(String this.error)
    : note = null,
      inverse = null,
      warning = null;

  /// `visualChange` for a layer merge that changes the picture.
  final String? warning;

  final Note? note;
  final Map<String, dynamic>? inverse;
  final String? error;
}

OpResult createNote({
  required String title,
  required List<String> existingTitles,
  required String background,
  required String orientation,
  String paper = 'white',
  required String noteId,
  required String pageId,
  required String pageRev,
  required String metaRev,
  required String orderRev,
  required String now,
  required String editedBy,
  String? coverId,
}) {
  final t = normalizeTitle(title, existingTitles);
  if (t == null) return const OpResult.error('titleTooLong');
  final landscape = orientation == 'landscape';
  return OpResult.ok(
    Note.trusted({
      'formatVersion': supportedFormatVersion,
      'noteId': noteId,
      'meta': {'title': t, 'coverId': ?coverId},
      'metaRev': metaRev,
      'metaSeq': 1,
      'orderRev': orderRev,
      'orderSeq': 1,
      'pages': [
        {
          'id': pageId,
          'width': landscape ? 842 : 595,
          'height': landscape ? 595 : 842,
          'background': background,
          'rev': pageRev,
          'seq': 1,
          'editedAt': now,
          'editedBy': editedBy,
          'elements': <Object?>[],
          if (paper != 'white') 'paper': paper,
        },
      ],
    }),
    {'op': 'deleteNote', 'noteId': noteId},
  );
}

/// Spec `canvas.create`: a one-page canvas; errors in the spec's order.
OpResult createCanvas({
  required String title,
  required List<String> existingTitles,
  required int width,
  required int height,
  required Object background,
  required String noteId,
  required String pageId,
  required String pageRev,
  required String metaRev,
  required String orderRev,
  required String now,
  required String editedBy,
}) {
  final t = normalizeTitle(title, existingTitles, fallback: canvasDefaultName);
  if (t == null) return const OpResult.error('titleTooLong');
  if (canvasSize(width, height)['ok'] != true) {
    return const OpResult.error('invalidSize');
  }
  if (!validCanvasBackground(background)) {
    return const OpResult.error('invalidBackground');
  }
  return OpResult.ok(
    Note.trusted({
      'formatVersion': supportedFormatVersion,
      'noteId': noteId,
      'meta': {'title': t, 'kind': 'canvas'},
      'metaRev': metaRev,
      'metaSeq': 1,
      'orderRev': orderRev,
      'orderSeq': 1,
      'pages': [
        {
          'id': pageId,
          'width': width,
          'height': height,
          'background': background,
          'rev': pageRev,
          'seq': 1,
          'editedAt': now,
          'editedBy': editedBy,
          'elements': <Object?>[],
        },
      ],
    }),
    {'op': 'deleteNote', 'noteId': noteId},
  );
}

OpResult applyOp(Note note, Map<String, dynamic> op, Ctx ctx) {
  // canvas.ops: checked before any other error of the operation.
  final mode = canvasMode(note);
  if (mode == CanvasMode.readOnly) return const OpResult.error('readOnly');
  if (mode == CanvasMode.canvas && pageOpNames.contains(op['op'])) {
    return const OpResult.error('notForCanvas');
  }
  return _applyOp(note, op, ctx);
}

OpResult _applyOp(Note note, Map<String, dynamic> op, Ctx ctx) =>
    switch (op['op']) {
      'addStroke' => addStroke(note, op, ctx),
      'addFill' => addStroke(note, op, ctx),
      'removeStroke' => removeStroke(note, op, ctx),
      'group' => _groupOp(note, op, ctx),
      'move' => _transformOp(note, op, ctx),
      'scale' => _transformOp(note, op, ctx),
      'rotate' => _transformOp(note, op, ctx),
      'replaceElements' => replaceElements(note, op, ctx),
      'reshapeStroke' => _reshapeStroke(note, op, ctx),
      'setStrokeColor' => _strokeOp(note, op, ctx),
      'setStrokeWidth' => _strokeOp(note, op, ctx),
      'setLink' => _setLink(note, op, ctx),
      'delete' => _delete(note, op, ctx),
      'insertElements' => insertElements(note, op, ctx),
      'paste' => _paste(note, op, ctx),
      'eraseStrokes' => _erase(note, op, ctx, partial: false),
      'erasePartial' => _erase(note, op, ctx, partial: true),
      'createTextBox' => _createTextBox(note, op, ctx),
      'insertImage' => _insertImage(note, op, ctx),
      'editText' => _editText(note, op, ctx),
      'setTextBoxWidth' => _editText(note, op, ctx),
      'createSticky' => _createSticky(note, op, ctx),
      'editSticky' => _editSticky(note, op, ctx),
      'inSticky' => _inSticky(note, op, ctx),
      final o when pageOpNames.contains(o) => applyPageOp(note, op, ctx),
      final o when layerOpNames.contains(o) => _layerOp(note, op, ctx),
      _ => const OpResult.error('unknownOp'),
    };

/// Layer operations (spec/layers.md `layers.ops`) on page `op.pageId`. The
/// inverse is a `restoreLayers` op; [OpResult.warning] is `visualChange` for a
/// merge that changes the picture.
OpResult _layerOp(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final pages = (json['pages'] as List).cast<Map<String, dynamic>>();
  final at = pages.indexWhere((p) => p['id'] == op['pageId']);
  if (at < 0) return const OpResult.error('pageNotFound');
  final r = applyLayerOpToPage(
    pages[at],
    op,
    rev: ctx.rev,
    now: ctx.now,
    editedBy: ctx.editedBy,
    lastSeenRemoteSeq: ctx.lastSeenRemoteSeq,
    ids: ctx.ids,
  );
  if (r.error != null) return OpResult.error(r.error!);
  pages[at] = r.page!;
  return OpResult.ok(Note.trusted(json), {
    ...r.inverse!,
    'pageId': op['pageId'],
  }, warning: r.warning);
}

/// Several ops as one: one history entry, so one undo step (a two-finger
/// scale and turn). Nothing is applied when one of them fails.
OpResult _groupOp(Note note, Map<String, dynamic> op, Ctx ctx) {
  var cur = note;
  final inverses = <Map<String, dynamic>>[];
  for (final o in op['ops'] as List) {
    final r = applyOp(cur, (o as Map).cast<String, dynamic>(), ctx);
    if (r.error != null) return OpResult.error(r.error!);
    cur = r.note!;
    if (r.inverse != null) inverses.insert(0, r.inverse!);
  }
  return OpResult.ok(cur, {
    'op': 'group',
    'pageId': op['pageId'],
    'ops': inverses,
  });
}

OpResult addStroke(Note note, Map<String, dynamic> op, Ctx ctx) {
  // Only the page that gets the stroke is copied (its element list shallowly):
  // a note is never changed in place, so the other pages and the strokes
  // already on this one are shared. A deep copy of the whole note at every pen
  // up grew with everything written so far.
  final json = {...note.json};
  final pages = [...(json['pages'] as List)];
  json['pages'] = pages;
  final at = pages.indexWhere((p) => (p as Map)['id'] == op['pageId']);
  Map<String, dynamic>? page;
  if (at >= 0) {
    page = {...(pages[at] as Map<String, dynamic>)};
    page['elements'] = [...(page['elements'] as List)];
    pages[at] = page;
  }
  if (page == null) return const OpResult.error('pageNotFound');
  // addFill (spec/fill.md) is the same insert for a fill element.
  final fill = op['op'] == 'addFill';
  if (fill ? !isValidFill(op['fill']) : !isValidStroke(op['stroke'])) {
    return OpResult.error(fill ? 'invalidFill' : 'invalidStroke');
  }
  final els = page['elements'] as List;
  final stroke =
      copyJsonValue(op[fill ? 'fill' : 'stroke']) as Map<String, dynamic>;
  fill ? roundFill(stroke) : roundStroke(stroke);
  if (els.any((e) => (e as Map)['id'] == stroke['id'])) {
    return const OpResult.error('duplicateId');
  }
  var index = els.length;
  if (op.containsKey('index')) {
    final i = op['index'];
    if (i is! num || i != i.truncateToDouble() || i < 0 || i > els.length) {
      return const OpResult.error('indexOutOfRange');
    }
    index = i.toInt();
  }
  els.insert(index, stroke);
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'removeStroke',
    'pageId': op['pageId'],
    'strokeId': stroke['id'],
  });
}

OpResult removeStroke(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final els = page['elements'] as List;
  final index = els.indexWhere((e) => (e as Map)['id'] == op['strokeId']);
  if (index < 0) return const OpResult.error('strokeNotFound');
  final removed = els.removeAt(index);
  _touch(page, ctx);
  final fill = (removed as Map)['type'] == 'fill';
  // insertElements, not createSticky: a kept sticky may hold what create rejects.
  if (removed['type'] == 'sticky') {
    return OpResult.ok(Note.trusted(json), {
      'op': 'insertElements',
      'pageId': op['pageId'],
      'items': [
        {'index': index, 'element': removed},
      ],
    });
  }
  return OpResult.ok(Note.trusted(json), {
    'op': fill ? 'addFill' : 'addStroke',
    'pageId': op['pageId'],
    fill ? 'fill' : 'stroke': removed,
    'index': index,
  });
}

Map<String, dynamic>? _page(Map<String, dynamic> json, Object? id) {
  for (final p in json['pages'] as List) {
    if ((p as Map<String, dynamic>)['id'] == id) return p;
  }
  return null;
}

void _touch(Map<String, dynamic> page, Ctx ctx) {
  final seq = page['seq'] as num;
  final base = seq > ctx.lastSeenRemoteSeq ? seq : ctx.lastSeenRemoteSeq;
  page['rev'] = ctx.rev;
  page['seq'] = base.toInt() + 1;
  page['editedAt'] = ctx.now;
  page['editedBy'] = ctx.editedBy;
}

bool _isStroke(Map e) => e['type'] == 'stroke';
bool _isText(Map e) => e['type'] == 'text';

// A text box has a string `text`; a bare `type: text` box (4.1 fixtures) keeps
// its stored height and is moved like any box element.
bool _isTextBox(Map e) => _isText(e) && e['text'] is String;

// A stored `height` of a text box is ignored and dropped on any write.
Map _noHeight(Map e) => _isTextBox(e) ? (e..remove('height')) : e;

/// Shared front of the selection ops: errors in spec order (own parameter
/// check runs between emptySelection and elementNotFound). Returns the page,
/// the selected elements in page order (as indices), or an error.
(Map<String, dynamic>?, List<int>, String?) _select(
  Map<String, dynamic> json,
  Map<String, dynamic> op,
  String? Function() own,
) {
  final page = _page(json, op['pageId']);
  if (page == null) return (null, const [], 'pageNotFound');
  final ids = {for (final i in (op['ids'] as List? ?? const [])) i};
  if (ids.isEmpty) return (null, const [], 'emptySelection');
  final bad = own();
  if (bad != null) return (null, const [], bad);
  final els = page['elements'] as List;
  final have = {for (final e in els) (e as Map)['id']};
  if (!ids.every(have.contains)) return (null, const [], 'elementNotFound');
  return (
    page,
    [
      for (var i = 0; i < els.length; i++)
        if (ids.contains((els[i] as Map)['id'])) i,
    ],
    null,
  );
}

double _d(Object? v) => (v as num).toDouble();

// ops.move / ops.scale / ops.rotate (spec/ops.md, spec/transform.md).
OpResult _transformOp(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final name = op['op'];
  final (page, idx, err) = _select(json, op, () {
    if (name == 'scale') {
      final sx = op['sx'], sy = op['sy'];
      if (sx is! num || sy is! num || !(sx > 0) || !(sy > 0)) {
        return 'invalidScale';
      }
    }
    return null;
  });
  if (err != null) return OpResult.error(err);
  final els = page!['elements'] as List;
  final before = [for (final i in idx) _noHeight(copyJsonValue(els[i]) as Map)];
  final bounds = selectionBounds([
    for (final i in idx) els[i] as Map<String, dynamic>,
  ]);
  if (bounds == null) return OpResult.ok(note, null);

  // Maps a point; `turn` is the angle added to box rotation.
  late final (double, double) Function(double, double) f;
  var turn = 0.0;
  var sx = 1.0, sy = 1.0;
  switch (name) {
    case 'move':
      final dx = _d(op['dx']), dy = _d(op['dy']);
      f = (x, y) => (x + dx, y + dy);
    case 'scale':
      sx = _d(op['sx']);
      sy = _d(op['sy']);
      final a = op['anchor'] as List;
      final ax = _d(a[0]), ay = _d(a[1]);
      f = (x, y) => (ax + (x - ax) * sx, ay + (y - ay) * sy);
    default:
      turn = _d(op['angle']);
      final r = turn * math.pi / 180, c = math.cos(r), s = math.sin(r);
      final rx = bounds.center.dx, ry = bounds.center.dy;
      f = (x, y) =>
          (rx + (x - rx) * c - (y - ry) * s, ry + (x - rx) * s + (y - ry) * c);
  }

  for (final i in idx) {
    final e = els[i] as Map<String, dynamic>;
    if (e['type'] == 'sticky') {
      // Only its centre follows: a sticky is never resized or turned.
      if (isValidSticky(e)) {
        final w = _d(e['width']), h = _d(e['height']);
        final (cx, cy) = f(_d(e['x']) + w / 2, _d(e['y']) + h / 2);
        e['x'] = round2(cx - w / 2);
        e['y'] = round2(cy - h / 2);
      }
      continue;
    }
    if (e['type'] == 'fill') {
      // A fill is an even-odd polygon: every point of its path is mapped.
      for (final l in (e['path'] as List)) {
        for (final p in (l as List)) {
          final pt = p as List;
          final (x, y) = f(_d(pt[0]), _d(pt[1]));
          pt[0] = round2(x);
          pt[1] = round2(y);
        }
      }
    } else if (_isStroke(e)) {
      // A shape stroke follows the shape rule; its points are made again.
      // If the shape rejects (collapse), nothing moves: it is drawn from shape.
      final shape = e['shape'];
      if (shape is Map && isKnownShape(shape)) {
        if (transformShape(shape, f, sx, sy, turn)) {
          e['points'] = shapeCorners(shape);
        }
        continue;
      }
      for (final p in (e['points'] as List? ?? const [])) {
        final pt = p as List;
        final (x, y) = f(_d(pt[0]), _d(pt[1]));
        pt[0] = round2(x);
        pt[1] = round2(y);
      }
    } else {
      final text = _isTextBox(e);
      final w = _d(e['width']), h = text ? textHeight(e) : _d(e['height']);
      final (cx, cy) = f(_d(e['x']) + w / 2, _d(e['y']) + h / 2);
      if (text) {
        e.remove('height');
        if (name == 'scale') {
          _scaleText(e, sx, cx, cy);
        } else {
          e['x'] = round2(cx - w / 2);
          e['y'] = round2(cy - h / 2);
          e['width'] = round2(w);
          if (name == 'rotate') e['rotation'] = _turned(e, turn);
        }
        continue;
      }
      var nw = w * sx, nh = h * sy;
      if (e['type'] == 'image') {
        nw = math.max(imageSizeMin, nw);
        nh = math.max(imageSizeMin, nh);
      }
      e['x'] = round2(cx - nw / 2);
      e['y'] = round2(cy - nh / 2);
      e['width'] = round2(nw);
      e['height'] = round2(nh);
      if (name == 'rotate') e['rotation'] = _turned(e, turn);
    }
  }
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'replaceElements',
    'pageId': op['pageId'],
    'elements': before,
  });
}

// round2 can reach 360 (359.999), which is stored as 0.
double _turned(Map e, double turn) =>
    round2((((_d(e['rotation'] ?? 0) + turn) % 360) + 360) % 360) % 360;

// spec/transform.md "Text boxes": scale. (cx, cy) is the mapped center.
void _scaleText(Map<String, dynamic> e, double sx, double cx, double cy) {
  double clampSize(double v) => round2(v.clamp(sizeMin, sizeMax));
  final nw = math.max(widthMin, round2(_d(e['width']) * sx));
  e['width'] = nw;
  e['size'] = clampSize(_d(e['size'] ?? sizeDefault) * sx);
  final runs = e['runs'];
  if (runs is List) {
    for (final r in runs) {
      if ((r as Map)['size'] != null) r['size'] = clampSize(_d(r['size']) * sx);
    }
    e['runs'] = normalizeRuns(runs, cpLen(e['text'] as String));
  }
  e['x'] = round2(cx - nw / 2);
  e['y'] = round2(cy - textHeight(e) / 2);
}

/// Inverse-only: each given element replaces the page element with its id.
OpResult replaceElements(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final els = page['elements'] as List;
  final given = [for (final e in op['elements'] as List) e as Map];
  final at = <int>[];
  for (final g in given) {
    final i = els.indexWhere((e) => (e as Map)['id'] == g['id']);
    if (i < 0) return const OpResult.error('elementNotFound');
    at.add(i);
  }
  final before = <Object?>[];
  for (var k = 0; k < given.length; k++) {
    before.add(els[at[k]]);
    els[at[k]] = copyJsonValue(given[k]);
  }
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'replaceElements',
    'pageId': op['pageId'],
    'elements': before,
  });
}

// ops.reshapeStroke (spec/shape.md): new `points` and `shape` of one stroke.
OpResult _reshapeStroke(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final els = page['elements'] as List;
  final i = els.indexWhere((e) => (e as Map)['id'] == op['id'] && _isStroke(e));
  if (i < 0) return const OpResult.error('strokeNotFound');
  final pts = op['points'];
  if (pts is! List ||
      pts.isEmpty ||
      !pts.every(
        (p) =>
            p is List &&
            (p.length == 4 || p.length == 6) &&
            p.every((n) => n is num && n.isFinite),
      )) {
    return const OpResult.error('invalidStroke');
  }
  final el = els[i] as Map<String, dynamic>;
  final inverse = {
    'op': 'reshapeStroke',
    'pageId': op['pageId'],
    'id': op['id'],
    'shape': copyJsonValue(el['shape']),
    'points': copyJsonValue(el['points']),
  };
  el['points'] = copyJsonValue(pts);
  if (op.containsKey('shape')) {
    if (op['shape'] == null) {
      el.remove('shape');
    } else {
      el['shape'] = copyJsonValue(op['shape']);
    }
  }
  roundStroke(el);
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), inverse);
}

final _colorRe = RegExp(r'^#[0-9a-f]{6}$');

// ops.setStrokeColor / ops.setStrokeWidth: strokes only.
OpResult _strokeOp(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final color = op['op'] == 'setStrokeColor';
  double width = 0;
  final (page, idx, err) = _select(json, op, () {
    if (color) {
      final c = op['color'];
      return c is String && _colorRe.hasMatch(c) ? null : 'invalidColor';
    }
    final w = op['width'];
    if (w is! num || !w.isFinite || w.abs() > 100) return 'invalidWidth';
    width = (w * 10).round() / 10; // Dart rounds half away from zero
    return width >= 0.5 && width <= 30 ? null : 'invalidWidth';
  });
  if (err != null) return OpResult.error(err);
  final els = page!['elements'] as List;
  final strokes = [
    for (final i in idx)
      if (_isStroke(els[i] as Map)) i,
  ];
  if (strokes.isEmpty) return OpResult.ok(note, null);
  final before = [for (final i in strokes) copyJsonValue(els[i]) as Map];
  for (final i in strokes) {
    final el = els[i] as Map<String, dynamic>;
    if (color) {
      el['color'] = op['color'];
    } else {
      // Each stroke is clamped to its own tool's range (spec/ops.md).
      final tool = el['tool'] as String;
      if (!penTools.contains(tool)) continue; // unknown tool: width stays
      final (lo, hi) = penWidthRange(tool);
      el['width'] = width.clamp(lo, hi);
    }
  }
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'replaceElements',
    'pageId': op['pageId'],
    'elements': before,
  });
}

/// spec/link.md: the selected elements and every element of a link they are in.
OpResult _setLink(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final to = linkTarget(op['link']);
  final (page, idx, err) = _select(json, op, () {
    if (op['link'] == null) return null;
    final ok =
        to != null && (to['url'] != null || _page(json, to['page']) != null);
    return ok ? null : 'invalidLink';
  });
  if (err != null) return OpResult.error(err);
  final els = (page!['elements'] as List).cast<Map<String, dynamic>>();
  final links = {for (final i in idx) ?linkOf(els[i])?.id};
  final hits = [
    for (final (i, e) in els.indexed)
      if ((idx.contains(i) || links.contains(linkOf(e)?.id)) &&
          (to != null || e.containsKey('link')))
        e,
  ];
  if (hits.isEmpty) return OpResult.ok(note, null);
  final before = [for (final e in hits) copyJsonValue(e) as Map];
  for (final e in hits) {
    if (to == null) {
      e.remove('link');
    } else {
      e['link'] = {'id': ctx.ids[0], ...to};
    }
  }
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'replaceElements',
    'pageId': op['pageId'],
    'elements': before,
  });
}

OpResult _delete(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final (page, idx, err) = _select(json, op, () => null);
  if (err != null) return OpResult.error(err);
  final els = page!['elements'] as List;
  final items = [
    for (final i in idx) {'index': i, 'element': _noHeight(els[i] as Map)},
  ];
  for (final i in idx.reversed) {
    els.removeAt(i);
  }
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'insertElements',
    'pageId': op['pageId'],
    'items': items,
  });
}

/// Inverse-only: puts elements back at their indices, in the given order.
/// With `removeIds` those elements are removed first (spec/ops.md).
OpResult insertElements(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final els = page['elements'] as List;
  final items = [for (final i in op['items'] as List) i as Map];
  final removeIds = op['removeIds'] as List?;
  final removed = <Map<String, dynamic>>[];
  if (removeIds != null) {
    final want = removeIds.toSet();
    final have = {for (final e in els) (e as Map)['id']};
    if (!want.every(have.contains)) {
      return const OpResult.error('elementNotFound');
    }
    for (var i = 0; i < els.length; i++) {
      if (want.contains((els[i] as Map)['id'])) {
        removed.add({'index': i, 'element': els[i]});
      }
    }
    els.removeWhere((e) => want.contains((e as Map)['id']));
  }
  final ids = <Object?>{for (final e in els) (e as Map)['id']};
  for (final it in items) {
    if (!ids.add((it['element'] as Map)['id'])) {
      return const OpResult.error('duplicateId');
    }
  }
  var n = els.length;
  for (final it in items) {
    final i = it['index'];
    if (i is! num || i != i.truncateToDouble() || i < 0 || i > n) {
      return const OpResult.error('indexOutOfRange');
    }
    els.insert(i.toInt(), copyJsonValue(it['element']));
    n++;
  }
  _touch(page, ctx);
  final inserted = [for (final it in items) (it['element'] as Map)['id']];
  return OpResult.ok(
    Note.trusted(json),
    removeIds == null
        ? {'op': 'delete', 'pageId': op['pageId'], 'ids': inserted}
        : {
            'op': 'insertElements',
            'pageId': op['pageId'],
            'removeIds': inserted,
            'items': removed,
          },
  );
}

// ops.eraseStrokes / ops.erasePartial (spec/erase.md): strokes only.
OpResult _erase(
  Note note,
  Map<String, dynamic> op,
  Ctx ctx, {
  required bool partial,
}) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final raw = op['path'];
  if (raw is! List || raw.isEmpty) return const OpResult.error('emptyPath');
  final width = roundEraserWidth(op['width']);
  if (width == null) return const OpResult.error('invalidEraserWidth');
  final path = [for (final p in raw) (_d((p as List)[0]), _d(p[1]))];
  final r = width / 2;
  final els = page['elements'] as List;
  final items = <Map<String, dynamic>>[];
  final newIds = <String>[];
  final out = <Object?>[];
  final hidden = hiddenLayerIds(page); // not hit (spec/layers.md UI hooks)
  for (var i = 0; i < els.length; i++) {
    final e = els[i] as Map<String, dynamic>;
    if (hidden.contains(e['id'])) {
      out.add(e);
      continue;
    }
    // A fill is removed whole when an eraser point is inside it (spec/fill.md).
    final isFill = e['type'] == 'fill';
    final pts = _isStroke(e) ? _strokePoints(e) : null;
    final tape = e['tool'] == 'tape';
    // A tape is touched by its whole band (center line + width / 2) and never split.
    final er = tape ? r + (_d(e['width']) / 2) : r;
    final touched = isFill
        ? fillTouched(e, path)
        : pts != null && touchesStroke(pts, path, er);
    if (!touched) {
      out.add(e);
      continue;
    }
    items.add({'index': i, 'element': e});
    if (!partial || tape || isFill) continue;
    final entries = denseOf(e) as List;
    for (final piece in splitPieces(pts!, path, r)) {
      final id = ctx.ids[newIds.length];
      newIds.add(id);
      out.add(
        (copyJsonValue(e) as Map<String, dynamic>)
          ..['id'] = id
          ..remove('shape') // a piece is a plain stroke
          ..['points'] = [for (final k in piece) copyJsonValue(entries[k])],
      );
    }
  }
  if (items.isEmpty) return OpResult.ok(note, null);
  els
    ..clear()
    ..addAll(out);
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'insertElements',
    'pageId': op['pageId'],
    if (partial) 'removeIds': newIds,
    'items': items,
  });
}

// null when the stroke has no points or a malformed one: never touched.
List<Pt>? _strokePoints(Map e) {
  final pts = denseOf(e);
  if (pts is! List || pts.isEmpty) return null;
  final out = <Pt>[];
  for (final p in pts) {
    if (p is! List || p.length < 2 || p[0] is! num || p[1] is! num) return null;
    out.add((_d(p[0]), _d(p[1])));
  }
  return out;
}

// ops.paste: copies with new ids, centered, nudged off equal boxes.
OpResult _paste(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final src = [for (final e in op['elements'] as List? ?? const []) e as Map];
  if (src.isEmpty) return const OpResult.error('emptySelection');
  final els = page['elements'] as List;
  final copies = [
    for (var i = 0; i < src.length; i++)
      (_noHeight(copyJsonValue(src[i]) as Map) as Map<String, dynamic>)
        ..['id'] = ctx.ids[i],
  ];
  regroupLinks(copies);
  // A sticky's children get new ids too, after those of the elements.
  var next = src.length;
  for (final c in copies) {
    if (!isValidSticky(c)) continue;
    for (final k in c['elements'] as List) {
      (k as Map)['id'] = ctx.ids[next++];
    }
  }
  // Pasted elements go on the given layer (the active one of the target page).
  if (op['layerId'] is String) {
    for (final c in copies) {
      if (c['type'] != 'sticky') c['layerId'] = op['layerId'];
    }
  }
  var dx = 0.0, dy = 0.0;
  final c = (op['target'] as Map?)?['center'] as List?;
  final union = selectionBounds(copies);
  if (c != null && union != null) {
    dx = _d(c[0]) - union.center.dx;
    dy = _d(c[1]) - union.center.dy;
  }
  List<double>? key(Map<String, dynamic> e) {
    final b = selectionBounds([e]);
    return b == null
        ? null
        : [b.left, b.top, b.right, b.bottom].map(round2).toList();
  }

  bool same(List<double>? a, List<double>? b) =>
      a != null &&
      b != null &&
      a[0] == b[0] &&
      a[1] == b[1] &&
      a[2] == b[2] &&
      a[3] == b[3];

  final taken = [for (final e in els) key(e as Map<String, dynamic>)];
  List<Map<String, dynamic>> shifted(double sx, double sy) {
    final out = <Map<String, dynamic>>[];
    for (final s in copies) {
      final e = copyJsonValue(s) as Map<String, dynamic>;
      if (e['type'] == 'fill') {
        for (final l in (e['path'] as List)) {
          for (final p in (l as List)) {
            (p as List)[0] = round2(_d(p[0]) + sx);
            p[1] = round2(_d(p[1]) + sy);
          }
        }
      } else if (_isStroke(e)) {
        for (final p in (e['points'] as List? ?? const [])) {
          (p as List)[0] = round2(_d(p[0]) + sx);
          p[1] = round2(_d(p[1]) + sy);
        }
      } else if (selectionBounds([e]) != null) {
        e['x'] = round2(_d(e['x']) + sx);
        e['y'] = round2(_d(e['y']) + sy);
      }
      out.add(e);
    }
    return out;
  }

  var out = shifted(dx, dy);
  for (var k = 1; k <= 20; k++) {
    if (!out.any((e) => taken.any((t) => same(key(e), t)))) break;
    out = shifted(dx + 12 * k, dy + 12 * k);
  }
  els.addAll(out);
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'delete',
    'pageId': op['pageId'],
    'ids': [for (final e in out) e['id']],
  });
}

// ---- text box operations (spec/ops.md "Text box operations") ----

bool _widthOk(Object? w) =>
    w is num && w.isFinite && round2(w.toDouble()) >= widthMin;

OpResult _createTextBox(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  if (!_widthOk(op['width'])) return const OpResult.error('invalidWidth');
  final runs = op.containsKey('runs') ? op['runs'] : const [];
  if (!validRuns(runs)) return const OpResult.error('invalidRuns');
  final text = normalizeNewlines(op['text'] as String);
  if (isBlankText(text)) return OpResult.ok(note, null);
  final id = ctx.ids[0];
  (page['elements'] as List).add({
    'id': id,
    'type': 'text',
    'x': round2(_d(op['x'])),
    'y': round2(_d(op['y'])),
    'width': round2(_d(op['width'])),
    'rotation': 0,
    'text': text,
    'runs': normalizeRuns(runs as List, cpLen(text)),
    'size': sizeDefault,
    'color': colorDefault,
    'bold': false,
    'italic': false,
    if (op['layerId'] is String) 'layerId': op['layerId'],
  });
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'delete',
    'pageId': op['pageId'],
    'ids': [id],
  });
}

// editText and setTextBoxWidth share the error order and the lookup.
OpResult _editText(Note note, Map<String, dynamic> op, Ctx ctx) {
  final width = op['op'] == 'setTextBoxWidth';
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  if (width ? !_widthOk(op['width']) : !validRuns(op['runs'])) {
    return OpResult.error(width ? 'invalidWidth' : 'invalidRuns');
  }
  final els = page['elements'] as List;
  final index = els.indexWhere((e) => (e as Map)['id'] == op['id']);
  if (index < 0) return const OpResult.error('elementNotFound');
  final e = els[index] as Map<String, dynamic>;
  if (!_isText(e)) return const OpResult.error('notTextBox');
  final before = copyJsonValue(e) as Map;
  e.remove('height');
  final String? text = width ? null : normalizeNewlines(op['text'] as String);
  _touch(page, ctx);
  if (width) {
    e['width'] = round2(_d(op['width']));
  } else if (isBlankText(text!)) {
    els.removeAt(index);
    return OpResult.ok(Note.trusted(json), {
      'op': 'insertElements',
      'pageId': op['pageId'],
      'items': [
        {'index': index, 'element': before},
      ],
    });
  } else {
    e['text'] = text;
    e['runs'] = normalizeRuns(op['runs'] as List, cpLen(text));
  }
  return OpResult.ok(Note.trusted(json), {
    'op': 'replaceElements',
    'pageId': op['pageId'],
    'elements': [before],
  });
}

// ---- ops.insertImage (spec/ops.md) ----

bool _px(Object? v) =>
    v is num && v.isFinite && v >= 1 && v == v.truncateToDouble();

bool _sizeOk(Object? v) =>
    v is num && v.isFinite && round2(v.toDouble()) >= imageSizeMin;

OpResult _insertImage(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  if (!_px(op['pxWidth']) ||
      !_px(op['pxHeight']) ||
      !_sizeOk(op['width']) ||
      !_sizeOk(op['height'])) {
    return const OpResult.error('invalidSize');
  }
  if (!isAssetHash(op['asset'])) return const OpResult.error('invalidAsset');
  if (!const {'jpg', 'png', 'webp'}.contains(op['ext'])) {
    return const OpResult.error('unsupportedExt');
  }
  final id = ctx.ids[0];
  (page['elements'] as List).add({
    'id': id,
    'type': 'image',
    'x': round2(_d(op['x'])),
    'y': round2(_d(op['y'])),
    'width': round2(_d(op['width'])),
    'height': round2(_d(op['height'])),
    'rotation': 0,
    'asset': op['asset'],
    'ext': op['ext'],
    'pxWidth': op['pxWidth'],
    'pxHeight': op['pxHeight'],
    if (op['layerId'] is String) 'layerId': op['layerId'],
  });
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'delete',
    'pageId': op['pageId'],
    'ids': [id],
  });
}

// ---- sticky note operations (spec/sticky.md) ----

OpResult _createSticky(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final s = copyJsonValue(op['sticky']);
  if (s is! Map<String, dynamic>) return const OpResult.error('badValue');
  roundSticky(s);
  if (!isValidSticky(s) || !(s['elements'] as List).every(isStickyChild)) {
    return const OpResult.error('badValue');
  }
  final els = page['elements'] as List;
  final kids = s['elements'] as List;
  if (els.any((e) => (e as Map)['id'] == s['id']) ||
      {for (final k in kids) (k as Map)['id']}.length != kids.length) {
    return const OpResult.error('duplicateId');
  }
  var index = els.length;
  if (op.containsKey('index')) {
    final i = op['index'];
    if (i is! num || i != i.truncateToDouble() || i < 0 || i > els.length) {
      return const OpResult.error('indexOutOfRange');
    }
    index = i.toInt();
  }
  els.insert(index, s);
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'removeStroke',
    'pageId': op['pageId'],
    'strokeId': s['id'],
  });
}

Map<String, dynamic>? _findSticky(Map<String, dynamic> page, Object? id) {
  for (final e in page['elements'] as List) {
    if ((e as Map)['id'] == id && isValidSticky(e)) {
      return e as Map<String, dynamic>;
    }
  }
  return null;
}

OpResult _editSticky(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final s = _findSticky(page, op['stickyId']);
  if (s == null) return const OpResult.error('stickyNotFound');
  final next = <String, Object>{};
  for (final k in const ['x', 'y', 'width', 'height']) {
    if (!op.containsKey(k)) continue;
    final v = op[k];
    if (v is! num || !v.isFinite) return const OpResult.error('badValue');
    final r = round2(v.toDouble());
    if ((k == 'width' || k == 'height') && r < stickyMinSize) {
      return const OpResult.error('badValue');
    }
    next[k] = r == r.truncateToDouble() && r.abs() < 1e15 ? r.toInt() : r;
  }
  if (op.containsKey('color')) {
    final c = op['color'];
    if (c is! String || !_colorRe.hasMatch(c)) {
      return const OpResult.error('badValue');
    }
    next['color'] = c;
  }
  next.removeWhere((k, v) => s[k] == v);
  if (next.isEmpty) return OpResult.ok(note, null);
  final inverse = <String, dynamic>{
    'op': 'editSticky',
    'pageId': op['pageId'],
    'stickyId': op['stickyId'],
    for (final k in next.keys) k: s[k],
  };
  s.addAll(next);
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), inverse);
}

const _stickyInnerOps = {
  'addStroke',
  'removeStroke',
  'eraseStrokes',
  'erasePartial',
  'createTextBox',
  'editText',
  'setTextBoxWidth',
  'delete',
  // inverses of the above
  'insertElements',
  'replaceElements',
};

// Not allowed in a sticky, or would put a fill, image or sticky into one.
// Unknown element types pass so that undo can restore a kept child.
bool _badInner(Map op) {
  bool banned(Object? e) =>
      e is Map && const {'fill', 'image', 'sticky'}.contains(e['type']);
  final items = op['items'], els = op['elements'];
  return !_stickyInnerOps.contains(op['op']) ||
      banned(op['stroke']) ||
      (items is List && items.any((i) => i is Map && banned(i['element']))) ||
      (els is List && els.any(banned));
}

OpResult _inSticky(Note note, Map<String, dynamic> op, Ctx ctx) {
  final json = note.copyJson();
  final page = _page(json, op['pageId']);
  if (page == null) return const OpResult.error('pageNotFound');
  final s = _findSticky(page, op['stickyId']);
  if (s == null) return const OpResult.error('stickyNotFound');
  final raw = op['inner'];
  if (raw is! Map || _badInner(raw)) return const OpResult.error('badValue');
  final inner = <String, dynamic>{...raw.cast<String, dynamic>()}
    ..['pageId'] = page['id']
    ..remove('layerId');
  final kids = s['elements'] as List;
  // removeStroke removes strokes only here (its inverse could not add others).
  if (inner['op'] == 'removeStroke' &&
      kids.any(
        (e) =>
            (e as Map)['id'] == inner['strokeId'] &&
            e['type'] != 'stroke' &&
            e['type'] != 'fill' &&
            e['type'] != 'sticky',
      )) {
    return const OpResult.error('strokeNotFound');
  }
  // The inner op runs on a page that holds only the sticky's elements.
  final virtual = Note.trusted({
    ...json,
    'pages': [
      <String, dynamic>{'id': page['id'], 'seq': page['seq'], 'elements': kids},
    ],
  });
  final r = _applyOp(virtual, inner, ctx);
  if (r.error != null) return OpResult.error(r.error!);
  final inverse = r.inverse;
  if (inverse == null) return OpResult.ok(note, null);
  // An undo that could not run (an eraser on a kept fill) refuses the op.
  if (_badInner(inverse)) return const OpResult.error('badValue');
  s['elements'] = r.note!.pages[0]['elements'];
  _touch(page, ctx);
  return OpResult.ok(Note.trusted(json), {
    'op': 'inSticky',
    'pageId': op['pageId'],
    'stickyId': op['stickyId'],
    'inner': inverse,
  });
}
