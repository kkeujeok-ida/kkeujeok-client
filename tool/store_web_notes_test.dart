// Writes the sample notes as .kkj files for the web screenshot.
// Run: flutter test tool/store_web_notes_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';

import 'handwriting.dart';
import 'pages.dart';

void main() {
  test('web sample notes', () {
    final dir = Directory('build/store_web')..createSync(recursive: true);
    for (final (i, (title, build)) in <(String, Pg Function())>[
      ('Photosynthesis', lecture1),
      ('Sea Trip', diary2),
      ('Sprint Sync', meeting1),
      ('Calculus', lecture2),
      ('November Diary', diary1),
      ('Journey Map', meeting2),
    ].indexed) {
      final id =
          '01926f3a-0000-7000-8000-${(i + 1).toString().padLeft(12, '0')}';
      File('${dir.path}/$id.kkj').writeAsBytesSync(
        encodeKkj(
          Note.trusted({
            'formatVersion': supportedFormatVersion,
            'noteId': id,
            'meta': {'title': title},
            'metaRev': id,
            'metaSeq': 1,
            'orderRev': id,
            'orderSeq': 1,
            'pages': [
              {
                ...build().page,
                'id': id,
                'rev': id,
                'seq': 1,
                'editedAt': '2026-11-${28 - i}T12:00:00.000Z',
                'editedBy': 'Tab',
              },
            ],
          }),
        ),
      );
    }
  });
}
