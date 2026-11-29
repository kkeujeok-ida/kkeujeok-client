// A painting on a canvas, shown in the real editor with the toolbar docked.
// Run: flutter test -j 1 tool/store_canvas_test.dart  (writes 10-canvas.png)
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show WidgetsApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/storage/hint_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/shell_test.dart' show pumpApp;
import 'handwriting.dart';
import 'pages.dart';
import 'store_pages_test.dart' show loadFonts;

const _id = '01926f3a-0000-7000-8000-000000000001';

/// Sunset over a mountain lake, 1920 x 1080.
Pg _painting() {
  final p = Pg('canvas', 'plain', 'white', 21);
  double r() => p.rnd.nextDouble();

  // a brush stroke: a gentle curve, never ruled straight
  void stroke(
    double x1,
    double y1,
    double x2,
    double y2,
    String c,
    double w,
    String tool, [
    double bend = 8,
  ]) => p.line(
    [
      (x1, y1),
      ((x1 + x2) / 2 + p.j(bend), (y1 + y2) / 2 + p.j(bend)),
      (x2, y2),
    ],
    c: c,
    w: w,
    tool: tool,
    smooth: true,
    wob: 1.2,
  );

  // sky: flat bands, then soft strokes over every seam
  const sky = [
    '#2b2d6e',
    '#4b3f8f',
    '#7b4fa3',
    '#b65a9a',
    '#e8707f',
    '#ff9466',
    '#ffb85c',
    '#ffd77a',
  ];
  for (final (i, c) in sky.indexed) {
    p.area([
      (0, i * 85.0),
      (1920, i * 85.0),
      (1920, i * 85.0 + 90),
      (0, i * 85.0 + 90),
    ], c);
  }
  for (final (i, c) in sky.indexed) {
    for (var k = 0; k < 16; k++) {
      final x = r() * 1900 - 100, y = i * 85.0 + 20 + r() * 80;
      stroke(x, y, x + 220 + r() * 300, y + p.j(18), c, 56, 'airbrush', 20);
    }
  }
  // blend each seam with both neighbours
  for (var i = 1; i < sky.length; i++) {
    for (var x = -200.0; x < 1900; x += 120) {
      for (final (c, dy) in [(sky[i - 1], 14.0), (sky[i], -14.0)]) {
        final y = i * 85.0 + dy + p.j(10);
        stroke(
          x + p.j(80),
          y,
          x + 300 + p.j(80),
          y + p.j(8),
          c,
          60,
          'airbrush',
        );
      }
    }
  }
  // sun and its glow
  for (final (rad, c) in [(190.0, '#ffd77a'), (140.0, '#ffe8a3')]) {
    for (var k = 0; k < 40; k++) {
      final a = r() * math.pi * 2, d = r() * rad * .6;
      final x = 1250 + d * math.cos(a), y = 500 + d * math.sin(a);
      stroke(x - 20, y, x + 20, y, c, 58, 'airbrush');
    }
  }
  p.area(p.ring(1250, 500, 82, 82), '#fff3c4');
  // clouds
  for (final (cx, cy) in [(330.0, 190.0), (860.0, 120.0), (1560.0, 250.0)]) {
    for (var k = 0; k < 22; k++) {
      final x = cx + p.j(170), y = cy + p.j(34);
      stroke(
        x - 60,
        y,
        x + 60,
        y + p.j(8),
        k.isEven ? '#ffb3a7' : '#f48fb1',
        24 + r() * 18,
        'watercolor',
        24,
      );
    }
  }
  // stars high up
  for (var k = 0; k < 70; k++) {
    final x = r() * 1920, y = r() * 190;
    p.area(
      p.ring(x, y, 1.6 + r() * 2, 1.6 + r() * 2),
      k % 5 == 0 ? '#ffe8a3' : '#ffffff',
    );
  }

  // mountains, far to near
  List<(double, double)> ridge(List<(double, double)> peaks, double base) => [
    (0, base),
    for (var i = 0; i + 1 < peaks.length; i++)
      for (var k = 0; k < 8; k++)
        (
          peaks[i].$1 + (peaks[i + 1].$1 - peaks[i].$1) * k / 8,
          peaks[i].$2 + (peaks[i + 1].$2 - peaks[i].$2) * k / 8 + p.j(9),
        ),
    peaks.last,
    (1920, base),
  ];
  for (final (peaks, fill, light) in [
    (
      [
        (0.0, 560.0),
        (260.0, 400.0),
        (520.0, 590.0),
        (820.0, 430.0),
        (1100.0, 640.0),
        (1480.0, 520.0),
        (1700.0, 420.0),
        (1920.0, 540.0),
      ],
      '#8a5a9e',
      '#b476a8',
    ),
    (
      [
        (0.0, 640.0),
        (180.0, 540.0),
        (430.0, 660.0),
        (640.0, 570.0),
        (960.0, 700.0),
        (1320.0, 660.0),
        (1600.0, 560.0),
        (1920.0, 650.0),
      ],
      '#4d3a72',
      '#6d4f8c',
    ),
  ]) {
    final top = ridge(peaks, 720);
    p.area(top, fill);
    p.line(
      top.sublist(1, top.length - 1),
      c: light,
      w: 7,
      tool: 'crayon',
      smooth: true,
    );
    for (final (x, y) in peaks) {
      for (var k = 0; k < 9; k++) {
        final dx = p.j(60);
        stroke(
          x + dx * .3,
          y + 16 + k * 6,
          x + dx,
          y + 70 + k * 9,
          light,
          5,
          'crayon',
          14,
        );
      }
    }
  }

  // lake: bands, ripples, the sun's road
  const water = ['#c9657f', '#9a5690', '#6a4a8a', '#473f7a', '#2f3566'];
  for (final (i, c) in water.indexed) {
    p.area([
      (0, 712 + i * 76.0),
      (1920, 712 + i * 76.0),
      (1920, 712 + i * 76.0 + 80),
      (0, 712 + i * 76.0 + 80),
    ], c);
    for (var k = 0; k < 28; k++) {
      final x = r() * 1900 - 60, y = 712 + i * 76.0 + r() * 76;
      stroke(
        x,
        y,
        x + 50 + r() * 170,
        y + p.j(4),
        water[(i + (k.isEven ? 1 : 4)) % 5],
        7 + r() * 9,
        'paintbrush',
        5,
      );
    }
  }
  for (var k = 0; k < 90; k++) {
    final y = 722 + r() * 340, spread = 30 + (y - 712) * .55;
    final x = 1250 + p.j(spread);
    stroke(
      x - 14 - r() * 40,
      y,
      x + 14 + r() * 40,
      y + p.j(3),
      k % 3 == 0 ? '#fff3c4' : '#ffb85c',
      4 + r() * 6,
      'paintbrush',
      4,
    );
  }

  // near shore and pines
  final shore = [
    (0.0, 840.0),
    (180.0, 868.0),
    (390.0, 935.0),
    (560.0, 1010.0),
    (700.0, 1080.0),
    (0.0, 1080.0),
  ];
  p.area(shore, '#1b1b38');
  p.area([
    (1500, 1080),
    (1660, 975),
    (1800, 930),
    (1920, 905),
    (1920, 1080),
  ], '#1b1b38');
  void pine(double x, double base, double h) {
    stroke(x, base, x, base - h, '#14142b', h * .035, 'paintbrush', 3);
    for (var y = base - h * .92; y < base - h * .08; y += h * .045) {
      final w = (y - (base - h)) * .26;
      for (final d in [-1.0, 1.0]) {
        stroke(
          x,
          y - h * .02,
          x + d * (w + p.j(8)),
          y + h * .045 + p.j(5),
          '#14142b',
          h * .028,
          'crayon',
          6,
        );
      }
    }
  }

  pine(90, 900, 430);
  pine(205, 915, 300);
  pine(310, 950, 220);
  pine(1840, 960, 390);
  pine(1735, 985, 250);

  // a little boat with someone in it
  p.area([(820, 868), (1000, 868), (968, 902), (850, 902)], '#17172f');
  stroke(905, 868, 903, 826, '#17172f', 17, 'paintbrush', 3);
  p.area(p.ring(903, 810, 15, 15), '#17172f');
  stroke(900, 840, 962, 886, '#17172f', 5, 'paintbrush');
  for (var k = 0; k < 9; k++) {
    final y = 912.0 + k * 9;
    stroke(850 + p.j(30), y, 970 + p.j(30), y, '#241f45', 6, 'paintbrush', 3);
  }
  // birds
  for (final (x, y) in [(620.0, 300.0), (690.0, 268.0), (745.0, 318.0)]) {
    p.line(
      [(x, y), (x + 16, y - 11), (x + 30, y), (x + 44, y - 11), (x + 60, y)],
      c: '#2b2d4e',
      w: 3.5,
      smooth: true,
    );
  }
  // signature
  p.text('Kkeujeok', 1660, 1030, s: 30, c: '#ffd77a');
  return p;
}

void main() {
  testWidgets('canvas', (t) async {
    WidgetsApp.debugAllowBannerOverride = false;
    await t.runAsync(loadFonts);
    final note = Note.trusted({
      'formatVersion': supportedFormatVersion,
      'noteId': _id,
      'meta': {'title': 'Sunset lake', 'kind': 'canvas'},
      'metaRev': _id,
      'metaSeq': 1,
      'orderRev': _id,
      'orderSeq': 1,
      'pages': [
        {
          ..._painting().page,
          'width': 1920,
          'height': 1080,
          'background': {'type': 'color', 'value': '#ffffff'},
          'id': _id,
          'rev': _id,
          'seq': 1,
          'editedAt': '2026-11-28T12:00:00.000Z',
          'editedBy': 'Tab',
        }..remove('paper'),
      ],
    });
    final docs = Directory.systemTemp.createTempSync('kkj-store-');
    File('${docs.path}/$noteDataDirName/$_id/working.kkj')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(encodeKkj(note));
    Future<void> settle() async {
      for (var i = 0; i < 150; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'hintDone.penEdit': true});
    final hints = HintStore(await SharedPreferences.getInstance());
    await pumpApp(
      t,
      noteData: NoteData(() async => docs),
      prefs: {'hintDone.penEdit': true},
      overrides: [
        hintStoreProvider.overrideWithValue(hints),
        // the toolbar, not the drawing puck
        canvasPuckProvider.overrideWith(() => DockPuckNotifier(false)),
      ],
    );
    t.view.physicalSize = const ui.Size(2560, 1440);
    t.view.devicePixelRatio = 2;
    await settle();
    await t.tap(find.text('Sunset lake'));
    await settle();
    await t.runAsync(() async {
      final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
      final img = await layer.toImage(const ui.Rect.fromLTWH(0, 0, 2560, 1440));
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('../store_assets/10-canvas.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
    WidgetsApp.debugAllowBannerOverride = true;
  });
}
