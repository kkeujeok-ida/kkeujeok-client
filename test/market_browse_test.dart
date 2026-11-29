import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/market/api.dart';
import 'package:kkeujeok/market/market_screen.dart';
import 'package:kkeujeok/market/my_products.dart' show MarketCounts;
import 'package:kkeujeok/ui/providers.dart';

import 'fake_auth_gateway.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

http.Response _error(String code, int status) => _json({
  'error': {'code': code},
}, status);

Map<String, Object> _card(String title) => {
  'productId': 'id-$title',
  'kind': 'brush',
  'title': title,
  'uploader': 'mina',
  'version': 1,
  'photoUrl': 'https://r2.test/$title',
  'likes': 3,
  'downloads': 5,
};

void main() {
  late List<String> calls;
  late bool blocked;
  late http.Response Function() likeAnswer,
      detailAnswer,
      reportAnswer,
      fileAnswer;
  late List<Object?> reports; // the report bodies
  Completer<void>? hold; // keeps the like or report answer back

  setUp(() {
    calls = [];
    blocked = false;
    hold = null;
    reports = [];
    reportAnswer = () => http.Response('', 204);
    likeAnswer = () => _error('server', 500);
    fileAnswer = () => _error('server', 500);
    detailAnswer = () => _json({
      ..._card('Chalk'),
      'description': 'dusty',
      'photos': [
        {'photoId': 'p1', 'url': 'https://r2.test/p1'},
      ],
      'liked': false,
    });
  });

  final client = MockClient((r) async {
    final q = r.url.query;
    calls.add('${r.method} ${r.url.path}${q.isEmpty ? '' : '?$q'}');
    if (r.url.path.endsWith('/reports')) reports.add(jsonDecode(r.body));
    if (['/like', '/reports', '/file'].any(r.url.path.endsWith)) {
      await hold?.future;
    }
    return switch (r.url.path) {
      '/health' => _json({'status': 'ok'}),
      '/v1/terms' => _json({'version': 'v1', 'accepted': true}),
      '/v1/me' => _json({'nickname': 'jieun', 'blocked': blocked}),
      '/v1/market' => _json({
        'popular': [_card('Chalk')],
        'latest': [_card('Grid')],
        'brushes': [_card('Ink')],
        'papers': <Object>[],
      }),
      '/v1/products' => _json({'items': <Object>[], 'nextCursor': null}),
      '/v1/products/id-Chalk' => detailAnswer(),
      '/v1/products/id-Chalk/comments' => _json({
        'items': <Object>[],
        'nextCursor': null,
        'role': 'none',
      }),
      '/v1/products/id-Chalk/like' => likeAnswer(),
      '/v1/products/id-Chalk/reports' => reportAnswer(),
      '/v1/products/id-Chalk/file' => fileAnswer(),
      _ => _error('notFound', 404),
    };
  });

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(1280, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          marketApiUrlProvider.overrideWithValue('https://api.test'),
          marketHttpProvider.overrideWithValue(client),
          authGatewayProvider.overrideWithValue(FakeAuthGateway()),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MarketScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('main rows, then Show more, tab, sort and search', (t) async {
    await pump(t);
    for (final row in [
      'Popular now',
      'New uploads',
      'New brushes',
      'New paper',
    ]) {
      expect(find.text(row), findsOneWidget);
    }
    expect(find.text('Show more'), findsNWidgets(4));
    expect(find.bySemanticsLabel('Chalk, Brush, mina'), findsOneWidget);

    await tap(t, find.text('Show more').first);
    expect(calls.last, 'GET /v1/products?sort=popular');
    expect(find.text('No products yet.'), findsOneWidget);

    await tap(t, find.text('Cover'));
    expect(calls.last, 'GET /v1/products?kind=cover&sort=new');
    await tap(t, find.text('Newest'));
    await tap(t, find.text('Popular').last);
    expect(calls.last, 'GET /v1/products?kind=cover&sort=popular');

    await tap(t, find.byTooltip('Search'));
    await t.enterText(find.byType(TextField), 'chalk');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(calls.last, 'GET /v1/products?kind=cover&q=chalk&sort=popular');
    expect(find.text('No results.'), findsOneWidget);
  });

  testWidgets('popup shows info; a failed like is reverted', (t) async {
    await pump(t);
    await tap(t, find.text('Chalk'));
    expect(find.text('dusty'), findsOneWidget);
    expect(_counts(5, 3), findsOneWidget);
    expect(find.bySemanticsLabel('Chalk photo 1/1'), findsWidgets);
    final get = find.widgetWithText(FilledButton, 'Get');
    expect(t.widget<FilledButton>(get).onPressed, isNotNull);

    hold = Completer<void>();
    await t.tap(find.text('Like'));
    await t.pump(); // before the answer
    expect(_counts(5, 4), findsOneWidget);
    hold!.complete();
    await t.pumpAndSettle();
    expect(_counts(5, 3), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsWidgets);

    likeAnswer = () => _json({'liked': true, 'likes': 9});
    await tap(t, find.text('Like'));
    expect(calls.last, 'PUT /v1/products/id-Chalk/like');
    expect(_counts(5, 9), findsOneWidget);
    await tap(t, find.byTooltip('Close'));
    expect(find.text('dusty'), findsNothing);
  });

  testWidgets('a blocked user cannot like', (t) async {
    blocked = true;
    await pump(t);
    await tap(t, find.text('Chalk'));
    expect(find.text('You are blocked from liking.'), findsOneWidget);
    await tap(t, find.text('Like'));
    expect(calls.where((c) => c.endsWith('/like')), isEmpty);
  });

  final send = find.widgetWithText(FilledButton, 'Send');
  bool canSend(WidgetTester t) =>
      t.widget<FilledButton>(send).onPressed != null;
  Future<void> openReport(WidgetTester t) async {
    await pump(t);
    await tap(t, find.text('Chalk'));
    await tap(t, find.widgetWithText(TextButton, 'Report'));
  }

  testWidgets('report: needs a reason, one request, detail stays', (t) async {
    blocked = true; // a blocked user may report
    await openReport(t);
    expect(canSend(t), isFalse);
    await tap(t, find.text('Spam'));
    hold = Completer<void>();
    await t.tap(send);
    await t.pump(); // before the answer
    expect(canSend(t), isFalse);
    await t.tap(send, warnIfMissed: false);
    hold!.complete();
    await t.pumpAndSettle();
    expect(reports, [
      {'reason': 'spam', 'description': ''},
    ]);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Report received'), findsWidgets);
    expect(find.text('dusty'), findsOneWidget);
  });

  testWidgets('report: a failure keeps the input and can retry', (t) async {
    await openReport(t);
    await tap(t, find.text('Copyright'));
    await t.enterText(find.byType(TextField), 'mine');
    for (final (answer, message) in <(http.Response Function(), String)>[
      (
        () => _error('rateLimited', 429),
        'Too many changes. Please try again later.',
      ),
      (
        () => _error('badDescription', 422),
        'A description is at most 1000 characters.',
      ),
      (
        () => throw http.ClientException('down'),
        'The market opens when you are online.',
      ),
    ]) {
      reportAnswer = answer;
      await tap(t, send);
      expect(find.text(message), findsOneWidget);
      expect(find.text('mine'), findsOneWidget);
      expect(canSend(t), isTrue);
    }
    reportAnswer = () => http.Response('', 204);
    await tap(t, send);
    expect(reports.length, 4);
    expect(reports.last, {'reason': 'copyright', 'description': 'mine'});
    expect(find.text('Report received'), findsWidgets);
  });

  testWidgets('report: a vanished product closes both popups', (t) async {
    reportAnswer = () => _error('notFound', 404);
    await openReport(t);
    await tap(t, find.text('Other'));
    calls.clear();
    await tap(t, send);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('dusty'), findsNothing);
    expect(find.text('This product is no longer available'), findsOneWidget);
    expect(calls, ['POST /v1/products/id-Chalk/reports', 'GET /v1/market']);
  });

  testWidgets('report: a like that finds it gone closes both', (t) async {
    likeAnswer = () => _error('notFound', 404);
    await pump(t);
    await tap(t, find.text('Chalk'));
    hold = Completer<void>();
    await t.tap(find.text('Like'));
    await t.pump();
    await tap(t, find.widgetWithText(TextButton, 'Report'));
    hold!.complete();
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('dusty'), findsNothing);
    expect(find.text('This product is no longer available'), findsOneWidget);
  });

  testWidgets('report: a receive failing under it shows in place', (t) async {
    await pump(t);
    await tap(t, find.text('Chalk'));
    hold = Completer<void>();
    await t.tap(find.widgetWithText(FilledButton, 'Get'));
    await t.pump();
    await t.tap(find.widgetWithText(TextButton, 'Report'));
    await t.pump(const Duration(seconds: 1));
    hold!.complete();
    await t.pumpAndSettle();
    await tap(t, find.text('Cancel'));
    expect(find.byType(SnackBar), findsNothing);
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('report: the description is cut at 1000 code points', (t) async {
    await openReport(t);
    // Two code points, one grapheme.
    await t.enterText(find.byType(TextField), 'e\u0301' * 600);
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text.runes.length, 1000);
  });

  testWidgets('a vanished product says so and reads the list again', (t) async {
    detailAnswer = () => _error('notFound', 404);
    await pump(t);
    calls.clear();
    await tap(t, find.text('Chalk'));
    expect(find.text('This product is no longer available'), findsOneWidget);
    expect(calls, ['GET /v1/products/id-Chalk', 'GET /v1/market']);
  });
}

Finder _counts(int downloads, int likes) => find.byWidgetPredicate(
  (w) => w is MarketCounts && w.downloads == downloads && w.likes == likes,
);
