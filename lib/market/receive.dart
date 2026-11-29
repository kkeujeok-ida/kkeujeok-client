// Story 65.6: receiving a product (spec/market.md "GET .../file" and "Library
// record"): download, verify, then assets and record on this device.
import '../model/brush_advanced.dart' show brushAssetAccept;
import '../model/custom_rules.dart' show customMaxBytes;
import '../model/market_record.dart';
import '../model/user_icon.dart';
import '../storage/asset_store.dart';
import '../storage/brush_file.dart';
import '../storage/library_store.dart';
import 'api.dart';
import 'diary.dart' show checkDiary;
import 'upload_sources.dart';
import 'validation.dart';

const _invalid = MarketException('invalidFile');

/// The page marks of a file response, typed; anything else is an invalid file.
DiaryMarks _marksOf(Object? v) {
  // A number with no fraction is whole (spec/market.md "Page marks").
  int whole(Object? n) => n is num && n % 1 == 0 ? n.toInt() : throw _invalid;
  if (v case {'cover': final Object? cover, 'papers': final List papers}) {
    return (
      cover: cover == null ? null : whole(cover),
      papers: [for (final p in papers) whole(p)],
    );
  }
  throw _invalid;
}

/// Saves nothing unless the file passes the SHA-256 and the upload check.
/// With [update] the record already there is rewritten. Returns the received
/// record. Throws [MarketException] (`invalidFile`,
/// `storeFailed` or a request's code).
Future<Map<String, Object?>> receiveProduct(
  MarketApi api,
  MarketCard card, {
  required AssetStore assets,
  required LibraryStore library,
  required Future<bool> Function() adoptAccount,
  required String? Function() account,
  bool update = false,
}) async {
  // A disconnect or switch during the download must not write the data back.
  final sub = account();
  void sameAccount() {
    if (sub == null || account() != sub) {
      throw const MarketException('storeFailed');
    }
  }

  final isBrush = card.kind == 'brush';
  final file = await api.file(card.productId);
  final bytes = await api.download(
    file.url,
    isBrush
        ? marketBrushMaxBytes
        : card.kind == 'diary'
        ? marketDiaryMaxBytes
        : card.kind == 'iconpack'
        ? marketIconpackMaxBytes
        : customMaxBytes,
  );
  if (AssetStore.sha256Hex(bytes) != file.sha256) throw _invalid;

  final files = <(List<int>, String)>[]; // bytes, ext
  final Map<String, Object?> record;
  final head = {
    'productId': card.productId,
    'version': file.version,
    'kind': card.kind,
    'name': card.title,
  };
  if (isBrush) {
    final read = await readBrushFile(
      bytes,
      maxRaw: marketBrushMaxUnpackedBytes,
    );
    final r = marketBrush(
      container: read.container,
      gzipSize: read.gzipSize,
      unpackedSize: read.unpackedSize,
      json: read.json,
      facts: read.facts,
    );
    if (r['ok'] != true) throw _invalid;
    final refs = (r['assets'] as List).cast<String>().toSet().toList();
    for (final h in refs) {
      final f = read.facts[h]!;
      final ext = brushAssetAccept(f.head, f.size, f.width, f.height)['ext']!;
      files.add((read.data[h]!, ext));
    }
    record = {
      ...head,
      'assets': refs,
      'tool': r['tool'],
      'brush': r['brush'],
      'icon': ?(read.json as Map)['icon'],
    };
  } else if (card.kind == 'iconpack') {
    final r = readIconpack(bytes);
    if (r['ok'] != true) throw _invalid;
    record = {...head, 'assets': <String>[], 'icons': r['icons']};
  } else if (card.kind == 'diary') {
    final r = await checkDiary(bytes, _marksOf(file.pages));
    if (r['ok'] != true) throw _invalid;
    files.add((bytes, 'pdf'));
    record = {
      ...head,
      'assets': [file.sha256],
      'pageCount': r['pageCount'],
      'cover': r['cover'],
      'papers': r['papers'],
    };
  } else {
    final item = await checkItem(
      card.kind == 'paper' ? MarketKind.paper : MarketKind.cover,
      (name: card.kind, bytes: bytes),
    );
    if (item.error != null) throw _invalid;
    files.add((bytes, bytes.first == 0xff ? 'jpg' : 'png'));
    record = {
      ...head,
      'assets': [file.sha256],
    };
  }
  if (marketRecord(record)['ok'] != true) throw _invalid;

  try {
    sameAccount();
    if (!await adoptAccount()) throw const MarketException('storeFailed');
    for (final (b, ext) in files) {
      sameAccount();
      await assets.write(b, ext);
    }
    sameAccount();
    if (!await library.add(record, update: update)) {
      throw const MarketException('storeFailed'); // removed meanwhile
    }
  } on MarketException {
    rethrow;
  } catch (_) {
    throw const MarketException('storeFailed');
  }
  return record;
}
