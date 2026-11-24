import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/storage/favorites_store.dart';
import 'package:kkeujeok/ui/favorite_star.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the star toggles, shows its state and survives a restart', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    Widget app() => ProviderScope(
      overrides: [favoritesStoreProvider.overrideWithValue(FavoritesStore(sp))],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: const Scaffold(body: FavoriteStar('n1')),
      ),
    );
    await t.pumpWidget(app());
    expect(find.byIcon(Icons.star_border), findsOneWidget);
    expect(find.byIcon(Icons.star), findsNothing);
    await t.tap(find.byType(IconButton));
    await t.pump();
    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(sp.getStringList('favorites'), ['n1']);

    // A new app run reads the stored list.
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app());
    expect(find.byIcon(Icons.star), findsOneWidget);
    await t.tap(find.byType(IconButton));
    await t.pump();
    expect(find.byIcon(Icons.star_border), findsOneWidget);
    expect(sp.getStringList('favorites'), isEmpty);
  });
}
