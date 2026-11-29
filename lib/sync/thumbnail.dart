import 'dart:typed_data';
import 'dart:ui' as ui;

import '../export/page_raster.dart' show StaticImages;
import '../model/note.dart' show isCustomBackground;
import '../render/asset_images.dart';
import '../render/page_painter.dart';

/// The first page as a PNG of [width] x [height] pixels, with its background
/// and every element (spec `drive-layout` "Library list summary"). Null when
/// it cannot be drawn. [readAsset] gives the bytes of a custom paper that is on
/// this device (never fetched); without them the page is plain.
Future<List<int>?> renderThumbnail(
  Map<String, dynamic> page,
  int width,
  int height, {
  Future<List<int>?> Function(String hash)? readAsset,
}) async {
  ui.Image? paper;
  try {
    final bg = page['background'];
    final hash = isCustomBackground(bg) ? (bg as Map)['asset'] as String : null;
    if (hash != null) {
      try {
        final b = await readAsset?.call(hash);
        if (b != null) {
          final codec = await customPaperCodec(Uint8List.fromList(b));
          paper = (await codec.getNextFrame()).image;
          codec.dispose();
          await prepareGround(paper);
        }
      } catch (_) {} // undecodable: plain
    }
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final cache = StrokePathCache();
    PagePainter(
      page: page,
      cache: cache,
      images: hash == null ? null : StaticImages({hash: ?paper}),
      invert: false, // the uploaded thumbnail keeps the original colors
    ).paint(canvas, ui.Size(width.toDouble(), height.toDouble()));
    cache.dispose(); // no texture is ready in one paint: drop the queued builds
    final image = await recorder.endRecording().toImage(width, height);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  } catch (_) {
    return null;
  } finally {
    invertedGround(paper)?.dispose();
    paper?.dispose();
  }
}
