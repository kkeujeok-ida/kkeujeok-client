// Play Store screenshots: the real editor showing synthetic sample notes.
// Run: flutter test -j 1 tool/store_pages_test.dart  (writes ../store_assets/*.png)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/model/text_metrics.dart';
import 'package:kkeujeok/render/tool_icons.dart';
import 'package:kkeujeok/storage/hint_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/pen_toolbar.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/shell_test.dart' show pumpApp;
import 'handwriting.dart';
import 'pages.dart';

const _id = '01926f3a-0000-7000-8000-000000000001';

Future<void> loadFonts() async {
  await TextMetrics.load();
  await ToolIcons.load();
  const dir = 'assets/fonts/Pretendard';
  for (final (family, files) in [
    (
      'Pretendard',
      ['$dir-Regular.otf', '$dir-Medium.otf', '$dir-SemiBold.otf'],
    ),
    ('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']),
  ]) {
    final l = FontLoader(family);
    for (final f in files) {
      l.addFont(rootBundle.load(f));
    }
    await l.load();
  }
}

void main() {
  // (page, note title, open the pen dialog: saved as 07-pen-settings)
  for (final (build, title, popover) in <(Pg Function(), String, bool)>[
    (lecture1, isKorean ? '생명과학 3주차' : 'Bio week 3', false),
    (lecture2, isKorean ? '수학 5강' : 'Calculus', false),
    (meeting1, isKorean ? '스프린트 회의' : 'Sprint sync', false),
    (meeting2, isKorean ? '기획 워크숍' : 'Workshop', false),
    (diary1, isKorean ? '11월 다이어리' : 'November', false),
    (diary2, isKorean ? '강릉 여행' : 'Sea trip', false),
    (meeting1, isKorean ? '도구 설정' : 'Pen setup', true),
  ]) {
    testWidgets(title, (t) async {
      WidgetsApp.debugAllowBannerOverride = false;
      await t.runAsync(loadFonts);
      final page = build();
      final note = Note.trusted({
        'formatVersion': supportedFormatVersion,
        'noteId': _id,
        'meta': {'title': title},
        'metaRev': _id,
        'metaSeq': 1,
        'orderRev': _id,
        'orderSeq': 1,
        'pages': [
          {
            ...page.page,
            'id': _id,
            'rev': _id,
            'seq': 1,
            'editedAt': '2026-11-28T12:00:00.000Z',
            'editedBy': 'Tab',
          },
        ],
      });
      final docs = Directory.systemTemp.createTempSync('kkj-store-');
      File('${docs.path}/$noteDataDirName/$_id/working.kkj')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(encodeKkj(note));

      Future<void> settle() async {
        for (var i = 0; i < 120; i++) {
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
        device: const [ui.Locale(isKorean ? 'ko' : 'en')],
        prefs: {'hintDone.penEdit': true},
        overrides: [hintStoreProvider.overrideWithValue(hints)],
      );
      t.view.physicalSize = const ui.Size(2560, 1440); // 1280 x 720 dp, 16:9
      t.view.devicePixelRatio = 2;
      await settle();
      await t.tap(find.text(title));
      await settle();
      if (popover) {
        // A second tap on the selected pen slot opens its dialog.
        await t.tapAt(const ui.Offset(420, 29));
        await settle();
        expect(find.byType(PenEditDialog), findsOneWidget);
      }
      await t.runAsync(() async {
        final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
        final img = await layer.toImage(
          const ui.Rect.fromLTWH(0, 0, 2560, 1440),
        );
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory(outDir).createSync(recursive: true);
        File('$outDir/${popover ? '07-pen-settings' : page.name}.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      });
      WidgetsApp.debugAllowBannerOverride = true;
    });
  }
}
