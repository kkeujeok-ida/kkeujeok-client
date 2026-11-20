import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/ops.dart';

// Story 35.9: addFill and the ops a fill takes part in (spec/fill.md).
const _ctx = Ctx(rev: 'r2', now: '2026-11-20T00:00:00.000Z', editedBy: 'T');

Map<String, dynamic> _fill() => {
  'id': 'f1',
  'type': 'fill',
  'color': '#e03131',
  'tolerance': 16,
  'path': [
    [
      [10, 10],
      [40, 10],
      [40, 30.123],
      [10, 30],
    ],
  ],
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
      'rev': 'r1',
      'seq': 1,
      'editedAt': '2026-11-19T00:00:00.000Z',
      'editedBy': 'T',
      'elements': [],
    },
  ],
}).note!;

List els(Note n) => n.pages.first['elements'] as List;

void main() {
  test('addFill rounds, one undo step removes it, redo restores', () {
    final r = applyOp(_note(), {
      'op': 'addFill',
      'pageId': 'p',
      'fill': _fill(),
    }, _ctx);
    expect(r.error, isNull);
    expect((els(r.note!).single as Map)['path'][0][2], [40, 30.12]);
    final u = applyOp(r.note!, r.inverse!, _ctx);
    expect(els(u.note!), isEmpty);
    final again = applyOp(u.note!, u.inverse!, _ctx);
    expect(els(again.note!).single['id'], 'f1');
  });

  test('invalid fill is refused', () {
    final bad = _fill()..['path'] = [
      [
        [1, 2],
      ],
    ];
    expect(
      applyOp(_note(), {'op': 'addFill', 'pageId': 'p', 'fill': bad}, _ctx)
          .error,
      'invalidFill',
    );
  });

  test('eraser removes a fill whole; move shifts every point', () {
    var n = applyOp(_note(), {
      'op': 'addFill',
      'pageId': 'p',
      'fill': _fill(),
    }, _ctx).note!;
    final moved = applyOp(n, {
      'op': 'move',
      'pageId': 'p',
      'ids': ['f1'],
      'dx': 5,
      'dy': 1,
    }, _ctx).note!;
    expect((els(moved).single as Map)['path'][0][0], [15, 11]);
    for (final op in ['eraseStrokes', 'erasePartial']) {
      final r = applyOp(n, {
        'op': op,
        'pageId': 'p',
        'path': [
          [20, 20],
        ],
        'width': 10,
      }, Ctx(now: _ctx.now, editedBy: 'T', rev: 'r3', ids: const ['a', 'b']));
      expect(els(r.note!), isEmpty, reason: op);
    }
    n = applyOp(n, {
      'op': 'eraseStrokes',
      'pageId': 'p',
      'path': [
        [100, 100],
      ],
      'width': 10,
    }, _ctx).note!;
    expect(els(n), hasLength(1)); // outside the polygon: kept
  });

  test('a fill in a version 3 file is unreadable', () {
    final j = _note().copyJson()..['formatVersion'] = 3;
    ((j['pages'] as List).first as Map)['elements'] = [_fill()];
    expect(Note.parse(j).status, ReadStatus.unreadable);
  });
}
