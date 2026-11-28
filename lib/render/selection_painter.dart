import 'package:flutter/widgets.dart';

import '../ui/kk.dart';
import 'page_painter.dart' show PageViewport;

const selectionHandleRadius = 6.0;
const selectionRotateGap = 28.0; // screen px above the box top

/// The lasso line being drawn and the selection box, in screen space over the
/// pages, so both go on past the page edge. [box] and [lasso] are in
/// document coordinates.
class SelectionPainter extends CustomPainter {
  SelectionPainter({
    required this.viewport,
    required this.box,
    this.angle,
    required this.lasso,
    required this.preview,
    required Listenable repaint,
    this.widthHandles,
    this.boxless,
    this.fixed,
  }) : super(repaint: repaint);

  final PageViewport viewport;
  final Rect? box;

  /// The angle in radians the selection box is turned by about its center.
  final double Function()? angle;
  final List<Offset> Function() lasso;

  /// The box a drag would leave (document coordinates, turned by the angle in
  /// radians about its center); null when nothing is being dragged. While it
  /// is set it is drawn instead of the box and its handles.
  final (Rect, double)? Function() preview;

  /// The two side handles of a single selected text box (document
  /// coordinates), if any.
  final List<Offset> Function()? widthHandles;

  /// True for a line or triangle: no box, only the [widthHandles] (also while
  /// a drag previews).
  final bool Function()? boxless;

  /// True for a lone sticky: the box without resize and rotate handles.
  final bool Function()? fixed;

  Offset _s(Offset d) => viewport.offset + d * viewport.scale;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = lasso();
    if (pts.length > 1) {
      canvas.drawPath(
        Path()..addPolygon([for (final p in pts) _s(p)], false),
        Paint()
          ..color = Kk.componentsSelectionOutline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    final b = box;
    if (b == null) return;
    final r = Rect.fromPoints(_s(b.topLeft), _s(b.bottomRight));
    final line = Paint()
      ..color = Kk.componentsSelectionOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final pv = preview();
    final fill = Paint()..color = Kk.componentsSelectionHandleFill;
    void handle(Offset c) {
      canvas
        ..drawCircle(c, selectionHandleRadius, fill)
        ..drawCircle(
          c,
          selectionHandleRadius,
          Paint()
            ..color = Kk.componentsSelectionHandleBorder
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
    }

    final bare = boxless?.call() ?? false;
    void vertices() {
      for (final h in widthHandles?.call() ?? const <Offset>[]) {
        handle(_s(h));
      }
    }

    if (pv != null) {
      final (pb, angle) = pv;
      final pr = Rect.fromPoints(_s(pb.topLeft), _s(pb.bottomRight));
      canvas
        ..save()
        ..translate(pr.center.dx, pr.center.dy)
        ..rotate(angle)
        ..translate(-pr.center.dx, -pr.center.dy)
        ..drawRect(pr, line)
        ..restore();
      if (bare) vertices();
      return;
    }
    if (bare) {
      vertices();
      return;
    }
    final turn = angle?.call() ?? 0;
    canvas.save();
    if (turn != 0) {
      canvas
        ..translate(r.center.dx, r.center.dy)
        ..rotate(turn)
        ..translate(-r.center.dx, -r.center.dy);
    }
    final outline = Path()..addRect(r);
    for (final m in outline.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, d + 4), line);
      }
    }
    if (fixed?.call() ?? false) {
      canvas.restore();
      return;
    }
    final top = Offset(r.center.dx, r.top - selectionRotateGap);
    canvas.drawLine(Offset(r.center.dx, r.top), top, line);
    for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight, top]) {
      handle(c);
    }
    canvas.restore();
    // The side handles of a text box are already placed in the document.
    for (final h in widthHandles?.call() ?? const <Offset>[]) {
      handle(_s(h));
    }
  }

  @override
  bool shouldRepaint(SelectionPainter old) => true;
}
