// Play Store screenshots of the note list and the market, with sample data.
// Run: flutter test -j 1 tool/store_screens_test.dart  (writes ../store_assets/*.png)
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show WidgetsApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kkeujeok/export/page_raster.dart';
import 'package:kkeujeok/library/folder_service.dart';
import 'package:kkeujeok/market/api.dart';
import 'package:kkeujeok/model/kkj_codec.dart';
import 'package:kkeujeok/model/note.dart';
import 'package:kkeujeok/storage/note_data.dart';
import 'package:kkeujeok/ui/providers.dart';

import '../test/shell_test.dart' show pumpApp;
import 'handwriting.dart';
import 'pages.dart';
import 'store_pages_test.dart' show loadFonts;

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 150; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _shot(WidgetTester t, String name) => t.runAsync(() async {
  final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
  final img = await layer.toImage(const ui.Rect.fromLTWH(0, 0, 2560, 1440));
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File('$outDir/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
});

Future<void> _landscape(WidgetTester t) async {
  t.view.physicalSize = const ui.Size(2560, 1440);
  t.view.devicePixelRatio = 2;
  await _settle(t);
}

String _id(int n) =>
    '01926f3a-0000-7000-8000-${n.toRadixString(16).padLeft(12, '0')}';

// Notes 13.. live in the folders, so each folder shows a count.
final _filed = {
  for (var i = 13; i <= 29; i++)
    _id(i): ['school', 'school', 'work', 'journal', 'school'][i % 5],
};

class _Folders extends FolderTreeNotifier {
  @override
  Future<FolderView> build() async => FolderView(
    folders: [
      LibraryFolder('school', isKorean ? '학교' : 'School', 'root'),
      LibraryFolder('work', isKorean ? '업무' : 'Work', 'root'),
      LibraryFolder('journal', isKorean ? '일기' : 'Journal', 'root'),
    ],
    noteFolder: _filed,
  );
}

// ---- market sample photos

const _korNames = {
  'Chunky Crayon': '통통 크레용',
  'Soft Watercolor': '말랑 수채화',
  'Sketch Charcoal': '스케치 목탄',
  'Starry Spray': '별빛 스프레이',
  'Bold Marker': '굵은 마커',
  'Lecture Grid': '강의용 모눈',
  'Cream Lined': '크림 줄노트',
  'Midnight Dots': '한밤의 도트',
  'Cornell Study': '코넬 공부장',
  'Wide Journal': '넓은 일기장',
  'Peach Bubbles': '복숭아 방울',
  'Deep Sea': '깊은 바다',
  'Spring Garden': '봄 정원',
  'Night Sky': '밤하늘',
  'Berry Mix': '베리 믹스',
};

// (400 x 300 pt)

const _tools = ['crayon', 'watercolor', 'charcoal', 'spray', 'marker'];

Pg _brush(int seed, String tool, List<String> colors) {
  final p = Pg('b$seed', 'plain', 'cream', seed);
  for (final (i, c) in colors.indexed) {
    final y = 70.0 + i * 78;
    p.line(
      [
        for (var x = 40.0; x <= 360; x += 40)
          (x, y + 24 * math.sin(x / 55 + i)),
      ],
      c: c,
      w: tool == 'spray' ? 44 : 28,
      tool: tool,
      smooth: true,
    );
  }
  return p;
}

Pg _paper(int seed, String bg, String paper, String c) {
  final p = Pg('p$seed', bg, paper, seed);
  p.hl(30, 190, 44, c, 24);
  p.text('to do', 40, 28, s: 30);
  for (var i = 0; i < 4; i++) {
    p.check(44, 100.0 + i * 46, i < 2);
    p.line([(76, 112.0 + i * 46), (330, 112.0 + i * 46)], c: '#adb5bd');
  }
  p.shade(300, 210, 70, 66, c, pw: 10);
  return p;
}

Pg _cover(int seed, String ground, String a, String b, String word) {
  final p = Pg('c$seed', 'plain', 'white', seed);
  p.area([(0, 0), (400, 0), (400, 300), (0, 300)], ground);
  for (var i = 0; i < 9; i++) {
    final x = 30.0 + (i * 131) % 350, y = 26.0 + (i * 89) % 250;
    p.disc(x, y, 14.0 + (i % 3) * 9, i.isEven ? a : b);
  }
  p.card(70, 110, 260, 82, '#ffffff', '#495057');
  p.text(word, 200 - p.measure(word, 38) / 2, 132, s: 38);
  return p;
}

Map<String, Pg> _products() => {
  'Chunky Crayon': _brush(1, _tools[0], ['#fa5252', '#fab005', '#228be6']),
  'Soft Watercolor': _brush(2, _tools[1], ['#74c0fc', '#da77f2', '#63e6be']),
  'Sketch Charcoal': _brush(3, _tools[2], ['#212529', '#495057', '#868e96']),
  'Starry Spray': _brush(4, _tools[3], ['#7048e8', '#f06595', '#22b8cf']),
  'Bold Marker': _brush(5, _tools[4], ['#ff922b', '#51cf66', '#339af0']),
  'Lecture Grid': _paper(6, 'grid', 'white', '#74c0fc'),
  'Cream Lined': _paper(7, 'lined', 'cream', '#ffc078'),
  'Midnight Dots': _paper(8, 'dot', 'white', '#d0bfff'),
  'Cornell Study': _paper(9, 'cornell', 'white', '#8ce99a'),
  'Wide Journal': _paper(10, 'lined-wide', 'cream', '#faa2c1'),
  'Peach Bubbles': _cover(11, '#ffe8cc', '#ff922b', '#faa2c1', 'notes'),
  'Deep Sea': _cover(12, '#1864ab', '#74c0fc', '#63e6be', 'ocean'),
  'Spring Garden': _cover(13, '#d3f9d8', '#faa2c1', '#ffd43b', 'bloom'),
  'Night Sky': _cover(14, '#2b2b52', '#ffd43b', '#b197fc', 'dream'),
  'Berry Mix': _cover(15, '#fff0f6', '#e64980', '#9775fa', 'study'),
};

String _kind(String title) => switch (_products()[title]!.name[0]) {
  'b' => 'brush',
  'p' => 'paper',
  _ => 'cover',
};

Map<String, Object> _card(int i, String title) => {
  'productId': 'id-$title',
  'kind': _kind(title),
  'title': isKorean ? _korNames[title]! : title,
  'uploader': (isKorean
      ? ['민지', '준호', '하루', '서연', '지훈']
      : ['mia', 'juno', 'haru', 'sam.draws', 'leo'])[i % 5],
  'version': 1,
  'photoUrl': 'https://r2.test/${Uri.encodeComponent(title)}',
  'likes': 40 + i * 17,
  'downloads': 120 + i * 53,
};

List<Map<String, Object>> _cards(List<String> titles) => [
  for (final (i, t) in titles.indexed) _card(i, t),
];

// ---- a network that serves the sample photos

class _Client implements HttpClient {
  _Client(this.photos);
  final Map<String, Uint8List> photos;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _Request(photos[Uri.decodeComponent(url.pathSegments.last)]!);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.bytes);
  final Uint8List bytes;
  @override
  Future<HttpClientResponse> close() async => _Response(bytes);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.bytes);
  final Uint8List bytes;
  @override
  int get statusCode => 200;
  @override
  int get contentLength => bytes.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  testWidgets('library', (t) async {
    WidgetsApp.debugAllowBannerOverride = false;
    await t.runAsync(loadFonts);
    final docs = Directory.systemTemp.createTempSync('kkj-store-');
    // (title, built-in cover or null for the first page, sample page)
    final notes = <(String, String?, Pg Function())>[
      (isKorean ? '광합성' : 'Photosynthesis', null, lecture1),
      (isKorean ? '바다 여행' : 'Sea Trip', 'cloud', diary2),
      (isKorean ? '스프린트 회의' : 'Sprint Sync', null, meeting1),
      (isKorean ? '미분과 적분' : 'Calculus', null, lecture2),
      (isKorean ? '11월 다이어리' : 'November Diary', 'bear-peek', diary1),
      (isKorean ? '여정 지도' : 'Journey Map', null, meeting2),
      (isKorean ? '스케치북' : 'Sketchbook', 'shooting-star', diary2),
      (isKorean ? '독서 기록' : 'Reading Log', 'sprout-hill', diary1),
      (isKorean ? '레시피' : 'Recipes', 'blossom', meeting1),
      (isKorean ? '아이디어' : 'Ideas', 'moon', meeting2),
      (isKorean ? '영어 단어' : 'English Vocab', 'pencil', lecture1),
      (isKorean ? '2027 계획' : 'Plans 2027', 'mountain', meeting1),
      for (var i = 13; i <= 29; i++)
        (
          'Page $i',
          ['cloud', 'moon', 'sage', 'coral', 'bear'][i % 5],
          lecture1,
        ),
    ];
    for (final (i, (title, cover, build)) in notes.indexed) {
      final id = _id(i + 1);
      final at =
          '2026-11-${math.max(1, 28 - i).toString().padLeft(2, '0')}T12:00:00.000Z';
      final note = Note.trusted({
        'formatVersion': supportedFormatVersion,
        'noteId': id,
        'meta': {'title': title, 'coverId': ?cover},
        'metaRev': id,
        'metaSeq': 1,
        'orderRev': id,
        'orderSeq': 1,
        'pages': [
          {
            ...build().page,
            'id': id,
            'rev': id,
            'seq': 1,
            'editedAt': at,
            'editedBy': 'Tab',
          },
        ],
      });
      File('${docs.path}/$noteDataDirName/$id/working.kkj')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(encodeKkj(note));
      File('${docs.path}/$noteDataDirName/$id/base.r1.kkj')
          .writeAsBytesSync(encodeKkj(note));
      // Already saved to Drive: no "waiting" badge on the card.
      File('${docs.path}/$noteDataDirName/$id/sync.json').writeAsStringSync(
        jsonEncode({
          'state': 'synced',
          'fileId': 'f$i',
          'baseHeadRevisionId': 'r1',
        }),
      );
    }
    await pumpApp(
      t,
      noteData: NoteData(() async => docs),
      device: const [ui.Locale(isKorean ? 'ko' : 'en')],
      prefs: {'librarySort': 'editedDesc'},
      overrides: [folderTreeProvider.overrideWith(_Folders.new)],
    );
    await _landscape(t);
    await _shot(t, '08-library');
    WidgetsApp.debugAllowBannerOverride = true;
  });

  testWidgets('market', (t) async {
    WidgetsApp.debugAllowBannerOverride = false;
    await t.runAsync(loadFonts);
    final photos = <String, Uint8List>{};
    await t.runAsync(() async {
      for (final MapEntry(:key, :value) in _products().entries) {
        photos[key] = (await renderPageRaster(
          {...value.page, 'width': 400, 'height': 300},
          800,
          600,
          readAsset: (_) async => null,
          scale: 2,
          png: true,
        ))!;
      }
    });
    debugNetworkImageHttpClientProvider = () => _Client(photos);

    http.Response json(Object body) =>
        http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    final server = MockClient(
      (r) async => switch (r.url.path) {
        '/health' => json({'status': 'ok'}),
        '/v1/terms' => json({'version': 'v1', 'accepted': true}),
        '/v1/me' => json({
          'nickname': isKorean ? '하루' : 'haru',
          'blocked': false,
        }),
        '/v1/market' => json({
          'popular': _cards([
            'Soft Watercolor',
            'Peach Bubbles',
            'Cream Lined',
            'Starry Spray',
            'Night Sky',
          ]),
          'latest': _cards([
            'Spring Garden',
            'Chunky Crayon',
            'Cornell Study',
            'Deep Sea',
            'Bold Marker',
          ]),
          'brushes': _cards([
            'Sketch Charcoal',
            'Chunky Crayon',
            'Bold Marker',
            'Soft Watercolor',
            'Starry Spray',
          ]),
          'papers': _cards([
            'Lecture Grid',
            'Wide Journal',
            'Midnight Dots',
            'Cornell Study',
            'Cream Lined',
          ]),
        }),
        _ => json({'items': <Object>[], 'nextCursor': null}),
      },
    );
    await pumpApp(
      t,
      device: const [ui.Locale(isKorean ? 'ko' : 'en')],
      overrides: [
        marketApiUrlProvider.overrideWithValue('https://api.test'),
        marketHttpProvider.overrideWithValue(server),
      ],
    );
    await _landscape(t);
    await t.tap(find.text(isKorean ? '마켓' : 'Market').first);
    await _settle(t);
    await _shot(t, '09-market');
    debugNetworkImageHttpClientProvider = null;
    WidgetsApp.debugAllowBannerOverride = true;
  });
}
