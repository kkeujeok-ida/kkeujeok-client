import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/pressure_curve.dart';
import 'package:kkeujeok/ui/curve_editor.dart';

const _labels = (
  graph: 'graph',
  input: 'in',
  output: 'out',
  pad: 'pad',
  add: 'add',
  remove: 'remove',
  reset: 'reset',
);

Widget _host(PressureCurve c, List<PressureCurve> log, {int? fixed}) =>
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: CurveEditor(
            curve: c,
            onChanged: log.add,
            labels: _labels,
            fixedCount: fixed,
            onReset: fixed == null ? () {} : null,
          ),
        ),
      ),
    );

void main() {
  testWidgets('screen reader increase moves the point; keys move it too', (
    t,
  ) async {
    final log = <PressureCurve>[];
    final c = PressureCurve.fromValues([0.2, 0.4, 0.5, 0.8]);
    await t.pumpWidget(_host(c, log));
    final h = t.ensureSemantics();
    final node = t.getSemantics(find.bySemanticsLabel('graph 1'));
    expect(node.value, contains('out 0.40'));
    t.semantics.increase(find.semantics.byLabel('graph 1'));
    await t.pump();
    expect(log.last.values[1], closeTo(0.45, 1e-9));
    h.dispose();
  });

  testWidgets('fixedCount hides add and remove', (t) async {
    await t.pumpWidget(
      _host(PressureCurve.fromValues([0.2, 0.4, 0.5, 0.8]), [], fixed: 2),
    );
    expect(find.text('add'), findsNothing);
    expect(find.text('remove'), findsNothing);
  });

  testWidgets('default shows add, remove, reset; arrow key nudges', (t) async {
    final log = <PressureCurve>[];
    await t.pumpWidget(
      _host(PressureCurve.fromValues([0.2, 0.4, 0.5, 0.8]), log),
    );
    expect(find.text('add'), findsOneWidget);
    expect(find.text('reset'), findsOneWidget);
    // focus the first point and press an arrow key
    final first = find
        .descendant(of: find.byType(CurveEditor), matching: find.byType(Focus))
        .first;
    Focus.of(
      t.element(
        find.descendant(of: first, matching: find.byType(Semantics)).first,
      ),
    ).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pump();
    expect(log, isNotEmpty);
    expect(log.last.values[1], closeTo(0.41, 1e-9));
  });

  testWidgets('point list: an end point moves up and down (flip)', (t) async {
    final log = <PressureCurve>[];
    await t.pumpWidget(
      _host(
        PressureCurve.fromCurve([
          [0, 0],
          [1, 1],
        ]),
        log,
        fixed: 2,
      ),
    );
    t.semantics.increase(find.semantics.byLabel('graph 1'));
    await t.pump();
    expect(log.last.points![0], [0.0, closeTo(0.05, 1e-9)]);
    t.semantics.decrease(find.semantics.byLabel('graph 2'));
    await t.pump();
    expect(log.last.points![1][0], 1.0);
  });

  testWidgets('a finger beside the curve adds a point; near an end it grabs', (
    t,
  ) async {
    var c = PressureCurve.fromCurve([
      [0, 0],
      [1, 1],
    ]);
    late StateSetter set;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, s) {
              set = s;
              return CurveEditor(
                curve: c,
                onChanged: (n) => set(() => c = n),
                labels: _labels,
              );
            },
          ),
        ),
      ),
    );
    final r = t.getRect(
      find
          .descendant(
            of: find.byType(CurveEditor),
            matching: find.byType(Listener),
          )
          .first,
    );
    // Middle of the diagonal, ~18 dp off it: a finger's miss still adds.
    final g = await t.startGesture(
      Offset(r.left + r.width / 2 + 13, r.top + r.height / 2 + 13),
    );
    await g.up();
    await t.pump();
    expect(c.points!.length, 3);
    // 32 dp from the end point, beside the curve: adds and drags the new
    // point, the end point stays.
    final g2 = await t.startGesture(Offset(r.right - 16, r.top + 28));
    await g2.moveBy(const Offset(0, 20));
    await g2.up();
    await t.pump();
    expect(c.points!.length, 4);
    expect(c.points!.last, [1.0, 1.0]);
  });
}
