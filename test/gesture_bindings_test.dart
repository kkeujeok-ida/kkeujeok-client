// Story 48.2: gesture bindings model, store and settings rows.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/gestures.dart';
import 'package:kkeujeok/storage/gesture_store.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/ui/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_auth_gateway.dart';

void main() {
  test('assign: incompatible pick leaves bindings unchanged', () {
    final d = resolveGestures(null);
    final r = assignGesture(d, 'twoPinch', 'noteMove');
    expect(r.error, 'incompatible');
    expect(r.bindings, d);
    expect(r.cleared, isEmpty);
  });

  test('store keeps the whole object and recovers from junk', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final s = GestureStore(sp);
    expect(s.read(), defaultGestures);
    final moved = assignGesture(defaultGestures, 'fourHorizontal', 'noteMove');
    await s.write(moved.bindings);
    expect(GestureStore(sp).read()['fourHorizontal'], 'noteMove');
    expect(GestureStore(sp).read()['threeHorizontal'], 'none');
    SharedPreferences.setMockInitialValues({'gestures': '{junk'});
    expect(
      GestureStore(await SharedPreferences.getInstance()).read(),
      defaultGestures,
    );
  });

  testWidgets('settings rows: pick, conflict notice, reset', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(900, 1400);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authGatewayProvider.overrideWithValue(FakeAuthGateway()),
          gestureStoreProvider.overrideWithValue(GestureStore(sp)),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    final c = ProviderScope.containerOf(t.element(find.byType(SettingsScreen)));
    Map<String, String> b() => c.read(gestureBindingsProvider);

    final row = find.byKey(const ValueKey('gesture-fourHorizontal'));
    await t.ensureVisible(row);
    await t.tap(row);
    await t.pumpAndSettle();
    await t.tap(find.text('Previous / next note').last);
    await t.pumpAndSettle();
    expect(b()['fourHorizontal'], 'noteMove');
    expect(b()['threeHorizontal'], 'none');
    expect(find.textContaining('moved from'), findsOneWidget);
    expect(GestureStore(sp).read()['fourHorizontal'], 'noteMove');

    final reset = find.text('Reset gestures to default');
    await t.ensureVisible(reset);
    await t.tap(reset);
    await t.pumpAndSettle();
    expect(b(), defaultGestures);
  });
}
