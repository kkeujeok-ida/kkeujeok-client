import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
