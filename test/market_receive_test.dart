import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:kkeujeok/drive/auth_gateway.dart' show AuthAccount, IdToken;
import 'package:kkeujeok/drive/drive_client.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/library/folder_service.dart';
import 'package:kkeujeok/library/library_sync.dart';
import 'package:kkeujeok/market/api.dart';
import 'package:kkeujeok/market/market_screen.dart';
import 'package:kkeujeok/market/my_products.dart' show MarketPopup;
import 'package:kkeujeok/market/receive.dart';
import 'package:kkeujeok/market/received_items.dart';
import 'package:kkeujeok/storage/asset_store.dart';
import 'package:kkeujeok/storage/brush_file.dart';
import 'package:kkeujeok/storage/library_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/storage/sync_device_store.dart';
import 'package:kkeujeok/storage/user_assets.dart';
import 'package:kkeujeok/sync/asset_sync.dart';
import 'package:kkeujeok/ui/cover_art.dart';
import 'package:kkeujeok/ui/pen_toolbar.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/ui/received.dart';
import 'package:kkeujeok/ui/tool_visibility_screen.dart';

import 'fake_auth_gateway.dart';
import 'fake_drive.dart';
import 'upload_env.dart';

const _brushId = '01920000-0000-7000-8000-000000000001';
const _paperId = '01920000-0000-7000-8000-000000000002';

Uint8List _png() {
  final i = img.Image(width: 64, height: 64, numChannels: 4);
  img.fillCircle(
    i,
    x: 32,
    y: 32,
    radius: 20,
    color: img.ColorRgba8(0, 0, 0, 255),
  );
  return img.encodePng(i);
}

/// A market that serves [file] as the file of every product.
MarketApi _api(List<int> file, {String? sha}) => MarketApi(
  baseUrl: 'https://api.test',
  idToken: ({interactive = false}) async => (token: 't', sub: 's') as IdToken?,
  client: MockClient((r) async {
    if (r.url.host == 'r2.test') return http.Response.bytes(file, 200);
    return http.Response(
      jsonEncode({
        'url': 'https://r2.test/f',
        'sha256': sha ?? AssetStore.sha256Hex(file),
        'size': file.length,
        'version': 1,
      }),
      200,
    );
  }),
);

MarketCard _card(String id, String kind) => MarketCard(
  productId: id,
  kind: kind,
  title: 'Chalk',
  uploader: 'mina',
  photoUrl: '',
  likes: 0,
  downloads: 0,
);

class _Removals extends Fake implements LibrarySync {
  final ids = <String>[];

  @override
  Future<void> remove(String productId) async => ids.add(productId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, Object?>> receive(
    UploadEnv env,
    MarketApi api,
    MarketCard card, [
    String? Function()? account,
  ]) => receiveProduct(
    api,
    card,
    assets: AssetStore(env.data),
    library: LibraryStore(env.data),
    adoptAccount: () async => true,
    account: account ?? () => 's',
  );

  test('an account switch during the download saves nothing', () async {
    final env = await UploadEnv.create();
    var calls = 0;
    await expectLater(
      receive(
        env,
        _api(_png()),
        _card(_paperId, 'paper'),
        () => calls++ == 0 ? 'a' : 'b',
      ),
      throwsA(
        isA<MarketException>().having((e) => e.code, 'code', 'storeFailed'),
      ),
    );
    expect((await LibraryStore(env.data).read()).records, isEmpty);
  });

  Future<List<int>> brushFile(UploadEnv env) async {
    final src = AssetStore(env.data);
    final tip = await src.write(_png(), 'png');
    final bytes = await buildBrushFile(
      name: 'Chalk',
      tool: 'pen',
      brush: {
        'tip': {'asset': tip},
      },
      store: src,
    );
    await src.remove(tip, 'png');
    return bytes!;
  }

  test('a brush and a paper: assets and record are written', () async {
    final env = await UploadEnv.create();
    final assets = AssetStore(env.data);
    final brush = await receive(
      env,
      _api(await brushFile(env)),
      _card(_brushId, 'brush'),
    );
    final tip = (brush['assets'] as List).single as String;
    expect(await assets.read(tip), isNotNull);
    expect(brush['tool'], 'pen');

    final png = _png();
    final paper = await receive(env, _api(png), _card(_paperId, 'paper'));
    expect(paper['assets'], [AssetStore.sha256Hex(png)]);
    expect(await assets.read(AssetStore.sha256Hex(png)), png);

    final l = await LibraryStore(env.data).read();
    expect(l.records.map((r) => r['productId']), [_brushId, _paperId]);
    expect(l.pending, [_brushId, _paperId]);
  });

  test('a hash mismatch or a bad file saves nothing', () async {
    final env = await UploadEnv.create();
    final png = _png();
    for (final api in [
      _api(png, sha: 'a' * 64),
      _api(utf8.encode('not an image')),
    ]) {
      await expectLater(
        receive(env, api, _card(_paperId, 'paper')),
        throwsA(
          isA<MarketException>().having((e) => e.code, 'code', 'invalidFile'),
        ),
      );
    }
    expect((await LibraryStore(env.data).read()).records, isEmpty);
    expect(await AssetStore(env.data).read(AssetStore.sha256Hex(png)), isNull);
  });

  test('offline Drive keeps the record pending, then uploads it', () async {
    final env = await UploadEnv.create();
    final record = await receive(env, _api(_png()), _card(_paperId, 'paper'));
    final folders = FolderService(
      drive: env.drive,
      device: env.device,
      store: env.store,
      allowed: () async => true,
      online: () async => env.online,
      upload: (_) async => true,
    );
    final store = LibraryStore(env.data);
    final sync = LibrarySync(
      store: store,
      drive: env.drive,
      device: env.device,
      assets: AssetStore(env.data),
      folderId: folders.systemFolderId,
      allowed: () async => true,
      online: () async => env.online,
    );
    env.online = false;
    await sync.flush();
    expect(env.drive.byKkeujeokId('item:$_paperId'), isNull);
    expect((await store.read()).pending, [_paperId]);

    env.online = true;
    // Another account takes the device while the flush runs.
    var asked = 0;
    await LibrarySync(
      store: store,
      drive: env.drive,
      device: env.device,
      assets: AssetStore(env.data),
      folderId: folders.systemFolderId,
      allowed: () async {
        if (++asked == 2) {
          await env.device.write(
            SyncDevice(sub: 'b', rootFolderId: env.root.id),
          );
        }
        return true;
      },
      online: () async => true,
    ).flush();
    expect(env.drive.byKkeujeokId('item:$_paperId'), isNull);
    expect((await store.read()).pending, [_paperId]);
    await env.device.write(SyncDevice(sub: 's', rootFolderId: env.root.id));

    await sync.flush();
    final file = env.drive.byKkeujeokId('item:$_paperId')!;
    expect(jsonDecode(utf8.decode(file.bytes)), record);
    expect(file.parents, [env.drive.byKkeujeokId('library')!.id]);
    final hash = (record['assets'] as List).single;
    expect(env.drive.byKkeujeokId('asset:$hash'), isNotNull);
    expect((await store.read()).pending, isEmpty);
    expect((await env.device.read()).createIntents, isEmpty);
  });

  group('65.7', () {
    Map<String, Object?> record(String hash, [int version = 1]) => {
      'productId': _paperId,
      'version': version,
      'kind': 'paper',
      'name': 'Kraft',
      'assets': [hash],
    };

    Future<(UploadEnv, LibraryStore, LibrarySync, AssetSync)> device() async {
      final env = await UploadEnv.create();
      final store = LibraryStore(env.data);
      final assets = AssetStore(env.data);
      final assetSync = AssetSync(
        store: assets,
        drive: env.drive,
        online: () async => env.online,
        allowed: () async => true,
        sleep: (_) async {},
        jitter: () => 0,
      );
      final folders = FolderService(
        drive: env.drive,
        device: env.device,
        store: env.store,
        allowed: () async => true,
        online: () async => env.online,
        upload: (_) async => true,
      );
      final sync = LibrarySync(
        store: store,
        drive: env.drive,
        device: env.device,
        assets: assets,
        folderId: folders.systemFolderId,
        allowed: () async => true,
        online: () async => env.online,
        wantAssets: assetSync.want,
      );
      return (env, store, sync, assetSync);
    }

    /// A record file another device wrote.
    Future<DriveFile> put(UploadEnv env, Map<String, Object?> r) async {
      final folder =
          env.drive.byKkeujeokId('library') ??
          env.drive.seed(
            name: '.library',
            kkeujeokId: 'library',
            parents: [env.root.id],
            mimeType: folderMimeType,
          );
      return env.drive.uploadSimple(
        metadata: {
          'name': '$_paperId.json',
          'parents': [folder.id],
          'appProperties': {'kkeujeokId': 'item:$_paperId'},
        },
        bytes: utf8.encode(jsonEncode(r)),
      );
    }

    FakeItem item(UploadEnv env, String id) =>
        env.drive.items.singleWhere((i) => i.id == id);

    test('a record from another device appears with its asset; the higher '
        'version stays', () async {
      final (env, store, sync, assetSync) = await device();
      final png = _png(), hash = AssetStore.sha256Hex(png);
      await env.drive.uploadSimple(
        metadata: {
          'name': '$hash.png',
          'parents': [env.root.id],
          'appProperties': {'kkeujeokId': 'asset:$hash'},
        },
        bytes: png,
      );
      final low = await put(env, record(hash));
      final high = await put(env, record(hash, 2));
      expect(await sync.pull(), isTrue);
      expect((await store.read()).records, [record(hash, 2)]);
      expect(item(env, low.id).trashed, isTrue);
      expect(item(env, high.id).trashed, isFalse);
      for (var i = 0; i < 200 && !assetSync.local.contains(hash); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(await AssetStore(env.data).read(hash), png);
    });

    test('an offline removal is queued, not read back, then done', () async {
      final (env, store, sync, _) = await device();
      final hash = await AssetStore(env.data).write(_png(), 'png');
      await store.add(record(hash));
      await sync.flush();
      final file = env.drive.byKkeujeokId('item:$_paperId')!;

      env.online = false;
      await sync.remove(_paperId);
      expect((await store.read()).records, isEmpty);
      expect(await sync.pull(), isFalse);
      expect((await store.read()).removed, [_paperId]);
      expect(file.trashed, isFalse);

      // The trash fails: the read goes on and still leaves the id out.
      env.online = true;
      env.drive.failures['update'] = [
        const DriveError('network'),
        const DriveError('network'),
      ];
      await sync.pull();
      await sync.pull();
      expect((await store.read()).records, isEmpty);

      await sync.pull();
      expect(file.trashed, isTrue);
      expect((await store.read()).removed, isEmpty);
      expect(env.drive.byKkeujeokId('asset:$hash')!.trashed, isFalse);
      expect(await AssetStore(env.data).read(hash), isNotNull);

      // Received again while a removal waits: the removal is dropped.
      await store.remove(_paperId);
      await store.add(record(hash));
      expect((await store.read()).removed, isEmpty);
    });

    test('a newer record is uploaded over an older one on Drive', () async {
      final (env, store, sync, _) = await device();
      final hash = await AssetStore(env.data).write(_png(), 'png');
      final old = await put(env, record(hash));
      await store.add(record(hash, 2));
      await sync.pull();
      expect((await store.read()).records, [record(hash, 2)]);
      // Rewritten in place: still the one file of the product.
      expect(item(env, old.id).trashed, isFalse);
      expect(env.drive.byKkeujeokId('item:$_paperId')!.id, old.id);
      await sync.pull();
      expect((await store.read()).records, [record(hash, 2)]);
    });

    test('a record removed while it is sent is not uploaded', () async {
      final (env, store, sync, _) = await device();
      final hash = await AssetStore(env.data).write(_png(), 'png');
      await store.add(record(hash));
      Future<void>? removal;
      env.drive.before = (call) {
        if (call.startsWith('upload')) removal ??= store.remove(_paperId);
      };
      await sync.flush();
      await removal;
      expect(env.drive.byKkeujeokId('item:$_paperId'), isNull);
    });

    test('a read is not written once the account check fails', () async {
      final (env, store, _, _) = await device();
      expect(
        await store.replace([record('a' * 64)], may: () async => false),
        isFalse,
      );
      expect((await store.read()).records, isEmpty);
    });

    test('an old upload leaves a newer receive pending', () async {
      final (_, store, _, _) = await device();
      await store.add(record('a' * 64, 2));
      await store.uploaded(_paperId, 1);
      expect((await store.read()).pending, [_paperId]);
    });

    test('a failed read keeps the cache', () async {
      final (env, store, sync, _) = await device();
      await store.add(record('a' * 64));
      await store.uploaded(_paperId, 1);
      await put(env, record('b' * 64, 2));
      env.drive.failures['content'] = [const DriveError('network')];
      expect(await sync.pull(), isFalse);
      expect((await store.read()).records, [record('a' * 64)]);
    });
  });

  final records = <Map<String, Object?>>[
    {
      'productId': _brushId,
      'version': 1,
      'kind': 'brush',
      'name': 'Chalk',
      'assets': <String>[],
      'tool': 'pencil',
      'brush': <String, Object?>{},
    },
    {
      'productId': _paperId,
      'version': 1,
      'kind': 'cover',
      'name': 'Kraft',
      'assets': ['a' * 64],
    },
  ];

  testWidgets('[Get] reads Received with a snackbar; outside tap closes', (
    t,
  ) async {
    t.view.physicalSize = const Size(1280, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final docs = Directory.systemTemp.createTempSync('kkj-receive-');
    addTearDown(() {
      try {
        docs.deleteSync(recursive: true);
      } on FileSystemException {
        // temp is cleaned later
      }
    });
    final png = _png();
    final card = {
      'productId': _paperId,
      'kind': 'paper',
      'title': 'Kraft',
      'uploader': 'mina',
      'photoUrl': 'https://r2.test/p',
      'likes': 0,
      'downloads': 0,
    };
    final hold = Completer<void>(); // keeps the download back
    var downloads = 0;
    final client = MockClient((r) async {
      if (r.url.path == '/f') {
        downloads++;
        await hold.future;
        return http.Response.bytes(png, 200);
      }
      final body = switch (r.url.path) {
        '/v1/terms' => {'version': 'v1', 'accepted': true},
        '/v1/me' => {'nickname': 'jieun', 'blocked': false},
        '/v1/market' => {
          'popular': [card],
          'latest': <Object>[],
          'brushes': <Object>[],
          'papers': <Object>[],
        },
        '/v1/products/$_paperId' => {
          ...card,
          'description': '',
          'photos': <Object>[],
          'liked': false,
        },
        '/v1/products/$_paperId/file' => {
          'url': 'https://r2.test/f',
          'sha256': AssetStore.sha256Hex(png),
          'size': png.length,
          'version': 1,
        },
        _ => {'status': 'ok'},
      };
      return http.Response(jsonEncode(body), 200);
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          marketApiUrlProvider.overrideWithValue('https://api.test'),
          marketHttpProvider.overrideWithValue(client),
          authGatewayProvider.overrideWithValue(
            FakeAuthGateway()
              ..account = const AuthAccount(sub: 's', email: 'e'),
          ),
          noteDataProvider.overrideWithValue(NoteData(() async => docs)),
          librarySyncProvider.overrideWith(
            (ref) => LibrarySync(
              store: ref.read(libraryStoreProvider),
              drive: FakeDrive(),
              device: ref.read(syncDeviceStoreProvider),
              assets: ref.read(assetStoreProvider),
              folderId: (_) async => null,
              allowed: () async => false,
              online: () async => false,
            ),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MarketScreen(),
        ),
      ),
    );
    // Real file IO runs between the pumps.
    Future<void> until(Finder f) async {
      for (var i = 0; i < 200 && f.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(f, findsWidgets);
    }

    await until(find.text('Kraft'));
    await t.tap(find.text('Kraft'));
    final get = find.widgetWithText(FilledButton, 'Get');
    await until(get);
    await t.pump(const Duration(seconds: 1));
    await t.tap(get);
    await t.pump();
    await t.tapAt(const Offset(5, 500));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Kraft'));
    final busy = find.widgetWithText(FilledButton, 'Getting');
    await until(busy);
    expect(t.widget<FilledButton>(busy).onPressed, isNull);
    hold.complete();
    await until(find.widgetWithText(FilledButton, 'Received'));
    expect(downloads, 1);
    await until(find.text('Added to your paper'));

    await t.tapAt(const Offset(5, 500));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(MarketPopup), findsNothing);
  });

  test('received images follow the user images and do not count', () {
    final mine = <UserAsset>[
      for (var i = 0; i < 20; i++)
        (hash: i.toRadixString(16).padLeft(64, '0'), ext: 'png', name: null),
    ];
    expect(receivedImages(records, CustomKind.cover, mine), [
      (hash: 'a' * 64, name: 'Kraft'),
    ]);
    // The limit is checked against the device's list only.
    expect(mine.length, 20);
    expect(receivedImages(records, CustomKind.paper, mine), isEmpty);
  });

  Widget app(Widget home) => ProviderScope(
    overrides: [
      libraryRecordsProvider.overrideWith((ref) async => records),
      // The built-in covers would push it out of the lazy row.
      coverIndexProvider.overrideWith((ref) async => const []),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: home),
    ),
  );

  testWidgets('a received brush is in the kind picker until turned off', (
    t,
  ) async {
    t.view.physicalSize = const Size(1280, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(const PenEditDialog(index: 0)));
    await t.pumpAndSettle();
    final box = ProviderScope.containerOf(
      t.element(find.byType(PenEditDialog)),
    );
    expect(find.text('Chalk'), findsNothing); // the icon only
    await t.tap(find.byTooltip('Chalk'));
    await t.pumpAndSettle();
    final pen = box.read(penSlotsProvider)[0];
    expect((pen.tool, pen.width, pen.market), ('pencil', 1.5, _brushId));
    // Its own tool's button leaves it.
    expect(pen.withTool('pencil').market, isNull);
    expect(pen.withTool('pencil').brush, isNull);

    box.read(toolsOffProvider.notifier).set(_brushId, true);
    await t.pumpAndSettle();
    expect(find.byTooltip('Chalk'), findsNothing);
    expect(box.read(penSlotsProvider)[0].tool, 'pencil');
  });

  testWidgets('Settings lists it, on; the cover picker offers the cover', (
    t,
  ) async {
    t.view.physicalSize = const Size(1280, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(const ToolVisibilityScreen()));
    await t.pumpAndSettle();
    final tile = find.widgetWithText(SwitchListTile, 'Chalk');
    expect(t.widget<SwitchListTile>(tile).value, isTrue);

    await t.pumpWidget(app(CoverChoice(selected: null, onChanged: (_) {})));
    await t.pump();
    await t.pump();
    expect(find.bySemanticsLabel('Kraft'), findsOneWidget);
  });

  testWidgets('received screen: remove only after the confirm', (t) async {
    t.view.physicalSize = const Size(1280, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sync = _Removals();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRecordsProvider.overrideWith((ref) async => [records.first]),
          librarySyncProvider.overrideWithValue(sync),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ReceivedItemsScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Chalk'));
    await t.pumpAndSettle();
    final remove = find.text('Remove from my Kkeujeok');
    await t.tap(remove);
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(sync.ids, isEmpty);
    await t.tap(remove);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Remove from my Kkeujeok'));
    await t.pumpAndSettle();
    expect(sync.ids, [_brushId]);
    expect(find.byType(MarketPopup), findsNothing);
  });
}
