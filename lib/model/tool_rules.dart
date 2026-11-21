// spec/fill.md: `tools.fillEyedropper`, the tool step of the paint bucket and
// the eyedropper.

/// One step of the tool state: `{tool, pickFrom, colorTarget, drawAs}`.
/// [event] is `{type: select, tool}`, `{type: pickEnd, color}` or
/// `{type: down, kind, button}`.
Map<String, Object?> toolStep(
  Map<String, Object?> state,
  Map<String, Object?> event,
) {
  var tool = state['tool'] as String;
  var pickFrom = state['pickFrom'] as String?;
  String? colorTarget, drawAs;
  switch (event['type']) {
    case 'select':
      final next = event['tool'] as String;
      pickFrom = next == 'pick' ? (tool == 'pick' ? pickFrom : tool) : null;
      tool = next;
    case 'pickEnd':
      final back = pickFrom ?? 'pen';
      if (event['color'] != null) colorTarget = back == 'fill' ? 'fill' : 'pen';
      tool = back;
      pickFrom = null;
    case 'down':
      final kind = event['kind'];
      final erasing =
          kind == 'invertedStylus' ||
          (kind == 'stylus' && event['button'] == true);
      if (tool == 'fill') {
        drawAs = erasing ? 'eraser' : 'fill';
      } else if (tool == 'eraser') {
        drawAs = 'eraser';
      }
  }
  return {
    'tool': tool,
    'pickFrom': pickFrom,
    'colorTarget': colorTarget,
    'drawAs': drawAs,
  };
}
