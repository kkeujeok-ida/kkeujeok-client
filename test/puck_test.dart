import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/model/puck_menu.dart';
import 'package:kkeujeok/model/puck_pos.dart';
import 'package:kkeujeok/storage/puck_pos_store.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:kkeujeok/ui/puck.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const vp = Size(400, 800);

  test('default position follows the left-handed setting, clamped', () {
    expect(puckCenter(null, vp, leftHanded: false), const Offset(352, 640));
    expect(puckCenter(null, vp, leftHanded: true), const Offset(48, 640));
    expect(puckCenter(null, const Size(60, 800), leftHanded: false).dx, 30);
  });

  test('stored fractions are clamped, never rewritten', () {
    expect(
      puckCenter(const PuckPos(1, 0), vp, leftHanded: false),
      const Offset(368, 32),
    );
    // A smaller window re-clamps; the stored fractions stay.
    const pos = PuckPos(0.9, 0.9);
    expect(
      puckCenter(pos, const Size(200, 300), leftHanded: false),
      const Offset(168, 268),
    );
    expect(puckCenter(pos, vp, leftHanded: false), const Offset(360, 720));
  });

  test('position persists and resets', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final store = PuckPosStore(sp);
    expect(store.read(), isNull);
    await store.write(PuckPos.of(const Offset(100, 200), vp));
    expect(store.read(), const PuckPos(0.25, 0.25));
    await store.write(null);
    expect(store.read(), isNull);
    SharedPreferences.setMockInitialValues({'puckPos': '{"fx":2,"fy":0}'});
    expect(PuckPosStore(await SharedPreferences.getInstance()).read(), isNull);
  });

  test(
    'dock style: toolbar by default, per kind, junk reads as toolbar',
    () async {
      SharedPreferences.setMockInitialValues({'canvasDock': 'nonsense'});
      final store = DockStyleStore(await SharedPreferences.getInstance());
      expect(store.readPuck(canvas: false), isFalse);
      expect(store.readPuck(canvas: true), isFalse);
      await store.write(canvas: true, puck: true);
      expect(store.readPuck(canvas: true), isTrue);
      expect(store.readPuck(canvas: false), isFalse);
      await store.write(canvas: true, puck: false);
      expect(store.readPuck(canvas: true), isFalse);
    },
  );

  test('size text', () {
    expect(puckSizeText(2.4), '2.4');
    expect(puckSizeText(2), '2.0');
    expect(puckSizeText(12), '12');
    expect(puckSizeText(12.5), '12.5');
  });

  testWidgets('shows the size text; hold then drag moves and stores', (
    t,
  ) async {
    t.view.physicalSize = vp;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final store = PuckPosStore(await SharedPreferences.getInstance());
    await t.pumpWidget(
      ProviderScope(
        overrides: [puckPosStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SizedBox.fromSize(
            size: vp,
            child: Stack(
              children: [
                DrawingPuck(
                  viewport: vp,
                  icon: (_) => const SizedBox(),
                  color: Colors.red,
                  opacity: 0.5,
                  sizeText: '2.4',
                  label: 'puck',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('2.4'), findsOneWidget);
    final g = await t.startGesture(const Offset(352, 640));
    await t.pump(DrawingPuck.holdTime + const Duration(milliseconds: 50));
    await g.moveTo(const Offset(200, 400));
    await g.up();
    await t.pumpAndSettle();
    expect(store.read(), const PuckPos(0.5, 0.5));
  });

  group('radial menu', () {
    const ids = [
      'brush', 'eraser', 'fill', 'eyedropper', 'shape', 'lasso', //
      'color', 'size', 'opacity', 'undo', 'redo',
    ];
    final applied = <String>[];
    final values = <double>[];

    Future<void> pump(WidgetTester t) async {
      t.view.physicalSize = vp;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      applied.clear();
      values.clear();
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Stack(
                children: [
                  DrawingPuck(
                    viewport: vp,
                    icon: (_) => const SizedBox(),
                    color: Colors.red,
                    opacity: 1,
                    label: 'puck',
                    items: [
                      for (final id in ids)
                        PuckItem(
                          id: id,
                          name: id,
                          icon: (_) => const SizedBox(),
                          kind: id == 'size'
                              ? PuckKind.value
                              : PuckKind.immediate,
                        ),
                    ],
                    onApply: applied.add,
                    rangeOf: (_) => (start: 2.0, lo: 0.5, hi: 10.0, step: 0.1),
                    onValue: (_, v) => values.add(v),
                    valueText: (_, v) => puckSizeText(v),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Where item [i] sits for the default puck centre.
    Offset itemAt(int i) {
      const c = Offset(352, 640);
      final a = puckArc(
        width: vp.width,
        height: vp.height,
        cx: c.dx,
        cy: c.dy,
        count: ids.length,
        leftHanded: false,
      );
      final k1 = a.rings[0].angles.length;
      final ring = i < k1 ? a.rings[0] : a.rings[1];
      final ang = ring.angles[i < k1 ? i : i - k1] * math.pi / 180;
      return c + Offset(math.sin(ang), -math.cos(ang)) * ring.radius;
    }

    testWidgets('drag to an item and release applies it; the centre cancels', (
      t,
    ) async {
      await pump(t);
      var g = await t.startGesture(const Offset(352, 640));
      await g.moveTo(const Offset(340, 600));
      await t.pump();
      await g.moveTo(itemAt(1));
      await t.pump();
      await g.up();
      await t.pumpAndSettle();
      expect(applied, ['eraser']);
      g = await t.startGesture(const Offset(352, 640));
      await g.moveTo(const Offset(340, 600));
      await t.pump();
      await g.moveTo(const Offset(352, 650));
      await g.up();
      await t.pumpAndSettle();
      expect(applied, ['eraser']);
    });

    testWidgets('dwell on size edits it: up is bigger, release keeps', (
      t,
    ) async {
      await pump(t);
      final g = await t.startGesture(const Offset(352, 640));
      await g.moveTo(const Offset(340, 600));
      await t.pump();
      final at = itemAt(7);
      await g.moveTo(at);
      await t.pump(const Duration(milliseconds: 600));
      await g.moveTo(at + const Offset(0, -60));
      await t.pump();
      expect(values.last, closeTo(4.2, 1e-9));
      expect(find.text('4.2'), findsOneWidget);
      await g.up();
      await t.pumpAndSettle();
      expect(applied, isEmpty);
      expect(find.text('4.2'), findsNothing); // the menu is closed
    });

    testWidgets('a tap leaves the menu open; an item tap applies it', (
      t,
    ) async {
      await pump(t);
      await t.tapAt(const Offset(352, 640));
      await t.pump();
      await t.tapAt(itemAt(2));
      await t.pumpAndSettle();
      expect(applied, ['fill']);
    });
  });
}
