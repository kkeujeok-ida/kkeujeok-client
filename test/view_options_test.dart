import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/page_view_mode.dart';
import 'package:kkeujeok/ui/view_options.dart';

void main() {
  Future<List<PageViewMode>> open(WidgetTester t, {bool phone = false}) async {
    final got = <PageViewMode>[];
    const base = PageViewMode.vertical;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ViewOptionsButton(
            mode: PageViewMode.vertical,
            phone: phone,
            onChanged: (f) => got.add(f(base)),
          ),
        ),
      ),
    );
    await t.tap(find.byTooltip('View options'));
    await t.pumpAndSettle();
    return got;
  }

  testWidgets('three rows, labeled, selected, tap changes one axis', (t) async {
    final got = await open(t);
    expect(find.byTooltip('Page turn'), findsOneWidget);
    expect(find.byTooltip('2 pages'), findsOneWidget);
    expect(
      t.getSemantics(find.bySemanticsLabel('Scroll')),
      isSemantics(isSelected: true),
    );
    await t.tap(find.byTooltip('Page turn'));
    expect(got.single.pagination, PageViewPagination.turn);
  });

  testWidgets('pages row hidden on a phone', (t) async {
    await open(t, phone: true);
    expect(find.byTooltip('Vertical'), findsOneWidget);
    expect(find.byTooltip('2 pages'), findsNothing);
  });
}
