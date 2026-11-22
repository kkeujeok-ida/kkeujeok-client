// The built-in tool icon files (spec/tool-icon-svg.md) pass the checks, and the
// toolbar draws them.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/tool_icon.dart';
import 'package:kkeujeok/render/tool_icons.dart';

void main() {
  final dir = Directory('lib/design_tokens/tool-icons');
  final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.svg')).toList();

  test('there are built-in icon files', () => expect(files.length, greaterThan(15)));

  for (final f in files) {
    test('${f.uri.pathSegments.last} is valid', () {
      expect(validateToolIcon(f.readAsStringSync()), isNull);
    });
  }

  test('pen: a body region and the old pen outline', () {
    final pen = parseToolIcon(File('${dir.path}/pen.svg').readAsStringSync())!;
    expect(pen.shapes[0].role, ToolIconRole.body);
    expect((pen.shapes[1] as ToolIconPath).d, 'M3 0V22.3L10 36L17 22.3V0M3 22.3H17');
    expect([pen.widthMin, pen.widthMax], [0.5, 10]);
  });

  test('svgPathData reads relative commands and curves', () {
    final b = svgPathData('m3,0 v22.3 c0,4 4,8 7,13.7 s7,-9 7,-13.7 V0z', 1).getBounds();
    expect(b.left, 3);
    expect(b.top, 0);
    expect(b.right, 17);
  });

  testWidgets('the painter draws a loaded icon', (tester) async {
    await ToolIcons.load();
    expect(ToolIcons.has('pen'), isTrue);
    expect(ToolIcons.has('eraser-partial'), isTrue);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CustomPaint(
          size: const Size(20, 36),
          painter: ToolIconPainter('pen', Colors.black, body: Colors.red, band: 3, grain: true),
        ),
      ),
    );
  });
}
