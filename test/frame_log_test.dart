import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/ui/frame_log.dart';

FrameTiming _frame(int start, int rasterUs) => FrameTiming(
  vsyncStart: start,
  buildStart: start + 100,
  buildFinish: start + 1000,
  rasterStart: start + 1100,
  rasterFinish: start + 1100 + rasterUs,
  rasterFinishWallTime: start + 1100 + rasterUs,
);

void main() {
  test('keeps slow frames only', () {
    recordFrames([_frame(1000, 5000), _frame(50000, 40000)]);
    final lines = frameLogLines().trim().split('\n');
    expect(lines, hasLength(1));
    expect(lines.single, contains('"raster":40.0'));
  });
}
