import 'note.dart';

// spec/canvas.md: canvas.kind and canvas.size.

const canvasMinSide = 64;
const canvasMaxSide = 4096; // draft until Story 33.8
const canvasPresets = [(1080, 1080), (1920, 1080), (595, 842)];

/// Short names of [canvasPresets], same order (shown beside the size).
const canvasPresetNames = ['insta', 'fhd', 'a4'];

/// Spec `canvas.newName`: the size text and the preset short name (or null).
({String size, String? name}) canvasPresetLabel(int width, int height) {
  final i = canvasPresets.indexOf((width, height));
  return (size: '$width×$height', name: i < 0 ? null : canvasPresetNames[i]);
}

const canvasMaxExportPixels = 33554432; // 2^25, draft

enum CanvasMode { note, canvas, readOnly }

final _color = RegExp(r'^#[0-9a-f]{6}$');

/// `{ok: true}` or `{ok: false, side, reason}`; width is judged first.
Map<String, Object?> canvasSize(Object? width, Object? height) {
  for (final (side, v) in [('width', width), ('height', height)]) {
    String? reason;
    if (v is! num || !v.isFinite) {
      reason = 'invalid';
    } else if (v != v.truncateToDouble()) {
      reason = 'notInteger';
    } else if (v < canvasMinSide) {
      reason = 'tooSmall';
    } else if (v > canvasMaxSide) {
      reason = 'tooLarge';
    }
    if (reason != null) return {'ok': false, 'side': side, 'reason': reason};
  }
  return {'ok': true};
}

/// A canvas background: `"transparent"` or a lowercase `#rrggbb` color.
bool validCanvasBackground(Object? b) =>
    b == 'transparent' ||
    (b is Map &&
        b['type'] == 'color' &&
        b['value'] is String &&
        _color.hasMatch(b['value'] as String));

CanvasMode canvasModeOf(Object? kind, List<Map<String, dynamic>> pages) {
  if (kind == null || kind == 'note') return CanvasMode.note;
  if (kind != 'canvas' || pages.length != 1) return CanvasMode.readOnly;
  final p = pages.first;
  return canvasSize(p['width'], p['height'])['ok'] == true &&
          validCanvasBackground(p['background'])
      ? CanvasMode.canvas
      : CanvasMode.readOnly;
}

CanvasMode canvasMode(Note n) => canvasModeOf(n.kind, n.pages);

/// The page as a canvas shows it: the ground is always white, whatever the
/// file says (spec/canvas.md). With [ground] false the ground is left out
/// (PNG export without background).
Map<String, dynamic> canvasGround(
  Map<String, dynamic> page, {
  bool ground = true,
}) => {
  ...page,
  'background': ground ? {'type': 'color', 'value': '#ffffff'} : 'transparent',
};
