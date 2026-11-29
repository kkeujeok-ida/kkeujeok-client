import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/image_rules.dart' show AssetState;
import 'package:kkeujeok/model/invert.dart' show paperRgb;
import 'package:kkeujeok/render/asset_images.dart';
import 'package:kkeujeok/render/page_painter.dart';

// spec/custom.md: paper under a custom image, inverted content on a dark ground.

class _Images implements PageImages {
  _Images(this.img);
  final ui.Image? img;
  @override
  ui.Image? image(Map<String, dynamic> e) => img;
  @override
  AssetState state(String asset) => AssetState.ready;
  @override
  bool pending(String asset) => false;
  @override
  String get downloadingLabel => '';
  @override
  String get failedLabel => '';
  @override
  String get imageLabel => '';
  @override
  String get pendingLabel => '';
}

/// A 100x60 picture with a black band on the left; the rest is clear or white.
Future<ui.Image> _paper({required bool opaque}) async {
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  if (opaque) c.drawColor(const Color(0xFFFFFFFF), BlendMode.src);
  c.drawRect(
    const Rect.fromLTWH(0, 0, 20, 60),
    Paint()..color = const Color(0xFF000000),
  );
  final img = await rec.endRecording().toImage(100, 60);
  await prepareGround(img);
  return img;
}

/// Pixels of the image band, the bare ground and a black pen stroke.
Future<List<List<int>>> _render(
  ui.Image? img,
  String paper, {
  required bool allDark,
}) async {
  final rec = ui.PictureRecorder();
  PagePainter(
    page: {
      'width': 100,
      'height': 60,
      'background': {'type': 'custom', 'asset': 'a' * 64},
      'paper': paper,
      'elements': [
        {
          'type': 'stroke',
          'id': 's',
          'tool': 'pen',
          'color': '#000000',
          'width': 10,
          'usePressure': false,
          'points': [
            [40, 40, 0.5, 0],
            [90, 40, 0.5, 10],
          ],
        },
      ],
    },
    cache: StrokePathCache(),
    images: _Images(img),
    invert: allDark,
  ).paint(ui.Canvas(rec), const Size(100, 60));
  final out = await rec.endRecording().toImage(100, 60);
  final d = (await out.toByteData())!.buffer.asUint8List();
  List<int> px(int x, int y) =>
      d.sublist((y * 100 + x) * 4, (y * 100 + x) * 4 + 3);
  return [px(10, 10), px(70, 10), px(65, 40)];
}

void main() {
  const white = [255, 255, 255], black = [0, 0, 0];
  const cream = [0xfb, 0xf5, 0xdf], dark = [0x16, 0x17, 0x1a];

  testWidgets('transparent and opaque custom papers', (t) async {
    await t.runAsync(() async {
      final clear = await _paper(opaque: false);
      final opaque = await _paper(opaque: true);
      expect(invertedGround(clear), isNotNull);
      expect(invertedGround(opaque), isNull);

      // [image content, ground, ink]
      expect(await _render(clear, 'white', allDark: false), [
        black,
        white,
        black,
      ]);
      expect(await _render(clear, 'white', allDark: true), [
        white,
        paperRgb,
        white,
      ]);
      expect(await _render(clear, 'cream', allDark: true), [
        black,
        cream,
        black,
      ]);
      for (final allDark in [false, true]) {
        expect(await _render(clear, 'black', allDark: allDark), [
          white,
          dark,
          black,
        ]);
        expect(await _render(opaque, 'black', allDark: allDark), [
          black,
          white,
          black,
        ]);
      }
      // Missing asset: plain white paper, as before.
      expect(await _render(null, 'black', allDark: true), [
        white,
        white,
        black,
      ]);
    });
  });
}
