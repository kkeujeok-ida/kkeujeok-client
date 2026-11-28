import 'dart:io';
import 'dart:typed_data';

import '../model/canvas_rules.dart' show canvasGround, canvasMaxExportPixels;
import 'page_raster.dart';

/// spec/canvas.md canvas.exportSize: `{pixelWidth, pixelHeight, alpha}` or
/// `{error}` (`invalidScale`, `exportTooLarge`).
Map<String, Object?> canvasExportSize(
  num width,
  num height,
  Object? scale,
  Object? background,
) {
  if (scale != 1 && scale != 2) return {'error': 'invalidScale'};
  final s = scale as int;
  final w = width.toInt() * s, h = height.toInt() * s;
  if (w * h > canvasMaxExportPixels) return {'error': 'exportTooLarge'};
  return {
    'pixelWidth': w,
    'pixelHeight': h,
    'alpha': background == 'transparent',
  };
}

/// Writes the PNG of the canvas page of [note] at [scale] into [dir] and
/// returns the file. Throws [CanvasExportTooLarge] (nothing written) when the
/// size is over the limit or the device cannot draw it.
Future<File> exportCanvasPng(
  Map<String, dynamic> note, {
  required int scale,
  required bool background,
  required Directory dir,
  required Future<Uint8List?> Function(String hash) readAsset,
}) async {
  final src = (note['pages'] as List).first as Map<String, dynamic>;
  // The ground is white or left out; the file's background is not used.
  final page = canvasGround(src, ground: background);
  final size = canvasExportSize(
    page['width'] as num,
    page['height'] as num,
    scale,
    page['background'],
  );
  if (size['error'] != null) throw CanvasExportTooLarge();
  final bytes = await renderPageRaster(
    page,
    size['pixelWidth'] as int,
    size['pixelHeight'] as int,
    readAsset: readAsset,
    scale: scale.toDouble(),
    png: true,
    stickyMarks: false,
  );
  if (bytes == null) throw CanvasExportTooLarge();
  await dir.create(recursive: true);
  final title = '${note['meta']?['title'] ?? 'canvas'}'.replaceAll(
    RegExp(r'[\/:*?"<>|]'),
    '_',
  );
  final file = File('${dir.path}${Platform.pathSeparator}$title@${scale}x.png');
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

class CanvasExportTooLarge implements Exception {}
