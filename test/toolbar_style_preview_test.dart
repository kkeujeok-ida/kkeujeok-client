import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/ui/toolbar_style_preview.dart';

void main() {
  testWidgets('a preview card picks its style', (t) async {
    String? picked;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: ToolbarStyleChoice(
              title: 'Toolbar style',
              labels: const {'slots': 'Pen slots', 'split': 'Pens and colors'},
              current: 'slots',
              onPick: (v) => picked = v,
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Pens and colors'));
    expect(picked, 'split');
    expect(t.takeException(), isNull);
  });
}
