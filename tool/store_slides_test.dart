// Google Play listing slides (2560 x 1440) composed from ../store_assets.
// Run: flutter test -j 1 tool/store_slides_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'store_pages_test.dart' show loadFonts;

// Korean listing: same (English) screens, Korean captions only.
// Run with --dart-define=KO=true.
const isKorean = bool.fromEnvironment('KO');

const _w = 2560.0, _h = 1440.0;
const _ink = ui.Color(0xFF232327), _soft = ui.Color(0xFF6B6A66);
const _cream = ui.Color(0xFFFFF3C4), _yellow = ui.Color(0xFFFCD45C);

Future<ui.Image> _load(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  return (await codec.getNextFrame()).image;
}

/// [text] with its top-left at [at]; returns the height used.
double _text(
  ui.Canvas c,
  String text,
  ui.Offset at,
  double size, {
  ui.Color color = _ink,
  FontWeight weight = FontWeight.w600,
  bool center = false,
}) {
  final p = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Pretendard',
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.18,
      ),
    ),
    textAlign: center ? TextAlign.center : TextAlign.left,
    textDirection: TextDirection.ltr,
  )..layout();
  p.paint(c, center ? at - ui.Offset(p.width / 2, 0) : at);
  return p.height;
}

/// A screenshot (or its [src] part) as a floating card, centred on [at].
void _card(
  ui.Canvas c,
  ui.Image img,
  ui.Offset at,
  double width, {
  double turn = 0,
  ui.Rect? src,
  double radius = 28,
}) {
  final s =
      src ??
      ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
  final r = ui.Rect.fromCenter(
    center: ui.Offset.zero,
    width: width,
    height: width * s.height / s.width,
  );
  final rr = ui.RRect.fromRectAndRadius(r, ui.Radius.circular(radius));
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(turn * math.pi / 180);
  c.drawRRect(
    rr.shift(const ui.Offset(0, 24)),
    ui.Paint()
      ..color = const ui.Color(0x38000000)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 34),
  );
  c.save();
  c.clipRRect(rr);
  c.drawImageRect(img, s, r, ui.Paint()..filterQuality = ui.FilterQuality.high);
  c.restore();
  c.drawRRect(
    rr,
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const ui.Color(0x22000000),
  );
  c.restore();
}

void _chip(ui.Canvas c, String label, ui.Offset at) {
  final p = TextPainter(
    text: TextSpan(
      text: label,
      style: const TextStyle(
        fontFamily: 'Pretendard',
        fontSize: 38,
        fontWeight: FontWeight.w600,
        color: _ink,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  c.drawRRect(
    ui.RRect.fromRectAndRadius(
      at & ui.Size(p.width + 56, p.height + 30),
      const ui.Radius.circular(60),
    ),
    ui.Paint()..color = _yellow,
  );
  p.paint(c, at + const ui.Offset(28, 15));
}

/// A generic tablet showing [img] on [screen].
void _tablet(ui.Canvas c, ui.Image img, ui.Rect screen) {
  final k = screen.width / 1800;
  final body = ui.RRect.fromRectAndRadius(
    screen.inflate(44 * k),
    ui.Radius.circular(70 * k),
  );
  c.drawRRect(
    body.shift(ui.Offset(0, 28 * k)),
    ui.Paint()
      ..color = const ui.Color(0x45000000)
      ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 40 * k),
  );
  c.drawRRect(body, ui.Paint()..color = const ui.Color(0xFF1B1B1F));
  c.drawRRect(
    body.deflate(3),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const ui.Color(0xFF4A4A52),
  );
  c.drawCircle(
    ui.Offset(screen.left - 22 * k, screen.center.dy),
    7 * k,
    ui.Paint()..color = const ui.Color(0xFF3A3F4B),
  );
  c.save();
  c.clipRRect(ui.RRect.fromRectAndRadius(screen, ui.Radius.circular(26 * k)));
  c.drawImageRect(
    img,
    ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
    screen,
    ui.Paint()..filterQuality = ui.FilterQuality.high,
  );
  c.restore();
}

/// A plain browser window of [width] at [at] showing [img]; no address.
void _browser(ui.Canvas c, ui.Image img, ui.Offset at, double width) {
  const bar = 76.0;
  final page = ui.Rect.fromLTWH(
    at.dx,
    at.dy + bar,
    width,
    width * img.height / img.width,
  );
  final win = ui.RRect.fromRectAndRadius(
    ui.Rect.fromLTRB(at.dx, at.dy, page.right, page.bottom),
    const ui.Radius.circular(26),
  );
  c.drawRRect(
    win.shift(const ui.Offset(0, 24)),
    ui.Paint()
      ..color = const ui.Color(0x38000000)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 34),
  );
  c.save();
  c.clipRRect(win);
  c.drawRect(win.outerRect, ui.Paint()..color = const ui.Color(0xFFE9E9EC));
  for (final (i, color) in const [0xFFFF5F57, 0xFFFEBC2E, 0xFF28C840].indexed) {
    c.drawCircle(
      at + ui.Offset(42.0 + i * 42, bar / 2),
      13,
      ui.Paint()..color = ui.Color(color),
    );
  }
  c.drawRRect(
    ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(at.dx + width * .3, at.dy + 16, width * .4, bar - 32),
      const ui.Radius.circular(22),
    ),
    ui.Paint()..color = const ui.Color(0xFFFFFFFF),
  );
  _text(
    c,
    'Kkeujeok Web',
    at + ui.Offset(width / 2, 23),
    26,
    color: _soft,
    weight: FontWeight.w400,
    center: true,
  );
  c.drawImageRect(
    img,
    ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
    page,
    ui.Paint()..filterQuality = ui.FilterQuality.high,
  );
  c.restore();
}

/// A round badge with two chasing arrows.
void _sync(ui.Canvas c, ui.Offset at) {
  c.drawCircle(
    at + const ui.Offset(0, 14),
    112,
    ui.Paint()
      ..color = const ui.Color(0x40000000)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 24),
  );
  c.drawCircle(at, 112, ui.Paint()..color = _yellow);
  final pen = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = 17
    ..strokeCap = ui.StrokeCap.round
    ..color = _ink;
  final box = ui.Rect.fromCircle(center: at, radius: 56);
  for (final start in const [-math.pi * .92, math.pi * .08]) {
    const sweep = math.pi * .72;
    c.drawArc(box, start, sweep, false, pen);
    final end = start + sweep;
    final tip = at + ui.Offset(math.cos(end), math.sin(end)) * 56;
    final dir = end + math.pi / 2; // clockwise tangent
    for (final side in const [2.45, -2.45]) {
      c.drawLine(
        tip,
        tip + ui.Offset(math.cos(dir + side), math.sin(dir + side)) * 32,
        pen,
      );
    }
  }
}

void main() {
  testWidgets('slides', (t) async {
    await t.runAsync(() async {
      await loadFonts();
      const dir = '../store_assets';
      const out = isKorean ? '$dir/ko/slides' : '$dir/slides';
      final shot = <String, ui.Image>{
        for (final n in [
          '01-lecture-biology',
          '02-lecture-math',
          '03-meeting-sprint',
          '04-meeting-journey',
          '05-diary-november',
          '06-diary-travel',
          '08-library',
          '09-market',
          '10-canvas',
        ])
          n.substring(0, 2): await _load('$dir/$n.png'),
        'adv': await _load('$dir/raw-advanced.png'),
        'web': await _load('$dir/raw-web.png'),
        'logo': await _load('../assets_raw/kkeujeok_logo.png'),
      };

      Future<void> slide(
        String name,
        ui.Color ground,
        void Function(ui.Canvas) draw, {
        // Output size; drawing stays in 2560-wide coordinates, scaled down.
        double w = _w,
        double h = _h,
      }) async {
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec)
          ..clipRect(ui.Rect.fromLTWH(0, 0, w, h))
          ..drawColor(ground, ui.BlendMode.src)
          ..scale(w / _w);
        draw(c);
        final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$out/$name.png')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      }

      // 1: cover, in the feature graphic's colours
      await slide('1-cover', _cream, (c) {
        _card(c, shot['05']!, const ui.Offset(2140, 330), 1100, turn: 9);
        _card(c, shot['02']!, const ui.Offset(2260, 1110), 1100, turn: -7);
        _card(c, shot['01']!, const ui.Offset(1900, 730), 1240, turn: -3);
        _card(c, shot['logo']!, const ui.Offset(340, 330), 320, radius: 74);
        _text(c, 'Kkeujeok', const ui.Offset(540, 270), 96);
        _text(
          c,
          isKorean
              ? '원하는대로\n쓰고 그리고\n끄적이다.'
              : 'Write it, draw it,\nscribble it\nyour way.',
          const ui.Offset(180, 600),
          140,
        );
        _text(
          c,
          isKorean
              ? '종이처럼 써지는 손글씨 노트'
              : 'Handwritten notes that feel like paper',
          const ui.Offset(186, 1120),
          50,
          color: _soft,
          weight: FontWeight.w400,
        );
        _chip(
          c,
          isKorean ? '펜과 브러시' : 'Pens & brushes',
          const ui.Offset(180, 1220),
        );
        _chip(
          c,
          isKorean ? '드라이브 동기화' : 'Drive sync',
          const ui.Offset(isKorean ? 450 : 560, 1220),
        );
        _chip(
          c,
          isKorean ? '마켓' : 'Market',
          const ui.Offset(isKorean ? 784 : 860, 1220),
        );
      });

      // Play feature graphic (1024 x 500): the cover, without chips.
      await slide('0-feature-graphic', _cream, (c) {
        _card(c, shot['05']!, const ui.Offset(2140, 250), 1100, turn: 9);
        _card(c, shot['02']!, const ui.Offset(2260, 1000), 1100, turn: -7);
        _card(c, shot['01']!, const ui.Offset(1880, 640), 1200, turn: -3);
        _card(c, shot['logo']!, const ui.Offset(310, 270), 280, radius: 66);
        _text(c, 'Kkeujeok', const ui.Offset(490, 218), 92);
        _text(
          c,
          isKorean
              ? '원하는대로\n쓰고 그리고\n끄적이다.'
              : 'Write it, draw it,\nscribble it\nyour way.',
          const ui.Offset(170, 480),
          isKorean ? 140 : 128,
        );
        _text(
          c,
          isKorean
              ? '종이처럼 써지는 손글씨 노트'
              : 'Handwritten notes that feel like paper',
          const ui.Offset(176, 1010),
          60,
          color: _soft,
          weight: FontWeight.w400,
        );
      }, w: 1024, h: 500);

      // 2: study and work notes
      await slide('2-study-and-work', const ui.Color(0xFFE7F1FF), (c) {
        _text(
          c,
          isKorean ? '생각하는 모양 그대로 필기' : 'Notes that think the way you do',
          const ui.Offset(_w / 2, 90),
          104,
          center: true,
        );
        _text(
          c,
          isKorean
              ? '도식, 수식, 차트, 스티커 메모까지 한 장에'
              : 'Diagrams, formulas, charts and sticky notes on one page',
          const ui.Offset(_w / 2, 232),
          50,
          color: _soft,
          weight: FontWeight.w400,
          center: true,
        );
        _card(c, shot['02']!, const ui.Offset(640, 700), 1150, turn: -6);
        _card(c, shot['03']!, const ui.Offset(1920, 700), 1150, turn: 6);
        _card(c, shot['01']!, const ui.Offset(1280, 940), 1600);
      });

      // 3: both kinds of document: paged notes and a free canvas
      await slide('3-notes-and-canvas', const ui.Color(0xFFFFEEE3), (c) {
        _text(
          c,
          isKorean ? '노트도, 캔버스도' : 'Notes and canvases',
          const ui.Offset(_w / 2, 60),
          104,
          center: true,
        );
        _text(
          c,
          isKorean ? '페이지를 넘기며 필기하는 노트부터, 마음껏 그리는 캔버스까지 한 앱에서' : 'Paged notebooks for writing and a free canvas for painting, in one app',
          const ui.Offset(_w / 2, 198),
          48,
          color: _soft,
          weight: FontWeight.w400,
          center: true,
        );
        _card(c, shot['05']!, const ui.Offset(780, 700), 1300, turn: -4);
        _card(c, shot['10']!, const ui.Offset(1670, 940), 1500, turn: 3);
        _chip(c, isKorean ? '노트' : 'Notes', const ui.Offset(300, 1200));
        _chip(c, isKorean ? '캔버스' : 'Canvas', const ui.Offset(2180, 390));
      });

      // 4: the pen dialog open over a note, on a tablet
      await slide('4-tools', const ui.Color(0xFFEFEAFB), (c) {
        _text(
          c,
          isKorean ? '획 하나까지 내 마음대로' : 'Tune every stroke',
          const ui.Offset(_w / 2, 56),
          100,
          center: true,
        );
        _text(
          c,
          isKorean ? '12가지 펜과 브러시, 필압·기울기 곡선, 블렌드 모드, 나만의 팁 이미지' : '12 pens and brushes, pressure and tilt curves, blend modes, your own tip images',
          const ui.Offset(_w / 2, 190),
          46,
          color: _soft,
          weight: FontWeight.w400,
          center: true,
        );
        _tablet(
          c,
          shot['adv']!,
          const ui.Rect.fromLTWH(380, 322, 1800, 1012.5),
        );
      });

      // 5: market
      await slide('5-market', const ui.Color(0xFFE4F6EA), (c) {
        _text(
          c,
          isKorean ? '사용자 간\n에셋의 공유' : 'Share assets\nbetween users',
          const ui.Offset(150, 170),
          124,
        );
        _text(
          c,
          isKorean ? '브러시, 속지, 표지.\n누구나 올리고,\n누구나 내려받아요.' : 'Brushes, papers and covers.\nAnyone can upload.\nAnyone can download.',
          const ui.Offset(156, 530),
          54,
          color: _soft,
          weight: FontWeight.w400,
        );
        _chip(c, isKorean ? '업로드' : 'Upload', const ui.Offset(150, 830));
        _chip(
          c,
          isKorean ? '다운로드' : 'Download',
          const ui.Offset(isKorean ? 370 : 420, 830),
        );
        _card(c, shot['08']!, const ui.Offset(2130, 1180), 900, turn: 7);
        _card(c, shot['09']!, const ui.Offset(1700, 660), 1660, turn: -3);
      });

      // 6: sync and the web client
      await slide('6-sync', const ui.Color(0xFFE6F4F8), (c) {
        _text(
          c,
          isKorean ? '태블릿에서 쓰고, 웹에서 이어서' : 'Write here, continue there',
          const ui.Offset(_w / 2, 60),
          104,
          center: true,
        );
        _text(
          c,
          isKorean ? '내 Google 드라이브로 동기화. 웹 브라우저에서도 설치 없이 쓸 수 있어요.' : 'Synced through your own Google Drive, and it runs in your web browser too',
          const ui.Offset(_w / 2, 198),
          48,
          color: _soft,
          weight: FontWeight.w400,
          center: true,
        );
        _browser(c, shot['web']!, const ui.Offset(940, 330), 1500);
        _tablet(c, shot['01']!, const ui.Rect.fromLTWH(160, 710, 1100, 618.75));
        _sync(c, const ui.Offset(840, 540));
      });
    });
  });
}
