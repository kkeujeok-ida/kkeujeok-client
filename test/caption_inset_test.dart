import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/platform/caption_inset.dart';

void main() {
  const channel = MethodChannel('com.kkeujeok_ida.app/window');

  Future<EdgeInsets> padIn(WidgetTester t, num captionPx) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => captionPx,
    );
    late EdgeInsets seen;
    late EdgeInsets seenView;
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          devicePixelRatio: 2,
          padding: EdgeInsets.only(top: 40, bottom: 10),
          viewPadding: EdgeInsets.only(top: 40, bottom: 10),
        ),
        child: CaptionInsetTrim(
          child: Builder(
            builder: (c) {
              seen = MediaQuery.paddingOf(c);
              seenView = MediaQuery.viewPaddingOf(c);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    await t.pump();
    expect(seenView.top, seen.top);
    return seen;
  }

  testWidgets('caption 높이(px)만큼 상단 padding을 줄이고 아래는 그대로', (t) async {
    final pad = await padIn(t, 60); // 60px / dpr 2 = 30dp
    expect(pad.top, 10);
    expect(pad.bottom, 10);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('caption이 padding보다 크면 0에서 멈춘다', (t) async {
    expect((await padIn(t, 200)).top, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('caption 0(Galaxy Tab, 분할 화면)이면 그대로', (t) async {
    expect((await padIn(t, 0)).top, 40);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
