// Tool icon SVG files (spec `tool-icon-svg.md`): the checks (`toolicon.validate`)
// and the reading (`toolicon.parse`). A file is data: only the numbers and
// strings returned here are drawn, the file text is never used otherwise.
import 'dart:convert';

import 'package:xml/xml.dart';

enum ToolIconRole { outline, body, face, ink, band, grain }

sealed class ToolIconShape {
  const ToolIconShape(this.role);
  final ToolIconRole role;
}

class ToolIconPath extends ToolIconShape {
  const ToolIconPath(super.role, this.d);
  final String d;
}

class ToolIconRect extends ToolIconShape {
  const ToolIconRect(super.role, this.x, this.y, this.width, this.height);
  final double x, y, width, height;
}

class ToolIconCircle extends ToolIconShape {
  const ToolIconCircle(super.role, this.cx, this.cy, this.r);
  final double cx, cy, r;
}

class ToolIcon {
  const ToolIcon({
    required this.viewBox,
    required this.name,
    required this.widthMin,
    required this.widthMax,
    required this.shapes,
  });

  final List<double> viewBox; // [0, 0, w, h]
  final String? name;
  final double? widthMin, widthMax;
  final List<ToolIconShape> shapes;

  double get width => viewBox[2];
  double get height => viewBox[3];
}

class _Fail implements Exception {
  const _Fail(this.code);
  final String code;
}

const _svgNs = 'http://www.w3.org/2000/svg';
const _maxBytes = 20480;
const _maxElements = 100;
const _maxDepth = 6;
const _maxPathNumbers = 2000;
const _viewBoxes = ['0 0 24 36', '0 0 32 36', '0 0 24 24'];
const _roles = {'body', 'face', 'ink', 'band', 'grain'};
const _attrs = <String, Set<String>>{
  'svg': {'xmlns', 'viewBox', 'data-kk-name', 'data-kk-width-min', 'data-kk-width-max'},
  'g': {'id'},
  'path': {'id', 'd'},
  'rect': {'id', 'x', 'y', 'width', 'height'},
  'circle': {'id', 'cx', 'cy', 'r'},
  'title': {},
  'desc': {},
};
const _arity = {'M': 2, 'L': 2, 'H': 1, 'V': 1, 'C': 6, 'S': 4, 'Q': 4, 'T': 2, 'Z': 0};
final _number = RegExp(r'^-?(\d+(\.\d*)?|\.\d+)$');
final _numberAt = RegExp(r'-?(\d+(\.\d*)?|\.\d+)');
final _idRe = RegExp(r'^[A-Za-z0-9_-]{1,32}$');
final _letter = RegExp(r'[A-Za-z]');
final _doctype = RegExp(r'<!doctype|<!entity', caseSensitive: false);
final _badValue = RegExp(r'url\(|javascript:|data:', caseSensitive: false);

double _num(String v) {
  if (!_number.hasMatch(v)) throw const _Fail('badNumber');
  final n = double.parse(v);
  if (n.abs() > 1000) throw const _Fail('badNumber');
  return n;
}

/// Counts the numbers of a path; `badPath` (structure) or `badNumber` (range).
int _checkPath(String d) {
  var i = 0;
  var count = 0;
  var cmd = '';
  var args = 0;
  var started = false;
  var outOfRange = false;
  void closeCmd() {
    if (cmd.isEmpty) return;
    final a = _arity[cmd.toUpperCase()]!;
    if (a == 0 ? args != 0 : (args == 0 || args % a != 0)) {
      throw const _Fail('badPath');
    }
  }

  while (i < d.length) {
    final ch = d[i];
    if (ch == ' ' || ch == ',' || ch == '\t' || ch == '\n' || ch == '\r') {
      i++;
      continue;
    }
    if (_letter.hasMatch(ch)) {
      final up = ch.toUpperCase();
      if (!_arity.containsKey(up)) throw const _Fail('badPath');
      if (!started && up != 'M') throw const _Fail('badPath');
      closeCmd();
      started = true;
      cmd = ch;
      args = 0;
      i++;
      continue;
    }
    final m = _numberAt.matchAsPrefix(d, i);
    if (m == null || cmd.isEmpty) throw const _Fail('badPath');
    if (double.parse(m[0]!).abs() > 1000) outOfRange = true;
    args++;
    count++;
    i += m[0]!.length;
  }
  if (!started) throw const _Fail('badPath');
  closeCmd();
  if (outOfRange) throw const _Fail('badNumber');
  return count;
}

bool _isControl(String s) =>
    s.runes.any((c) => c < 0x20 || c == 0x7f);

(double, double)? _widthPair(XmlElement root) {
  final a = root.getAttribute('data-kk-width-min');
  final b = root.getAttribute('data-kk-width-max');
  if (a == null && b == null) return null;
  if (a == null || b == null || !_number.hasMatch(a) || !_number.hasMatch(b)) {
    throw const _Fail('badMeta');
  }
  final lo = double.parse(a), hi = double.parse(b);
  if (!(lo > 0 && lo < hi && hi <= 200)) throw const _Fail('badMeta');
  return (lo, hi);
}

ToolIcon _read(String svg) {
  if (utf8.encode(svg).length > _maxBytes) throw const _Fail('tooBig');
  if (_doctype.hasMatch(svg)) throw const _Fail('forbiddenDoctype');
  final XmlElement root;
  try {
    root = XmlDocument.parse(svg).rootElement;
  } on Object {
    throw const _Fail('notXml');
  }
  if (root.name.local != 'svg' || root.name.namespaceUri != _svgNs) {
    throw const _Fail('notSvgRoot');
  }

  final ids = <String>{};
  final shapes = <ToolIconShape>[];
  var elements = 0, numbers = 0, drawn = 0;
  var titleLong = false;

  void walk(XmlElement el, int depth, ToolIconRole inherited) {
    final name = el.name.local;
    final isRoot = depth == 1;
    if (el.name.namespaceUri != _svgNs ||
        !_attrs.containsKey(name) ||
        (name == 'svg' && !isRoot)) {
      throw const _Fail('forbiddenElement');
    }
    final allowed = _attrs[name]!;
    for (final a in el.attributes) {
      if (!allowed.contains(a.name.qualified)) {
        throw const _Fail('forbiddenAttribute');
      }
    }
    for (final a in el.attributes) {
      if (_badValue.hasMatch(a.value)) throw const _Fail('forbiddenValue');
    }
    String? at(String n) => el.getAttribute(n);
    var role = inherited;
    ToolIconRole? own;
    if (name == 'rect') {
      for (final n in ['width', 'height']) {
        if (at(n) == null) throw const _Fail('badNumber');
      }
    }
    if (name == 'circle' && at('r') == null) throw const _Fail('badNumber');
    for (final n in ['x', 'y', 'width', 'height', 'cx', 'cy', 'r']) {
      final v = at(n);
      if (v == null) continue;
      final x = _num(v);
      if ((n == 'width' || n == 'height' || n == 'r') && !(x > 0)) {
        throw const _Fail('badNumber');
      }
    }
    var pathCount = 0;
    if (name == 'path') {
      final d = at('d');
      if (d == null) throw const _Fail('badPath');
      pathCount = _checkPath(d);
    }
    final id = at('id');
    if (id != null) {
      if (!_idRe.hasMatch(id) || ids.contains(id)) throw const _Fail('badId');
      ids.add(id);
      if (_roles.contains(id)) {
        own = ToolIconRole.values.byName(id);
      }
    }
    if (own == ToolIconRole.band && name != 'rect') {
      throw const _Fail('badRole');
    }
    if (own == ToolIconRole.grain && name != 'g' && name != 'circle') {
      throw const _Fail('badRole');
    }
    if (depth > _maxDepth) throw const _Fail('tooDeep');
    elements++;
    numbers += pathCount;
    if (elements > _maxElements || numbers > _maxPathNumbers) {
      throw const _Fail('tooMany');
    }
    if (own != null) role = own;

    double n(String k, [double def = 0]) => at(k) == null ? def : double.parse(at(k)!);
    if (name == 'path') {
      shapes.add(ToolIconPath(role, at('d')!.trim()));
    } else if (name == 'rect') {
      shapes.add(ToolIconRect(role, n('x'), n('y'), n('width'), n('height')));
    } else if (name == 'circle') {
      shapes.add(ToolIconCircle(role, n('cx'), n('cy'), n('r')));
    }
    if (name == 'path' || name == 'rect' || name == 'circle') drawn++;

    final isText = name == 'title' || name == 'desc';
    for (final node in el.children) {
      if (node is XmlElement) {
        if (name != 'svg' && name != 'g') throw const _Fail('forbiddenElement');
        walk(node, depth + 1, role);
      } else if (node is XmlText || node is XmlCDATA) {
        final t = node.value ?? '';
        if (isText) {
          if (t.length > 200) titleLong = true;
        } else if (t.trim().isNotEmpty) {
          throw const _Fail('forbiddenElement');
        }
      }
    }
  }

  walk(root, 1, ToolIconRole.outline);

  final vb = (root.getAttribute('viewBox') ?? '').trim();
  if (!_viewBoxes.contains(vb)) throw const _Fail('badViewBox');
  final name = root.getAttribute('data-kk-name');
  if (name != null && (name.length > 40 || _isControl(name))) {
    throw const _Fail('badMeta');
  }
  final pair = _widthPair(root);
  if (vb == '0 0 24 36' && pair == null) throw const _Fail('badMeta');
  if (titleLong) throw const _Fail('badMeta');
  if (drawn == 0) throw const _Fail('empty');
  return ToolIcon(
    viewBox: vb.split(' ').map(double.parse).toList(),
    name: name,
    widthMin: pair?.$1,
    widthMax: pair?.$2,
    shapes: shapes,
  );
}

/// `toolicon.validate`: `null` when the file is fine, else the error code.
String? validateToolIcon(String svg) {
  try {
    _read(svg);
    return null;
  } on _Fail catch (e) {
    return e.code;
  }
}

/// `toolicon.parse`: the icon, or `null` when the file fails the checks.
ToolIcon? parseToolIcon(String svg) {
  try {
    return _read(svg);
  } on _Fail {
    return null;
  }
}
