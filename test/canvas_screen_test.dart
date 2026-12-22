import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/render/page_painter.dart';
import 'package:kkeujeok/drive/auth_gateway.dart';
import 'package:kkeujeok/drive/root_folder.dart' show RootStatus;
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/model/pen_only.dart';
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


class _PenOnly extends PenOnlyNotifier {
  @override
  PenOnlyMode build() => PenOnlyMode.on;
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

  Future<void> open(WidgetTester t, Note n, {bool penOnly = false}) async {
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
          if (penOnly) penOnlyProvider.overrideWith(_PenOnly.new),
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
    expect(find.text('PNG 크기'), findsOneWidget);
  });

  testWidgets('a note keeps its page UI', (t) async {
    await open(t, makeNote());
    expect(find.byTooltip('페이지'), findsOneWidget);
  });

  // An unpositioned child in the body Stack once shrank it to 0x0: a blank editor.
  testWidgets('the page area fills the editor', (t) async {
    await open(t, makeNote());
    final pointer = find.descendant(
      of: find.byType(NoteEditor),
      matching: find.byWidgetPredicate(
        (w) => w is Listener && w.onPointerDown != null,
      ),
    );
    expect(t.getSize(pointer.first), t.getSize(find.byType(NoteEditor)));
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

  testWidgets('two-finger twist turns a canvas; reset puts it upright', (t) async {
    await open(t, _canvas());
    expect(find.byTooltip('회전 초기화'), findsNothing);
    final c = t.getCenter(find.byType(NoteEditor));
    final a = await t.startGesture(c + const Offset(-60, 0));
    final b = await t.startGesture(c + const Offset(60, 0));
    // Turn the second finger a quarter turn about the first one's mid point.
    for (var k = 1; k <= 10; k++) {
      final ang = k * 0.15;
      await a.moveTo(c + Offset(-60 * math.cos(ang), -60 * math.sin(ang)));
      await b.moveTo(c + Offset(60 * math.cos(ang), 60 * math.sin(ang)));
      await t.pump();
    }
    await a.up();
    await b.up();
    await tick(t);
    expect(find.byTooltip('회전 초기화'), findsOneWidget);
    expect(store.writes, 0); // a twist is not an edit
    await t.tap(find.byTooltip('회전 초기화'));
    await tick(t);
    expect(find.byTooltip('회전 초기화'), findsNothing);
  });

  // Story 49.2: a twisted canvas, then a double tap with a finger.
  Future<void> twist(WidgetTester t) async {
    final c = t.getCenter(find.byType(NoteEditor));
    final a = await t.startGesture(c + const Offset(-60, 0));
    final b = await t.startGesture(c + const Offset(60, 0));
    for (var k = 1; k <= 10; k++) {
      final ang = k * 0.15;
      await a.moveTo(c + Offset(-60 * math.cos(ang), -60 * math.sin(ang)));
      await b.moveTo(c + Offset(60 * math.cos(ang), 60 * math.sin(ang)));
      await t.pump();
    }
    await a.up();
    await b.up();
    await tick(t);
  }

  Future<void> doubleTap(WidgetTester t) async {
    final p = t.getCenter(find.byType(NoteEditor)) + const Offset(0, 200);
    await t.tapAt(p);
    await t.pump(const Duration(milliseconds: 100));
    await t.tapAt(p + const Offset(3, 2));
    await tick(t);
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('double tap turns a canvas upright (finger not writing)', (t) async {
    await open(t, _canvas(), penOnly: true);
    await twist(t);
    expect(find.byTooltip('회전 초기화'), findsOneWidget);
    await doubleTap(t);
    expect(find.byTooltip('회전 초기화'), findsNothing);
    expect(store.writes, 0);
  });

  testWidgets('one finger moves a zoomed, turned canvas with the finger', (
    t,
  ) async {
    await open(t, _canvas(), penOnly: true);
    await twist(t);
    final c = t.getCenter(find.byType(NoteEditor));
    final a = await t.startGesture(c + const Offset(-50, 0));
    final b = await t.startGesture(c + const Offset(50, 0));
    for (final x in [110.0, 111.0, 450.0]) {
      await b.moveTo(c + Offset(x, 0));
    }
    await a.up();
    await b.up();
    await tick(t);
    PageViewport vp() => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<PagePainter>()
        .first
        .viewport!;
    final v0 = vp();
    final f = await t.startGesture(c);
    await f.moveBy(const Offset(0, -20));
    await f.moveBy(const Offset(0, -20));
    await f.up();
    await tick(t);
    // The canvas was turned by about 1.5 rad: up on screen is sideways on it.
    final d = vp().offset - v0.offset;
    expect(vp().scale, v0.scale);
    expect(d.distance, closeTo(40, 0.01));
    expect(d.dx.abs(), greaterThan(35));
  });

  testWidgets('a canvas turns at once with both two-finger gestures off', (
    t,
  ) async {
    await open(t, _canvas());
    final ct = ProviderScope.containerOf(t.element(find.byType(NoteEditor)));
    ct.read(gestureBindingsProvider.notifier)
      ..assign('twoPinch', 'none')
      ..assign('twoDrag', 'none');
    await tick(t);
    final c = t.getCenter(find.byType(NoteEditor));
    final a = await t.startGesture(c + const Offset(-60, 0));
    final b = await t.startGesture(c + const Offset(60, 0));
    await b.moveTo(c + const Offset(50, 40));
    await t.pump();
    expect(find.byTooltip('회전 초기화'), findsOneWidget);
    await a.up();
    await b.up();
    await tick(t);
  });

  testWidgets('double tap does nothing while a finger writes', (t) async {
    await open(t, _canvas(), penOnly: false);
    await twist(t);
    await doubleTap(t);
    expect(find.byTooltip('회전 초기화'), findsOneWidget);
  });

  testWidgets('width fit on a scrolled note keeps the place', (t) async {
    await open(t, makeNote(), penOnly: true);
    PageViewport vp() => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<PagePainter>()
        .first
        .viewport!;
    await t.drag(find.byType(NoteEditor), const Offset(0, -300));
    await tick(t);
    final before = vp();
    await doubleTap(t);
    expect(vp().scale, closeTo(before.scale, 1e-9));
    expect(vp().offset.dy, closeTo(before.offset.dy, 0.01));
  });

  testWidgets('a note does not turn', (t) async {
    await open(t, makeNote());
    final c = t.getCenter(find.byType(NoteEditor));
    final a = await t.startGesture(c + const Offset(-60, 0));
    final b = await t.startGesture(c + const Offset(60, 0));
    for (var k = 1; k <= 10; k++) {
      final ang = k * 0.15;
      await a.moveTo(c + Offset(-60 * math.cos(ang), -60 * math.sin(ang)));
      await b.moveTo(c + Offset(60 * math.cos(ang), 60 * math.sin(ang)));
      await t.pump();
    }
    await a.up();
    await b.up();
    await tick(t);
    expect(find.byTooltip('회전 초기화'), findsNothing);
  });
}
