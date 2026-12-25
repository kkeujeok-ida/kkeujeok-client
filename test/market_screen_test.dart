import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/market/api.dart';
import 'package:kkeujeok/market/market_screen.dart';
import 'package:kkeujeok/storage/hint_store.dart';
import 'package:kkeujeok/ui/providers.dart';

import 'fake_auth_gateway.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

http.Response _error(String code, int status) => _json({
  'error': {'code': code},
}, status);

/// A scripted server; [override] answers first when it returns non-null.
class _Server {
  bool accepted = true;
  final calls = <String>[];
  final tokens = <String?>[];
  Future<http.Response?> Function(http.Request)? override;

  late final client = MockClient((r) async {
    final call = '${r.method} ${r.url.path}';
    calls.add(call);
    tokens.add(r.headers['authorization']);
    final o = await override?.call(r);
    if (o != null) return o;
    switch (call) {
      case 'GET /health':
        return _json({'status': 'ok'});
      case 'GET /v1/terms':
        return _json({'version': 'v1', 'accepted': accepted});
      case 'POST /v1/terms/consent':
        accepted = true;
        return _json({'version': 'v1', 'accepted': true});
      case 'GET /v1/me':
        return _json({'nickname': 'mina', 'blocked': false});
      case 'PUT /v1/me/nickname':
        return _error('nicknameTaken', 409);
    }
    return _error('notFound', 404);
  });
}

void main() {
  late _Server server;
  late FakeAuthGateway auth;
  setUp(() {
    server = _Server();
    auth = FakeAuthGateway();
  });

  Future<void> pump(
    WidgetTester t, {
    bool settle = true,
    List<dynamic> overrides = const [],
  }) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          marketApiUrlProvider.overrideWithValue('https://api.test'),
          marketHttpProvider.overrideWithValue(server.client),
          authGatewayProvider.overrideWithValue(auth),
          ...overrides,
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MarketScreen(),
        ),
      ),
    );
    if (settle) await t.pumpAndSettle();
  }

  testWidgets('tutorial: an empty market shows only the upload step', (t) async {
    server.override = (r) async => r.url.path == '/v1/market'
        ? _json({
            'popular': <Object>[],
            'latest': <Object>[],
            'brushes': <Object>[],
            'papers': <Object>[],
          })
        : null;
    await pump(t, overrides: [
      hintStoreProvider.overrideWithValue(HintStore(null)),
    ]);
    expect(find.text('Share your own creations'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Share your own creations'), findsNothing);
  });

  testWidgets('tutorial: with products, list, card and upload', (t) async {
    server.override = (r) async => r.url.path == '/v1/market'
        ? _json({
            'popular': [
              {
                'productId': 'p',
                'kind': 'brush',
                'title': 'Chalk',
                'uploader': 'mina',
                'version': 1,
                'photoUrl': 'https://r2.test/p',
                'likes': 0,
                'downloads': 0,
              },
            ],
            'latest': <Object>[],
            'brushes': <Object>[],
            'papers': <Object>[],
          })
        : null;
    await pump(t, overrides: [
      hintStoreProvider.overrideWithValue(HintStore(null)),
    ]);
    for (final (text, button) in [
      ('Browse and tap what you like', 'Next'),
      ('Open an item to get it', 'Next'),
      ('Share your own creations', 'Done'),
    ]) {
      expect(find.text(text), findsOneWidget);
      await t.tap(find.text(button));
      await t.pumpAndSettle();
    }
  });

  testWidgets('terms gate, agree, then the top bar', (t) async {
    server.accepted = false;
    await pump(t);
    expect(find.text('Market terms'), findsOneWidget);
    expect(find.byTooltip('Profile menu'), findsNothing);
    await t.tap(find.text('Agree'));
    await t.pumpAndSettle();
    expect(find.text('mina'), findsOneWidget);
    expect(server.tokens.first, isNull); // health carries no token
    expect(server.tokens.last, 'Bearer id-token');
  });

  testWidgets('a terms version mismatch asks again', (t) async {
    server.accepted = false;
    server.override = (r) async =>
        r.method == 'POST' ? _error('termsVersionMismatch', 409) : null;
    await pump(t);
    await t.tap(find.text('Agree'));
    await t.pumpAndSettle();
    expect(find.text('Market terms'), findsOneWidget);
    expect(server.calls.where((c) => c == 'GET /v1/terms'), hasLength(2));
  });

  testWidgets('a slow server shows waking, then fails with retry', (t) async {
    server.override = (r) =>
        Future.delayed(const Duration(seconds: 200), () => null);
    await pump(t, settle: false);
    await t.pump(marketWakeNotice);
    expect(find.textContaining('Waking the server'), findsOneWidget);
    await t.pump(marketTimeout);
    expect(find.text('Try again'), findsOneWidget);
    await t.pump(const Duration(seconds: 200)); // drain the fake delay
  });

  testWidgets('offline, then retry works', (t) async {
    server.override = (r) async => throw http.ClientException('no route');
    await pump(t);
    expect(find.textContaining('when you are online'), findsOneWidget);
    server.override = null;
    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(find.text('mina'), findsOneWidget);
  });

  testWidgets('5xx and malformed bodies show the error', (t) async {
    for (final bad in [
      http.Response('<html>', 502),
      http.Response('<html>', 200),
      _json({'version': 1}),
    ]) {
      server.override = (r) async => r.url.path == '/v1/terms' ? bad : null;
      await t.pumpWidget(const SizedBox());
      await pump(t);
      expect(find.text('Try again'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('401 retries once with a new token, then sign in', (t) async {
    auth.idTokens = ['old', 'new'];
    server.override = (r) async => r.headers['authorization'] == 'Bearer old'
        ? _error('unauthorized', 401)
        : null;
    await pump(t);
    expect(find.text('mina'), findsOneWidget);

    server.override = (r) async =>
        r.url.path == '/health' ? null : _error('unauthorized', 401);
    server.calls.clear();
    await t.pumpWidget(const SizedBox());
    await pump(t);
    expect(server.calls, ['GET /health', 'GET /v1/terms', 'GET /v1/terms']);
    server.override = null;
    await t.tap(find.text('Sign in with Google'));
    await t.pumpAndSettle();
    expect(auth.idTokenCalls.last, isTrue);
    expect(find.text('mina'), findsOneWidget);
  });

  testWidgets('nickname errors stay in the dialog with the input', (t) async {
    await pump(t);
    await t.tap(find.byTooltip('Profile menu'));
    await t.pumpAndSettle();
    await t.tap(find.text('Change nickname'));
    await t.pumpAndSettle();

    Future<void> save(String name) async {
      await t.enterText(find.byType(TextField), name);
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(find.widgetWithText(TextField, name), findsOneWidget);
    }

    server.calls.clear();
    await save('a b');
    expect(find.textContaining('2 to 20'), findsOneWidget);
    expect(server.calls, isEmpty); // checked before sending
    await save('taken');
    expect(find.text('That nickname is taken.'), findsOneWidget);
    server.override = (r) async => _error('rateLimited', 429);
    await save('again');
    expect(find.textContaining('Too many changes'), findsOneWidget);
  });

  testWidgets('a cancelled or other-account sign-in does not reload', (
    t,
  ) async {
    server.override = (r) async =>
        r.url.path == '/health' ? null : _error('unauthorized', 401);
    await pump(t);
    server.calls.clear();
    auth.idSubs['other'] = 'sub-b';
    for (final token in [null, 'other']) {
      auth.idTokens = [token];
      auth.idTokenCalls.clear();
      await t.tap(find.text('Sign in with Google'));
      await t.pumpAndSettle();
      expect(auth.idTokenCalls, [true]); // no second Google sheet
      expect(server.calls, isEmpty);
      expect(find.text('Sign in with Google'), findsOneWidget);
    }
  });

  testWidgets('a write is not retried as another account', (t) async {
    await pump(t);
    await t.tap(find.byTooltip('Profile menu'));
    await t.pumpAndSettle();
    await t.tap(find.text('Change nickname'));
    await t.pumpAndSettle();
    auth.idTokens = ['other'];
    auth.idSubs['other'] = 'sub-b';
    server.override = (r) async => _error('unauthorized', 401);
    server.calls.clear();
    server.tokens.clear();
    await t.enterText(find.byType(TextField), 'newname');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(server.calls, ['PUT /v1/me/nickname']);
    expect(server.tokens, ['Bearer id-token']);
    expect(find.textContaining('sign-in expired'), findsOneWidget);
  });

  test('the terms page sits beside the privacy page', () {
    expect(
      marketTermsUri(Uri.parse('https://x.test/site/ko/privacy/')).toString(),
      'https://x.test/site/ko/terms/',
    );
    expect(marketTermsUri(Uri.parse('https://x.test/other')), isNull);
  });
}
