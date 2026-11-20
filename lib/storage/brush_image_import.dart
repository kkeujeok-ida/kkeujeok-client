import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../model/brush_advanced.dart';
import 'asset_store.dart';

/// Why a picked image was not taken (the `error` of `brush.advanced.asset`,
/// plus `blank`, and a failed write).
enum BrushImportError {
  unsupported,
  tooLarge,
  tooManyPixels,
  unreadable,
  blank,
  storeFailed,
}

/// The stored hash, or the reason it was refused.
typedef BrushImport = ({String? hash, BrushImportError? error});

String _hex(List<int> b) =>
    [for (final x in b.take(12)) x.toRadixString(16).padLeft(2, '0')].join();

BrushImportError _err(String code) => switch (code) {
  'tooLarge' => BrushImportError.tooLarge,
  'tooManyPixels' => BrushImportError.tooManyPixels,
  'unreadable' => BrushImportError.unreadable,
  _ => BrushImportError.unsupported,
};

/// Imports a picked tip or texture image (spec `brush.advanced.asset`): the
/// file is checked (PNG or WebP, 2 MiB, 1024 px), turned into a PNG whose RGB
/// is black and whose alpha is the mask (the picture's alpha, else the
/// inverted luminance), checked again, and stored under its SHA-256.
Future<BrushImport> importBrushImage(List<int> bytes, AssetStore store) async {
  BrushImport fail(BrushImportError e) => (hash: null, error: e);
  ui.Image? img;
  try {
    var w = 0, h = 0;
    try {
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
      img = (await codec.getNextFrame()).image;
      codec.dispose();
      w = img.width;
      h = img.height;
    } catch (_) {
      // a side below 1: unreadable (after the format and size checks)
    }
    final a = brushAssetAccept(_hex(bytes), bytes.length, w, h);
    if (a['error'] != null) return fail(_err(a['error']!));
    final raw = await img!.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    final mask = raw == null ? null : brushAssetAlpha(raw.buffer.asUint8List());
    if (mask == null) return fail(BrushImportError.blank);
    final px = Uint8List(w * h * 4);
    for (var i = 0; i < mask.alpha.length; i++) {
      px[i * 4 + 3] = mask.alpha[i];
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, done.complete);
    final out = await done.future;
    final png = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    if (png == null) return fail(BrushImportError.unreadable);
    final stored = png.buffer.asUint8List();
    final b = brushAssetAccept(_hex(stored), stored.length, w, h);
    if (b['error'] != null) return fail(_err(b['error']!));
    try {
      return (hash: await store.write(stored, 'png'), error: null);
    } catch (_) {
      return fail(BrushImportError.storeFailed);
    }
  } finally {
    img?.dispose();
  }
}
