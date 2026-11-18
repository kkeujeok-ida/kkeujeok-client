import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/storage/smooth_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<int> _read(Map<String, Object> init) async {
  SharedPreferences.setMockInitialValues(init);
  return SmoothStore(await SharedPreferences.getInstance()).read();
}

void main() {
  // Story 39.1: the level is the number of passes; an old level v is ceil(v / 2).
  test('old scale moves to the new one: 10 becomes 5, 1 stays 1', () async {
    expect(await _read({'smooth': 10}), 5);
    expect(await _read({'smooth': 9}), 5);
    expect(await _read({'smooth': 1}), 1);
    expect(await _read({'smooth': 0}), 0);
    expect(await _read({'smooth': 'strong'}), 4);
  });

  test('a saved new level wins and may reach 10', () async {
    expect(await _read({'smooth2': 10, 'smooth': 3}), 10);
    expect(await _read({}), 0);
  });
}
