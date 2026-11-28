import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/brush_advanced.dart';
import 'package:kkeujeok/render/brush_assets.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/storage/asset_store.dart';
import 'package:kkeujeok/storage/brush_image_import.dart';
import 'package:kkeujeok/storage/note_data.dart';

Future<Uint8List> _png(int w, int h, int Function(int x, int y) rgba) async {
  final px = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final v = rgba(x, y);
      px.setRange((y * w + x) * 4, (y * w + x) * 4 + 4, [
        v >> 24 & 255,
        v >> 16 & 255,
        v >> 8 & 255,
        v & 255,
      ]);
    }
  }
  ui.Image? img;
  ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, (i) {
    img = i;
  });
  while (img == null) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  final d = await img!.toByteData(format: ui.ImageByteFormat.png);
  return d!.buffer.asUint8List();
}

void main() {
  test('brush assets of strokes inside a sticky note are referenced', () {
    final hash = 'a' * 64;
    final stroke = {
      'type': 'stroke',
      'brush': {
        'tip': {'asset': hash},
      },
    };
    expect(
      brushReferencedAssets([
        {
          'elements': [
            {
              'type': 'sticky',
              'elements': [stroke],
            },
          ],
        },
      ]),
      [hash],
    );
  });

  late Directory dir;
  late AssetStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('brush_adv');
    store = AssetStore(NoteData(() async => dir));
  });
  tearDown(() => dir.delete(recursive: true));

  testWidgets(
    'import: alpha and luminance masks are stored as black alpha PNG',
    (t) async {
      await t.runAsync(() async {
        // Opaque picture: black is ink, white is empty.
        final lum = await _png(8, 8, (x, y) => x < 4 ? 0x000000FF : 0xFFFFFFFF);
        final r = await importBrushImage(lum, store);
        expect(r.error, isNull);
        final stored = (await store.read(r.hash!))!;
        expect(AssetStore.sha256Hex(stored), r.hash);
        // Storing the stored file again gives the same hash (idempotent).
        final again = await importBrushImage(stored, store);
        expect(again.hash, r.hash);

        // A picture with alpha keeps its alpha.
        final al = await _png(8, 8, (x, y) => y < 4 ? 0xFF000000 : 0xFF0000FF);
        expect((await importBrushImage(al, store)).error, isNull);
      });
    },
  );

  testWidgets('import: refuses a blank image and a JPEG', (t) async {
    await t.runAsync(() async {
      final blank = await _png(4, 4, (x, y) => 0xFFFFFFFF);
      expect(
        (await importBrushImage(blank, store)).error,
        BrushImportError.blank,
      );
      final jpeg = Uint8List.fromList([
        0xff,
        0xd8,
        0xff,
        0xe0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
      ]);
      expect(
        (await importBrushImage(jpeg, store)).error,
        BrushImportError.unsupported,
      );
    });
  });

  testWidgets(
    'a tip that is not on the device keeps the kind look; a ready one is stamps',
    (t) async {
      await t.runAsync(() async {
        final bytes = await _png(8, 8, (x, y) => 0xFF0000FF);
        final hash = (await importBrushImage(bytes, store)).hash!;
        final stroke = {
          'id': 's',
          'type': 'stroke',
          'tool': 'pen',
          'color': '#000000',
          'width': 4,
          'usePressure': false,
          'brush': {
            'tip': {'asset': hash},
          },
          'points': [
            [10, 10, 0.5, 0],
            [60, 10, 0.5, 10],
          ],
        };
        BrushAssets.instance.use((h) async => null);
        expect(brushDraw(stroke).grain, isFalse); // polygon, stroke untouched
        BrushAssets.instance.use(store.read);
        brushDraw(stroke); // starts the load
        for (var k = 0; k < 100 && !BrushAssets.instance.tipReady(hash); k++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(BrushAssets.instance.tipReady(hash), isTrue);
        expect(brushDraw(stroke).grain, isTrue);
        expect(
          stabilizePoints(50, [
            [0, 0],
            [10, 0],
          ]).last[0],
          6,
        );
      });
    },
  );
}
