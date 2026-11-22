import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/puck_pos.dart';
import 'providers.dart';

/// Size text of a tool (spec/toolbar-draw.md "Look"): one decimal below 10,
/// else one decimal with a trailing `.0` dropped.
String puckSizeText(double v) {
  final t = v.toStringAsFixed(1);
  return v < 10 || !t.endsWith('.0') ? t : t.substring(0, t.length - 2);
}

/// Black or white, whichever reads on [c] at [opacity] over the checker.
Color puckInk(Color c, double opacity) {
  final blended = Color.alphaBlend(c.withValues(alpha: opacity), Colors.white);
  return blended.computeLuminance() > 0.5 ? Colors.black : Colors.white;
}

/// The floating drawing puck (Story 38.2): [icon] on the current [color] at
/// [opacity] (over a checker when below 1), [sizeText] under it. Hold it
/// 600 ms in place, then drag to move it; the position is kept per device
/// ([puckPosProvider]). A tap, or a drag that starts before the hold time,
/// calls [onOpenMenu] (the radial menu of Story 38.4). Place it in a Stack
/// that fills the viewport; it takes touches only inside its circle.
class DrawingPuck extends ConsumerStatefulWidget {
  const DrawingPuck({
    super.key,
    required this.viewport,
    required this.icon,
    required this.color,
    required this.opacity,
    required this.label,
    this.sizeText,
    this.onOpenMenu,
  });

  final Size viewport;

  /// The tool glyph in the given ink color.
  final Widget Function(Color ink) icon;
  final Color color;
  final double opacity;
  final String? sizeText;
  final String label;

  /// Null until the radial menu exists.
  final VoidCallback? onOpenMenu;

  static const holdTime = Duration(milliseconds: 600);
  static const slop = 8.0;

  @override
  ConsumerState<DrawingPuck> createState() => _DrawingPuckState();
}

class _DrawingPuckState extends ConsumerState<DrawingPuck> {
  Timer? _hold;
  int? _pointer;
  Offset _down = Offset.zero, _grab = Offset.zero;
  Offset? _moving; // the centre while in move mode
  bool _opened = false;

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  Offset _centre() => puckCenter(
    ref.read(puckPosProvider),
    widget.viewport,
    leftHanded: ref.read(leftHandedProvider),
  );

  void _onDown(PointerDownEvent e) {
    if (_pointer != null) return;
    _pointer = e.pointer;
    _down = e.position;
    _grab = _centre() - e.position;
    _opened = false;
    _hold = Timer(DrawingPuck.holdTime, () {
      unawaited(HapticFeedback.lightImpact());
      setState(() => _moving = _centre());
    });
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    if (_moving != null) {
      setState(() => _moving = puckClamp(e.position + _grab, widget.viewport));
    } else if (!_opened && (e.position - _down).distance > DrawingPuck.slop) {
      _hold?.cancel();
      _opened = true;
      widget.onOpenMenu?.call();
    }
  }

  void _onUp(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    final moved = _moving;
    if (moved == null && !_opened) widget.onOpenMenu?.call();
    _end();
    // Letting go without moving stores nothing.
    if (moved != null && moved != _centre()) {
      unawaited(_store(moved));
    }
  }

  Future<void> _store(Offset centre) => ref
      .read(puckPosProvider.notifier)
      .set(PuckPos.of(centre, widget.viewport));

  void _end() {
    _hold?.cancel();
    _pointer = null;
    if (mounted) setState(() => _moving = null);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(puckPosProvider);
    ref.watch(leftHandedProvider);
    final c = _moving ?? _centre();
    final ink = puckInk(widget.color, widget.opacity);
    return Positioned(
      left: c.dx - puckRadius,
      top: c.dy - puckRadius,
      width: puckDiameter,
      height: puckDiameter,
      child: Semantics(
        label: widget.label,
        button: true,
        excludeSemantics: true,
        onTap: widget.onOpenMenu,
        customSemanticsActions: {
          for (final (name, d) in const [
            ('Move up', Offset(0, -32)),
            ('Move down', Offset(0, 32)),
            ('Move left', Offset(-32, 0)),
            ('Move right', Offset(32, 0)),
          ])
            CustomSemanticsAction(label: name): () =>
                unawaited(_store(puckClamp(_centre() + d, widget.viewport))),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: (e) {
            if (e.pointer == _pointer) _end();
          },
          child: AnimatedScale(
            scale: _moving != null ? 1.1 : 1,
            duration: const Duration(milliseconds: 100),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ink, width: 2),
                boxShadow: const [
                  BoxShadow(blurRadius: 2, color: Colors.black26),
                ],
              ),
              child: ClipOval(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (widget.opacity < 1)
                      const Positioned.fill(
                        child: CustomPaint(painter: _Checker()),
                      ),
                    Positioned.fill(
                      child: ColoredBox(
                        color: widget.color.withValues(alpha: widget.opacity),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        widget.icon(ink),
                        SizedBox(
                          height: 13,
                          child: Text(
                            widget.sizeText ?? '',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.2,
                              color: ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 8 squares across, `#cfcfcf` / `#ffffff`.
class _Checker extends CustomPainter {
  const _Checker();

  @override
  void paint(Canvas canvas, Size s) {
    final q = s.width / 8;
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFFFFFFF));
    final grey = Paint()..color = const Color(0xFFCFCFCF);
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        if ((x + y).isOdd) {
          canvas.drawRect(Rect.fromLTWH(x * q, y * q, q, q), grey);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Checker old) => false;
}
