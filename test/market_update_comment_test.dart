// Stories 68.3 and 68.6: new versions, the update rewrite, file replacement and
// the comments of a product.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:kkeujeok/drive/auth_gateway.dart' show IdToken;
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/library/folder_service.dart';
import 'package:kkeujeok/library/library_sync.dart';
import 'package:kkeujeok/market/api.dart';
import 'package:kkeujeok/market/comments.dart';
import 'package:kkeujeok/market/received_items.dart';
import 'package:kkeujeok/market/upload_dialog.dart';
import 'package:kkeujeok/market/upload_sources.dart';
import 'package:kkeujeok/storage/asset_store.dart';
import 'package:kkeujeok/storage/library_store.dart';
import 'package:kkeujeok/ui/providers.dart';

import 'fake_auth_gateway.dart';
import 'upload_env.dart';

const _id = '01920000-0000-7000-8000-000000000002';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

MarketApi _api(Future<http.Response> Function(http.Request) handler) =>
    MarketApi(
      baseUrl: 'https://api.test',
      idToken: ({interactive = false}) async =>
          (token: 't', sub: 's') as IdToken?,
      client: MockClient(handler),
    );

Map<String, Object?> _record(int version, String hash) => {
  'productId': _id,
  'version': version,
  'kind': 'paper',
  'name': 'Grid',
  'assets': [hash],
};

Widget _app(Widget home, [List overrides = const []]) => ProviderScope(
  overrides: [...overrides],
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);

Map<String, Object?> _comment(
  String id, {
  bool mine = false,
  List<Object>? replies,
}) => {
  'commentId': id,
  'author': 'mina',
  'body': 'body $id',
  'createdAt': '2026-11-29T00:00:00.000Z',
  'mine': mine,
  'byUploader': false,
  'replies': ?replies,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an update rewrites the record and the same Drive file', () async {
    final env = await UploadEnv.create();
    final store = LibraryStore(env.data);
    final assets = AssetStore(env.data);
    final one = await assets.write(
      img.encodePng(img.Image(width: 64, height: 64)),
      'png',
    );
    final two = await assets.write(
      img.encodePng(img.Image(width: 65, height: 65)),
      'png',
    );
    final folders = FolderService(
      drive: env.drive,
      device: env.device,
      store: env.store,
      allowed: () async => true,
      online: () async => true,
      upload: (_) async => true,
    );
    final sync = LibrarySync(
      store: store,
      drive: env.drive,
      device: env.device,
      assets: assets,
      folderId: folders.systemFolderId,
      allowed: () async => true,
      online: () async => true,
    );
    await store.add({..._record(1, one), 'later': 'kept'});
    await sync.flush();
    List<String> files() => [
      for (final i in env.drive.items)
        if (i.appProperties['kkeujeokId'] == 'item:$_id' && !i.trashed) i.id,
    ];
    final before = files();
    expect(before, hasLength(1));

    expect(await store.add(_record(2, two), update: true), isTrue);
    var l = await store.read();
    expect(l.records.single, {..._record(2, two), 'later': 'kept'});
    expect(l.pending, [_id]);
    await sync.flush();
    expect(files(), before);
    l = await store.read();
    expect(l.pending, isEmpty);

    // Another device removed it: the update creates nothing.
    await env.drive.update(before.single, trashed: true);
    expect(await store.add(_record(3, two), update: true), isTrue);
    await sync.flush();
    expect(files(), isEmpty);
    l = await store.read();
    expect(l.records, isEmpty);
    expect(l.pending, isEmpty);
    expect(await store.add(_record(3, two), update: true), isFalse);

    // Never uploaded: an update of it is still sent.
    await store.add(_record(1, one));
    await store.add(_record(2, two), update: true);
    await sync.flush();
    expect(files(), hasLength(1));
  });

  testWidgets('a greater version is marked and applied only on press', (
    t,
  ) async {
    t.view.physicalSize = const Size(1280, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final calls = <String>[];
    final api = _api((r) async {
      calls.add(r.url.path);
      if (r.url.path == '/v1/versions') {
        return _json({
          'items': [
            {'productId': _id, 'version': 2},
          ],
        });
      }
      return _json({
        'error': {'code': 'notFound'},
      }, 404);
    });
    late UploadEnv env;
    await t.runAsync(() async {
      env = await UploadEnv.create();
      await LibraryStore(env.data).add({
        'productId': _id,
        'version': 1,
        'kind': 'iconpack',
        'name': 'Quills',
        'assets': <String>[],
        'icons': [
          {'name': 'a', 'svg': '<svg/>'},
        ],
      });
    });
    await t.pumpWidget(
      _app(ReceivedItemsScreen(api: api), [
        noteDataProvider.overrideWithValue(env.data),
      ]),
    );
    for (var i = 0; i < 40; i++) {
      await t.runAsync(() => Future<void>.delayed(Durations.short2));
      await t.pumpAndSettle();
    }
    expect(find.text('New version'), findsOneWidget);
    expect(calls, ['/v1/versions']);

    await t.tap(find.text('Update'));
    await t.pumpAndSettle();
    // The product is gone: nothing is saved and the person is told.
    expect(calls.last, '/v1/products/$_id');
    expect(find.text('This product is no longer available'), findsOneWidget);
    await t.runAsync(() async {
      final l = await LibraryStore(env.data).read();
      expect(l.records.single['version'], 1);
    });
  });

  Future<List<http.Request>> comments(
    WidgetTester t,
    String role, {
    List<Object>? items,
    bool blocked = false,
  }) async {
    t.view.physicalSize = const Size(800, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sent = <http.Request>[];
    var named = false;
    final api = _api((r) async {
      sent.add(r);
      if (r.method == 'GET') {
        return _json({
          'items': items ?? [_comment('c1', replies: [])],
          'nextCursor': null,
          'role': role,
        });
      }
      if (r.method == 'DELETE') return http.Response('', 204);
      if (r.url.path == '/v1/me/nickname') {
        named = true;
        return _json({'nickname': 'jieun'});
      }
      return named
          ? _json(_comment('new', mine: true, replies: []), 201)
          : _json({
              'error': {'code': 'nicknameRequired'},
            }, 409);
    });
    await t.pumpWidget(
      _app(
        Scaffold(
          body: SingleChildScrollView(
            child: MarketComments(
              api: api,
              productId: _id,
              blocked: blocked,
              received: false,
              onClose: (_) => true,
              onNickname: (_) {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return sent;
  }

  testWidgets('comment input follows the role', (t) async {
    await comments(t, 'none');
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Reply'), findsNothing);
    expect(find.text('Report'), findsOneWidget);
  });

  testWidgets('the uploader replies per comment', (t) async {
    await comments(t, 'uploader');
    expect(find.byType(TextField), findsNothing);
    await t.tap(find.text('Reply'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('a blocked receiver sees a disabled input', (t) async {
    await comments(t, 'receiver', blocked: true);
    expect(t.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(find.text('You are blocked and cannot comment.'), findsOneWidget);
  });

  testWidgets('a receiver without a nickname names, then the comment goes', (
    t,
  ) async {
    final sent = await comments(t, 'receiver', items: []);
    await t.enterText(find.byType(TextField), '  hello ');
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'jieun');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(jsonDecode(sent.last.body), {'body': 'hello'});
    expect(find.text('body new'), findsOneWidget);
    expect(find.text('hello'), findsNothing);
  });

  testWidgets('deleting a comment with replies leaves the notice', (t) async {
    await comments(
      t,
      'receiver',
      items: [
        _comment('c1', mine: true, replies: [_comment('r1')]),
      ],
    );
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Delete'));
    await t.pumpAndSettle();
    expect(find.text('This comment was deleted'), findsOneWidget);
    expect(find.text('body c1'), findsNothing);
    expect(find.text('body r1'), findsOneWidget);
  });

  testWidgets(
    'a failed reply keeps its text when its comment is not reloaded',
    (t) async {
      t.view.physicalSize = const Size(800, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = _api((r) async {
        if (r.method == 'POST') {
          return _json({
            'error': {'code': 'notFound'},
          }, 404);
        }
        final second = r.url.queryParameters.containsKey('cursor');
        return _json({
          'items': [_comment(second ? 'c2' : 'c1', replies: [])],
          'nextCursor': second ? null : 'next',
          'role': 'uploader',
        });
      });
      await t.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: MarketComments(
                api: api,
                productId: _id,
                blocked: false,
                received: false,
                onClose: (_) => true,
                onNickname: (_) {},
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Show more'));
      await t.pumpAndSettle();
      await t.tap(find.text('Reply').last);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'typed');
      await t.tap(find.byTooltip('Send'));
      await t.pumpAndSettle();
      expect(find.text('body c2'), findsNothing);
      expect(find.text('typed'), findsOneWidget);
    },
  );

  testWidgets('replacing a file keeps one uploadId across a retry', (t) async {
    t.view.physicalSize = const Size(1280, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final bodies = <String>[];
    final product = {
      'productId': _id,
      'kind': 'cover',
      'title': 'Alpha',
      'description': '',
      'status': 'public',
      'downloads': 0,
      'likes': 0,
      'photos': <Object>[],
    };
    final api = _api((r) async {
      bodies.add(latin1.decode(r.bodyBytes));
      return bodies.length == 1 ? http.Response('', 502) : _json(product, 201);
    });
    late UploadEnv env;
    await t.runAsync(() async => env = await UploadEnv.create());
    Object? result;
    await t.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<Object>(
              context: context,
              builder: (_) =>
                  UploadDialog(api: api, replace: MarketProduct.parse(product)),
            ),
            child: const Text('open'),
          ),
        ),
        [
          noteDataProvider.overrideWithValue(env.data),
          authGatewayProvider.overrideWithValue(FakeAuthGateway()),
          marketPickerProvider.overrideWithValue(
            (kind, {bool photos = false}) async => [
              (
                name: 'c.png',
                bytes: img.encodePng(img.Image(width: 64, height: 64)),
              ),
            ],
          ),
        ],
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Choose a file'));
    await t.pumpAndSettle();
    await t.tap(find.byType(CheckboxListTile));
    await t.pumpAndSettle();
    final send = find.widgetWithText(FilledButton, 'Replace file');
    await t.tap(send);
    await t.pumpAndSettle();
    await t.tap(send);
    await t.pumpAndSettle();
    String uploadId(String b) =>
        RegExp(r'"uploadId":"([^"]+)"').firstMatch(b)![1]!;
    expect(bodies, hasLength(2));
    expect(uploadId(bodies[1]), uploadId(bodies[0]));
    expect(result, isA<MarketProduct>());
  });
}
