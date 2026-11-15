import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/export/export_rules.dart';
import 'package:kkeujeok/model/image_rules.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ops/ops.dart';

// Story 32.5: a custom-image page in the export plan and the upload set.
void main() {
  final h = 'ab' * 32;
  final note = createNote(
    title: 'n',
    existingTitles: const [],
    background: 'plain',
    orientation: 'portrait',
    noteId: 'n1',
    pageId: 'p1',
    pageRev: 'r',
    metaRev: 'r',
    orderRev: 'r',
    now: '2026-11-15T00:00:00.000Z',
    editedBy: 'd',
  ).note!;
  final json = note.copyJson();
  ((json['pages'] as List).first as Map)['background'] = {
    'type': 'custom',
    'asset': h,
  };
  final custom = note.copyJson()..addAll(json);

  test('plan: custom page has no paper and needs its asset', () {
    final n = Note.trusted(custom);
    final range = {'mode': 'all', 'current': 1};
    expect(exportPlan(n, range, <String>{})['error'], 'assetMissing');
    final plan = exportPlan(n, range, {h});
    final p = (plan['pages'] as List).first as Map;
    expect(plan['assets'], [h]);
    expect(p['background'], 'custom');
    expect(p['custom'], {'asset': h});
    expect(p.containsKey('paper'), isFalse);
    expect(p['lines'], 0);
    expect(referencedAssets(n), [h]);
  });
}
