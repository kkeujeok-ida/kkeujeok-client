import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/export/export_rules.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/storage/asset_store.dart';
import 'package:kkeujeok/storage/brush_file.dart';
import 'package:kkeujeok/storage/note_data.dart';

Map<String, dynamic> _note(
  Map<String, dynamic>? brush, [
  String tool = 'pen',
]) => {
  'formatVersion': 4,
  'id': 'n',
  'meta': {'title': 't'},
  'pages': [
    {
      'id': 'p',
      'width': 100,
      'height': 100,
      'elements': [
        {
          'type': 'stroke',
          'id': 's',
          'tool': tool,
          'color': '#000000',
          'width': 2,
          'points': [
            [10, 10, 0.5, 0],
            [50, 50, 0.5, 10],
          ],
          'brush': ?brush,
        },
      ],
    },
  ],
};

String _kind(Map<String, dynamic>? brush, [String tool = 'pen']) {
  final r = exportPlan(Note.trusted(_note(brush, tool)), {
    'mode': 'all',
  }, const []);
  return (((r['pages'] as List).first as Map)['elements'] as List).first['kind']
      as String;
}

void main() {
  test('export: blend, tip or texture make a raster page', () {
    expect(_kind(null), 'pen');
    expect(_kind({'blend': 'normal'}), 'pen');
    expect(_kind({'blend': 'Multiply'}), 'pen'); // unknown: drawn normal
    expect(_kind({'blend': 'multiply'}), 'raster');
    expect(
      _kind({
        'tip': {'asset': 'a' * 64},
      }),
      'raster',
    );
    expect(_kind({'texture': 'asset:${'b' * 64}'}), 'raster');
    expect(_kind({'blend': 'screen'}, 'highlighter'), 'highlighter');
  });

  test('brush file: round trip and rejections', () async {
    final dir = Directory.systemTemp.createTempSync('kkjbrush');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = AssetStore(NoteData(() async => dir));
    final bytes = await buildBrushFile(
      name: 'Chalk',
      tool: 'pen',
      brush: {'blend': 'screen', 'spacing': 0.3},
      store: store,
    );
    final r = await importBrushFile(bytes!, store);
    expect(r.error, isNull);
    expect(r.name, 'Chalk');
    expect(r.brush, {'blend': 'screen', 'spacing': 0.3});
    // a named asset that is not on the device cannot be exported
    expect(
      await buildBrushFile(
        tool: 'pen',
        brush: {
          'tip': {'asset': 'a' * 64},
        },
        store: store,
      ),
      isNull,
    );
    expect(
      (await importBrushFile([1, 2, 3], store)).error!['error'],
      'notGzip',
    );
    final newer = gzip.encode(
      utf8.encode(
        jsonEncode({
          'format': 'kkeujeok-brush',
          'version': 2,
          'tool': 'pen',
          'brush': {},
        }),
      ),
    );
    expect(
      (await importBrushFile(newer, store)).error!['error'],
      'unsupportedVersion',
    );
  });
}
