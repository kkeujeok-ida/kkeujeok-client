import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/storage/toolbar_options_store.dart';
import 'package:kkeujeok/ui/pen_toolbar.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('tool area popup: one button, bubble, pick, again', (t) async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final key = GlobalKey();
    var eraser = false, opened = 0;
    for (final vertical in [false, true]) {
      eraser = false;
      opened = 0;
      await t.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: StatefulBuilder(
                  builder: (context, set) => PenToolbar(
                    slots: const [],
                    vertical: vertical,
                    toolsPopup: true,
                    toolsKey: key,
                    eraserSelected: eraser,
                    onEraser: () =>
                        eraser ? opened++ : set(() => eraser = true),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byTooltip('Lasso'), findsNothing);
      expect(find.byIcon(Icons.menu), findsOneWidget);

      await t.tap(find.byTooltip('Tools'));
      await t.pumpAndSettle();
      final lasso = t.getCenter(find.byTooltip('Lasso'));
      final text = t.getCenter(find.byTooltip('Text'));
      expect(vertical ? lasso.dx == text.dx : lasso.dy == text.dy, isTrue);

      await t.tap(find.byTooltip('Eraser (Stroke)'));
      await t.pumpAndSettle();
      expect(find.byType(PenBubble), findsNothing);
      expect(eraser, isTrue);
      expect(find.byIcon(Icons.menu), findsNothing);
      expect(opened, 0);

      await t.tap(find.byTooltip('Tools'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Eraser (Stroke)'));
      await t.pumpAndSettle();
      expect(opened, 1);
    }

    // Nothing stored is the old expanded bar; a choice is kept per style.
    final c = ProviderContainer(
      overrides: [
        toolbarOptionsStoreProvider.overrideWithValue(ToolbarOptionsStore(sp)),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(toolbarOptionsProvider)['toolArea']['slots'], 'inline');
    c.read(toolbarOptionsProvider.notifier).setToolArea('popup');
    expect(ToolbarOptionsStore(sp).read()['toolArea'], {
      'slots': 'popup',
      'split': 'popup',
    });
  });
}
