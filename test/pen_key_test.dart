import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/platform/pen_key.dart';

void main() {
  test('only key 604 from a Pen device is the pen button', () {
    expect(isPenButtonKey(604, 'Lenovo Tab Pen Plus Consumer Control'), isTrue);
    expect(isPenButtonKey(604, 'gpio-keys'), isFalse);
    expect(isPenButtonKey(604, null), isFalse);
    expect(isPenButtonKey(24, 'Lenovo Tab Pen Plus Consumer Control'), isFalse);
  });
}
