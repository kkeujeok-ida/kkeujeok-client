import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/storage/new_note_defaults_store.dart';

void main() {
  test('pushRecent: most recent first, no duplicates, at most 3', () {
    var l = <(int, int)>[];
    for (final s in [(100, 100), (200, 100), (100, 100), (300, 300), (400, 400)]) {
      l = pushRecent(l, s);
    }
    expect(l, [(400, 400), (300, 300), (100, 100)]);
  });

  test('custom sizes persist without prefs for the session', () async {
    final s = NewNoteDefaultsStore(null);
    await s.addCustomSize(500, 600);
    await s.addCustomSize(500, 600);
    await s.pushRecentSize(500, 600);
    expect(s.customSizes(), [(500, 600)]);
    expect(s.recentSizes(), [(500, 600)]);
    await s.removeCustomSize(500, 600);
    expect(s.customSizes(), isEmpty);
  });
}
