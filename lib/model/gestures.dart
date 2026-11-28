// gestures.resolve / gestures.assign (spec/gestures.md).
import 'dart:ui' show Offset;

/// Gesture ids in table order (the tie-break order of resolve).
const gestureIds = [
  'twoPinch',
  'twoDrag',
  'threeHorizontal',
  'threeVertical',
  'fourHorizontal',
  'fourVertical',
];

/// Action ids; `none` is allowed on every gesture.
const gestureActionIds = [
  'zoom',
  'pan',
  'noteMove',
  'brushSize',
  'opacity',
  'none',
];

const _allowedOn = <String, List<String>>{
  'zoom': ['twoPinch'],
  'pan': ['twoDrag'],
  'noteMove': ['threeHorizontal', 'fourHorizontal'],
  'brushSize': ['threeVertical', 'fourVertical'],
  'opacity': ['threeVertical', 'fourVertical'],
};

const defaultGestures = <String, String>{
  'twoPinch': 'zoom',
  'twoDrag': 'pan',
  'threeHorizontal': 'noteMove',
  'threeVertical': 'brushSize',
  'fourHorizontal': 'none',
  'fourVertical': 'none',
};

bool gestureAllows(String gesture, String action) =>
    action == 'none' || (_allowedOn[action]?.contains(gesture) ?? false);

/// Actions a picker offers on [gesture], in table order.
List<String> actionsFor(String gesture) => [
  for (final a in gestureActionIds)
    if (gestureAllows(gesture, a)) a,
];

Map<String, String> resolveGestures(Object? stored) {
  final m = stored is Map ? stored : const {};
  final out = <String, String>{};
  final used = <String>{};
  for (final g in gestureIds) {
    final v = m[g];
    var a = v is String && gestureAllows(g, v) && actionIdKnown(v)
        ? v
        : defaultGestures[g]!;
    if (a != 'none' && !used.add(a)) a = 'none';
    out[g] = a;
  }
  return out;
}

bool actionIdKnown(String a) => gestureActionIds.contains(a);

({Map<String, String> bindings, List<String> cleared, String? error})
assignGesture(Map<String, String> bindings, String gesture, String action) {
  if (!gestureIds.contains(gesture) ||
      !actionIdKnown(action) ||
      !gestureAllows(gesture, action)) {
    return (bindings: bindings, cleared: <String>[], error: 'incompatible');
  }
  final out = {...bindings};
  final cleared = <String>[];
  if (action != 'none') {
    for (final g in gestureIds) {
      if (g != gesture && out[g] == action) {
        out[g] = 'none';
        cleared.add(g);
      }
    }
  }
  out[gesture] = action;
  return (bindings: out, cleared: cleared, error: null);
}

/// gestures.axis: `none`, `horizontal` or `vertical` from the mean displacement.
String gestureAxis(double dx, double dy) {
  final ax = dx.abs(), ay = dy.abs();
  if (ax < 16 && ay < 16) return 'none';
  if (ax >= 1.5 * ay) return 'horizontal';
  if (ay >= 1.5 * ax) return 'vertical';
  return 'none';
}

/// gestures.value: up (negative dy) grows the value; 300 px covers the range.
double gestureValue(
  double start,
  double dy,
  double lo,
  double hi,
  double step,
) {
  final x = (start - dy * (hi - lo) / 300).clamp(lo, hi);
  final q = x / step;
  final r = (q < 0 ? -(-q + 0.5).floorToDouble() : (q + 0.5).floorToDouble());
  return (r * step).clamp(lo, hi);
}

/// gestures.doubleTap: true when two taps make a one-finger double tap.
bool gestureDoubleTap({
  required Offset firstAt,
  required int firstUp,
  required Offset secondAt,
  required int secondDown,
  required String kind,
  required int fingers,
  required bool fingerWrites,
  required String tool,
  required bool onTarget,
}) {
  final gap = secondDown - firstUp;
  return kind == 'touch' &&
      fingers == 1 &&
      !fingerWrites &&
      tool != 'text' &&
      tool != 'lasso' &&
      tool != 'laser' &&
      !onTarget &&
      gap >= 0 &&
      gap <= 300 &&
      (secondAt - firstAt).distance <= 24;
}
