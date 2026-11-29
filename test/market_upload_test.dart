import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/market/draft.dart';
import 'package:kkeujeok/market/api.dart';
import 'package:kkeujeok/market/market_screen.dart';
import 'package:kkeujeok/market/upload_photos.dart';
import 'package:kkeujeok/market/upload_sources.dart';
import 'package:kkeujeok/market/validation.dart';
import 'package:kkeujeok/model/brush_preset.dart';
import 'package:kkeujeok/storage/asset_store.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/providers.dart';

import 'fake_auth_gateway.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

http.Response _error(String code, int status, [String? field]) => _json({
  'error': {'code': code, 'field': ?field},
}, status);

final _png = img.encodePng(img.Image(width: 80, height: 80));

img.Image _noise(int w, int h) {
  final random = Random(1);
  final image = img.Image(width: w, height: h);
  for (final p in image) {
    p.setRgb(random.nextInt(256), random.nextInt(256), random.nextInt(256));
  }
  return image;
}

void main() {
  late List<String> bodies;
  late http.Response answer;
  late Map<String, Object?> me;

  setUp(() {
    bodies = [];
    me = {'nickname': 'mina', 'blocked': false};
  });

  Future<void> pump(WidgetTester t) async {
    t.view.physicalSize = const Size(1200, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final client = MockClient((r) async {
      switch ('${r.method} ${r.url.path}') {
        case 'GET /health':
          return _json({'status': 'ok'});
        case 'GET /v1/terms':
          return _json({'version': 'v1', 'accepted': true});
        case 'GET /v1/me':
          return _json(me);
        case 'PUT /v1/me/nickname':
          return _json({'nickname': 'mina'});
        case 'POST /v1/products':
          bodies.add(latin1.decode(r.bodyBytes));
          return answer;
      }
      return _error('notFound', 404);
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          marketApiUrlProvider.overrideWithValue('https://api.test'),
          marketHttpProvider.overrideWithValue(client),
          authGatewayProvider.overrideWithValue(FakeAuthGateway()),
          marketPickerProvider.overrideWithValue(
            (kind, {bool photos = false}) async => [
              (name: 'a.png', bytes: _png),
            ],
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
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  bool canPublish(WidgetTester t) =>
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Publish'))
          .onPressed !=
      null;

  /// Picks a cover, a title, a photo and confirms the rights.
  Future<void> fill(WidgetTester t) async {
    await tap(t, find.text('Cover').last); // not the market tab
    await tap(t, find.text('Choose a file'));
    expect(find.text('Chosen file: a.png'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Title'), 'My cover');
    await t.pump();
    expect(canPublish(t), isFalse);
    await t.ensureVisible(find.text('Add photos'));
    await t.runAsync(() async {
      await t.tap(find.text('Add photos'));
      await Future<void>.delayed(const Duration(seconds: 2)); // the isolate
    });
    await t.pumpAndSettle();
    expect(find.byTooltip('Remove photo 1'), findsOneWidget);
    expect(canPublish(t), isFalse); // rights not confirmed
    await tap(t, find.byType(Checkbox));
    expect(canPublish(t), isTrue);
  }

  Set<String?> ids() => {
    for (final b in bodies)
      RegExp(r'"productId":"([^"]+)"').firstMatch(b)!.group(1),
  };

  test('a draft is kept per account and a logout removes it', () async {
    final dir = Directory.systemTemp.createTempSync('kkj-draft-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final data = NoteData(() async => dir);
    final store = MarketDraftStore(data.rootDir);
    await store.write(
      'a',
      UploadDraft(
        productId: 'p1',
        kind: MarketKind.cover,
        choice: 'file',
        file: (name: 'a.png', bytes: _png),
        title: 'T',
        description: 'd',
        photos: [(id: 'x', bytes: _png)],
      ),
    );
    final d = (await store.read('a'))!;
    expect((d.productId, d.kind, d.title), ('p1', MarketKind.cover, 'T'));
    expect(d.file!.bytes, _png);
    expect(d.photos.single.bytes, _png);
    expect(await store.read('b'), isNull);
    await data.clear();
    expect(await store.read('a'), isNull);
  });

  test('a big photo is shrunk, a small one kept, junk refused', () {
    final big = img.encodeJpg(_noise(1600, 1200), quality: 100);
    expect(big.length, greaterThan(marketPhotoMaxBytes));
    expect(shrinkPhoto(big)!.length, lessThanOrEqualTo(marketPhotoMaxBytes));
    expect(shrinkPhoto(_png), same(_png));
    final wide = shrinkPhoto(
      img.encodePng(img.Image(width: 5000, height: 100)),
    );
    expect(img.decodeImage(wide!)!.width, lessThanOrEqualTo(4096));
    expect(shrinkPhoto(utf8.encode('not a picture')), isNull);
  });

  test('a gray PNG stays gray when re-encoded', () {
    for (final (format, channels) in [
      (img.Format.uint8, 1),
      (img.Format.uint16, 1),
      (img.Format.uint1, 1),
      (img.Format.uint8, 2),
    ]) {
      // Wider than 4096, so it is re-encoded.
      final gray = img.Image(
        width: 5000,
        height: 100,
        format: format,
        numChannels: channels,
      );
      final white = gray.maxChannelValue;
      for (final p in gray) {
        p.r = white;
        if (channels == 2) p.g = white; // opaque
      }
      final out = img.decodeImage(shrinkPhoto(img.encodePng(gray))!)!;
      final p = out.getPixel(10, 10);
      for (final c in [p.r, p.g, p.b]) {
        expect(c, greaterThan(250), reason: '$format x$channels');
      }
    }
  });

  test('files get the market error at the time of choosing', () async {
    MarketFile f(List<int> b) => (name: 'a', bytes: Uint8List.fromList(b));
    final junk = f(utf8.encode('not a brush'));
    expect((await checkItem(MarketKind.brush, junk)).error, 'notGzip');
    expect((await checkItem(MarketKind.paper, junk)).error, 'unsupported');
    expect((await checkItem(MarketKind.cover, f(_png))).file, isNotNull);
    // A gzip bomb stops at the unpacked limit.
    final bomb = f(gzip.encode(Uint8List(marketBrushMaxUnpackedBytes + 1)));
    expect((await checkItem(MarketKind.brush, bomb)).error, 'tooLarge');
  });

  test('app items become files; a missing asset is said so', () async {
    final root = await Directory.systemTemp.createTemp('kkj_market');
    addTearDown(() => root.delete(recursive: true));
    final store = AssetStore(NoteData(() async => root));
    const preset = BrushPreset(
      id: '1',
      name: 'Chalk',
      tool: 'pen',
      width: 2,
      usePressure: true,
    );
    expect((await presetItem(preset, store)).file!.name, 'pen.kkjbrush');
    final hash = await store.write(_png, 'png');
    final paper = (hash: hash, ext: 'png', name: null);
    expect((await userItem(MarketKind.paper, paper, store)).file, isNotNull);
    final gone = (hash: 'a' * 64, ext: 'png', name: null);
    expect(
      (await userItem(MarketKind.paper, gone, store)).error,
      'notOnDevice',
    );
  });

  testWidgets('nickname first, required fields, retry keeps the id, close', (
    t,
  ) async {
    me = {'nickname': null, 'blocked': false};
    answer = _error('serviceFull', 507);
    await pump(t);

    // Cancelling the nickname opens nothing.
    await tap(t, find.byTooltip('Upload'));
    expect(find.text('Set nickname'), findsOneWidget);
    await tap(t, find.text('Cancel'));
    expect(find.text('Publish'), findsNothing);
    await tap(t, find.byTooltip('Upload'));
    await t.enterText(find.byType(TextField), 'mina');
    await tap(t, find.text('Save'));

    // Nothing entered: closes without asking.
    await tap(t, find.byTooltip('Close'));
    expect(find.text('Publish'), findsNothing);
    await tap(t, find.byTooltip('Upload'));
    await fill(t);

    await tap(t, find.text('Publish'));
    expect(find.text('Uploads are not available right now'), findsOneWidget);
    answer = _error('tooLarge', 422, 'photos');
    await tap(t, find.text('Publish'));
    expect(find.textContaining('Promo photos: The file'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'My cover'), findsOneWidget);

    // Android back asks; keeping leaves the input.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, find.text('Keep editing'));
    // A tap outside asks too.
    await t.tapAt(const Offset(2, 2));
    await t.pumpAndSettle();
    await tap(t, find.text('Keep editing'));

    // 200 with the same input is a plain success.
    answer = _json({'productId': 'x'});
    await tap(t, find.text('Publish'));
    expect(find.text('Published'), findsOneWidget);
    expect(find.text('Publish'), findsNothing);
    expect(bodies, hasLength(3));
    expect(ids(), hasLength(1));
    expect(bodies.last, contains('name="file"; filename="a.png"'));
    expect(bodies.last, contains('name="photos"; filename="photo1.png"'));
  });

  testWidgets('200 after changed input says the changes were not applied', (
    t,
  ) async {
    answer = _error('x', 502);
    await pump(t);
    await tap(t, find.byTooltip('Upload'));
    await fill(t);
    await tap(t, find.text('Publish'));
    await t.enterText(find.widgetWithText(TextField, 'My cover'), 'Other');
    await t.pump();
    answer = _json({'productId': 'x'});
    await tap(t, find.text('Publish'));
    expect(find.textContaining('were not applied'), findsOneWidget);
    expect(find.text('Published'), findsNothing);
    expect(ids(), hasLength(1));
  });

  testWidgets('a refused send leaves no snapshot; the cursor stays', (t) async {
    answer = _error('serviceFull', 507);
    await pump(t);
    await tap(t, find.byTooltip('Upload'));
    await fill(t);
    await tap(t, find.text('Publish'));
    await t.enterText(find.widgetWithText(TextField, 'My cover'), 'Other');
    await t.pump();
    final description = find.widgetWithText(TextField, 'Description');
    await t.showKeyboard(description);
    t.testTextInput.updateEditingValue(
      TextEditingValue(
        text: 'a' * 1001,
        selection: const TextSelection.collapsed(offset: 5),
      ),
    );
    await t.pump();
    final value = t.widget<TextField>(find.byType(TextField).last).controller!;
    expect(value.text.length, 1000);
    expect(value.selection, const TextSelection.collapsed(offset: 5));
    answer = _json({'productId': 'x'});
    await tap(t, find.text('Publish'));
    expect(find.text('Published'), findsOneWidget);
  });

  testWidgets('a blocked user cannot start an upload', (t) async {
    me = {'nickname': 'mina', 'blocked': true};
    await pump(t);
    final plus = t.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.add),
    );
    expect(plus.onPressed, isNull);
    expect(find.text('You are blocked from uploading.'), findsOneWidget);
  });
}
