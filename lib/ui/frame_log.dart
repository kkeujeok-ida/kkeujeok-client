import 'dart:convert';
import 'dart:ui' show FrameTiming, FramePhase;

import 'package:flutter/scheduler.dart';

// Temporary diagnostic for first-visit jank: slow frames and screen marks,
// appended to the exported sync log. Remove once the cause is fixed.
const _slowUs = 16000;
const _slowTotalUs = 32000;
const _keep = 3000;

final _entries = <(int, Map<String, Object>)>[];

void _add(int at, Map<String, Object> e) {
  _entries.add((at, e));
  if (_entries.length > _keep) _entries.removeAt(0);
}

/// Names the screen that the following frames belong to. The stamp is the
/// vsync clock, the same one FrameTiming uses (timings arrive late).
void markScreen(String name) => _add(
  SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds,
  {'screen': name},
);

void recordFrames(List<FrameTiming> timings) {
  for (final t in timings) {
    final build = t.buildDuration.inMicroseconds;
    final raster = t.rasterDuration.inMicroseconds;
    final wait = t.vsyncOverhead.inMicroseconds;
    final total = t.totalSpan.inMicroseconds;
    if (build < _slowUs &&
        raster < _slowUs &&
        wait < _slowUs &&
        total < _slowTotalUs) {
      continue;
    }
    final at = t.timestampInMicroseconds(FramePhase.vsyncStart);
    _add(at, {
      'wait': wait / 1000,
      'build': build / 1000,
      'raster': raster / 1000,
      'total': total / 1000,
    });
  }
}

/// One JSON line per entry, in time order; `t` is milliseconds.
String frameLogLines() {
  final sorted = [..._entries]..sort((a, b) => a.$1.compareTo(b.$1));
  return sorted
      .map((e) => '${jsonEncode({'t': e.$1 ~/ 1000, ...e.$2})}\n')
      .join();
}
