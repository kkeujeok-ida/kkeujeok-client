import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/pdf_rules.dart';
import 'package:kkeujeok/render/pdf_pages.dart';

void main() {
  test('render size: whole page and a zoomed region', () {
    final w = pdfRenderSize(600, 800, null, 0.5);
    expect((w.bw, w.bh, w.sx, w.sy), (300, 400, 0, 0));
    final t = pdfRenderSize(
      600,
      800,
      const Rect.fromLTWH(100, 200, 200, 100),
      2,
    );
    expect(
      (t.bw, t.bh, t.sx, t.sy, t.fw, t.fh),
      (400, 200, -200, -400, 1200, 1600),
    );
  });

  test('PDFium renders a sample page to a non-blank bitmap of that size', () {
    final path = '${Directory.current.parent.path}/test/pdf/mixed.pdf';
    final s = pdfRenderSize(200, 300, null, 1);
    final px = renderPdfPage(path, 0, s)!;
    expect(px.length, s.bw * s.bh * 4);
    expect(px.any((b) => b != 255), isTrue);
    expect(renderPdfPage(path, 99, s), isNull);
  });

  test('PDFium reads the links of links.pdf', () {
    final path = '${Directory.current.parent.path}/test/pdf/links.pdf';
    final read = readPdfLinks(path, 0)!;
    expect(read.pageCount, 3);
    expect(read.links.first['rect'], [72, 680, 272, 710]);
    // The middle of each of the six annotations, top to bottom (612 x 792).
    Object? at(num y) => pdfLinkHit({
      'box': [0, 0, 612, 792],
      'rotate': 0,
      'userUnit': 1,
      'pageCount': read.pageCount,
      'links': read.links,
      'point': [100, y],
    });
    expect([97, 147, 197, 247, 297, 347].map(at).toList(), [
      {'page': 2},
      {'page': 1},
      {'uri': 'https://example.com/kkeujeok'},
      null,
      null,
      null,
    ]);
    expect(readPdfLinks(path, 1)!.links.single['page'], 0);
    expect(readPdfLinks(path, 99), isNull);
  });
}
