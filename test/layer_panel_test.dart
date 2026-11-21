import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/ui/layer_panel.dart';

Map<String, dynamic> _page() => {
  'id': 'p',
  'width': 100,
  'height': 100,
  'background': 'transparent',
  'layers': [
    {'id': 'a', 'name': 'A', 'visible': true, 'opacity': 1.0, 'blend': 'normal'},
    {'id': 'b', 'name': 'B', 'visible': true, 'opacity': 0.8, 'blend': 'multiply'},
  ],
  'elements': [],
};

void main() {
  testWidgets(
    'the panel: thumbnails and add only, a tap opens the settings bubble, the pen is not blocked',
    (t) async {
      final merged = <String>[];
      final opacity = <double>[];
      final host = LayerPanelHost(
        changed: ValueNotifier(0),
        page: _page,
        active: () => 'b',
        onActive: (_) {},
        onAdd: () {},
        onDuplicate: (_) {},
        onMerge: merged.add,
        onDelete: (_) {},
        onRename: (_, _) {},
        onMove: (_, _) {},
        onVisible: (_, _) {},
        onOpacity: (_, v) => opacity.add(v),
        onBlend: (_, _) {},
      );
      var taps = 0;
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Stack(
              children: [
                // The page under the panel keeps getting presses: no scrim.
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                  ),
                ),
                Positioned(top: 0, right: 0, child: LayerPanel(host: host)),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      // Default view: thumbnails and one add button only.
      expect(find.byTooltip('Merge down'), findsNothing);
      expect(find.byType(Slider), findsNothing);
      expect(find.text('80'), findsOneWidget); // opacity number only
      expect(find.byTooltip('Add layer'), findsOneWidget);

      await t.tap(find.text('80')); // thumbnail: the settings bubble opens
      await t.pumpAndSettle();
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('Multiply'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '40');
      await t.testTextInput.receiveAction(TextInputAction.done);
      expect(opacity, [0.4]);

      await t.tap(find.byTooltip('Merge down'));
      expect(merged, ['b']);
      await t.pumpAndSettle();

      await t.tapAt(const Offset(10, 500)); // outside the panel (bubble closed)
      expect(taps, 0); // the open bubble took the press
    },
  );
}
