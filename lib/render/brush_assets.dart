import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../model/brush_advanced.dart';
import '../model/image_rules.dart';
import '../storage/asset_store.dart';
import '../sync/asset_sync.dart';

const _flipOrder = ['none', 'h', 'v', 'hv'];
const _white = ui.Color(0xFFFFFFFF);

/// The tip and texture images of the brushes (spec/brush-advanced.md), as
/// white masks that carry only the alpha of the stored image. A hash that is
/// not on the device (or not decodable) is simply not ready: the stroke is
/// then drawn with the look of its kind and nothing is changed in the note.
class BrushAssets extends ChangeNotifier {
  static final instance = BrushAssets();

  Future<List<int>?> Function(String hash)? _read;
  AssetSync? _sync;

  final _tips = <String, List<ui.Image>>{}; // 128 x 128, in [_flipOrder]
  final _grain = <String, ui.Image>{}; // as stored
  final _loading = <String>{};
  final _futures = <String, Future<void>>{};
  final _bad = <String>{};
  final _missing = <String>{}; // asked, bytes not here yet

  /// The editor gives the store; a new local asset re-asks the missing ones.
  void attach(AssetStore store, AssetSync sync) {
    _sync?.removeListener(_synced);
    _read = store.read;
    _sync = sync..addListener(_synced);
  }

  void _synced() {
    if (_missing.isEmpty) return;
    final s = _sync;
    if (s != null && _missing.any(s.local.contains)) {
      _missing.removeWhere(s.local.contains);
      notifyListeners();
    }
  }

  /// A test or tool without a store.
  @visibleForTesting
  void use(Future<List<int>?> Function(String hash)? read) {
    _read = read;
    _tips.clear();
    _grain.clear();
    _loading.clear();
    _futures.clear();
    _bad.clear();
    _missing.clear();
  }

  /// Loads [hashes] and waits (an export draws once, so the images must be
  /// there first). [read] is used when no store is attached.
  Future<void> preload(
    Iterable<String> hashes,
    Future<List<int>?> Function(String hash) read,
  ) async {
    _read ??= read;
    for (final h in hashes) {
      _ensure(h);
    }
    await Future.wait([for (final h in hashes) ?_futures[h]]);
  }

  bool tipReady(String hash) => tip(hash, 'none') != null;
  bool grainReady(String hash) => grain(hash) != null;

  ui.Image? tip(String hash, String flip) {
    _ensure(hash);
    final l = _tips[hash];
    if (l == null) return null;
    final i = _flipOrder.indexOf(flip);
    return l[i < 0 ? 0 : i];
  }

  ui.Image? grain(String hash) {
    _ensure(hash);
    return _grain[hash];
  }

  void _ensure(String hash) {
    if (_tips.containsKey(hash) ||
        _bad.contains(hash) ||
        _missing.contains(hash) ||
        !isAssetHash(hash) ||
        !_loading.add(hash)) {
      return;
    }
    _futures[hash] = _load(hash);
  }

  Future<void> _load(String hash) async {
    try {
      final bytes = await _read?.call(hash);
      if (bytes == null) {
        _missing.add(hash);
        return;
      }
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
      final src = (await codec.getNextFrame()).image;
      codec.dispose();
      final raw = await src.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      final mask = raw == null
          ? null
          : brushAssetAlpha(raw.buffer.asUint8List());
      if (mask == null) {
        src.dispose();
        _bad.add(hash);
        return;
      }
      final paint = ui.Paint()
        ..filterQuality = ui.FilterQuality.medium
        ..colorFilter = mask.mode == 'alpha'
            ? const ui.ColorFilter.mode(_white, ui.BlendMode.srcIn)
            : const ui.ColorFilter.matrix([
                0, 0, 0, 0, 255, //
                0, 0, 0, 0, 255,
                0, 0, 0, 0, 255,
                -0.2126, -0.7152, -0.0722, 0, 255,
              ]);
      final w = src.width, h = src.height;
      final rec = ui.PictureRecorder();
      ui.Canvas(rec).drawImage(src, ui.Offset.zero, paint);
      final pic = rec.endRecording();
      final grain = pic.toImageSync(w, h);
      // The tip is drawn contained in a square, mirrored as asked.
      final tips = <ui.Image>[];
      final k = 128 / (w > h ? w : h);
      for (final f in _flipOrder) {
        final r = ui.PictureRecorder();
        ui.Canvas(r)
          ..translate(64, 64)
          ..scale(f.contains('h') ? -k : k, f.contains('v') ? -k : k)
          ..translate(-w / 2, -h / 2)
          ..drawPicture(pic);
        final tp = r.endRecording();
        tips.add(tp.toImageSync(128, 128));
        tp.dispose();
      }
      pic.dispose();
      src.dispose();
      _grain[hash] = grain;
      _tips[hash] = tips;
    } catch (_) {
      _bad.add(hash);
    } finally {
      _loading.remove(hash);
      notifyListeners();
    }
  }
}
