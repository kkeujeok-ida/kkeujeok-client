import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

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

/// Takes the caption bar height out of `padding.top` and `viewPadding.top`
/// for the whole app (MaterialApp.builder), so every screen reaches the top.
/// Re-read whenever the window metrics change.
class CaptionInsetTrim extends StatefulWidget {
  const CaptionInsetTrim({super.key, required this.child});

  final Widget child;

  @override
  State<CaptionInsetTrim> createState() => _CaptionInsetTrimState();
}

class _CaptionInsetTrimState extends State<CaptionInsetTrim>
    with WidgetsBindingObserver {
  double _px = 0;
  int _reads = 0;

  Future<void> _read() async {
    final n = ++_reads;
    final px = await captionInsetTop();
    // Only the newest read counts: an older reply may arrive last.
    if (mounted && n == _reads && px != _px) setState(() => _px = px);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_read());
  }

  @override
  void didChangeMetrics() => unawaited(_read());

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_px <= 0) return widget.child;
    final mq = MediaQuery.of(context);
    final dp = _px / mq.devicePixelRatio;
    double trim(double top) => top - dp < 0 ? 0 : top - dp;
    return MediaQuery(
      data: mq.copyWith(
        padding: mq.padding.copyWith(top: trim(mq.padding.top)),
        viewPadding: mq.viewPadding.copyWith(top: trim(mq.viewPadding.top)),
      ),
      child: widget.child,
    );
  }
}
