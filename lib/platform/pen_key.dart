import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.kkeujeok_ida.app/penKey');

/// Lenovo Tab Pen's button arrives as `keyCode 604` from a separate input
/// device whose name holds "Pen" (spec/decisions/android-pen-button.md).
bool isPenButtonKey(int keyCode, String? deviceName) =>
    keyCode == 604 && (deviceName?.toLowerCase().contains('pen') ?? false);

/// Calls [onPress] for each pen button press until [onPress] is set to null.
/// Android only; elsewhere nothing is ever sent.
void listenPenButton(VoidCallback? onPress) {
  _channel.setMethodCallHandler(
    onPress == null
        ? null
        : (call) async {
            if (call.method != 'key') return;
            final m = call.arguments as Map;
            if (isPenButtonKey(m['code'] as int, m['device'] as String?)) {
              onPress();
            }
          },
  );
}
