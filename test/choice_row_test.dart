import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/ui/choice_row.dart';

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Column(children: [child])),
);

void main() {
  testWidgets('a long row scrolls sideways; tap picks; only user tiles move', (
    t,
  ) async {
    String? tapped;
    final moves = <(int, int)>[];
    await t.pumpWidget(
      _app(
        ChoiceRow(
          artSize: const Size(60, 80),
          onReorderUser: (f, to) => moves.add((f, to)),
          items: [
            addChoice('add', () => tapped = 'add'),
            for (var i = 0; i < 12; i++)
              ChoiceItem(
                id: 'd$i',
                name: 'd$i',
                art: const SizedBox(),
                onTap: () => tapped = 'd$i',
              ),
            for (var i = 0; i < 3; i++)
              ChoiceItem(
                id: 'u$i',
                name: 'u$i',
                art: const SizedBox(),
                userIndex: i,
                onTap: () => tapped = 'u$i',
                onRename: () {},
                onDelete: () {},
              ),
          ],
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.text('add'), findsOneWidget);
    // The user tiles lie beyond the screen until the row is scrolled.
    expect(find.text('u2').hitTestable(), findsNothing);
    await t.tap(find.text('add'));
    expect(tapped, 'add');
    await t.drag(find.text('d1'), const Offset(-2000, 0));
    await t.pumpAndSettle();
    expect(find.text('u2').hitTestable(), findsOneWidget);
    await t.tap(find.text('u1'));
    expect(tapped, 'u1');
    // Long press, then drag u2 left over u0: user indexes 2 -> 0.
    final g = await t.startGesture(t.getCenter(find.text('u2')));
    await t.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(-150, 0));
    await t.pump();
    await g.moveBy(const Offset(-30, 0));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect(moves, [(2, 0)]);
  });

  testWidgets('the more menu is as wide as its items', (t) async {
    await t.pumpWidget(
      _app(
        ChoiceRow(
          artSize: const Size(60, 80),
          items: [
            ChoiceItem(
              id: 'u0',
              name: 'u0',
              art: const SizedBox(),
              userIndex: 0,
              onRename: () {},
              onDelete: () {},
            ),
          ],
        ),
      ),
    );
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    expect(
      t.getSize(find.byType(PopupMenuItem<String>).first).width,
      greaterThan(60),
    );
    expect(find.byType(PopupMenuItem<String>), findsNWidgets(2));
  });
}
