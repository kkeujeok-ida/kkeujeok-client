// The pen dialog with the advanced brush settings open, for the tools slide.
// Run: flutter test -j 1 tool/store_advanced_test.dart
import 'dart:io';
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

void main() {
  testWidgets('advanced brush settings', (t) async {
    WidgetsApp.debugAllowBannerOverride = false;
    await t.runAsync(loadFonts);
    final note = Note.trusted({
      'formatVersion': supportedFormatVersion,
      'noteId': _id,
      'meta': {'title': isKorean ? '스프린트 회의' : 'Sprint sync'},
      'metaRev': _id,
      'metaSeq': 1,
      'orderRev': _id,
      'orderSeq': 1,
      'pages': [
        {
          ...meeting1().page,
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
    t.view.physicalSize = const ui.Size(2560, 1440);
    t.view.devicePixelRatio = 2;
    await settle();
    await t.tap(find.text(isKorean ? '스프린트 회의' : 'Sprint sync'));
    await settle();
    await t.tapAt(const ui.Offset(420, 29));
    await settle();
    await t.tap(find.text(isKorean ? '고급 브러시 설정' : 'Advanced brush settings'));
    await settle();
    // turn the four curves on (screenshot px / 2 = dp)
    for (final at in const [
      (1468, 205),
      (1820, 188),
      (1468, 705),
      (1820, 687),
    ]) {
      await t.tapAt(ui.Offset(at.$1 / 2, at.$2 / 2));
      await settle();
    }
    await t.runAsync(() async {
      final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
      final img = await layer.toImage(const ui.Rect.fromLTWH(0, 0, 2560, 1440));
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$outDir/raw-advanced.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
    WidgetsApp.debugAllowBannerOverride = true;
  });
}
