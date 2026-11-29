// Rules of the library record (spec/market.md market.record,
// market.recordDuplicates, market.choices). Pure.
import 'brush_advanced.dart' show brushAssetRefs;
import 'pdf_rules.dart' show isPdfBackground;
import 'user_icon.dart' show isPackName;

final _productId = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);
final _hash = RegExp(r'^[0-9a-f]{64}$');

bool _isRecord(Object? j) {
  if (j is! Map) return false;
  final id = j['productId'], version = j['version'], kind = j['kind'];
  final name = j['name'], assets = j['assets'];
  if (id is! String || !_productId.hasMatch(id)) return false;
  if (version is! num || !(version >= 1) || version % 1 != 0) return false;
  if (name is! String || name.isEmpty || name.runes.length > 60) return false;
  if (assets is! List ||
      !assets.every((a) => a is String && _hash.hasMatch(a))) {
    return false;
  }
  if (kind == 'paper' || kind == 'cover' || kind == 'diary') {
    if (assets.length != 1 || ['tool', 'brush', 'icon'].any(j.containsKey)) {
      return false;
    }
    return kind != 'diary' || _isDiaryMarks(j, assets.first as String);
  }
  if (kind == 'iconpack') {
    final icons = j['icons'];
    return assets.isEmpty &&
        !['tool', 'brush', 'icon'].any(j.containsKey) &&
        icons is List &&
        icons.isNotEmpty &&
        icons.length <= 100 &&
        icons.every(
          (e) => e is Map && isPackName(e['name']) && e['svg'] is String,
        );
  }
  final tool = j['tool'], brush = j['brush'];
  if (kind != 'brush' || tool is! String || tool.isEmpty || brush is! Map) {
    return false;
  }
  if (j.containsKey('icon') && j['icon'] is! String) return false;
  final named = brushAssetRefs(brush).toSet();
  return assets.length == named.length &&
      assets.toSet().length == named.length &&
      named.containsAll(assets);
}

bool _isDiaryMarks(Map j, String asset) {
  bool whole(Object? v, num min, num max) =>
      v is num && v % 1 == 0 && v >= min && v <= max;
  final count = j['pageCount'], cover = j['cover'], papers = j['papers'];
  if (!whole(count, 1, 500)) return false;
  final last = (count as num) - 1;
  if (!j.containsKey('cover') || (cover != null && !whole(cover, 0, last))) {
    return false;
  }
  if (papers is! List) return false;
  num before = -1;
  for (final p in papers) {
    if (p is! Map || !whole(p['page'], before + 1, last)) return false;
    before = p['page'] as num;
    final w = p['width'], h = p['height'];
    if (w is! num || h is! num || !(w > 0) || !(h > 0)) return false;
    if (!isPdfBackground({
      ...p,
      'type': 'pdf',
      'asset': asset,
      'page': before.toInt(),
    })) {
      return false;
    }
  }
  return true;
}

/// `market.record`.
Map<String, Object?> marketRecord(Object? json) => {'ok': _isRecord(json)};

/// `market.recordDuplicates`: [items] are `{id, version, createdTime}`.
Map<String, Object?> marketRecordDuplicates(List<Map<String, Object?>> items) {
  final sorted = [...items]
    ..sort((a, b) {
      var c = (b['version'] as num).compareTo(a['version'] as num);
      if (c == 0) {
        c = (a['createdTime'] as String).compareTo(b['createdTime'] as String);
      }
      return c != 0 ? c : (a['id'] as String).compareTo(b['id'] as String);
    });
  return {
    'keep': sorted.first['id'],
    'trash': [for (final i in sorted.skip(1)) i['id']],
  };
}

/// `market.choices`: [records] are valid, with distinct `productId`.
Map<String, Object?> marketChoices(
  String kind,
  List<String> local,
  List<Map<String, Object?>> records,
) {
  final mine =
      [
        for (final r in records)
          if (r['kind'] == kind) r,
      ]..sort(
        (a, b) =>
            (a['productId'] as String).compareTo(b['productId'] as String),
      );
  final listed = {...local};
  return {
    'items': kind == 'brush'
        ? [
            for (final r in mine) {'productId': r['productId']},
          ]
        : [
            for (final h in local) {'asset': h, 'productId': null},
            for (final r in mine)
              if (listed.add((r['assets'] as List).first as String))
                {
                  'asset': (r['assets'] as List).first,
                  'productId': r['productId'],
                },
          ],
    'userCount': local.length,
  };
}
