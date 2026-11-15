import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/drive/auth_gateway.dart';
import 'package:kkeujeok/drive/root_folder.dart' show RootStatus;
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/ui/pen_toolbar.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/note_store.dart';
import 'package:kkeujeok/storage/sync_info.dart';
import 'package:kkeujeok/sync/note_receiver.dart';
import 'package:kkeujeok/sync/upload_coordinator.dart';
import 'package:kkeujeok/ui/note_editor.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/ui/sync_display.dart' show connectivityChangesProvider;

import 'fake_auth_gateway.dart';
import 'fake_receiver.dart';
import 'sync_display_test.dart' show tick;
import 'upload_env.dart';

/// A store whose sync state is scripted and read without file IO.
class _Store extends NoteStore {
  _Store() : super(NoteData(() async => Directory.systemTemp));

  final states = <String, SyncInfo>{};
  final _c = StreamController<({String noteId, bool sync})>.broadcast(
    sync: true,
  );
  int writes = 0;

  @override
  Stream<({String noteId, bool sync})> get changes => _c.stream;

  void set(String id, SyncState s, {Map<String, Object?>? error}) {
    states[id] = SyncInfo(state: s, lastError: error);
    _c.add((noteId: id, sync: true));
  }

  @override
  Future<void> write(Note note) async => writes++;

  @override
  Future<SyncRead> readSync(String noteId) async {
    final i = states[noteId] ?? const SyncInfo(state: SyncState.synced);
    return (info: i, base: null, hasUnsent: false, state: i.state);
  }

  @override
  Future<List<String>> ids() async => states.keys.toList();
}

class _Coord implements UploadCoordinator {
  final calls = <String>[];

  @override
  Future<void> Function()? flushOpen;

  @override
  Future<void> syncNow(String id) async => calls.add('syncNow:$id');
  @override
  Future<void> noteClosed(String id) async => calls.add('closed:$id');

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Root extends RootFolderNotifier {
  @override
  RootFolderState build() => const RootFolderState(RootStatus.ready);
}


Note _canvas({String kind = 'canvas', Object bg = 'transparent'}) {
  final j = makeNote().copyJson();
  (j['meta'] as Map)['kind'] = kind;
  final p = (j['pages'] as List).first as Map;
  p['width'] = 400;
  p['height'] = 300;
  p['background'] = bg;
  return Note.trusted(j);
}

void main() {
  late _Store store;
  setUp(() => store = _Store());

  Future<void> open(WidgetTester t, Note n) async {
    t.view.physicalSize = const Size(900, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          noteStoreProvider.overrideWithValue(store),
          uploadCoordinatorProvider.overrideWithValue(_Coord()),
          connectivityChangesProvider.overrideWithValue(
            const Stream<bool>.empty(),
          ),
          networkProbeProvider.overrideWithValue(() async => true),
          noteReceiverProvider.overrideWithValue(RecReceiver()),
          rootFolderProvider.overrideWith(_Root.new),
        ],
        child: MaterialApp(
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NoteEditor(note: n),
        ),
      ),
    );
    await tick(t);
  }

  testWidgets('canvas hides page UI and offers PNG export', (t) async {
    await open(t, _canvas());
    expect(find.byTooltip('페이지'), findsNothing);
    await t.tap(find.byTooltip('더 보기'));
    await t.pumpAndSettle();
    expect(find.text('PNG 내보내기'), findsOneWidget);
    await t.tap(find.text('PNG 내보내기'));
    await t.pumpAndSettle();
    expect(find.text('PNG 내보내기는 곧 제공됩니다'), findsOneWidget);
  });

  testWidgets('a note keeps its page UI', (t) async {
    await open(t, makeNote());
    expect(find.byTooltip('페이지'), findsOneWidget);
  });

  testWidgets('unknown kind is view only: no edit, no save', (t) async {
    await open(t, _canvas(kind: 'sketch'));
    final g = await t.startGesture(
      t.getCenter(find.byType(NoteEditor)),
      kind: PointerDeviceKind.mouse,
    );
    await g.moveBy(const Offset(60, 30));
    await g.up();
    await tick(t);
    expect(store.writes, 0);
  });
}
