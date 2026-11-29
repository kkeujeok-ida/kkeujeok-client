// The upload popup's temporary save: one draft per account, on this device
// only (in the app's note data, so a logout removes it), never sent.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../storage/atomic_file.dart';
import '../storage/note_data.dart' show marketDraftDirName;
import 'upload_sources.dart';
import 'validation.dart';

class UploadDraft {
  const UploadDraft({
    required this.productId,
    required this.kind,
    required this.choice,
    required this.file,
    required this.title,
    required this.description,
    required this.photos,
    this.marks = noDiaryMarks,
  });

  /// Kept so that publishing the draft cannot make a second product after an
  /// unanswered send.
  final String productId;
  final MarketKind kind;
  final String choice;
  final MarketFile? file;
  final String title, description;
  final List<({String id, Uint8List bytes})> photos;

  /// The page marks of a diary.
  final DiaryMarks marks;
}

class MarketDraftStore {
  MarketDraftStore(this._dir);

  final Future<Directory> Function() _dir;

  Future<File> _file(String account) async => File(
    '${(await _dir()).path}/$marketDraftDirName/'
    '${Uri.encodeComponent(account)}.json',
  );

  /// Null when there is none or it cannot be read.
  Future<UploadDraft?> read(String account) async {
    try {
      final j = jsonDecode(await (await _file(account)).readAsString()) as Map;
      final file = j['file'] as Map?;
      return UploadDraft(
        productId: j['productId'] as String,
        kind: MarketKind.values.byName(j['kind'] as String),
        choice: j['choice'] as String,
        file: file == null
            ? null
            : (
                name: file['name'] as String,
                bytes: base64Decode(file['bytes'] as String),
              ),
        marks: (
          cover: j['cover'] as int?,
          papers: ((j['papers'] as List?) ?? const []).cast<int>().toList(),
        ),
        title: j['title'] as String,
        description: j['description'] as String,
        photos: [
          for (final p in j['photos'] as List)
            (
              id: (p as Map)['id'] as String,
              bytes: base64Decode(p['bytes'] as String),
            ),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String account, UploadDraft d) async => writeFileAtomic(
    await _file(account),
    utf8.encode(
      jsonEncode({
        'productId': d.productId,
        'kind': d.kind.name,
        'choice': d.choice,
        if (d.file case final f?)
          'file': {'name': f.name, 'bytes': base64Encode(f.bytes)},
        'cover': d.marks.cover,
        'papers': d.marks.papers,
        'title': d.title,
        'description': d.description,
        'photos': [
          for (final p in d.photos)
            {'id': p.id, 'bytes': base64Encode(p.bytes)},
        ],
      }),
    ),
  );

  Future<void> delete(String account) async {
    try {
      await (await _file(account)).delete();
    } catch (_) {} // nothing to remove
  }
}
