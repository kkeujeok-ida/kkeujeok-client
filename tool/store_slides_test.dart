// Google Play listing slides (2560 x 1440) composed from ../store_assets.
// Run: flutter test -j 1 tool/store_slides_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'handwriting.dart' show isKorean, outDir;
import 'store_pages_test.dart' show loadFonts;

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

void main() {
  testWidgets('slides', (t) async {
    await t.runAsync(() async {
      await loadFonts();
      const dir = outDir;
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
        ])
          n.substring(0, 2): await _load('$dir/$n.png'),
        'adv': await _load('$dir/raw-advanced.png'),
        'logo': await _load('../assets_raw/kkeujeok_logo.png'),
      };
      // The note page only, without the editor toolbar.
      const page = ui.Rect.fromLTWH(0, 116, 2560, 1324);

      Future<void> slide(
        String name,
        ui.Color ground,
        void Function(ui.Canvas) draw,
      ) async {
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec)
          ..clipRect(const ui.Rect.fromLTWH(0, 0, _w, _h))
          ..drawColor(ground, ui.BlendMode.src);
        draw(c);
        final img = await rec.endRecording().toImage(_w.toInt(), _h.toInt());
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/slides/$name.png')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      }

      // 1: cover, in the feature graphic's colours
      await slide('1-cover', _cream, (c) {
        _card(c, shot['05']!, const ui.Offset(2140, 330), 1100, turn: 9);
        _card(c, shot['02']!, const ui.Offset(2260, 1110), 1100, turn: -7);
        _card(c, shot['01']!, const ui.Offset(1900, 730), 1240, turn: -3);
        _card(c, shot['logo']!, const ui.Offset(340, 330), 320, radius: 74);
        _text(c, isKorean ? '끄적' : 'Kkeujeok', const ui.Offset(540, 270), 96);
        _text(
          c,
          isKorean
              ? '끄적이고,\n간직하고,\n내 것으로.'
              : 'Scribble it.\nKeep it.\nMake it yours.',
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

      // 3: diary and journaling
      await slide('3-journal', const ui.Color(0xFFFFEEE3), (c) {
        _text(
          c,
          isKorean ? '하루를 끄적이다' : 'Doodle your days',
          const ui.Offset(150, 130),
          112,
        );
        _text(
          c,
          isKorean ? '일기, 플래너, 여행 기록까지.\n형광펜, 크레용, 수채 브러시,\n테이프로 진짜 공책처럼.' : 'Diaries, planners and travel logs:\nhighlighters, crayons, watercolor\nand tape, just like a real notebook.',
          const ui.Offset(156, 310),
          48,
          color: _soft,
          weight: FontWeight.w400,
        );
        _card(c, shot['06']!, const ui.Offset(1850, 420), 1280, turn: 4);
        _card(
          c,
          shot['04']!,
          const ui.Offset(640, 1080),
          1060,
          turn: -5,
          src: page,
        );
        _card(c, shot['05']!, const ui.Offset(1600, 990), 1440, turn: -2);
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
        // the tablet: dark body, thin bezel, camera dot, the screen inside
        const screen = ui.Rect.fromLTWH(380, 322, 1800, 1012.5);
        final body = ui.RRect.fromRectAndRadius(
          screen.inflate(44),
          const ui.Radius.circular(70),
        );
        c.drawRRect(
          body.shift(const ui.Offset(0, 28)),
          ui.Paint()
            ..color = const ui.Color(0x45000000)
            ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 40),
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
          ui.Offset(screen.left - 22, screen.center.dy),
          7,
          ui.Paint()..color = const ui.Color(0xFF3A3F4B),
        );
        final img = shot['adv']!;
        c.save();
        c.clipRRect(
          ui.RRect.fromRectAndRadius(screen, const ui.Radius.circular(26)),
        );
        c.drawImageRect(
          img,
          ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          screen,
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
        c.restore();
      });

      // 5: market
      await slide('5-market', const ui.Color(0xFFE4F6EA), (c) {
        _text(
          c,
          isKorean ? '만든 것을\n함께 나누기' : 'Share what\nyou make',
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
    });
  });
}
