import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.kkeujeok_ida.app/window');

/// Height (screen pixels) of the system caption bar that Flutter counts in
/// `MediaQuery.padding.top` although the window is full screen (Lenovo
/// OneVision). 0 when there is none, in a split window, or off Android.
Future<double> captionInsetTop() async {
  if (defaultTargetPlatform != TargetPlatform.android) return 0;
  try {
    return (await _channel.invokeMethod<num>('captionTop') ?? 0).toDouble();
  } on MissingPluginException {
    return 0;
  } on PlatformException {
    return 0;
  }
}
