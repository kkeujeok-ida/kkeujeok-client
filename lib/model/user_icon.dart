// Rules of user icons and icon packs (spec/usericon.md, spec/market.md
// market.iconpack). Pure.
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;

import '../sync/version_list.dart' show isTimestamp;
import 'tool_icon.dart';

const marketIconpackMaxBytes = 1048576;

/// Tool id to `{icon, changedAt, ...}`.
typedef Assignments = Map<String, Map<String, Object?>>;

typedef CatalogIcon = ({
  String sha256,
  String? name,
  String? productId,
  String svg,
  ToolIcon icon,
});

final _hash = RegExp(r'^[0-9a-f]{64}$');

/// The text of an icon: one leading U+FEFF removed.
String iconText(String svg) => svg.startsWith('﻿') ? svg.substring(1) : svg;

String iconHash(String text) => sha256.convert(utf8.encode(text)).toString();

/// The text of file [bytes] (a BOM stays); null when they are not UTF-8.
String? utf8Text(List<int> bytes) {
  try {
    final text = utf8.decode(bytes);
    // The decoder drops a leading BOM; keep it so that the bytes round-trip.
    final bom =
        bytes.length >= 3 &&
        bytes[0] == 0xef &&
        bytes[1] == 0xbb &&
        bytes[2] == 0xbf;
    return bom ? '﻿$text' : text;
  } on FormatException {
    return null;
  }
}

/// `usericon.add`
Map<String, Object?> userIconAdd(String svg, List<String> existing) {
  final text = iconText(svg);
  final code = validateToolIcon(text);
  if (code != null) return {'ok': false, 'code': code};
  final icon = parseToolIcon(text)!;
  final hash = iconHash(text);
  return {
    'ok': true,
    'sha256': hash,
    'name': icon.name,
    'viewBox': icon.viewBox,
    'file': '$hash.svg',
    'kkeujeokId': 'icon:$hash',
    'new': !existing.contains(hash),
  };
}

/// The valid entries of a `tools` object.
Assignments iconEntries(Object? tools) {
  bool valid(Object? e) {
    if (e is! Map || !e.containsKey('icon')) return false;
    final icon = e['icon'];
    return (icon == null || (icon is String && _hash.hasMatch(icon))) &&
        isTimestamp(e['changedAt']);
  }

  return {
    if (tools is Map)
      for (final e in tools.entries)
        if (valid(e.value))
          e.key as String: (e.value as Map).cast<String, Object?>(),
  };
}

/// Equal JSON values, whatever the key order.
bool sameJson(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((k) => b.containsKey(k) && sameJson(a[k], b[k]));
  }
  if (a is List && b is List) {
    return a.length == b.length &&
        [for (var i = 0; i < a.length; i++) i]
            .every((i) => sameJson(a[i], b[i]));
  }
  return a == b;
}

/// `usericon.assign` `fn: "set"`
Map<String, Object?> userIconSet({
  required Object? tools,
  required String tool,
  required String? icon,
  required List<num> toolViewBox,
  required List<num>? iconViewBox,
  required String now,
}) {
  if (icon != null && !sameJson(toolViewBox, iconViewBox)) {
    return {'ok': false, 'error': 'viewBox'};
  }
  final next = iconEntries(tools);
  final before = next[tool]?['changedAt'] as String?;
  final changedAt = before != null && before.compareTo(now) >= 0
      ? DateTime.parse(before)
            .add(const Duration(milliseconds: 1))
            .toIso8601String()
      : now;
  next[tool] = {'icon': icon, 'changedAt': changedAt};
  return {'ok': true, 'tools': next};
}

/// `usericon.assign` `fn: "merge"`; `upload`: the result differs from [remote]
/// as given.
({Assignments tools, bool upload}) userIconMerge(
  Object? local,
  Object? remote,
) {
  final tools = iconEntries(local);
  for (final MapEntry(key: id, value: r) in iconEntries(remote).entries) {
    final l = tools[id];
    var take = l == null;
    if (l != null) {
      var c = (r['changedAt'] as String).compareTo(l['changedAt'] as String);
      // `null` is the smallest icon.
      if (c == 0) {
        c = ((r['icon'] as String?) ?? '').compareTo(
          (l['icon'] as String?) ?? '',
        );
      }
      take = c > 0;
    }
    if (take) tools[id] = r;
  }
  return (tools: tools, upload: !sameJson(tools, remote));
}

bool fitsViewBox(ToolIcon icon, List<num> viewBox) =>
    sameJson(icon.viewBox, viewBox);

/// Every icon there is, in picker order (`usericon.choices` without the viewBox
/// filter). [user] is `(sha256, svg)`.
List<CatalogIcon> iconCatalog(
  List<({String sha256, String svg})> user,
  List<Map<String, Object?>> records,
) {
  final out = <CatalogIcon>[];
  final listed = <String>{};
  void add(String raw, String? expected, String? name, String? productId) {
    final svg = iconText(raw);
    final hash = iconHash(svg);
    if ((expected != null && hash != expected) || listed.contains(hash)) return;
    final icon = parseToolIcon(svg);
    if (icon == null) return;
    listed.add(hash);
    out.add((
      sha256: hash,
      name: productId == null ? icon.name : name,
      productId: productId,
      svg: svg,
      icon: icon,
    ));
  }

  for (final u in user) {
    add(u.svg, u.sha256, null, null);
  }
  final packs =
      [
        for (final r in records)
          if (r['kind'] == 'iconpack') r,
      ]..sort(
        (a, b) =>
            (a['productId'] as String).compareTo(b['productId'] as String),
      );
  for (final r in packs) {
    for (final e in (r['icons'] as List).cast<Map>()) {
      add(
        e['svg'] as String,
        null,
        e['name'] as String,
        r['productId'] as String,
      );
    }
  }
  return out;
}

/// `usericon.choices`
Map<String, Object?> userIconChoices({
  required List<num> viewBox,
  required String? assigned,
  required List<({String sha256, String svg})> user,
  required List<Map<String, Object?>> records,
}) {
  final items = [
    for (final c in iconCatalog(user, records))
      if (fitsViewBox(c.icon, viewBox))
        {'sha256': c.sha256, 'name': c.name, 'productId': c.productId},
  ];
  return {
    'items': items,
    'icon': items.any((i) => i['sha256'] == assigned) ? assigned : null,
  };
}

final _control = RegExp(r'[\x00-\x1f\x7f]');
final _surrogate = RegExp(r'\p{Cs}', unicode: true);

/// A pack entry name: 1..40 UTF-16 units, no control character, no lone
/// surrogate.
bool isPackName(Object? v) =>
    v is String &&
    v.isNotEmpty &&
    v.length <= 40 &&
    !_control.hasMatch(v) &&
    !_surrogate.hasMatch(v);

/// `market.iconpack`
Map<String, Object?> marketIconpack(int size, String container, Object? json) {
  Map<String, Object?> fail(String error, [int? index, String? reason]) => {
    'ok': false,
    'error': error,
    'index': ?index,
    'reason': ?reason,
  };
  if (size > marketIconpackMaxBytes) return fail('tooLarge');
  if (container != 'ok') return fail('notJson');
  if (json is! Map || json['format'] != 'kkeujeok.iconpack') {
    return fail('wrongFormat');
  }
  if (json['version'] != 1) return fail('unsupportedVersion');
  final list = json['icons'];
  if (list is! List || list.isEmpty || list.length > 100) {
    return fail('badIconCount');
  }
  final icons = <Map<String, Object?>>[];
  for (final (index, e) in list.indexed) {
    if (e is! Map || !isPackName(e['name'])) return fail('badName', index);
    final svg = e['svg'];
    if (svg is! String) return fail('badIcon', index, 'notString');
    final code = validateToolIcon(iconText(svg));
    if (code != null) return fail('badIcon', index, code);
    icons.add({'name': e['name'], 'svg': svg});
  }
  return {'ok': true, 'icons': icons};
}

bool _finite(Object? v) => switch (v) {
  final num n => n.isFinite,
  final List l => l.every(_finite),
  final Map m => m.values.every(_finite),
  _ => true,
};

/// The file of a pack, read and checked.
Map<String, Object?> readIconpack(List<int> bytes) {
  Object? json;
  var container = 'ok';
  try {
    json = jsonDecode(utf8.decode(bytes));
    // A number too large for a double is not JSON.
    if (!_finite(json)) container = 'notJson';
  } on FormatException {
    container = 'notJson';
  }
  return marketIconpack(
    bytes.length,
    container,
    container == 'ok' ? json : null,
  );
}

Uint8List iconpackBytes(List<({String name, String svg})> icons) => utf8.encode(
  jsonEncode({
    'format': 'kkeujeok.iconpack',
    'version': 1,
    'icons': [
      for (final i in icons) {'name': i.name, 'svg': i.svg},
    ],
  }),
);
