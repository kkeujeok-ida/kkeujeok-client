import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../model/image_rules.dart';
import '../model/invert.dart' show invertColor;
import '../storage/asset_store.dart';
import '../sync/asset_sync.dart';

/// What the page painter needs to draw image elements.
abstract class PageImages {
  /// The decoded image of an asset, or null while it is not ready.
  ui.Image? image(Map<String, dynamic> element);

  AssetState state(String asset);

  /// True while Drive is not known to hold the asset.
  bool pending(String asset);

  String get downloadingLabel;
  String get failedLabel;
  String get imageLabel;
  String get pendingLabel;
}

/// Transparent custom papers: the decoded picture to its lightness-inverted
/// copy. No entry: the picture is opaque.
final _inverted = Expando<ui.Image>();

/// The inverted copy of a transparent custom paper; null for an opaque one.
ui.Image? invertedGround(ui.Image? ground) =>
    ground == null ? null : _inverted[ground];

/// Finds out once whether [img] is transparent and, if so, keeps its inverted
/// copy for [invertedGround]. The caller disposes that copy with [img].
Future<void> prepareGround(ui.Image img) async {
  if (_inverted[img] != null) return;
  final data = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  if (data == null) return;
  final w = img.width, h = img.height;
  final px = await compute(
    invertGroundPixels,
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  if (px == null) return;
  final buf = await ui.ImmutableBuffer.fromUint8List(px);
  final d = ui.ImageDescriptor.raw(
    buf,
    width: w,
    height: h,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await d.instantiateCodec();
  _inverted[img] = (await codec.getNextFrame()).image;
  codec.dispose();
  d.dispose();
  buf.dispose();
}

/// Straight RGBA to premultiplied RGBA with `invert.color` on RGB and alpha
/// kept; null when every pixel is opaque.
// shortcut: one conversion per unique color, quick for line art; a transparent
// photo with millions of colors takes seconds (off the UI thread).
Uint8List? invertGroundPixels(Uint8List rgba) {
  var i = 3;
  while (i < rgba.length && rgba[i] == 255) {
    i += 4;
  }
  if (i >= rgba.length) return null;
  final out = Uint8List(rgba.length);
  final memo = <int, List<int>>{};
  for (var p = 0; p < rgba.length; p += 4) {
    final a = rgba[p + 3];
    if (a == 0) continue;
    final key = rgba[p] << 16 | rgba[p + 1] << 8 | rgba[p + 2];
    final c = memo[key] ??= invertColor(
      '#${key.toRadixString(16).padLeft(6, '0')}',
    );
    for (var k = 0; k < 3; k++) {
      out[p + k] = (c[k] * a + 127) ~/ 255;
    }
    out[p + 3] = a;
  }
  return out;
}

/// The inverted PNG of a transparent image file, or null when it is opaque
/// (a PDF export on black paper).
Future<Uint8List?> invertedGroundPng(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final img = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    await prepareGround(img);
    final inv = invertedGround(img);
    if (inv == null) return null;
    final data = await inv.toByteData(format: ui.ImageByteFormat.png);
    inv.dispose();
    return data?.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    img.dispose();
  }
}

/// A custom paper decoded with its longest side at most [AssetImages.maxSide]
/// (its background map has no pixel size to go by).
Future<ui.Codec> customPaperCodec(Uint8List bytes) async =>
    ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (w, h) => math.max(w, h) <= AssetImages.maxSide
          ? const ui.TargetImageSize()
          : w >= h
          ? const ui.TargetImageSize(width: AssetImages.maxSide)
          : const ui.TargetImageSize(height: AssetImages.maxSide),
    );

/// Decodes the stored bytes of an asset once and keeps the result. A decode
/// target keeps the longest side to [maxSide] px so a large photo does not
/// hold full resolution in memory.
class AssetImages extends ChangeNotifier implements PageImages {
  AssetImages(
    this.store,
    this.sync, {
    this.downloadingLabel = '',
    this.failedLabel = '',
    this.imageLabel = '',
    this.pendingLabel = '',
  }) {
    sync.addListener(notifyListeners);
  }

  final AssetStore store;
  final AssetSync sync;
  static const maxSide = 2048;

  @override
  String downloadingLabel, failedLabel, imageLabel, pendingLabel;

  final _images = <String, ui.Image>{};
  final _loading = <String>{};
  final _undecodable = <String>{};
  final _grounding = <String>{};
  final _grounded = <String>{};
  bool _disposed = false;

  /// For custom papers of painters that are given no [PageImages] (thumbnails,
  /// previews); set with the app's asset sync.
  static AssetImages? shared;

  @override
  void dispose() {
    _disposed = true;
    sync.removeListener(notifyListeners);
    for (final i in _images.values) {
      invertedGround(i)?.dispose();
      i.dispose();
    }
    _images.clear();
    super.dispose();
  }

  @override
  AssetState state(String asset) => assetState(asset, sync.local, sync.failed);

  @override
  bool pending(String asset) => !sync.confirmed.contains(asset);

  @override
  ui.Image? image(Map<String, dynamic> e) {
    final h = e['asset'];
    if (h is! String || !sync.local.contains(h)) return null;
    final img = _images[h];
    if (img == null && !_undecodable.contains(h) && _loading.add(h)) {
      _load(h, e);
    }
    // A custom paper is not shown before its transparency is known.
    if (img != null && e['type'] == 'custom' && !_grounded.contains(h)) {
      if (_grounding.add(h)) _ground(h, img);
      return null;
    }
    return img;
  }

  Future<void> _ground(String hash, ui.Image img) async {
    try {
      await prepareGround(img);
    } catch (_) {
      // shown as an opaque picture
    }
    _grounding.remove(hash);
    if (_disposed) {
      invertedGround(img)?.dispose();
      return;
    }
    _grounded.add(hash);
    notifyListeners();
  }

  Future<void> _load(String hash, Map<String, dynamic> e) async {
    try {
      final bytes = await store.read(hash);
      if (bytes == null || _disposed) return;
      final pw = (e['pxWidth'] as num?)?.toInt() ?? 0;
      final ph = (e['pxHeight'] as num?)?.toInt() ?? 0;
      final big = math.max(pw, ph) > maxSide;
      final codec = e['type'] == 'custom'
          ? await customPaperCodec(Uint8List.fromList(bytes))
          : await ui.instantiateImageCodec(
              Uint8List.fromList(bytes),
              targetWidth: big && pw >= ph ? maxSide : null,
              targetHeight: big && ph > pw ? maxSide : null,
            );
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (_disposed) {
        frame.image.dispose();
        return;
      }
      _images[hash] = frame.image;
    } catch (_) {
      // undecodable: stays a placeholder, not tried again
      _undecodable.add(hash);
    } finally {
      _loading.remove(hash);
      if (!_disposed) notifyListeners();
    }
  }
}

/// [AssetImages.shared]: reads only what is on this device, never fetches.
class StoredImages extends AssetImages {
  StoredImages(super.store, super.sync);
  final _asked = <String>{};

  @override
  ui.Image? image(Map<String, dynamic> e) {
    final h = e['asset'];
    if (h is String && !sync.local.contains(h)) {
      if (_asked.add(h)) {
        store.local({h}).then((l) {
          if (l.contains(h)) sync.markLocal(h);
        });
      }
      return null;
    }
    return super.image(e);
  }
}

const _placeholder = Color(0xFFE0E0E0);
const _placeholderInk = Color(0xFF555555);

/// Draws image element [e] (rotation about its center) in page coordinates:
/// the image, or a grey placeholder at the stored size with its state text.
void paintImageElement(
  Canvas canvas,
  Map<String, dynamic> e,
  PageImages? source,
  double zoom, {
  bool underlay = false,
}) {
  final x = (e['x'] as num).toDouble(), y = (e['y'] as num).toDouble();
  final w = (e['width'] as num).toDouble(), h = (e['height'] as num).toDouble();
  final rot = ((e['rotation'] as num?) ?? 0).toDouble();
  final box = Rect.fromLTWH(x, y, w, h);
  final asset = '${e['asset']}';
  canvas.save();
  if (rot != 0) {
    canvas
      ..translate(box.center.dx, box.center.dy)
      ..rotate(rot * math.pi / 180)
      ..translate(-box.center.dx, -box.center.dy);
  }
  final img = source?.image(e);
  if (img != null) {
    // All Dark: a transparent image sits on the original white paper.
    if (underlay)
      canvas.drawRect(box, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      box,
      Paint()..filterQuality = FilterQuality.medium,
    );
  } else {
    canvas.drawRect(box, Paint()..color = _placeholder);
    final st = source?.state(asset);
    final text = switch (st) {
      AssetState.downloading => source!.downloadingLabel,
      AssetState.failed => source!.failedLabel,
      _ => '',
    };
    if (text.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(fontSize: 12, color: _placeholderInk),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: math.max(1, w - 4));
      tp.paint(canvas, Offset(x + (w - tp.width) / 2, y + (h - tp.height) / 2));
    }
  }
  if (source != null && source.pending(asset) && img != null) {
    // A small clock on the corner, the same size on screen at any zoom.
    final s = 18 / zoom;
    final c = Offset(x + w - s, y + 2 / zoom);
    canvas
      ..drawCircle(
        c + Offset(s / 2, s / 2),
        s / 2,
        Paint()..color = const Color(0xCCFFFFFF),
      )
      ..drawCircle(
        c + Offset(s / 2, s / 2),
        s / 2 - 1.5 / zoom,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 / zoom
          ..color = _placeholderInk,
      )
      ..drawLine(
        c + Offset(s / 2, s / 2),
        c + Offset(s / 2, s * 0.25),
        Paint()
          ..strokeWidth = 1.5 / zoom
          ..color = _placeholderInk,
      )
      ..drawLine(
        c + Offset(s / 2, s / 2),
        c + Offset(s * 0.7, s / 2),
        Paint()
          ..strokeWidth = 1.5 / zoom
          ..color = _placeholderInk,
      );
  }
  canvas.restore();
}

/// True for an image element the painter can draw.
bool drawableImage(Object? e) =>
    e is Map<String, dynamic> &&
    e['type'] == 'image' &&
    e['id'] is String &&
    e['x'] is num &&
    e['y'] is num &&
    e['width'] is num &&
    e['height'] is num;
