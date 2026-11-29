// What can be uploaded: the user's own brush presets, papers and covers, or a
// picked file. Both are checked with the market.* rules; nothing here changes
// the user's data.
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../model/brush_preset.dart';
import '../model/custom_rules.dart';
import '../model/user_icon.dart';
import '../storage/asset_store.dart';
import '../storage/brush_file.dart';
import '../storage/user_assets.dart';
import 'diary.dart' show checkDiary;
import 'validation.dart';

enum MarketKind { brush, paper, cover, diary, iconpack }

typedef MarketFile = ({String name, Uint8List bytes});

/// A checked file, or why it cannot be uploaded.
/// `index`: the icon of a refused pack, from 0.
typedef MarketItem = ({
  MarketFile? file,
  String? error,
  String? reason,
  int? index,
});

/// The system picker: `.kkjbrush` for a brush, `.kkjicons` or SVG files for
/// icons, else JPEG or PNG. [photos] allows several. Empty when nothing was chosen.
typedef MarketPicker = Future<List<MarketFile>> Function(
  MarketKind kind, {
  bool photos,
});

final marketPickerProvider = Provider<MarketPicker>(
  (ref) => (kind, {bool photos = false}) async {
    // Android knows no MIME type for `.kkjbrush`: any file, then checked.
    final any = kind == MarketKind.brush || kind == MarketKind.iconpack;
    final type = any ? FileType.any : FileType.custom;
    final extensions = any
        ? null
        : kind == MarketKind.diary
        ? const ['pdf']
        : const ['jpg', 'jpeg', 'png'];
    final picked = photos
        ? await FilePicker.pickFiles(type: type, allowedExtensions: extensions)
        : [
            ?await FilePicker.pickFile(
              type: type,
              allowedExtensions: extensions,
            ),
          ];
    return [
      for (final f in picked) (name: f.name, bytes: await f.readAsBytes()),
    ];
  },
);

MarketItem _bad(String error, [String? reason, int? index]) =>
    (file: null, error: error, reason: reason, index: index);

/// The item of [file], or the error the server would give for it.
Future<MarketItem> checkItem(MarketKind kind, MarketFile file) async {
  final bytes = file.bytes;
  Map<String, Object?> r;
  if (kind == MarketKind.iconpack) {
    r = readIconpack(bytes);
  } else if (kind == MarketKind.diary) {
    r = await checkDiary(bytes);
  } else if (kind == MarketKind.brush) {
    if (bytes.length > marketBrushMaxBytes) return _bad('tooLarge');
    final read = await readBrushFile(
      bytes,
      maxRaw: marketBrushMaxUnpackedBytes,
    );
    r = marketBrush(
      container: read.container,
      gzipSize: read.gzipSize,
      unpackedSize: read.unpackedSize,
      json: read.json,
      facts: read.facts,
    );
  } else {
    var width = 0, height = 0;
    if (bytes.length <= customMaxBytes) {
      try {
        final info = img.findDecoderForData(bytes)!.startDecode(bytes)!;
        (width, height) = (info.width, info.height);
      } catch (_) {
        return _bad('unsupported');
      }
    }
    final head = [
      for (final b in bytes.take(12)) b.toRadixString(16).padLeft(2, '0'),
    ].join();
    r = marketImage(head, bytes.length, width, height);
  }
  if (r['ok'] != true) {
    return _bad(
      r['error'] as String,
      r['reason'] as String?,
      r['index'] as int?,
    );
  }
  return (file: file, error: null, reason: null, index: null);
}

/// One pack of the chosen icons; an icon without a name gets [fallback].
Future<MarketItem> iconsItem(
  List<CatalogIcon> icons,
  String Function(int n) fallback,
) => checkItem(MarketKind.iconpack, (
  name: 'icons.kkjicons',
  bytes: iconpackBytes([
    for (final (i, c) in icons.indexed)
      (name: isPackName(c.name) ? c.name! : fallback(i + 1), svg: c.svg),
  ]),
));

Future<MarketItem> presetItem(BrushPreset preset, AssetStore store) async {
  // A preset without brush settings still has to make a valid file.
  final bytes = await buildBrushFile(
    name: preset.name,
    tool: preset.tool,
    brush: preset.brush ?? <String, Object?>{},
    store: store,
  );
  if (bytes == null) return _bad('notOnDevice');
  return checkItem(MarketKind.brush, (
    name: '${preset.tool}.kkjbrush',
    bytes: Uint8List.fromList(bytes),
  ));
}

Future<MarketItem> userItem(
  MarketKind kind,
  UserAsset asset,
  AssetStore store,
) async {
  final bytes = await store.read(asset.hash);
  if (bytes == null) return _bad('notOnDevice');
  return checkItem(kind, (
    name: '${kind.name}.${asset.ext}',
    bytes: Uint8List.fromList(bytes),
  ));
}
