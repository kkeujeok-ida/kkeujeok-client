// Promo photos are shrunk before sending (spec/market.md): at most 500 KB,
// sides 64..4096. Pure Dart, so it runs in `compute`, off the UI thread.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../model/custom_rules.dart';

const marketPhotoMaxBytes = 512000;

/// image 4.8.0 composites a gray (or gray + alpha) source as red: spread the
/// gray over RGB first.
img.Image _colored(img.Image source) {
  if (source.hasPalette || source.numChannels > 2) return source;
  final out = img.Image(
    width: source.width,
    height: source.height,
    numChannels: 4,
  );
  final scale = 255 / source.maxChannelValue;
  for (final p in source) {
    final gray = (p.r * scale).round();
    final alpha = source.numChannels == 2 ? (p.g * scale).round() : 255;
    out.setPixelRgba(p.x, p.y, gray, gray, gray, alpha);
  }
  return out;
}

/// The photo as it is when it already fits, else a smaller JPEG; null when it
/// cannot be read or made to fit.
// shortcut: pure Dart, a very large photo takes seconds; move to a native codec if that is felt.
Uint8List? shrinkPhoto(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final long = math.max(decoded.width, decoded.height);
    final short = math.min(decoded.width, decoded.height);
    final jpegOrPng =
        img.JpegDecoder().isValidFile(bytes) ||
        img.PngDecoder().isValidFile(bytes);
    if (jpegOrPng &&
        bytes.length <= marketPhotoMaxBytes &&
        short >= customSideMin &&
        long <= customSideMax) {
      return bytes;
    }
    final upright = img.bakeOrientation(decoded);
    // JPEG has no alpha: transparent parts go white. The new image also has no EXIF.
    final flat = img.Image(width: upright.width, height: upright.height)
      ..clear(img.ColorRgb8(255, 255, 255));
    img.compositeImage(flat, _colored(upright));
    for (
      var scale = math.min(1.0, customSideMax / long);
      (short * scale).round() >= customSideMin;
      scale *= 0.75
    ) {
      final sized = scale == 1
          ? flat
          : img.copyResize(
              flat,
              width: (flat.width * scale).round(),
              height: (flat.height * scale).round(),
              interpolation: img.Interpolation.average,
            );
      for (final quality in const [85, 70]) {
        final out = img.encodeJpg(sized, quality: quality);
        if (out.length <= marketPhotoMaxBytes) return out;
      }
    }
    return null;
  } catch (_) {
    return null;
  }
}
