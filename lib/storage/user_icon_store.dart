// The user icons and tool assignments of this device (spec/usericon.md
// "Storage"): what Drive does not have yet and the removals it does not know.
// Kept in `assets/icons.json`, so it is cleared with the account's other local
// data.
import 'dart:convert';
import 'dart:io';

import '../model/user_icon.dart';
import 'atomic_file.dart';
import 'note_data.dart';

typedef UserIcon = ({String sha256, String svg});

/// [dirty]: the assignments changed here since Drive had them.
typedef UserIcons = ({
  List<UserIcon> icons,
  List<String> pending,
  List<String> removed,
  Assignments tools,
  bool dirty,
});

const UserIcons _empty = (
  icons: [],
  pending: [],
  removed: [],
  tools: {},
  dirty: false,
);

class UserIconStore {
  UserIconStore(this._data);

  final NoteData _data;
  Future<void> _tail = Future<void>.value();

  Future<T> _locked<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  Future<File> _file() async => File(
    '${(await _data.rootDir()).path}${Platform.pathSeparator}assets'
    '${Platform.pathSeparator}icons.json',
  );

  /// Throws for a file that is there but unreadable.
  Future<UserIcons> _load() async {
    final f = await _file();
    if (!await f.exists()) return _empty;
    final j = jsonDecode(await f.readAsString()) as Map;
    return (
      icons: [
        for (final i in j['icons'] as List)
          (sha256: (i as Map)['sha256'] as String, svg: i['svg'] as String),
      ],
      pending: (j['pending'] as List).whereType<String>().toList(),
      removed: (j['removed'] as List).whereType<String>().toList(),
      tools: iconEntries(j['tools']),
      dirty: j['dirty'] == true,
    );
  }

  /// Read-modify-write; [change] returns null for no change. Throws when the
  /// file cannot be written; an unreadable file is not overwritten.
  Future<void> _modify(
    UserIcons? Function(UserIcons s) change, {
    Future<bool> Function()? may,
  }) => _locked(() async {
    final next = change(await _load());
    if (next == null || (may != null && !await may())) return;
    await writeFileAtomic(
      await _file(),
      utf8.encode(
        jsonEncode({
          'icons': [
            for (final i in next.icons) {'sha256': i.sha256, 'svg': i.svg},
          ],
          'pending': next.pending,
          'removed': next.removed,
          'tools': next.tools,
          'dirty': next.dirty,
        }),
      ),
    );
  });

  /// Never throws; an unreadable file reads as empty.
  Future<UserIcons> read() => _locked(() async {
    try {
      return await _load();
    } catch (_) {
      return _empty;
    }
  });

  Future<void> add(List<UserIcon> added) => _modify((s) {
    final icons = [...s.icons];
    final fresh = <String>[];
    for (final i in added) {
      if (icons.any((x) => x.sha256 == i.sha256)) continue;
      icons.add(i);
      fresh.add(i.sha256);
    }
    return (
      icons: icons,
      pending: [...s.pending, ...fresh],
      removed: [
        for (final h in s.removed)
          if (!added.any((i) => i.sha256 == h)) h,
      ],
      tools: s.tools,
      dirty: s.dirty,
    );
  });

  Future<void> remove(String hash) => _modify(
    (s) => (
      icons: [
        for (final i in s.icons)
          if (i.sha256 != hash) i,
      ],
      pending: [...s.pending.where((h) => h != hash)],
      removed: [...s.removed.where((h) => h != hash), hash],
      tools: s.tools,
      dirty: s.dirty,
    ),
  );

  /// A change by the person: [change] gives the new assignments, or null.
  Future<void> assign(Assignments? Function(Assignments tools) change) =>
      _modify((s) {
        final tools = change(s.tools);
        return tools == null
            ? null
            : (
                icons: s.icons,
                pending: s.pending,
                removed: s.removed,
                tools: tools,
                dirty: true,
              );
      });

  /// The assignments merged with Drive's. Nothing is written when [may] says no
  /// just before (a disconnect cleared the data).
  Future<void> merged(
    Assignments Function(Assignments tools) merge, {
    required Future<bool> Function() may,
  }) async {
    await _modify(may: may, (s) {
      final tools = merge(s.tools);
      return sameJson(tools, s.tools)
          ? null
          : (
              icons: s.icons,
              pending: s.pending,
              removed: s.removed,
              tools: tools,
              dirty: s.dirty,
            );
    });
  }

  /// Drive has these assignments now; a change made meanwhile stays to be sent.
  Future<void> assignSent(Assignments sent) => _modify(
    (s) => s.dirty && sameJson(s.tools, sent)
        ? (
            icons: s.icons,
            pending: s.pending,
            removed: s.removed,
            tools: s.tools,
            dirty: false,
          )
        : null,
  );

  Future<void> removalDone(String hash) => _modify(
    (s) => s.removed.contains(hash)
        ? (
            icons: s.icons,
            pending: s.pending,
            removed: [...s.removed.where((h) => h != hash)],
            tools: s.tools,
            dirty: s.dirty,
          )
        : null,
  );

  Future<void> uploaded(String hash) => _modify(
    (s) => s.pending.contains(hash)
        ? (
            icons: s.icons,
            pending: [...s.pending.where((h) => h != hash)],
            removed: s.removed,
            tools: s.tools,
            dirty: s.dirty,
          )
        : null,
  );

  /// A full read of Drive: pending uploads and [sent] stay, queued removals and
  /// [gone] stay out. Nothing is written when [may] says no.
  Future<void> replace(
    List<UserIcon> read, {
    required Future<bool> Function() may,
    Set<String> sent = const {},
    Set<String> gone = const {},
  }) async {
    await _modify(may: may, (s) {
      final held = {...s.pending, ...sent};
      final out = {...s.removed, ...gone};
      // Picker order: what is here keeps its place.
      final icons = [
        for (final i in s.icons)
          if (held.contains(i.sha256) ||
              (!out.contains(i.sha256) &&
                  read.any((r) => r.sha256 == i.sha256)))
            i,
      ];
      for (final r in read) {
        if (!out.contains(r.sha256) &&
            !icons.any((i) => i.sha256 == r.sha256)) {
          icons.add(r);
        }
      }
      return (
        icons: icons,
        pending: s.pending,
        removed: s.removed,
        tools: s.tools,
        dirty: s.dirty,
      );
    });
  }
}
