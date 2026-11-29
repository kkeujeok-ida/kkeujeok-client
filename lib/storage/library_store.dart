// The received items on this device (spec/market.md "Library record"): the
// records, which of them Drive does not have yet (and which of those rewrite one
// it had) and which removals Drive does not know yet. Kept in
// `assets/library.json`, so it is cleared with the account's other local data.
import 'dart:convert';
import 'dart:io';

import '../model/market_record.dart';
import 'atomic_file.dart';
import 'note_data.dart';

typedef Library = ({
  List<Map<String, Object?>> records,
  List<String> pending,
  List<String> removed,
  List<String> rewrites,
});

const Library _empty = (records: [], pending: [], removed: [], rewrites: []);

/// The keys an update takes from the new file only (spec/market.md "Updating a
/// received item").
const _contentKeys = {
  'assets',
  'tool',
  'brush',
  'icon',
  'icons',
  'pageCount',
  'cover',
  'papers',
};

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
      removed: (j['removed'] as List? ?? const []).whereType<String>().toList(),
      rewrites: (j['rewrites'] as List? ?? const [])
          .whereType<String>()
          .toList(),
    );
  }

  Future<void> _write(Library l) async => writeFileAtomic(
    await _file(),
    utf8.encode(
      jsonEncode({
        'records': l.records,
        'pending': l.pending,
        'removed': l.removed,
        'rewrites': l.rewrites,
      }),
    ),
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
  /// With [update] the stored record is rewritten, keeping its unknown keys,
  /// and false is returned when it is no longer there.
  Future<bool> add(Map<String, Object?> record, {bool update = false}) =>
      _locked(() async {
        final l = await _load();
        final id = record['productId'] as String;
        var next = record;
        // Drive had it: not pending, or pending as a rewrite already.
        final rewrite =
            update && (!l.pending.contains(id) || l.rewrites.contains(id));
        if (update) {
          final old = l.records.where((r) => r['productId'] == id).firstOrNull;
          if (old == null) return false;
          next = {
            for (final e in old.entries)
              if (!_contentKeys.contains(e.key)) e.key: e.value,
            ...record,
          };
        }
        await _write((
          records: [
            for (final r in l.records)
              if (r['productId'] != id) r,
            next,
          ],
          pending: [...l.pending.where((p) => p != id), id],
          removed: [...l.removed.where((p) => p != id)],
          rewrites: [...l.rewrites.where((p) => p != id), if (rewrite) id],
        ));
        return true;
      });

  /// Drops the record at once and queues its removal from Drive.
  Future<void> remove(String productId) => _locked(() async {
    final l = await _load();
    await _write((
      records: [
        for (final r in l.records)
          if (r['productId'] != productId) r,
      ],
      pending: [...l.pending.where((p) => p != productId)],
      removed: [...l.removed.where((p) => p != productId), productId],
      rewrites: [...l.rewrites.where((p) => p != productId)],
    ));
  });

  /// Another device removed [productId] before its rewrite was sent: the
  /// record goes, and nothing is queued. Nothing for any other record.
  Future<void> dropRewrite(String productId) => _locked(() async {
    final l = await _load();
    if (!l.rewrites.contains(productId)) return;
    await _write((
      records: [
        for (final r in l.records)
          if (r['productId'] != productId) r,
      ],
      pending: [...l.pending.where((p) => p != productId)],
      removed: l.removed,
      rewrites: [...l.rewrites.where((p) => p != productId)],
    ));
  });

  /// Drive has no file of [productId] any more.
  Future<void> removalDone(String productId) => _locked(() async {
    final l = await _load();
    if (!l.removed.contains(productId)) return;
    await _write((
      records: l.records,
      pending: l.pending,
      removed: [...l.removed.where((p) => p != productId)],
      rewrites: l.rewrites,
    ));
  });

  /// A full read of Drive: [read] replaces the cache. Pending uploads and the
  /// ids in [sent] (the listing may lag) stay as they are here; queued removals
  /// and the ids in [gone] stay out. Nothing is written, and false returned,
  /// when [may] says no just before the write (a disconnect cleared the data).
  Future<bool> replace(
    List<Map<String, Object?>> read, {
    required Future<bool> Function() may,
    Set<String> sent = const {},
    Set<String> gone = const {},
  }) => _locked(() async {
    final l = await _load();
    final held = {...l.pending, ...sent};
    final out = {...l.removed, ...gone, ...held};
    if (!await may()) return false;
    await _write((
      records: [
        for (final r in l.records)
          if (held.contains(r['productId'])) r,
        for (final r in read)
          if (!out.contains(r['productId'])) r,
      ],
      pending: l.pending,
      removed: l.removed,
      rewrites: l.rewrites,
    ));
    return true;
  });

  /// Drive has [version] of [productId] now. Nothing when the data was cleared
  /// or another version was received meanwhile: that one stays pending.
  Future<void> uploaded(String productId, num version) => _locked(() async {
    final l = await _load();
    if (!l.pending.contains(productId) ||
        !l.records.any(
          (r) => r['productId'] == productId && r['version'] == version,
        )) {
      return;
    }
    await _write((
      records: l.records,
      pending: [...l.pending.where((p) => p != productId)],
      removed: l.removed,
      rewrites: [...l.rewrites.where((p) => p != productId)],
    ));
  });
}
