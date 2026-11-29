// Story 67.3: receiving a diary with the real PDFium on a sample file, its
// upload to Drive, the note made from it, the cover and the page marks.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
import 'package:kkeujeok/market/diary.dart';
import 'package:kkeujeok/market/receive.dart';
import 'package:kkeujeok/market/validation.dart';
import 'package:kkeujeok/storage/asset_store.dart';
import 'package:kkeujeok/storage/library_store.dart';
import 'package:kkeujeok/storage/user_assets.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/ui/received.dart';
import 'package:kkeujeok/model/custom_rules.dart';

import 'upload_env.dart';

const _id = '01920000-0000-7000-8000-000000000009';

MarketApi _api(List<int> file, Object? pages) => MarketApi(
  baseUrl: 'https://api.test',
  idToken: ({interactive = false}) async => (token: 't', sub: 's') as IdToken?,
  client: MockClient((r) async {
    if (r.url.host == 'r2.test') return http.Response.bytes(file, 200);
    return http.Response(
      jsonEncode({
        'url': 'https://r2.test/f',
        'sha256': AssetStore.sha256Hex(file),
        'size': file.length,
        'version': 1,
        'pages': pages,
      }),
      200,
    );
  }),
);

const _card = MarketCard(
  productId: _id,
  kind: 'diary',
  title: ' Planner.pdf ',
  uploader: 'mina',
  photoUrl: '',
  likes: 0,
  downloads: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final pdf = File('${Directory.current.parent.path}/test/pdf/mixed.pdf')
      .readAsBytesSync();
  final hash = AssetStore.sha256Hex(pdf);

  test('a received diary: record, Drive asset, new note', () async {
    final env = await UploadEnv.create();
    final assets = AssetStore(env.data);
    final store = LibraryStore(env.data);
    Future<Map<String, Object?>> receive(Object? pages) => receiveProduct(
      _api(pdf, pages),
      _card,
      assets: assets,
      library: store,
      adoptAccount: () async => true,
      account: () => 's',
    );
    for (final bad in [
      {'cover': 0, 'papers': [99]},
      null,
    ]) {
      await expectLater(receive(bad), throwsA(isA<MarketException>()));
    }
    expect(await assets.pdfPath(hash), isNull);

    final record = await receive({
      'cover': 0,
      'papers': [1],
    });
    expect(record['assets'], [hash]);
    expect(await assets.pdfPath(hash), isNotNull);
    expect(diaryPapers([record]).single.paper['page'], 1);
    expect(receivedImages([record], CustomKind.paper, const []), isEmpty);

    final folders = FolderService(
      drive: env.drive,
      device: env.device,
      store: env.store,
      allowed: () async => true,
      online: () async => true,
      upload: (_) async => true,
    );
    await LibrarySync(
      store: store,
      drive: env.drive,
      device: env.device,
      assets: assets,
      folderId: folders.systemFolderId,
      allowed: () async => true,
      online: () async => true,
    ).flush();
    expect((await store.read()).pending, isEmpty);
    expect(env.drive.byKkeujeokId('asset:$hash')!.mimeType, 'application/pdf');

    final container = ProviderContainer(
      overrides: [noteDataProvider.overrideWithValue(env.data)],
    );
    addTearDown(container.dispose);
    final sub = container.listen(libraryProvider, (_, _) {});
    addTearDown(sub.close);
    expect(
      await container.read(libraryProvider.notifier).createFromDiary(record),
      isTrue,
    );
    final note = (await container.read(libraryProvider.future)).single.note!;
    expect(note.title, ' Planner.pdf ');
    final json = note.copyJson();
    final pages = json['pages'] as List;
    expect(pages.length, record['pageCount']);
    expect(pages[1]['background'], containsPair('asset', hash));
    final cover = userCoverAsset((json['meta'] as Map)['coverId'])!;
    final image = img.decodeJpg(
      Uint8List.fromList((await assets.read(cover))!),
    )!;
    expect([image.width, image.height].reduce((a, b) => a > b ? a : b), 1024);
  });

  test('the cover size', () {
    expect(diaryCoverSize(595, 842), (724, 1024));
    expect(diaryCoverSize(100, 3200), (64, 2048));
    expect(diaryCoverSize(10, 641), isNull);
  });

  testWidgets('the page marks: one cover, ascending papers', (tester) async {
    DiaryMarks marks = (cover: 0, papers: [2]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          diaryOpenerProvider.overrideWithValue(
            (_) async =>
                (pages: 3, thumb: (_) async => null, close: () async {}),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ko'),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, setState) => DiaryPages(
                bytes: pdf,
                marks: marks,
                onChanged: (m) => setState(() => marks = m),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('표지-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('속지-0')));
    await tester.pump();
    expect(marks.cover, 1);
    expect(marks.papers, [0, 2]);
  });
}
