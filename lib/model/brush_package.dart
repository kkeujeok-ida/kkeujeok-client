// Spec rule `brush.advanced.package` (spec/brush-advanced.md): the brush file
// `.kkjbrush` (gzip of UTF-8 JSON) check on import and build on export. Pure.
import 'brush_advanced.dart';

const brushFileFormat = 'kkeujeok-brush';
const brushFileMaxBytes = 8388608;
const brushFileMaxAssets = 4;

/// The sorted, unique assets [brush] names.
List<String> brushFileRefs(Object? brush) =>
    brushAssetRefs(brush).toSet().toList()..sort();

/// Facts of one entry of `assets`, from its decoded bytes (null: undecodable).
typedef BrushAssetFacts = ({
  String sha256,
  String head,
  int size,
  int width,
  int height,
});

/// `fn: check`. [container] is `ok`, `notGzip` or `notJson`.
Map<String, Object?> brushPackageCheck({
  required String container,
  required int gzipSize,
  required Object? json,
  required Map<String, BrushAssetFacts?> facts,
}) {
  Map<String, Object?> fail(String e, [Map<String, Object?> x = const {}]) => {
    'ok': false,
    'error': e,
    ...x,
  };
  if (gzipSize > brushFileMaxBytes) return fail('tooLarge');
  if (container == 'notGzip') return fail('notGzip');
  if (container == 'notJson') return fail('notJson');
  if (json is! Map || json['format'] != brushFileFormat) {
    return fail('wrongFormat');
  }
  if (json['version'] != 1) return fail('unsupportedVersion');
  final tool = json['tool'];
  if (tool is! String || tool.isEmpty) return fail('badTool');
  final name = json['name'];
  if (json.containsKey('name') && (name is! String || name.length > 64)) {
    return fail('badName');
  }
  final brush = json['brush'];
  if (brush is! Map) return fail('badBrush');
  final assets = json.containsKey('assets') ? json['assets'] : const {};
  if (assets is! Map) return fail('badAssets');
  if (assets.length > brushFileMaxAssets) return fail('tooManyAssets');
  final refs = brushFileRefs(brush);
  for (final h in refs) {
    if (!assets.containsKey(h)) return fail('assetMissing', {'asset': h});
    final f = facts[h];
    if (assets[h] is! String || f == null)
      return fail('badAssets', {'asset': h});
    if (f.sha256 != h) return fail('hashMismatch', {'asset': h});
    final r = brushAssetAccept(f.head, f.size, f.width, f.height);
    if (r['error'] != null) {
      return fail('assetRejected', {'asset': h, 'reason': r['error']});
    }
  }
  return {
    'ok': true,
    'tool': tool,
    'name': name,
    'brush': brush,
    'assets': refs,
  };
}

/// `fn: build`: `{json}` or `{error: assetMissing, asset}`. [assets] maps a
/// hash to the base64 of its stored bytes.
Map<String, Object?> brushPackageBuild({
  String? name,
  required String tool,
  required Object? brush,
  required Map<String, String> assets,
}) {
  final out = <String, Object?>{};
  for (final h in brushFileRefs(brush)) {
    final b = assets[h];
    if (b == null) return {'error': 'assetMissing', 'asset': h};
    out[h] = b;
  }
  return {
    'json': {
      'format': brushFileFormat,
      'version': 1,
      'name': ?name,
      'tool': tool,
      'brush': brush,
      'assets': out,
    },
  };
}
