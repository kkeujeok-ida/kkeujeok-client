// pen.splitRead / pen.splitOps (spec/toolbar-split.md). The state keeps its
// stored JSON shape: `{pens, selected, colors: {pen, highlighter}}`.

import 'brush.dart';
import 'note.dart' show copyJsonValue;
import 'pen.dart';
import 'pen_palette.dart';

const maxSplitPens = 12, maxSplitColors = 8;

final _hex = RegExp(r'^#[0-9a-fA-F]{6}$');
bool _isHex(Object? v) => v is String && _hex.hasMatch(v);
bool _isIndex(Object? v, int length) =>
    v is num && v == v.truncate() && v >= 0 && v < length;
double _round(num v, int k) => (v * k + 0.5 + 1e-9).floorToDouble() / k;

double _fitWidth(String tool, num v) {
  final (lo, hi) = penWidthRange(tool);
  return _round(v, 10).clamp(lo, hi).toDouble();
}

Map<String, dynamic> _newPen(String tool, String color) {
  final d = defaultPenOf(tool);
  final widths = [
    for (final f in const [0.5, 1, 2]) _fitWidth(tool, d.width * f),
  ];
  return {
    'tool': tool,
    'color': color,
    'width': widths[1],
    'usePressure': d.usePressure,
    'widths': widths,
    'widthIndex': 1,
  };
}

Map<String, dynamic> _readPen(Map p) {
  final tool = p['tool'] as String;
  final (lo, hi) = penWidthRange(tool);
  final w = p['widths'];
  final widths =
      w is List &&
          w.length == 3 &&
          w.every((x) => x is num && x >= lo && x <= hi)
      ? [...w]
      : _newPen(tool, '')['widths'] as List;
  final at = _isIndex(p['widthIndex'], 3)
      ? (p['widthIndex'] as num).toInt()
      : 1;
  final brush = p['brush'], market = p['market'];
  return {
    'tool': tool,
    'color': (p['color'] as String).toLowerCase(),
    'width': widths[at],
    'usePressure': p['usePressure'],
    if (brush is Map && brush.isNotEmpty) 'brush': brush,
    if (p['lineMode'] == true) 'lineMode': true,
    if (market is String && market.isNotEmpty) 'market': market,
    'widths': widths,
    'widthIndex': at,
  };
}

/// [stored] is any JSON value; [palette] is the device palette per family.
Map<String, dynamic> readSplitPens(
  Object? stored,
  Map<String, List<String>> palette,
) {
  final s = stored is Map ? stored : const {};
  final sc = s['colors'] is Map ? s['colors'] as Map : const {};
  List<String> colorsOf(String family) {
    final list = sc[family];
    if (list is List &&
        list.isNotEmpty &&
        list.length <= maxSplitColors &&
        list.every(_isHex)) {
      final low = [for (final c in list) (c as String).toLowerCase()];
      if (low.toSet().length == low.length) return low;
    }
    return palette[family]!.take(3).toList();
  }

  final colors = {
    for (final f in const ['pen', 'highlighter']) f: colorsOf(f),
  };
  final list = s['pens'];
  final valid =
      list is List &&
      list.isNotEmpty &&
      list.length <= maxSplitPens &&
      list.every(
        (p) =>
            p is Map &&
            penTools.contains(p['tool']) &&
            _isHex(p['color']) &&
            p['usePressure'] is bool,
      );
  final pens = valid
      ? [for (final p in list) _readPen(p as Map)]
      : [
          for (final t in const ['pen', 'fountain', 'highlighter'])
            _newPen(t, colors[paletteFamily(t)]!.first),
        ];
  return {
    'pens': pens,
    'selected': _isIndex(s['selected'], pens.length)
        ? (s['selected'] as num).toInt()
        : 0,
    'colors': colors,
  };
}

/// A new state with [op] done; an op that cannot be done changes nothing.
Map<String, dynamic> applySplitOp(
  Map<String, dynamic> state,
  Map<String, Object?> op,
) {
  final next = copyJsonValue(state) as Map<String, dynamic>;
  final pens = next['pens'] as List;
  var selected = next['selected'] as int;
  final pen = pens[selected] as Map;
  final tool = pen['tool'] as String;
  final colors = next['colors'] as Map;
  final cells = colors[paletteFamily(tool)] as List;
  final i = op['index'], value = op['value'], hex = op['color'];
  final kind = op['tool'];
  switch (op['type']) {
    case 'selectPen':
      if (_isIndex(i, pens.length)) selected = (i as num).toInt();
    case 'selectColor':
      if (_isIndex(i, cells.length)) pen['color'] = cells[(i as num).toInt()];
    case 'addColor':
      if (!_isHex(hex)) break;
      final c = (hex as String).toLowerCase();
      if (!cells.contains(c)) {
        if (cells.length >= maxSplitColors) break;
        cells.add(c);
      }
      pen['color'] = c;
    case 'editColor':
      if (!_isIndex(i, cells.length) || !_isHex(hex)) break;
      final c = (hex as String).toLowerCase();
      if (!cells.contains(c)) cells[(i as num).toInt()] = c;
      pen['color'] = c;
    case 'deleteColor':
      if (cells.length <= 1 || !_isIndex(i, cells.length)) break;
      final at = (i as num).toInt();
      final gone = cells.removeAt(at);
      if (pen['color'] == gone) {
        pen['color'] = cells[at.clamp(0, cells.length - 1)];
      }
    case 'selectWidth':
      if (!_isIndex(i, 3)) break;
      pen['widthIndex'] = (i as num).toInt();
      pen['width'] = (pen['widths'] as List)[i.toInt()];
    case 'editWidth':
      if (value is! num || !value.isFinite) break;
      final w = _fitWidth(tool, value);
      pen['widths'] = [...pen['widths'] as List]
        ..[pen['widthIndex'] as int] = w;
      pen['width'] = w;
    case 'setOpacity':
      if (paletteFamily(tool) == 'highlighter' ||
          value is! num ||
          !value.isFinite) {
        break;
      }
      final v = _round(value.clamp(0.05, 1), 100);
      final brush = <String, Object?>{...?pen['brush'] as Map?};
      if (v == brushResolve(tool, null).opacity) {
        brush.remove('opacity');
      } else {
        brush['opacity'] = v;
      }
      brush.isEmpty ? pen.remove('brush') : pen['brush'] = brush;
    case 'addPen':
      if (pens.length >= maxSplitPens || !penTools.contains(kind)) break;
      final k = kind as String;
      pens.add(_newPen(k, (colors[paletteFamily(k)] as List).first as String));
      selected = pens.length - 1;
    case 'deletePen':
      if (pens.length <= 1 || !_isIndex(i, pens.length)) break;
      final at = (i as num).toInt();
      pens.removeAt(at);
      if (at < selected) {
        selected -= 1;
      } else if (at == selected) {
        selected = at.clamp(0, pens.length - 1);
      }
    case 'setKind':
      if (!penTools.contains(kind)) break;
      final k = kind as String;
      if (k != tool) {
        final to = colors[paletteFamily(k)] as List;
        final keep =
            paletteFamily(k) == paletteFamily(tool) ||
            to.contains(pen['color']);
        pen.addAll(_newPen(k, (keep ? pen['color'] : to.first) as String));
      }
      pen.remove('brush');
      pen.remove('market');
  }
  next['selected'] = selected;
  return next;
}

/// A split pen as the editor and the toolbar use a pen.
Pen splitPenOf(Map p) => Pen(
  tool: p['tool'] as String,
  color: p['color'] as String,
  width: (p['width'] as num).toDouble(),
  usePressure: p['usePressure'] as bool,
  brush: (p['brush'] as Map?)?.cast<String, Object?>(),
  lineMode: p['lineMode'] == true,
  market: p['market'] as String?,
);
