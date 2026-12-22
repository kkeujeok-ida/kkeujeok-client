import 'dart:io';

import '../storage/atomic_file.dart';
import 'isolate_mark.dart';

const openNoteFileName = 'open-note.txt';

/// The note the editor has open, as a file in the documents root, so the
/// WorkManager task (maybe another isolate) never uploads it (spec `sync`
/// "Triggers": no upload while a note is open).
///
/// The file is `<note id> <process id> <isolate mark>`: a mark left by a dead
/// process or a dead isolate (the app was closed with the editor open) does not
/// count, so the background task uploads that note. `main` also clears it.
class OpenNote {
  OpenNote(this._dir, {int? processId}) : _pid = processId ?? pid;

  final Future<Directory> Function() _dir;
  final int _pid;
  Future<void> _tail = Future<void>.value();

  Future<T> _locked<T>(Future<T> Function() body) {
    final run = _tail.then((_) => body());
    _tail = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  Future<File> _file() async {
    final d = await _dir();
    return File('${d.path}${Platform.pathSeparator}$openNoteFileName');
  }

  /// Never throws; a marker that cannot be written only means the note may
  /// be uploaded by the background task.
  Future<void> set(String noteId) => _locked(() async {
    try {
      await writeFileAtomic(
        await _file(),
        '$noteId $_pid ${IsolateMark.self}'.codeUnits,
      );
    } catch (_) {}
  });

  /// Removes the marker when it names [noteId], or always without one.
  Future<void> clear([String? noteId]) => _locked(() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      if (noteId == null ||
          (await f.readAsString()).split(' ').first == noteId) {
        await f.delete();
      }
    } catch (_) {}
  });

  Future<String?> read() => _locked(() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      final s = (await f.readAsString()).trim().split(' ');
      if (s.length != 3 || s[1] != '$_pid') return null;
      return await IsolateMark.alive(s[2]) ? s[0] : null;
    } catch (_) {
      return null;
    }
  });
}
