// What can be uploaded: the user's own brush presets, papers and covers, or a
// picked file. Both are checked with the market.* rules; nothing here changes
// the user's data.
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../model/brush_preset.dart';
import '../model/custom_rules.dart';
import '../storage/asset_store.dart';
import '../storage/brush_file.dart';
import '../storage/user_assets.dart';
import 'diary.dart' show checkDiary;
import 'validation.dart';

enum MarketKind { brush, paper, cover, diary }

typedef MarketFile = ({String name, Uint8List bytes});

/// A checked file, or why it cannot be uploaded.
typedef MarketItem = ({MarketFile? file, String? error, String? reason});

/// The system picker: `.kkjbrush` for a brush, else JPEG or PNG. [photos]
/// allows several. Empty when nothing was chosen.
typedef MarketPicker = Future<List<MarketFile>> Function(
  MarketKind kind, {
  bool photos,
});

final marketPickerProvider = Provider<MarketPicker>(
  (ref) => (kind, {bool photos = false}) async {
    // Android knows no MIME type for `.kkjbrush`: any file, then checked.
    final type = kind == MarketKind.brush ? FileType.any : FileType.custom;
    final extensions = kind == MarketKind.brush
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

MarketItem _bad(String error, [String? reason]) =>
    (file: null, error: error, reason: reason);

/// The item of [file], or the error the server would give for it.
Future<MarketItem> checkItem(MarketKind kind, MarketFile file) async {
  final bytes = file.bytes;
  Map<String, Object?> r;
  if (kind == MarketKind.diary) {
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
    return _bad(r['error'] as String, r['reason'] as String?);
  }
  return (file: file, error: null, reason: null);
}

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
