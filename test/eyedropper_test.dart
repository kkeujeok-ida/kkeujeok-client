import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/fill_region.dart';

void main() {
  test('fillPick: alpha 0 keeps the colour', () {
    expect(fillPick(10, 20, 30, 0), isNull);
  });
  test('fillPick: raw lower-case RGB, no blending', () {
    expect(fillPick(255, 0, 171, 1), '#ff00ab');
    expect(fillPick(0, 0, 0, 255), '#000000');
  });
}
