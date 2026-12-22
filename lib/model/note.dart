import 'number.dart';

/// Highest `formatVersion` this client reads and writes.
const supportedFormatVersion = 4;

const backgrounds = {
  'plain',
  'lined',
  'grid',
  'dot',
  'grid-s',
  'dot-s',
  'cornell',
  'cornell-lined',
  'lined-wide',
};

const papers = ['white', 'cream', 'black'];

/// The page `paper` as drawn: one of [papers], else `white` (spec/page-background.md).
String effectivePaper(Object? paper) =>
    paper is String && papers.contains(paper) ? paper : 'white';

/// A `type: "custom"` background with a 64-hex `asset` (spec/custom.md); a
/// malformed one is read as plain. Drawing the image is Story 32.5.
bool isCustomBackground(Object? bg) =>
    bg is Map &&
    bg['type'] == 'custom' &&
    bg['asset'] is String &&
    RegExp(r'^[0-9a-f]{64}$').hasMatch(bg['asset'] as String);

enum ReadStatus { ok, unsupportedVersion, unreadable }

/// Outcome of reading a note file (spec `note.formatVersion`).
class NoteReadResult {
  const NoteReadResult(this.status, [this.note]);
  final ReadStatus status;
  final Note? note;

  /// Only an ok note may be written back.
  bool get writable => status == ReadStatus.ok;
}

/// A note as the original JSON map, so fields this client does not know ride
/// along untouched. Treat as immutable: ops work on [copyJson] copies.
class Note {
  Note._(this._json);

  /// Wraps a map an op built; no validation, no copy.
  factory Note.trusted(Map<String, dynamic> json) = Note._;

  final Map<String, dynamic> _json;

  /// Validates [json] (spec `note.formatVersion`, steps 1-3) and wraps a deep
  /// copy of it. Numbers are not rounded here.
  static NoteReadResult parse(Object? json) {
    if (json is! Map<String, dynamic>) {
      return const NoteReadResult(ReadStatus.unreadable);
    }
    final v = json['formatVersion'];
    if (_isInt(v) && (v as num) > supportedFormatVersion) {
      return const NoteReadResult(ReadStatus.unsupportedVersion);
    }
    if (!_validNote(json, _isInt(v) ? (v as num).toInt() : 0)) return const NoteReadResult(ReadStatus.unreadable);
    return NoteReadResult(
      ReadStatus.ok,
      Note._(_copy(json) as Map<String, dynamic>),
    );
  }

  String get noteId => _json['noteId'] as String;
  String get orderRev => _json['orderRev'] as String;
  String get metaRev => _json['metaRev'] as String;
  String get title => (_json['meta'] as Map)['title'] as String;

  /// `meta.kind` as read (any JSON value), null when absent.
  Object? get kind => (_json['meta'] as Map)['kind'];

  /// `meta.coverId` when it is a string, else null (also when not known).
  String? get coverId {
    final c = (_json['meta'] as Map)['coverId'];
    return c is String ? c : null;
  }

  /// Do not modify.
  List<Map<String, dynamic>> get pages =>
      (_json['pages'] as List).cast<Map<String, dynamic>>();

  /// The map itself, for ops that copy only what they change. Do not modify.
  Map<String, dynamic> get json => _json;

  /// Exact deep copy, free to mutate.
  Map<String, dynamic> copyJson() => _copy(_json) as Map<String, dynamic>;

  /// What gets written: a deep copy with every defined number through round2.
  Map<String, dynamic> toJson() {
    final j = copyJson();
    for (final k in const ['metaSeq', 'orderSeq']) {
      j[k] = _round(j[k]);
    }
    for (final p in (j['pages'] as List).cast<Map<String, dynamic>>()) {
      for (final k in const ['width', 'height', 'seq']) {
        p[k] = _round(p[k]);
      }
      final bg = p['background'];
      if (bg is Map<String, dynamic> && bg['type'] == 'pdf') {
        if (bg['box'] is List)
          bg['box'] = [for (final n in bg['box']) _round(n)];
        bg['userUnit'] = _round(bg['userUnit']);
      }
      for (final e in p['elements'] as List) {
        if (e is Map<String, dynamic> && e['type'] == 'stroke') roundStroke(e);
        if (e is Map<String, dynamic> && e['type'] == 'fill') roundFill(e);
        // A malformed sticky is written as it was read.
        if (isValidSticky(e)) roundSticky(e as Map<String, dynamic>);
      }
    }
    return j;
  }
}

/// Rounds the defined numbers of a stroke in place (`width`, every point).
void roundStroke(Map<String, dynamic> s) {
  s['width'] = _round(s['width']);
  s['points'] = [
    for (final p in s['points'] as List) [for (final n in p as List) _round(n)],
  ];
}

/// Rounds every point of a fill's `path` in place.
void roundFill(Map<String, dynamic> f) {
  f['path'] = [
    for (final l in f['path'] as List)
      [
        for (final p in l as List) [for (final n in p as List) _round(n)],
      ],
  ];
}

/// Smallest side of a sticky note, page pt (spec/sticky.md).
const stickyMinSize = 80;

bool _finite(Object? v) => v is num && v.isFinite;

/// A sticky note with a usable shape (spec/sticky.md). Others are kept as read
/// but never drawn or edited. Child types are not checked here.
bool isValidSticky(Object? e) {
  if (e is! Map<String, dynamic> || e['type'] != 'sticky') return false;
  final w = e['width'], h = e['height'], c = e['color'], els = e['elements'];
  return _isStr(e['id']) &&
      _finite(e['x']) &&
      _finite(e['y']) &&
      w is num &&
      w.isFinite &&
      w >= stickyMinSize &&
      h is num &&
      h.isFinite &&
      h >= stickyMinSize &&
      c is String &&
      RegExp(r'^#[0-9a-f]{6}$').hasMatch(c) &&
      els is List &&
      els.every(
        (k) => k is Map<String, dynamic> && _isStr(k['id']) && _isStr(k['type']),
      );
}

/// A child a sticky may be created with: a valid stroke or a text box.
bool isStickyChild(Object? e) =>
    isValidStroke(e) ||
    (e is Map<String, dynamic> &&
        e['type'] == 'text' &&
        _isStr(e['id']) &&
        _isStr(e['text']) &&
        _finite(e['x']) &&
        _finite(e['y']) &&
        _finite(e['width']));

/// Rounds the defined numbers of a sticky and its stroke/text children in
/// place; anything else (unknown fields and types) stays.
void roundSticky(Map<String, dynamic> s) {
  void keys(Map m, List<String> names) {
    for (final k in names) {
      if (m.containsKey(k)) m[k] = _round(m[k]);
    }
  }

  keys(s, const ['x', 'y', 'width', 'height']);
  final els = s['elements'];
  if (els is! List) return;
  for (final e in els) {
    if (isValidStroke(e)) {
      roundStroke(e as Map<String, dynamic>);
    } else if (e is Map<String, dynamic> && e['type'] == 'text') {
      keys(e, const ['x', 'y', 'width', 'rotation', 'size']);
      final runs = e['runs'];
      if (runs is List) {
        for (final r in runs) {
          if (r is Map) keys(r, const ['size']);
        }
      }
    }
  }
}

/// True for a well-formed element of `type: "fill"` (spec/fill.md).
bool isValidFill(Object? e) =>
    e is Map<String, dynamic> &&
    e['type'] == 'fill' &&
    _validElement(e, supportedFormatVersion);

/// Deep equality of two JSON values; key order does not matter and numbers
/// compare by value (1 equals 1.0).
bool jsonEqual(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((k) => b.containsKey(k) && jsonEqual(a[k], b[k]));
  }
  if (a is List && b is List) {
    return a.length == b.length &&
        Iterable<int>.generate(a.length).every((i) => jsonEqual(a[i], b[i]));
  }
  return a == b;
}

/// Deep copy of a JSON value.
Object? copyJsonValue(Object? v) => _copy(v);

Object? _copy(Object? v) => v is Map
    ? {for (final e in v.entries) e.key as String: _copy(e.value)}
    : v is List
    ? [for (final e in v) _copy(e)]
    : v;

Object? _round(Object? v) {
  if (v is! double) return v;
  final r = round2(v);
  return r == r.truncateToDouble() && r.abs() < 1e15 ? r.toInt() : r;
}

bool _isInt(Object? v) => v is num && v.isFinite && v == v.truncateToDouble();
bool _isStr(Object? v) => v is String;

bool _validNote(Map<String, dynamic> m, int version) {
  if (!_isInt(m['formatVersion']) || (m['formatVersion'] as num) < 1) {
    return false;
  }
  final meta = m['meta'];
  if (meta is! Map<String, dynamic> || !_isStr(meta['title'])) return false;
  if (meta.containsKey('coverId') && !_isStr(meta['coverId'])) return false;
  final pages = m['pages'];
  return _isStr(m['noteId']) &&
      _isStr(m['metaRev']) &&
      _isInt(m['metaSeq']) &&
      _isStr(m['orderRev']) &&
      _isInt(m['orderSeq']) &&
      pages is List &&
      pages.every((p) => _validPage(p, version));
}

/// A pattern name, or a `type: "pdf"` or `"custom"` object of any shape (a malformed one is
/// kept as it is and read as plain, spec/pdf.md).
bool _validBackground(Object? b) =>
    backgrounds.contains(b) ||
    b == 'transparent' || // canvas (spec/canvas.md); validity is canvas.kind's
    (b is Map &&
        (b['type'] == 'pdf' || b['type'] == 'custom' || b['type'] == 'color'));

bool _validPage(Object? p, int version) {
  if (p is! Map<String, dynamic>) return false;
  final w = p['width'], h = p['height'], els = p['elements'];
  return _isStr(p['id']) &&
      w is num &&
      w > 0 &&
      h is num &&
      h > 0 &&
      _validBackground(p['background']) &&
      _isStr(p['rev']) &&
      _isInt(p['seq']) &&
      _isStr(p['editedAt']) &&
      _isStr(p['editedBy']) &&
      els is List &&
      els.every((e) => _validElement(e, version));
}

/// True for a well-formed element of `type: "stroke"`.
bool isValidStroke(Object? e) =>
    e is Map<String, dynamic> &&
    e['type'] == 'stroke' &&
    _validElement(e, supportedFormatVersion);

/// [version] >= 4: any string `tool` is kept (spec/brush-kinds.md "Unknown tools").
bool _validElement(Object? e, int version) {
  if (e is! Map<String, dynamic> || !_isStr(e['id']) || !_isStr(e['type'])) {
    return false;
  }
  if (e['type'] == 'fill') {
    // A fill is a note-format 4 element: in an older file it is unreadable.
    final path = e['path'];
    return version >= 4 &&
        _isStr(e['color']) &&
        _isInt(e['tolerance']) &&
        path is List &&
        path.every(
          (l) =>
              l is List &&
              l.length >= 3 &&
              l.every(
                (p) =>
                    p is List &&
                    p.length == 2 &&
                    p.every((n) => n is num && n.isFinite),
              ),
        );
  }
  if (e['type'] != 'stroke') return true;
  final pts = e['points'];
  return (version >= 4
          ? _isStr(e['tool'])
          : const {
              'pen',
              'highlighter',
              'fountain',
              'pencil',
              'tape',
            }.contains(e['tool'])) &&
      _isStr(e['color']) &&
      e['width'] is num &&
      e['usePressure'] is bool &&
      pts is List &&
      pts.every(
        (p) =>
            p is List &&
            (p.length == 4 || p.length == 6) &&
            p.every((n) => n is num),
      );
}
