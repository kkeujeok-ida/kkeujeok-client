import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/layers.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/history.dart';
import 'package:kkeujeok/ops/ops.dart';

// Story 37.2/37.8: layer ops through the note history, the hidden-layer erase
// rule and the composite grouping (spec/layers.md).
Ctx _ctx([List<String> ids = const []]) => Ctx(
  rev: 'r${ids.length}',
  now: '2026-11-20T00:00:00.000Z',
  editedBy: 'T',
  ids: ids,
);

Map<String, dynamic> _stroke(String id, [String? layer]) => {
  'id': id,
  'type': 'stroke',
  'tool': 'pen',
  'color': '#000000',
  'width': 3,
  'usePressure': false,
  'points': [
    [0, 0, 0.5, 0],
    [50, 0, 0.5, 10],
  ],
  'layerId': ?layer,
};

Note _note() => Note.parse({
  'formatVersion': 4,
  'noteId': 'n',
  'meta': {'title': 't'},
  'metaRev': 'm',
  'metaSeq': 1,
  'orderRev': 'o',
  'orderSeq': 1,
  'pages': [
    {
      'id': 'p',
      'width': 595,
      'height': 842,
      'background': 'plain',
      'rev': 'r0',
      'seq': 1,
      'editedAt': '2026-11-19T00:00:00.000Z',
      'editedBy': 'T',
      'elements': [_stroke('a'), _stroke('b')],
    },
  ],
}).note!;

void main() {
  test('layer ops and move are one undo step each; undo/redo round-trip', () {
    final h = History(_note());
    expect(
      h.doOp({'op': 'addLayer', 'pageId': 'p', 'id': 'L2'}, _ctx()),
      isNull,
    );
    expect(
      h.doOp({
        'op': 'moveElements',
        'pageId': 'p',
        'ids': ['a'],
        'layerId': 'L2',
      }, _ctx()),
      isNull,
    );
    final page = h.note.pages.first;
    expect(
      [for (final e in page['elements'] as List) (e as Map)['layerId']],
      ['base', 'L2'],
    );
    expect(h.undoDepth, 2);
    expect(h.undo(_ctx()), isNull);
    expect(h.undo(_ctx()), isNull);
    // Undoing the first op leaves the implicit base layer in the file.
    expect(
      [for (final l in h.note.pages.first['layers'] as List) (l as Map)['id']],
      ['base'],
    );
    expect(h.redo(_ctx()), isNull);
    expect((h.note.pages.first['layers'] as List).length, 2);
  });

  test('composite drops hidden layers and groups in layer order', () {
    final h = History(_note())
      ..doOp({'op': 'addLayer', 'pageId': 'p', 'id': 'L2'}, _ctx())
      ..doOp({
        'op': 'moveElements',
        'pageId': 'p',
        'ids': ['a'],
        'layerId': 'L2',
      }, _ctx());
    var g = compositeGroups(h.note.pages.first);
    expect([for (final x in g) x.layerId], ['base', 'L2']);
    expect([for (final e in g[0].elements) (e as Map)['id']], ['b']);
    h.doOp({
      'op': 'setLayerVisible',
      'pageId': 'p',
      'id': 'L2',
      'visible': false,
    }, _ctx());
    g = compositeGroups(h.note.pages.first);
    expect([for (final x in g) x.layerId], ['base']);
    expect(hiddenLayerIds(h.note.pages.first), {'a'});
  });

  test('eraser does not hit an element on a hidden layer', () {
    final h = History(_note())
      ..doOp({'op': 'addLayer', 'pageId': 'p', 'id': 'L2'}, _ctx())
      ..doOp({
        'op': 'moveElements',
        'pageId': 'p',
        'ids': ['a'],
        'layerId': 'L2',
      }, _ctx())
      ..doOp({
        'op': 'setLayerVisible',
        'pageId': 'p',
        'id': 'L2',
        'visible': false,
      }, _ctx());
    h.doOp({
      'op': 'eraseStrokes',
      'pageId': 'p',
      'path': [
        [0, 0],
        [50, 0],
      ],
      'width': 10,
    }, _ctx());
    expect([
      for (final e in h.note.pages.first['elements'] as List) (e as Map)['id'],
    ], ['a']);
  });
}
