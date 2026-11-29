// Upload checks of spec/market.md (market.brush, market.image, market.text).
// Pure. The server runs the same checks and its result is the one that counts.
import '../library/library_rules.dart' show libraryKey, nfcText;
import '../model/brush_package.dart';
import '../model/custom_rules.dart';
import '../model/pdf_rules.dart';
import '../model/tool_icon.dart';

const marketBrushMaxBytes = 5242880;
const marketBrushMaxUnpackedBytes = 16777216;
const marketDiaryMaxBytes = 20971520;

/// The page marks of a diary: page numbers from 0.
typedef DiaryMarks = ({int? cover, List<int> papers});

const DiaryMarks noDiaryMarks = (cover: null, papers: <int>[]);

Map<String, Object?> _fail(String error) => {'ok': false, 'error': error};

/// `market.brush`. [unpackedSize] is the byte count after gunzip.
Map<String, Object?> marketBrush({
  required String container,
  required int gzipSize,
  required int unpackedSize,
  required Object? json,
  required Map<String, BrushAssetFacts?> facts,
}) {
  if (gzipSize > marketBrushMaxBytes ||
      unpackedSize > marketBrushMaxUnpackedBytes) {
    return _fail('tooLarge');
  }
  final r = brushPackageCheck(
    container: container,
    gzipSize: gzipSize,
    json: json,
    facts: facts,
  );
  if (r['ok'] != true || !(json as Map).containsKey('icon')) return r;
  final icon = json['icon'];
  final code = icon is String ? validateToolIcon(icon) : 'notString';
  return code == null ? r : {..._fail('badIcon'), 'reason': code};
}

/// `market.image` `fn: image`: a paper or cover file, or a photo.
Map<String, Object?> marketImage(String head, int size, int width, int height) {
  final r = customAccept(head, size, width, height, 0);
  final error = r['error'];
  return error == null ? {'ok': true, 'ext': r['ext']} : _fail(error as String);
}

/// `market.image` `fn: photos`.
Map<String, Object?> marketPhotos(int count) =>
    count >= 1 && count <= 5 ? {'ok': true} : _fail('badPhotoCount');

// Control characters, line and paragraph separators, lone surrogates.
bool _isControl(int c) =>
    c < 0x20 ||
    (c >= 0x7f && c <= 0x9f) ||
    c == 0x2028 ||
    c == 0x2029 ||
    (c >= 0xd800 && c <= 0xdfff);

// A control character that is not a tab or a line break.
bool _isTextControl(int c) => c != 9 && c != 10 && c != 13 && _isControl(c);

final _nickname = RegExp(r'^[\p{L}\p{Nd}_-]+$', unicode: true);
const _fillers = {0x115f, 0x1160, 0x3164, 0xffa0};

/// `market.text`: [fn] is `title`, `description`, `comment` or `nickname`.
Map<String, Object?> marketText(String fn, Object? input) {
  final error = switch (fn) {
    'title' => 'badTitle',
    'description' => 'badDescription',
    'comment' => 'badComment',
    _ => 'badNickname',
  };
  if (input is! String) return _fail(error);
  var value = input;
  final bool ok;
  if (fn == 'title') {
    value = input.trim(); // the white space set of the spec
    final n = value.runes.length;
    ok = n >= 1 && n <= 60 && !value.runes.any(_isControl);
  } else if (fn == 'description') {
    ok = value.runes.length <= 1000 && !value.runes.any(_isTextControl);
  } else if (fn == 'comment') {
    value = input.trim();
    final n = value.runes.length;
    ok = n >= 1 && n <= 500 && !value.runes.any(_isTextControl);
  } else {
    value = nfcText(input);
    final n = value.runes.length;
    ok =
        n >= 2 &&
        n <= 20 &&
        _nickname.stringMatch(value) == value &&
        !value.runes.any(_fillers.contains);
  }
  if (!ok) return _fail(error);
  return {
    'ok': true,
    'value': value,
    if (fn == 'nickname') 'key': libraryKey(value),
  };
}

/// `market.diary`: the PDF and the page marks. [parse] is that of `pdf.import`.
Map<String, Object?> marketDiary(
  int size,
  String head,
  Map<String, Object?> parse,
  DiaryMarks marks,
) {
  if (head != pdfHeadHex) return _fail('notPdf');
  if (size > marketDiaryMaxBytes) return _fail('tooLarge');
  final pdf = pdfImport({
    'fileName': '',
    'size': size,
    'head': head,
    'sha256': '',
    'parse': parse,
  });
  if (pdf['error'] != null) return _fail(pdf['error'] as String);
  final pages = (pdf['pages'] as List).cast<Map>();
  final (:cover, :papers) = marks;
  if ([?cover, ...papers].any((p) => p < 0 || p >= pages.length)) {
    return _fail('pageOutOfRange');
  }
  if (papers.toSet().length != papers.length) return _fail('pageDuplicate');
  for (var i = 1; i < papers.length; i++) {
    if (papers[i] < papers[i - 1]) return _fail('pageOrder');
  }
  return {
    'ok': true,
    'pageCount': pages.length,
    'cover': cover,
    'papers': [
      for (final p in papers)
        {
          'page': p,
          for (final k in const ['box', 'rotate', 'userUnit'])
            k: (pages[p]['background'] as Map)[k],
          'width': pages[p]['width'],
          'height': pages[p]['height'],
        },
    ],
  };
}
