// Spec rules `layers.normalize`, `layers.composite`, `layers.ops` (spec/layers.md);
// ported from test/tools/layers.js. Pure, on page JSON maps.
import 'brush_advanced.dart' show brushBlends;
import 'link.dart' show regroupLinks;
import 'note.dart' show copyJsonValue;
import 'number.dart';

const maxLayers = 32;
const layerNameMax = 40;
const baseLayerId = 'base';

Map<String, dynamic> _baseLayer() => {
  'id': baseLayerId,
  'name': '',
  'visible': true,
  'opacity': 1,
  'blend': 'normal',
};

Map<String, dynamic> _readLayer(Map l) {
  final o = copyJsonValue(l) as Map<String, dynamic>;
  if (o['name'] is! String) o['name'] = '';
  if (o['visible'] is! bool) o['visible'] = true;
  final op = o['opacity'];
  o['opacity'] = op is num && op.isFinite
      ? round2(op.toDouble().clamp(0.0, 1.0))
      : 1;
  final b = o['blend'];
  if (b is! String || b == '') o['blend'] = 'normal';
  return o;
}

// A sticky note is on no layer: above them all, untouched by layer ops.
bool _sticky(Map e) => e['type'] == 'sticky';

bool _on(Map e, Object? layerId) => !_sticky(e) && e['layerId'] == layerId;

/// `layers.normalize`: a copy of [page] with a real layer list and every
/// element on an existing layer.
Map<String, dynamic> normalizeLayers(Map<String, dynamic> page) {
  final p = copyJsonValue(page) as Map<String, dynamic>;
  final seen = <String>{};
  final layers = <Map<String, dynamic>>[
    if (p['layers'] is List)
      for (final l in p['layers'] as List)
        if (l is Map && l['id'] is String && l['id'] != '' && seen.add(l['id'] as String))
          _readLayer(l),
  ];
  if (layers.length > maxLayers) layers.removeRange(maxLayers, layers.length);
  if (layers.isEmpty) layers.add(_baseLayer());
  p['layers'] = layers;
  final ids = {for (final l in layers) l['id']};
  p['elements'] = [
    for (final e in (p['elements'] as List? ?? const []))
      if (e is Map &&
          (_sticky(e) ||
              (e['layerId'] is String && ids.contains(e['layerId']))))
        e
      else
        {...(e as Map<String, dynamic>), 'layerId': layers[0]['id']},
  ];
  return p;
}

/// The layers a page has as drawn (not written): the stored list or the
/// implicit `base`.
List<Map<String, dynamic>> pageLayers(Map<String, dynamic> page) {
  final raw = page['layers'];
  if (raw is! List) return [_baseLayer()];
  return (normalizeLayers({
    'layers': raw,
    'elements': const [],
  })['layers'] as List).cast<Map<String, dynamic>>();
}

/// The layer id of [e] on a page with [layers] (bottom layer when unknown).
String layerOf(List<Map<String, dynamic>> layers, Map e) {
  final id = e['layerId'];
  return id is String && layers.any((l) => l['id'] == id)
      ? id
      : layers[0]['id'] as String;
}

/// True when a page needs no layer drawing: no `layers`, or one plain visible layer.
bool layersTrivial(Map<String, dynamic> page) {
  final raw = page['layers'];
  if (raw is! List) return true;
  final ls = pageLayers(page);
  return ls.length == 1 && _plain(ls[0]);
}

bool _plain(Map l) =>
    l['visible'] == true && l['opacity'] == 1 && (l['blend'] == 'normal');

/// The page layer `Blend` name as a layer draws it (unknown is normal).
String layerBlend(Map l) =>
    brushBlends.containsKey(l['blend']) ? l['blend'] as String : 'normal';

typedef LayerGroup = ({
  String layerId,
  double opacity,
  String blend,
  List<Object?> elements,
});

/// `layers.composite` over [els] (default the page's elements): groups bottom
/// to top, hidden and opacity-0 layers left out; each holds the elements
/// themselves, in array order.
List<LayerGroup> compositeGroups(Map<String, dynamic> page, [List? els]) {
  final layers = pageLayers(page);
  final all = els ?? page['elements'] as List;
  return [
    for (final l in layers)
      if (l['visible'] == true && (l['opacity'] as num) != 0)
        (
          layerId: l['id'] as String,
          opacity: (l['opacity'] as num).toDouble(),
          blend: layerBlend(l),
          elements: [
            for (final e in all)
              if (e is Map && !_sticky(e) && layerOf(layers, e) == l['id']) e,
          ],
        ),
  ];
}

/// Ids of the elements on a hidden layer (not hit by eraser, lasso, tap).
Set<String> hiddenLayerIds(Map<String, dynamic> page) {
  if (page['layers'] is! List) return const {};
  final layers = pageLayers(page);
  final hid = {
    for (final l in layers)
      if (l['visible'] != true) l['id'],
  };
  if (hid.isEmpty) return const {};
  return {
    for (final e in page['elements'] as List)
      if (e is Map && !_sticky(e) && hid.contains(layerOf(layers, e)))
        e['id'] as String,
  };
}

/// The layer new elements go on: [active] when it exists, else the top layer.
/// Null when the page has no stored `layers` (elements then carry no `layerId`).
String? targetLayerId(Map<String, dynamic> page, String? active) {
  if (page['layers'] is! List) return null;
  final ls = pageLayers(page);
  return ls.any((l) => l['id'] == active)
      ? active
      : ls.last['id'] as String;
}

class LayerResult {
  const LayerResult.ok(this.page, this.inverse, [this.warning, this.activeLayerId])
    : error = null;
  const LayerResult.error(String this.error)
    : page = null,
      inverse = null,
      warning = null,
      activeLayerId = null;
  final Map<String, dynamic>? page, inverse;
  final String? warning, error;

  /// `mergeDown` only: the layer the merge left (the new active layer).
  final String? activeLayerId;
}

const layerOpNames = {
  'addLayer',
  'deleteLayer',
  'renameLayer',
  'moveLayer',
  'setLayerVisible',
  'setLayerOpacity',
  'setLayerBlend',
  'duplicateLayer',
  'mergeDown',
  'moveElements',
  'restoreLayers',
};

int _len(String s) => s.runes.length;

/// `layers.ops`. [ctx]: `rev`, `now`, `editedBy`, `lastSeenRemoteSeq`, `ids`.
LayerResult applyLayerOpToPage(
  Map<String, dynamic> page,
  Map<String, dynamic> op, {
  required String rev,
  required String now,
  required String editedBy,
  required int lastSeenRemoteSeq,
  required List<String> ids,
}) {
  final before = normalizeLayers(page);
  final p = copyJsonValue(before) as Map<String, dynamic>;
  final layers = (p['layers'] as List).cast<Map<String, dynamic>>();
  var els = (p['elements'] as List).cast<Map<String, dynamic>>();
  int find(Object? id) => layers.indexWhere((l) => l['id'] == id);
  LayerResult fail(String e) => LayerResult.error(e);
  LayerResult done([String? warning, String? active]) {
    p['elements'] = els;
    final seq = (p['seq'] as num?) ?? 0;
    p['rev'] = rev;
    p['seq'] = (seq > lastSeenRemoteSeq ? seq.toInt() : lastSeenRemoteSeq) + 1;
    p['editedAt'] = now;
    p['editedBy'] = editedBy;
    return LayerResult.ok(p, {
      'op': 'restoreLayers',
      'layers': before['layers'],
      'elements': before['elements'],
    }, warning, active);
  }

  bool okId(Object? v) => v is String && v != '';
  bool okName(Object? v) => v == null || (v is String && _len(v) <= layerNameMax);
  final id = op['id'];
  final i = id == null ? -1 : find(id);
  switch (op['op']) {
    case 'addLayer':
      if (layers.length >= maxLayers) return fail('limit');
      if (!okId(id) || !okName(op['name'])) return fail('badValue');
      if (i >= 0) return fail('duplicateId');
      final at = op['above'] == null ? layers.length : find(op['above']) + 1;
      if (op['above'] != null && at == 0) return fail('notFound');
      layers.insert(at, {
        'id': id,
        'name': op['name'] ?? '',
        'visible': true,
        'opacity': 1,
        'blend': 'normal',
      });
      return done();
    case 'deleteLayer':
      if (i < 0) return fail('notFound');
      if (layers.length == 1) return fail('lastLayer');
      layers.removeAt(i);
      els = [for (final e in els) if (!_on(e, id)) e];
      return done();
    case 'renameLayer':
      if (i < 0) return fail('notFound');
      final n = op['name'];
      if (n is! String || _len(n) > layerNameMax) return fail('badValue');
      layers[i]['name'] = n;
      return done();
    case 'moveLayer':
      if (i < 0) return fail('notFound');
      final x = op['index'];
      if (x is! num || x != x.truncateToDouble() || x < 0 || x >= layers.length) {
        return fail('badValue');
      }
      layers.insert(x.toInt(), layers.removeAt(i));
      return done();
    case 'setLayerVisible':
      if (i < 0) return fail('notFound');
      if (op['visible'] is! bool) return fail('badValue');
      layers[i]['visible'] = op['visible'];
      return done();
    case 'setLayerOpacity':
      if (i < 0) return fail('notFound');
      final o = op['opacity'];
      if (o is! num || !(o >= 0 && o <= 1)) return fail('badValue');
      layers[i]['opacity'] = round2(o.toDouble());
      return done();
    case 'setLayerBlend':
      if (i < 0) return fail('notFound');
      if (!brushBlends.containsKey(op['blend'])) return fail('badValue');
      layers[i]['blend'] = op['blend'];
      return done();
    case 'duplicateLayer':
      if (i < 0) return fail('notFound');
      if (layers.length >= maxLayers) return fail('limit');
      final nid = op['newId'];
      if (!okId(nid) || !okName(op['name'])) return fail('badValue');
      if (find(nid) >= 0) return fail('duplicateId');
      final mine = [for (final e in els) if (_on(e, id)) e];
      if (ids.length < mine.length) return fail('badValue');
      final copies = [
        for (var k = 0; k < mine.length; k++)
          {
            ...(copyJsonValue(mine[k]) as Map<String, dynamic>),
            'id': ids[k],
            'layerId': nid,
          },
      ];
      regroupLinks(copies);
      layers.insert(i + 1, {
        ...(copyJsonValue(layers[i]) as Map<String, dynamic>),
        'id': nid,
        'name': op['name'] ?? layers[i]['name'],
      });
      els = [...els, ...copies];
      return done();
    case 'mergeDown':
      if (i < 0) return fail('notFound');
      if (i == 0) return fail('bottom');
      final up = layers[i], low = layers[i - 1];
      final visual =
          up['visible'] != low['visible'] ||
          up['opacity'] != low['opacity'] ||
          up['blend'] != low['blend'];
      final slots = [
        for (var k = 0; k < els.length; k++)
          if (_on(els[k], up['id']) || _on(els[k], low['id'])) k,
      ];
      final moved = [
        for (final e in els) if (_on(e, low['id'])) e,
        for (final e in els)
          if (_on(e, up['id'])) {...e, 'layerId': low['id']},
      ];
      els = [...els];
      for (var n = 0; n < slots.length; n++) {
        els[slots[n]] = moved[n];
      }
      layers.removeAt(i);
      return done(visual ? 'visualChange' : null, low['id'] as String);
    case 'moveElements':
      final to = find(op['layerId']);
      if (to < 0) return fail('notFound');
      if (op['ids'] is! List) return fail('badValue');
      final want = {...(op['ids'] as List)};
      final hit = [
        for (final e in els) if (!_sticky(e) && want.contains(e['id'])) e,
      ];
      if (hit.isEmpty) return fail('notFound');
      els = [
        for (final e in els) if (_sticky(e) || !want.contains(e['id'])) e,
        for (final e in hit) {...e, 'layerId': op['layerId']},
      ];
      return done();
    case 'restoreLayers':
      p['layers'] = copyJsonValue(op['layers']);
      els = (copyJsonValue(op['elements']) as List).cast<Map<String, dynamic>>();
      return done();
    default:
      return fail('unknownOp');
  }
}
