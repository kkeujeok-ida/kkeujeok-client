import 'dart:convert';
import 'dart:io';

import '../model/custom_rules.dart';
import '../model/image_rules.dart' show isAssetHash;
import 'asset_store.dart';
import 'atomic_file.dart';
import 'image_intake.dart';
import 'note_data.dart';

enum CustomKind { cover, paper }

/// [name] is the user's label; null shows the default "내 이미지 N".
typedef UserAsset = ({String hash, String ext, String? name});

const userAssetNameMax = 40;

/// The user covers and papers this device lists (spec/custom.md). Only the
/// list is kept here (`assets/user_assets.json`, not synced: the note file and
/// Drive carry the images a note uses); the bytes are ordinary assets.
/// Removing from the list never deletes the file: notes that use it still draw.
class UserAssets {
  UserAssets(this._data, this._assets);

  final NoteData _data;
  final AssetStore _assets;

  Future<File> _file() async => File(
    '${(await _data.rootDir()).path}${Platform.pathSeparator}assets'
    '${Platform.pathSeparator}user_assets.json',
  );

  Future<Map<String, List<UserAsset>>> _read() async {
    final out = {for (final k in CustomKind.values) k.name: <UserAsset>[]};
    try {
      final j = jsonDecode(await (await _file()).readAsString());
      for (final k in out.keys) {
        for (final e in (j[k] as List? ?? const [])) {
          if (e is Map &&
              isAssetHash(e['hash']) &&
              (e['ext'] == 'jpg' || e['ext'] == 'png')) {
            final n = e['name'];
            out[k]!.add((
              hash: e['hash'] as String,
              ext: e['ext'] as String,
              name: n is String && n.isNotEmpty ? n : null,
            ));
          }
        }
      }
    } catch (_) {
      // missing or unreadable: an empty list
    }
    return out;
  }

  Future<void> _write(Map<String, List<UserAsset>> m) async {
    final j = {
      for (final e in m.entries)
        e.key: [
          for (final a in e.value)
            {'hash': a.hash, 'ext': a.ext, if (a.name != null) 'name': a.name},
        ],
    };
    await writeFileAtomic(await _file(), utf8.encode(jsonEncode(j)));
  }

  Future<List<UserAsset>> list(CustomKind kind) async =>
      (await _read())[kind.name]!;

  /// Checks [img] with `custom.accept` and stores it. Returns the asset, or
  /// the error code of the rule (`unsupported`, `tooLarge`, `tooSmall`,
  /// `tooManyPixels`, `limitReached`). A converted (HEIC) picture is
  /// `unsupported`: there is no conversion for user images.
  Future<({UserAsset? asset, String? error})> add(
    CustomKind kind,
    PickedImage img, {
    String? name,
  }) async {
    final m = await _read();
    final mine = m[kind.name]!;
    final head = [
      for (final b in img.bytes.take(12)) b.toRadixString(16).padLeft(2, '0'),
    ].join();
    final r = customAccept(
      head,
      img.bytes.length,
      img.pxWidth,
      img.pxHeight,
      mine.length,
    );
    if (img.converted) return (asset: null, error: 'unsupported');
    final hash = AssetStore.sha256Hex(img.bytes);
    // The same image twice is one asset.
    final same = mine.where((a) => a.hash == hash);
    if (same.isNotEmpty) return (asset: same.first, error: null);
    if (r['error'] != null) return (asset: null, error: r['error'] as String);
    final ext = r['ext'] as String;
    await _assets.write(img.bytes, ext);
    final a = (hash: hash, ext: ext, name: name);
    mine.add(a);
    await _write(m);
    return (asset: a, error: null);
  }

  /// Sets the label of [hash]; a blank [name] restores the default.
  Future<void> rename(CustomKind kind, String hash, String name) async {
    final m = await _read();
    final l = m[kind.name]!;
    final i = l.indexWhere((a) => a.hash == hash);
    if (i < 0) return;
    final t = String.fromCharCodes(name.trim().runes.take(userAssetNameMax));
    l[i] = (hash: l[i].hash, ext: l[i].ext, name: t.isEmpty ? null : t);
    await _write(m);
  }

  /// Moves the entry at [from] to [to] (indexes of the list before the move).
  Future<void> move(CustomKind kind, int from, int to) async {
    final m = await _read();
    final l = m[kind.name]!;
    if (from < 0 || from >= l.length || to < 0 || to >= l.length) return;
    l.insert(to, l.removeAt(from));
    await _write(m);
  }

  Future<void> remove(CustomKind kind, String hash) async {
    final m = await _read();
    m[kind.name]!.removeWhere((a) => a.hash == hash);
    await _write(m);
  }
}
