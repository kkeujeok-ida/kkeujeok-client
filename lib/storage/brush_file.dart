import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../model/brush_advanced.dart';
import '../model/brush_package.dart';
import 'asset_store.dart';

/// Brush file `.kkjbrush` I/O (spec `brush.advanced.package`): gzip of UTF-8
/// JSON with the settings and the stored bytes of the images the brush names.

/// `{error, asset?, reason?}` or the checked brush. A rejected file changes
/// nothing: assets are written only after every entry passed.
typedef BrushFileResult = ({
  Map<String, Object?>? error,
  String? tool,
  String? name,
  Map<String, Object?>? brush,
  List<String> assets,
});

BrushFileResult _fail(Map<String, Object?> e) =>
    (error: e, tool: null, name: null, brush: null, assets: const []);

String _hex(List<int> b) =>
    [for (final x in b.take(12)) x.toRadixString(16).padLeft(2, '0')].join();

/// The gzip bytes of the brush file, or null when a named asset is not on
/// this device.
Future<List<int>?> buildBrushFile({
  String? name,
  required String tool,
  required Map<String, Object?> brush,
  required AssetStore store,
}) async {
  final assets = <String, String>{};
  for (final h in brushFileRefs(brush)) {
    final b = await store.read(h);
    if (b == null) return null;
    assets[h] = base64.encode(b);
  }
  final r = brushPackageBuild(
    name: name,
    tool: tool,
    brush: brush,
    assets: assets,
  );
  final json = r['json'];
  return json == null ? null : gzip.encode(utf8.encode(jsonEncode(json)));
}

class _Chunks implements Sink<List<int>> {
  _Chunks(this.onChunk);
  final void Function(List<int>) onChunk;

  @override
  void add(List<int> chunk) => onChunk(chunk);

  @override
  void close() {}
}

/// gunzip that stops past [max] bytes (null), so a gzip bomb is not held in
/// memory; throws on bytes that are not gzip.
List<int>? _gunzip(List<int> bytes, int? max) {
  if (max == null) return gzip.decode(bytes);
  final out = BytesBuilder();
  var over = false;
  try {
    gzip.decoder.startChunkedConversion(
        _Chunks((chunk) {
          out.add(chunk);
          if (out.length > max) {
            over = true;
            throw const FormatException('too large');
          }
        }),
      )
      ..add(bytes)
      ..close();
  } catch (_) {
    if (!over) rethrow;
  }
  return over ? null : out.takeBytes();
}

/// The input of the `check` rules from the bytes of a brush file; stores
/// nothing. `unpackedSize` is `maxRaw + 1` past the cap.
Future<
  ({
    String container,
    int gzipSize,
    int unpackedSize,
    Object? json,
    Map<String, BrushAssetFacts?> facts,
    Map<String, List<int>> data,
    Set<String> blank,
  })
>
readBrushFile(List<int> bytes, {int? maxRaw}) async {
  var container = 'ok';
  Object? json;
  var unpackedSize = 0;
  if (bytes.length <= brushFileMaxBytes) {
    try {
      final raw = _gunzip(bytes, maxRaw);
      unpackedSize = raw?.length ?? maxRaw! + 1;
      try {
        if (raw == null) throw const FormatException('too large');
        json = jsonDecode(utf8.decode(raw));
      } catch (_) {
        container = 'notJson';
      }
    } catch (_) {
      container = 'notGzip';
    }
  }
  final assets = json is Map && json['assets'] is Map
      ? json['assets'] as Map
      : const {};
  final facts = <String, BrushAssetFacts?>{};
  final decoded = <String, List<int>>{};
  final blank = <String>{};
  if (container == 'ok' && assets.length <= brushFileMaxAssets) {
    for (final e in assets.entries) {
      final k = e.key;
      if (k is! String || e.value is! String) continue;
      List<int> b;
      try {
        b = base64.decode(e.value as String);
      } catch (_) {
        facts[k] = null;
        continue;
      }
      var w = 0, h = 0;
      final head = _hex(b);
      // The size checks come first: a huge or foreign file is not decoded.
      if (brushAssetAccept(head, b.length, 1, 1)['error'] == null) {
        try {
          final codec = await ui.instantiateImageCodec(Uint8List.fromList(b));
          final img = (await codec.getNextFrame()).image;
          codec.dispose();
          w = img.width;
          h = img.height;
          if (w <= brushAssetMaxSide && h <= brushAssetMaxSide) {
            final raw = await img.toByteData(
              format: ui.ImageByteFormat.rawStraightRgba,
            );
            if (raw == null ||
                brushAssetAlpha(raw.buffer.asUint8List()) == null) {
              blank.add(k);
            }
          }
          img.dispose();
        } catch (_) {}
      }
      decoded[k] = b;
      facts[k] = (
        sha256: AssetStore.sha256Hex(b),
        head: head,
        size: b.length,
        width: w,
        height: h,
      );
    }
  }
  return (
    container: container,
    gzipSize: bytes.length,
    unpackedSize: unpackedSize,
    json: json,
    facts: facts,
    data: decoded,
    blank: blank,
  );
}

/// Checks [bytes] as a brush file and, when it passes, stores its assets.
Future<BrushFileResult> importBrushFile(
  List<int> bytes,
  AssetStore store,
) async {
  final read = await readBrushFile(bytes);
  final facts = read.facts, data = read.data;
  final blank = read.blank;
  final r = brushPackageCheck(
    container: read.container,
    gzipSize: read.gzipSize,
    json: read.json,
    facts: facts,
  );
  if (r['ok'] != true) return _fail(r);
  final refs = (r['assets'] as List).cast<String>();
  for (final h in refs) {
    if (blank.contains(h)) {
      return _fail({
        'ok': false,
        'error': 'assetRejected',
        'asset': h,
        'reason': 'blank',
      });
    }
  }
  try {
    for (final h in refs) {
      final ext = brushAssetAccept(
        facts[h]!.head,
        facts[h]!.size,
        facts[h]!.width,
        facts[h]!.height,
      )['ext']!;
      await store.write(data[h]!, ext);
    }
  } catch (_) {
    return _fail({'ok': false, 'error': 'storeFailed'});
  }
  return (
    error: null,
    tool: r['tool'] as String,
    name: r['name'] as String?,
    brush: (r['brush'] as Map).cast<String, Object?>(),
    assets: refs,
  );
}
