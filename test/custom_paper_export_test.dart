import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/export/export_rules.dart';
import 'package:kkeujeok/export/pdf_writer.dart';
import 'package:kkeujeok/model/invert.dart' show invertColor;
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/render/asset_images.dart';
import 'package:kkeujeok/storage/asset_store.dart';

// spec/export.md: a custom page on black paper, and the size cap of a paper.

const _color = Color(0xFF204080);

/// A [w] x [h] PNG, the left half [_color], the rest clear.
Future<Uint8List> _png(int w, int h) async {
  final rec = ui.PictureRecorder();
  ui.Canvas(
    rec,
  ).drawRect(Rect.fromLTWH(0, 0, w / 2, h.toDouble()), Paint()..color = _color);
  final img = await rec.endRecording().toImage(w, h);
  final d = await img.toByteData(format: ui.ImageByteFormat.png);
  return d!.buffer.asUint8List();
}

/// Every stream of [pdf], inflated, as latin1.
String _streams(Uint8List pdf) {
  final s = latin1.decode(pdf);
  return [
    for (final m in RegExp(
      r'stream\r?\n(.*?)\r?\n?endstream',
      dotAll: true,
    ).allMatches(s))
      () {
        final raw = latin1.encode(m[1]!);
        try {
          return latin1.decode(zlib.decode(raw));
        } catch (_) {
          return m[1]!;
        }
      }(),
  ].join('\n');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('black custom page: paper fill and the inverted picture', () async {
    final png = await _png(64, 64);
    final hash = AssetStore.sha256Hex(png);
    final note = Note.trusted({
      'formatVersion': 3,
      'noteId': 'n',
      'meta': {'title': 't'},
      'metaRev': 'm',
      'metaSeq': 1,
      'orderRev': 'o',
      'orderSeq': 1,
      'pages': [
        {
          'id': 'p',
          'width': 100,
          'height': 100,
          'background': {'type': 'custom', 'asset': hash},
          'paper': 'black',
          'rev': 'r',
          'seq': 1,
          'editedAt': 'x',
          'editedBy': 'y',
          'elements': <Object?>[],
        },
      ],
    });
    final pdf = await buildPdf(
      plan: exportPlan(note, {'mode': 'all', 'current': 1}, [hash]),
      note: note,
      readAsset: (_) async => png,
      regularFont: Uint8List(0),
      semiBoldFont: Uint8List(0),
    );
    final s = _streams(pdf);
    expect(s, contains('0.08627')); // #16171a
    String run(List<int> rgb) =>
        String.fromCharCodes([for (var i = 0; i < 8; i++) ...rgb]);
    expect(s, contains(run(invertColor('#204080'))));
    expect(s, isNot(contains(run([0x20, 0x40, 0x80]))));
  });

  test('a large custom paper is decoded at the longest side cap', () async {
    final codec = await customPaperCodec(await _png(3000, 150));
    final img = (await codec.getNextFrame()).image;
    expect([img.width, img.height], [AssetImages.maxSide, 102]);
  });
}
