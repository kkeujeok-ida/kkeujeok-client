// Story 67.3: a diary's PDF on this device (spec/market.md "Diary"): the check
// with PDFium, page pictures, the note cover and the paper pages.
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/custom_rules.dart';
import '../model/pdf_rules.dart';
import '../render/pdf_pages.dart' show renderPdfPage;
import '../storage/pdf_intake.dart';
import 'validation.dart';

/// Runs [body] with a temporary file of [bytes]: PDFium reads by path.
Future<T> _asFile<T>(
  Uint8List bytes,
  Future<T> Function(String path) body,
) async {
  final dir = await Directory.systemTemp.createTemp('kkj-diary');
  try {
    final f = File('${dir.path}/diary.pdf');
    await f.writeAsBytes(bytes);
    return await body(f.path);
  } finally {
    await dir.delete(recursive: true);
  }
}

/// `market.diary` of a file, with PDFium as the reader.
Future<Map<String, Object?>> checkDiary(
  Uint8List bytes, [
  DiaryMarks marks = noDiaryMarks,
]) async {
  final head = [
    for (final b in bytes.take(5)) b.toRadixString(16).padLeft(2, '0'),
  ].join();
  // A file the rule refuses by its head or size is not parsed.
  if (head != pdfHeadHex || bytes.length > marketDiaryMaxBytes) {
    return marketDiary(bytes.length, head, const {'status': 'corrupt'}, marks);
  }
  final probe = await _asFile(
    bytes,
    (path) => probePdf(path, PdfCancel(), (_, _) {}),
  );
  return marketDiary(probe.size, probe.head, probe.parse, marks);
}

/// The paper pages of the received diaries (spec "Paper pages in add page"):
/// by `productId`, then page.
List<
  ({String productId, String name, String asset, Map<String, Object?> paper})
>
diaryPapers(List<Map<String, Object?>> records) => [
  for (final r in [
    for (final r in records)
      if (r['kind'] == 'diary') r,
  ]..sort((a, b) => '${a['productId']}'.compareTo('${b['productId']}')))
    for (final p in r['papers'] as List)
      (
        productId: r['productId'] as String,
        name: r['name'] as String,
        asset: (r['assets'] as List).first as String,
        paper: (p as Map).cast<String, Object?>(),
      ),
];

/// The pixel size of a diary cover (spec "New note from a diary"); null past
/// 64 to 1.
(int, int)? diaryCoverSize(num w, num h) {
  final long = math.max(w, h), short = math.min(w, h);
  if (!(short > 0) || long / short > customSideMax / customSideMin) return null;
  final side = math.min(
    customSideMax,
    math.max(1024, (customSideMin * long / short).ceil()),
  );
  return ((w * side / long).round(), (h * side / long).round());
}

// PDFium is not thread safe: one render at a time.
Future<void> _renders = Future.value();

/// BGRA pixels of page [index] of [path] on white, [w] x [h]; null on failure.
Future<Uint8List?> _render(String path, int index, int w, int h) {
  final out = _renders.then(
    (_) => Isolate.run(
      () => renderPdfPage(path, index, (
        bw: w,
        bh: h,
        sx: 0,
        sy: 0,
        fw: w,
        fh: h,
      )),
    ),
  );
  _renders = out.then((_) {}, onError: (_) {});
  return out;
}

/// A JPEG of the BGRA [pixels] that passes `custom.accept`: lower quality, then
/// size; null when none fits.
Uint8List? coverJpeg(Uint8List pixels, int w, int h) {
  var image = img.Image.fromBytes(
    width: w,
    height: h,
    bytes: pixels.buffer,
    numChannels: 4,
    order: img.ChannelOrder.bgra,
  );
  while (math.min(image.width, image.height) >= customSideMin) {
    for (final quality in const [90, 75, 60]) {
      final out = img.encodeJpg(image, quality: quality);
      if (out.length <= customMaxBytes) {
        final ok = marketImage('ffd8ff', out.length, image.width, image.height);
        return ok['ok'] == true ? out : null;
      }
    }
    image = img.copyResize(image, width: (image.width * 0.75).round());
  }
  return null;
}

/// The cover image of a page [pageWidth] x [pageHeight] pt of the PDF at
/// [path]; null when no image can be made.
Future<Uint8List?> diaryCover(
  String path,
  int page,
  num pageWidth,
  num pageHeight,
) async {
  final size = diaryCoverSize(pageWidth, pageHeight);
  if (size == null) return null;
  try {
    final (w, h) = size;
    final pixels = await _render(path, page, w, h);
    if (pixels == null) return null;
    return await Isolate.run(() => coverJpeg(pixels, w, h));
  } catch (_) {
    return null;
  }
}

/// The pages of a picked PDF as pictures; [close] removes its temporary file.
typedef DiaryDoc = ({
  int pages,
  Future<ui.Image?> Function(int index) thumb,
  Future<void> Function() close,
});

const _thumbSide = 160;

Future<DiaryDoc> _openDiary(Uint8List bytes) async {
  final dir = await Directory.systemTemp.createTemp('kkj-diary');
  Future<void> close() async {
    await _renders; // a render may still be reading the file
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  try {
    final path = '${dir.path}/diary.pdf';
    await File(path).writeAsBytes(bytes);
    final probe = await probePdf(path, PdfCancel(), (_, _) {});
    final plan = pdfImport(probe.input(''));
    final pages = (plan['pages'] as List).cast<Map>();
    return (
      pages: pages.length,
      close: close,
      thumb: (int i) async {
        final pw = pages[i]['width'] as num, ph = pages[i]['height'] as num;
        final k = _thumbSide / math.max(pw, ph);
        final w = math.max(1, (pw * k).round()),
            h = math.max(1, (ph * k).round());
        final pixels = await _render(path, i, w, h);
        if (pixels == null) return null;
        final buf = await ui.ImmutableBuffer.fromUint8List(pixels);
        final codec = await ui.ImageDescriptor.raw(
          buf,
          width: w,
          height: h,
          pixelFormat: ui.PixelFormat.bgra8888,
        ).instantiateCodec();
        return (await codec.getNextFrame()).image;
      },
    );
  } catch (_) {
    await close();
    rethrow;
  }
}

/// Tests give a fake: the real one runs PDFium in isolates.
final diaryOpenerProvider = Provider<Future<DiaryDoc> Function(Uint8List)>(
  (ref) => _openDiary,
);

/// The page thumbnails of a diary PDF, each with its cover and paper marks.
class DiaryPages extends ConsumerStatefulWidget {
  const DiaryPages({
    super.key,
    required this.bytes,
    required this.marks,
    required this.onChanged,
  });

  final Uint8List bytes;
  final DiaryMarks marks;

  /// Null while the popup sends.
  final ValueChanged<DiaryMarks>? onChanged;

  @override
  ConsumerState<DiaryPages> createState() => _DiaryPagesState();
}

class _DiaryPagesState extends ConsumerState<DiaryPages> {
  late Future<DiaryDoc> _doc = ref.read(diaryOpenerProvider)(widget.bytes);

  void _close(Future<DiaryDoc> doc) =>
      doc.then((d) => d.close()).catchError((_) {});

  @override
  void didUpdateWidget(DiaryPages old) {
    super.didUpdateWidget(old);
    if (identical(old.bytes, widget.bytes)) return;
    _close(_doc);
    _doc = ref.read(diaryOpenerProvider)(widget.bytes);
  }

  @override
  void dispose() {
    _close(_doc);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final marks = widget.marks;
    final change = widget.onChanged;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(l.marketUploadPages, style: theme.textTheme.titleSmall),
        ),
        Text(l.marketUploadPagesHint, style: theme.textTheme.bodySmall),
        const SizedBox(height: KkjTokens.spacing2),
        FutureBuilder<DiaryDoc>(
          key: ObjectKey(widget.bytes),
          future: _doc,
          builder: (_, snapshot) {
            final doc = snapshot.data;
            if (doc == null) {
              return Text(
                snapshot.hasError
                    ? l.marketErrorCorrupt
                    : l.marketUploadPreparing,
              );
            }
            Widget mark(
              int i,
              String label,
              bool on,
              DiaryMarks Function(bool) next,
            ) => Semantics(
              label: '${l.marketUploadPageN(i + 1)} $label',
              excludeSemantics: true,
              checked: on,
              onTap: change == null ? null : () => change(next(!on)),
              child: FilterChip(
                key: ValueKey('$label-$i'),
                label: Text(label),
                selected: on,
                onSelected: change == null ? null : (v) => change(next(v)),
              ),
            );
            // Lazy: a diary may have 500 pages.
            return SizedBox(
              height: 360,
              child: ListView.builder(
                itemCount: doc.pages,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(bottom: KkjTokens.spacing2),
                  child: Row(
                    children: [
                      SizedBox.square(
                        dimension: 80,
                        child: _Thumb(
                          key: ValueKey((widget.bytes.hashCode, i)),
                          load: () => doc.thumb(i),
                        ),
                      ),
                      const SizedBox(width: KkjTokens.spacing3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.marketUploadPageN(i + 1)),
                            Wrap(
                              spacing: KkjTokens.spacing2,
                              children: [
                                mark(
                                  i,
                                  l.marketUploadMarkCover,
                                  marks.cover == i,
                                  (v) => (
                                    cover: v ? i : null,
                                    papers: marks.papers,
                                  ),
                                ),
                                mark(
                                  i,
                                  l.marketUploadMarkPaper,
                                  marks.papers.contains(i),
                                  (v) => (
                                    cover: marks.cover,
                                    papers: v
                                        ? ([...marks.papers, i]..sort())
                                        : [
                                            for (final p in marks.papers)
                                              if (p != i) p,
                                          ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Thumb extends StatefulWidget {
  const _Thumb({super.key, required this.load});

  final Future<ui.Image?> Function() load;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    widget.load().then((image) {
      if (!mounted) return image?.dispose();
      setState(() => _image = image);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _image == null
      ? const Icon(Icons.picture_as_pdf_outlined)
      : RawImage(image: _image, fit: BoxFit.contain);
}
