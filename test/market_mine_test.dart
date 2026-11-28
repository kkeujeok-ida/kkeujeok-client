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
import 'package:kkeujeok/market/my_products.dart';
import 'package:kkeujeok/ui/providers.dart';

import 'fake_auth_gateway.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

http.Response _error(String code, int status) => _json({
  'error': {'code': code},
}, status);

Map<String, Object?> _product(String id, String title, {bool hidden = false}) =>
    {
      'productId': id,
      'kind': 'cover',
      'title': title,
      'description': '',
      'status': hidden ? 'hidden' : 'public',
      'downloads': 3,
      'likes': 2,
      // The test HTTP client answers 400: the photos fail to load.
      'photos': [
        {'photoId': '$id-1', 'url': 'https://r2.test/$id-1', 'size': 1},
        {'photoId': '$id-2', 'url': 'https://r2.test/$id-2', 'size': 1},
      ],
    };

void main() {
  late List<Map<String, Object?>> products;
  late List<http.Request> sent;

  /// The answers to the next writes, else success.
  late List<http.Response> answers;
  late List<http.Response> pageAnswers; // for `cursor=` requests
  late bool paged;
  late bool blocked;
  Completer<void>? hold; // a PATCH waits for it

  setUp(() {
    products = [_product('a', 'Alpha'), _product('b', 'Beta', hidden: true)];
    sent = [];
    answers = [];
    pageAnswers = [];
    paged = false;
    blocked = false;
    hold = null;
  });

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(1280, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final client = MockClient((r) async {
      sent.add(r);
      switch ('${r.method} ${r.url.path}') {
        case 'GET /health':
          return _json({'status': 'ok'});
        case 'GET /v1/terms':
          return _json({'version': 'v1', 'accepted': true});
        case 'GET /v1/me':
          return _json({
            'nickname': 'mina',
            'blocked': blocked,
            'usedBytes': 1572864,
            'quotaBytes': 209715200,
          });
        case 'GET /v1/me/products':
          if (r.url.queryParameters['cursor'] != null) {
            if (pageAnswers.isNotEmpty) return pageAnswers.removeAt(0);
            return _json({'items': products, 'nextCursor': null});
          }
          return _json({
            'items': paged ? products.take(1).toList() : products,
            'nextCursor': paged ? 'c1' : null,
          });
        case 'PATCH /v1/products/a':
          await hold?.future;
          if (answers.isNotEmpty) return answers.removeAt(0);
          final saved = {..._product('a', 'Renamed')};
          products = [saved, ...products.skip(1)];
          return _json(saved);
        case 'DELETE /v1/products/a':
          if (answers.isNotEmpty) return answers.removeAt(0);
          products = products.skip(1).toList();
          return http.Response('', 204);
      }
      return _error('notFound', 404);
    });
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
    await t.tap(find.byTooltip('Profile menu'));
    await t.pumpAndSettle();
    await t.tap(find.text('My products'));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Iterable<http.Request> writes(String method) =>
      sent.where((r) => r.method == method);

  testWidgets('an empty list says so', (t) async {
    products = [];
    await pump(t);
    expect(find.text('You have not uploaded anything yet.'), findsOneWidget);
    expect(find.text('1.5 MB of 200 MB used'), findsOneWidget);
  });

  testWidgets('cards, then a second page with retry and no duplicates', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    paged = true;
    pageAnswers = [_error('x', 502)];
    await pump(t);
    expect(find.text('Downloads 3 · Likes 2'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is MarketPhoto && w.label == 'Alpha photo 1/2',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Alpha, Cover, Downloads 3, Likes 2'),
      findsOneWidget,
    );
    await tap(t, find.text('Show more'));
    expect(find.text('Alpha'), findsOneWidget);
    await tap(t, find.widgetWithText(OutlinedButton, 'Try again'));
    expect(find.text('Alpha'), findsOneWidget); // in both pages
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Downloads 3 · Likes 2 · Hidden'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
    // A failed photo offers a new list.
    expect(find.text('Some photos could not be loaded.'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('edit sends only what changed and updates the card', (t) async {
    answers = [_error('userQuotaExceeded', 409)];
    await pump(t);
    await tap(t, find.text('Alpha'));
    await tap(t, find.text('Edit'));
    expect(find.text('Kind'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    bool canSave() =>
        t
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
            .onPressed !=
        null;
    expect(canSave(), isFalse);
    // Nothing changed: closes without asking.
    await tap(t, find.byTooltip('Close'));
    expect(find.text('Save'), findsNothing);

    await tap(t, find.text('Alpha'));
    await tap(t, find.text('Edit'));
    await t.enterText(find.widgetWithText(TextField, 'Alpha'), 'Renamed');
    await t.pump();
    await tap(t, find.byTooltip('Remove photo 1'));
    await tap(t, find.byTooltip('Close'));
    await tap(t, find.text('Keep editing'));
    await tap(t, find.text('Save'));
    expect(
      find.text('You have used all 200MB of upload space'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'Renamed'), findsOneWidget);
    await tap(t, find.text('Save'));
    final body = writes('PATCH').last.body;
    expect(body, contains('{"title":"Renamed","photos":["a-2"]}'));
    expect(body, isNot(contains('filename=')));
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Renamed'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  });

  Future<void> editAlpha(WidgetTester t) async {
    await tap(t, find.text('Alpha'));
    await tap(t, find.text('Edit'));
    await t.enterText(find.widgetWithText(TextField, 'Alpha'), 'Renamed');
    await t.pump();
  }

  testWidgets('badRequest keeps a photo change without the stale ids', (
    t,
  ) async {
    answers = [_error('badRequest', 400)];
    await pump(t);
    await editAlpha(t);
    await tap(t, find.byTooltip('Remove photo 1'));
    products = [
      {
        ..._product('a', 'Alpha'),
        'photos': [
          {'photoId': 'a-2', 'url': 'https://r2.test/a-2', 'size': 1},
          {'photoId': 'a-9', 'url': 'https://r2.test/a-9', 'size': 1},
        ],
      },
    ];
    await tap(t, find.text('Save'));
    await tap(t, find.text('Save'));
    expect(writes('PATCH').last.body, contains('"photos":["a-2"]'));
  });

  testWidgets('a stale photoId is dropped before the retry', (t) async {
    answers = [_error('badRequest', 400)];
    await pump(t);
    await editAlpha(t);
    products = [
      {
        ..._product('a', 'Alpha'),
        'photos': [
          {'photoId': 'a-9', 'url': 'https://r2.test/a-9', 'size': 1},
        ],
      },
    ];
    await tap(t, find.text('Save'));
    await tap(t, find.text('Save'));
    expect(writes('PATCH').last.body, contains('{"title":"Renamed"}'));
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('closing while saving reads the list then and on the answer', (
    t,
  ) async {
    hold = Completer<void>();
    await pump(t);
    await editAlpha(t);
    await t.tap(find.text('Save'));
    await t.pump();
    int lists() => sent.where((r) => r.url.path == '/v1/me/products').length;
    final before = lists();
    await t.tap(find.byTooltip('Close'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.widgetWithText(FilledButton, 'Close'));
    await t.pumpAndSettle();
    expect(lists(), before + 1);
    hold!.complete();
    await t.pumpAndSettle();
    expect(lists(), before + 2);
    expect(find.text('Renamed'), findsOneWidget);
  });

  testWidgets('a reload pages on before it calls a product gone', (t) async {
    paged = true;
    await pump(t);
    await tap(t, find.text('Alpha'));
    // Newer products pushed it off the first page.
    products = [_product('n', 'New'), ...products];
    await tap(
      t,
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Try again'),
      ),
    );
    expect(find.text('This product is no longer available'), findsNothing);
    expect(find.text('Edit'), findsOneWidget);
  });

  testWidgets('delete stays on failure, then leaves the list', (t) async {
    answers = [_error('rateLimited', 429)];
    await pump(t);
    await tap(t, find.text('Alpha'));
    await tap(t, find.text('Delete'));
    expect(
      find.text('Delete this product? Files people already received remain.'),
      findsOneWidget,
    );
    final confirm = find.widgetWithText(FilledButton, 'Delete');
    await tap(t, confirm);
    expect(find.textContaining('Too many changes'), findsOneWidget);
    await tap(t, confirm);
    expect(find.text('Deleted'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('a product that is gone is said so and the list reloads', (
    t,
  ) async {
    answers = [_error('notFound', 404)];
    await pump(t);
    await tap(t, find.text('Alpha'));
    await tap(t, find.text('Delete'));
    products = products.skip(1).toList();
    await tap(t, find.widgetWithText(FilledButton, 'Delete'));
    expect(find.text('This product is no longer available'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
  });

  testWidgets('a blocked user can delete but not edit', (t) async {
    blocked = true;
    await pump(t);
    await tap(t, find.text('Alpha'));
    OutlinedButton button(String text) =>
        t.widget(find.widgetWithText(OutlinedButton, text));
    expect(button('Edit').onPressed, isNull);
    expect(button('Delete').onPressed, isNotNull);
    expect(
      find.text('You are blocked from editing. You can still delete.'),
      findsOneWidget,
    );
  });

  testWidgets('another Google account is never sent', (t) async {
    await pump(t);
    final auth = ProviderScope.containerOf(
      t.element(find.byType(MaterialApp)),
    ).read(authGatewayProvider) as FakeAuthGateway;
    auth.idTokens = ['other'];
    auth.idSubs['other'] = 'sub-b';
    await tap(t, find.text('Alpha'));
    await tap(t, find.text('Delete'));
    // The expired token of this visit: the next one is someone else's.
    answers = [_error('unauthorized', 401)];
    await tap(t, find.widgetWithText(FilledButton, 'Delete'));
    expect(writes('DELETE'), hasLength(1));
    expect(find.text('Alpha'), findsNothing);
    expect(find.textContaining('Your sign-in expired'), findsOneWidget);
  });
}
