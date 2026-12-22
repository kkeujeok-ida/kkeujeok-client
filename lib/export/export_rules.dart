import '../model/layers.dart' show layersTrivial;
import '../model/link.dart' show linkLayout;
import '../model/brush_advanced.dart' show brushAssetRefs, brushBlend;
import '../model/image_rules.dart' show isAssetHash;
import '../model/note.dart';
import '../model/note_title.dart' show isTitleTrim;
import '../model/number.dart';
import '../model/select.dart' show selectionBounds;
import '../model/text_layout.dart';
import '../model/pdf_rules.dart' show isPdfBackground, patternOf;
import '../render/page_background.dart';
import '../render/stroke_outline.dart';

// A page with one of these strokes is one raster (tape: export.md, the Epic 35 kinds: brush-kinds.md).
const _rasterTools = {
  'tape',
  'airbrush',
  'marker',
  'paintbrush',
  'watercolor',
  'crayon',
  'charcoal',
  'spray',
};

// A custom tip or texture, or a blend other than normal (the highlighter
// ignores `brush.blend`), is a raster page too (spec/brush-advanced.md).
bool _customBrush(Map e) =>
    brushAssetRefs(e['brush']).isNotEmpty ||
    (e['tool'] != 'highlighter' &&
        brushBlend(e['tool'], e['brush']) != 'normal');

// Spec rules of spec/export.md: export.range, export.fileName, export.plan.
// Pure; the PDF writer draws what the plan lists.

String _trim(String s) {
  final r = s.runes.toList();
  var a = 0, b = r.length;
  while (a < b && isTitleTrim(r[a])) {
    a++;
  }
  while (b > a && isTitleTrim(r[b - 1])) {
    b--;
  }
  return String.fromCharCodes(r.sublist(a, b));
}

/// `export.range`: `{pages}` or `{error}`.
Map<String, dynamic> exportRange(Map<String, dynamic> input) {
  final mode = input['mode'], pageCount = input['pageCount'] as int;
  if (mode == 'all') {
    return {
      'pages': [for (var i = 1; i <= pageCount; i++) i],
    };
  }
  if (mode == 'current') {
    return {
      'pages': [input['current']],
    };
  }
  final t = _trim(input['text'] is String ? input['text'] as String : '');
  if (t.isEmpty) return {'error': 'emptyRange'};
  // \s of the spec is the trim set of note.title.
  const ws = r'[\t\n\v\f\r    -     　﻿]';
  final m = RegExp('^([0-9]+)(?:$ws*-$ws*([0-9]+))?\$').firstMatch(t);
  if (m == null) return {'error': 'invalidFormat'};
  final a = BigInt.parse(m.group(1)!);
  final b = m.group(2) == null ? a : BigInt.parse(m.group(2)!);
  if (a > b) return {'error': 'reversedRange'};
  if (a < BigInt.one || b > BigInt.from(pageCount)) {
    return {'error': 'outOfRange'};
  }
  return {
    'pages': [for (var i = a.toInt(); i <= b.toInt(); i++) i],
  };
}

final _reserved = RegExp(
  r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$',
  caseSensitive: false,
);

/// `export.fileName`: `{name}`.
Map<String, dynamic> exportFileName(Map<String, dynamic> input) {
  var s = String.fromCharCodes([
    for (final c in _trim(input['title'] as String).runes)
      r'\/:*?"<>|'.contains(String.fromCharCode(c)) || c <= 0x1f || c == 0x7f
          ? 0x5f
          : c,
  ]);
  s = s.replaceFirst(RegExp(r'[. ]+$'), '');
  if (s.isEmpty) s = '이름 없는 노트';
  if (_reserved.hasMatch(s.split('.').first)) s = '_$s';
  return {'name': '$s.pdf'};
}

bool _visible(Map<String, dynamic> e, num w, num h) {
  if (e['type'] == 'fill') return true; // part of the page raster (fill.md)
  final b = selectionBounds([e]);
  if (b == null) return false;
  var x0 = round2(b.left), y0 = round2(b.top);
  var x1 = round2(b.right), y1 = round2(b.bottom);
  if (e['type'] == 'stroke') {
    final g = (e['width'] as num) / 2;
    x0 -= g;
    y0 -= g;
    x1 += g;
    y1 += g;
  }
  return x1 > 0 && y1 > 0 && x0 < w && y0 < h;
}

Map<String, dynamic> _textEntry(Map<String, dynamic> e, Set<String> fonts) {
  final lay = layoutText(e);
  final cps = (e['text'] is String ? e['text'] as String : '').runes.toList();
  final lines = [
    for (final l in lay.lines)
      String.fromCharCodes(cps.sublist(l.start, l.end))
          .replaceFirst(RegExp(r' +$'), ''),
  ];
  final runs = normalizeRuns(
    e['runs'] is List ? e['runs'] as List : const [],
    cps.length,
  );
  final bold = textStyles(e).bold;
  final colors = <String>[];
  for (var i = 0; i < cps.length; i++) {
    if (isTitleTrim(cps[i])) continue;
    Map<String, dynamic>? r;
    for (final x in runs) {
      if ((x['start'] as int) <= i && i < (x['end'] as int)) r = x;
    }
    final color = (r?['color'] ?? e['color'] ?? '#000000') as String;
    if (!colors.contains(color)) colors.add(color);
    fonts.add(bold[i] ? 'Pretendard-SemiBold' : 'Pretendard-Regular');
  }
  return {
    'id': e['id'],
    'kind': 'text',
    'x': e['x'],
    'y': e['y'],
    'width': e['width'],
    'height': round2(lay.height),
    'rotation': e['rotation'] ?? 0,
    'lines': lines,
    'colors': colors,
  };
}

/// `export.paper`: paper colors and pattern counts per page.
Map<String, dynamic> exportPaper(Map<String, dynamic> input) {
  final entries = <Map<String, dynamic>>[];
  final custom = <String>{};
  for (final p in (input['pages'] as List).cast<Map<String, dynamic>>()) {
    final bgv = p['background'];
    if (isCustomBackground(bgv)) {
      final a = (bgv as Map)['asset'] as String;
      custom.add(a);
      final paper = effectivePaper(p['paper']);
      entries.add({
        'background': 'custom',
        'custom': {'asset': a},
        if (paper != 'white')
          'paper': pageBackground('plain', 1, 1, paper)['paper'],
        'lines': 0,
        'dots': 0,
      });
      continue;
    }
    final name = patternOf(bgv);
    final bg = pageBackground(
      name,
      p['width'] as num,
      p['height'] as num,
      p['paper'],
    );
    entries.add({
      'background': name,
      'paper': bg['paper'],
      'lineColor': bg['lineColor'],
      'dotColor': bg['dotColor'],
      'lines': (bg['lines'] as List).length,
      'dots': (bg['dots'] as List).length,
    });
  }
  return {
    'pages': entries,
    if (custom.isNotEmpty) 'customAssets': custom.toList()..sort(),
  };
}

/// The note without its sticky notes: an export with the switch off.
Note withoutStickies(Note note) => Note.trusted({
  ...note.json,
  'pages': [
    for (final p in note.pages)
      {
        ...p,
        'elements': [
          for (final e in p['elements'] as List)
            if (!(e is Map && e['type'] == 'sticky')) e,
        ],
      },
  ],
});

/// `export.plan`: the PDF content, or `{error}` (range error, or
/// `assetMissing` with the missing hashes).
Map<String, dynamic> exportPlan(
  Note note,
  Map<String, dynamic> range,
  Iterable<String> localAssets,
) {
  final r = exportRange({...range, 'pageCount': note.pages.length});
  if (r['error'] != null) return r;
  final fonts = <String>{}, assets = <String>{}, pdfAssets = <String>{};
  final pages = <Map<String, dynamic>>[];
  for (final n in r['pages'] as List) {
    final p = note.pages[(n as int) - 1];
    final w = p['width'] as num, h = p['height'] as num;
    final isPdf = isPdfBackground(p['background']);
    final ref = isPdf ? p['background'] as Map : null;
    // A page with a tape is one raster (spec/export.md "Answer tape"): its
    // elements, fonts, assets and PDF are not exported as objects.
    final raster =
        !layersTrivial(p) || // layers compose as one raster (spec/layers.md)
        // a sticky's strokes count like the page's
        [
          for (final e in p['elements'] as List)
            if (isValidSticky(e)) ...(e as Map)['elements'] as List else e,
        ].any(
          (e) =>
              e is Map &&
              (e['type'] == 'fill' || // a fill is raster like the Epic 35 kinds
                  (e['type'] == 'stroke' &&
                      (_rasterTools.contains(e['tool']) || _customBrush(e)))),
        );
    if (ref != null && !raster) pdfAssets.add(ref['asset'] as String);
    final isCustom = isCustomBackground(p['background']);
    if (isCustom) assets.add((p['background'] as Map)['asset'] as String);
    final bg = pageBackground(patternOf(p['background']), w, h, p['paper']);
    // A PDF or custom-image page has no paper, no pattern: the ground is the
    // original page or the image.
    final nLines = isPdf || isCustom ? 0 : (bg['lines'] as List).length;
    final nDots = isPdf || isCustom ? 0 : (bg['dots'] as List).length;
    final elements = <Map<String, dynamic>>[], omitted = <String>[];
    final bare = isPdf || isCustom;
    // A custom page has a paper fill only when it is not white.
    final customPaper = isCustom && effectivePaper(p['paper']) != 'white';
    var min = customPaper ? 1 : (bare ? 0 : 1 + (nLines + nDots > 0 ? 1 : 0));
    var max = customPaper ? 1 : (bare ? 0 : 1 + nLines + nDots), images = 0;
    // One element of the page or of a sticky: counted and listed in [out].
    void add(Map<String, dynamic> e, List<Map<String, dynamic>> out) {
      switch (e['type']) {
        case 'stroke':
          final hl = e['tool'] == 'highlighter';
          final kind = switch (e['tool']) {
            'highlighter' => 'highlighter',
            'fountain' => 'fountain',
            'pencil' => 'pencil',
            _ => 'pen',
          };
          final polys = hl
              ? highlighterPolygons(
                  (e['width'] as num).toDouble(),
                  e['points'] as List,
                ).length
              : 1;
          min += 1;
          max += polys;
          out.add(
            hl
                ? {
                    'id': e['id'],
                    'kind': 'highlighter',
                    'color': e['color'],
                    'polygons': polys,
                    'opacity': 0.4,
                    'blend': 'multiply',
                  }
                : {
                    'id': e['id'],
                    'kind': kind,
                    'color': e['color'],
                    'polygons': 1,
                    if (kind == 'pencil') 'texture': 'alpha',
                  },
          );
        case 'text':
          out.add(_textEntry(e, fonts));
        case 'image':
          images++;
          assets.add(e['asset'] as String);
          out.add({
            'id': e['id'],
            'kind': 'image',
            'x': e['x'],
            'y': e['y'],
            'width': e['width'],
            'height': e['height'],
            'rotation': e['rotation'] ?? 0,
            'asset': e['asset'],
            'ext': e['ext'],
          });
      }
    }

    final stickies = <Map<String, dynamic>>[];
    for (final e in (p['elements'] as List).cast<Map<String, dynamic>>()) {
      final sticky = e['type'] == 'sticky';
      if (sticky && !isValidSticky(e)) continue; // not drawn, as on screen
      if (!_visible(e, w, h)) {
        omitted.add(e['id'] as String);
        continue;
      }
      if (raster) continue;
      sticky ? stickies.add(e) : add(e, elements);
    }
    final underlines = raster
        ? const <List<double>>[]
        : [for (final l in linkLayout(p)) l.line];
    min += underlines.length;
    max += underlines.length;
    // Stickies are above every other element (spec/sticky.md); none on a
    // raster page, where the picture has them.
    for (final s in stickies) {
      min += 3; // ground, band, edge
      max += 3;
      final children = <Map<String, dynamic>>[];
      for (final k in (s['elements'] as List).cast<Map<String, dynamic>>()) {
        // strokes and text boxes only; one wholly outside the note is left out
        if ((isValidStroke(k) || k['type'] == 'text') &&
            _visible(k, s['width'] as num, s['height'] as num)) {
          add(k, children);
        }
      }
      elements.add({
        'id': s['id'],
        'kind': 'sticky',
        'x': s['x'],
        'y': s['y'],
        'width': s['width'],
        'height': s['height'],
        'color': s['color'],
        'elements': children,
      });
    }
    if (raster) {
      min = max = 0;
      images = 1;
      elements
        ..clear()
        ..add({
          'kind': 'raster',
          'width_px': (w * 2.5).ceil(),
          'height_px': (h * 2.5).ceil(),
        });
    }
    pages.add({
      'number': n,
      'id': p['id'],
      'width': w,
      'height': h,
      'orientation': w > h ? 'landscape' : 'portrait',
      'paper': ?(isPdf || (isCustom && !customPaper) ? null : bg['paper']),
      'background': isPdf
          ? 'pdf'
          : isCustom
          ? 'custom'
          : patternOf(p['background']),
      if (isCustom) 'custom': {'asset': (p['background'] as Map)['asset']},
      'lines': nLines,
      'dots': nDots,
      'shapes': {'min': min, 'max': max},
      'images': images,
      'omitted': omitted,
      'elements': elements,
      if (underlines.isNotEmpty) 'underlines': underlines,
      if (ref != null && !raster)
        'pdf': {'asset': ref['asset'], 'page': ref['page']},
    });
  }
  final local = localAssets.toSet();
  bool gone(String h) => !isAssetHash(h) || !local.contains(h);
  final missing = [...assets.where(gone), ...pdfAssets.where(gone)]..sort();
  if (missing.isNotEmpty) {
    final pdfMissing = pdfAssets.where(gone).toList()..sort();
    return {
      'error': 'assetMissing',
      'assets': missing,
      if (pdfMissing.isNotEmpty) 'pdfAssets': pdfMissing,
    };
  }
  return {
    'fileName': exportFileName({'title': note.title})['name'],
    'fonts': [
      for (final f in const ['Pretendard-Regular', 'Pretendard-SemiBold'])
        if (fonts.contains(f)) f,
    ],
    'assets': assets.toList()..sort(),
    if (pdfAssets.isNotEmpty) 'pdfAssets': pdfAssets.toList()..sort(),
    'pages': pages,
  };
}
