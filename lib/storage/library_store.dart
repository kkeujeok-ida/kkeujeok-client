// The received items on this device (spec/market.md "Library record"): the
// records and which of them Drive does not have yet. Kept in
// `assets/library.json`, so it is cleared with the account's other local data.
import 'dart:convert';
import 'dart:io';

import '../model/market_record.dart';
import 'atomic_file.dart';
import 'note_data.dart';

typedef Library = ({List<Map<String, Object?>> records, List<String> pending});

const Library _empty = (records: [], pending: []);

class LibraryStore {
  LibraryStore(this._data);

  final NoteData _data;
  Future<void> _tail = Future<void>.value();

  Future<T> _locked<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  Future<File> _file() async => File(
    '${(await _data.rootDir()).path}${Platform.pathSeparator}assets'
    '${Platform.pathSeparator}library.json',
  );

  /// Throws for a file that is there but unreadable.
  Future<Library> _load() async {
    final f = await _file();
    if (!await f.exists()) return _empty;
    final j = jsonDecode(await f.readAsString()) as Map;
    return (
      records: [
        for (final r in j['records'] as List)
          if (marketRecord(r)['ok'] == true) (r as Map).cast<String, Object?>(),
      ],
      pending: (j['pending'] as List).whereType<String>().toList(),
    );
  }

  Future<void> _write(Library l) async => writeFileAtomic(
    await _file(),
    utf8.encode(jsonEncode({'records': l.records, 'pending': l.pending})),
  );

  /// Never throws; an unreadable file reads as empty.
  Future<Library> read() => _locked(() async {
    try {
      return await _load();
    } catch (_) {
      return _empty;
    }
  });

  /// Saves [record] (replacing one of the same product) as not yet uploaded.
  /// Throws when it cannot be written; an unreadable file is not overwritten.
  Future<void> add(Map<String, Object?> record) => _locked(() async {
    final l = await _load();
    final id = record['productId'] as String;
    await _write((
      records: [
        for (final r in l.records)
          if (r['productId'] != id) r,
        record,
      ],
      pending: [...l.pending.where((p) => p != id), id],
    ));
  });

  /// Drive has [productId] now. Nothing when the data was cleared meanwhile.
  Future<void> uploaded(String productId) => _locked(() async {
    final l = await _load();
    if (!l.pending.contains(productId)) return;
    await _write((
      records: l.records,
      pending: [...l.pending.where((p) => p != productId)],
    ));
  });
}
