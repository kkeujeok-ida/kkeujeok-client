import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import 'kk.dart';

/// The widgets a tutorial can point at. A screen puts the key on its widget.
abstract final class TutorialKeys {
  static final fab = GlobalKey(debugLabel: 'tutorial-fab');
  static final search = GlobalKey(debugLabel: 'tutorial-search');
  static final folderCard = GlobalKey(debugLabel: 'tutorial-folder-card');
  static final folderRow = GlobalKey(debugLabel: 'tutorial-folder-row');
  static final marketRow = GlobalKey(debugLabel: 'tutorial-market-row');
  static final marketRail = GlobalKey(debugLabel: 'tutorial-market-rail');
}

/// One step: the first of [targets] that is on screen is pointed at; a step
/// with none of them is left out.
typedef TutorialStep = ({List<GlobalKey> targets, String text});

/// Shows [steps] over the whole app. [onSeen] runs on Skip, Done and back.
/// Does nothing when no target is on screen.
void showTutorial(
  BuildContext context,
  List<TutorialStep> steps,
  VoidCallback onSeen,
) {
  if (!steps.any((s) => s.targets.any((k) => _targetRect(k) != null))) return;
  Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      // No motion, so "remove animations" needs no special case.
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => _Tutorial(steps: steps, onSeen: onSeen),
    ),
  );
}

/// Global rect of the widget with [key], or null when it is not on screen.
Rect? _targetRect(GlobalKey key) {
  final context = key.currentContext;
  final rect = _globalRect(context?.findRenderObject());
  if (context == null || rect == null) return null;
  final view = View.of(context);
  final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
  if (!rect.overlaps(screen)) return null;
  // A lazy list keeps rows built just outside its viewport.
  final list = context.findAncestorStateOfType<ScrollableState>();
  final port = _globalRect(list?.context.findRenderObject());
  return port == null || rect.overlaps(port) ? rect : null;
}

Rect? _globalRect(RenderObject? box) =>
    box is RenderBox && box.attached && box.hasSize
    ? box.localToGlobal(Offset.zero) & box.size
    : null;

class _Tutorial extends StatefulWidget {
  const _Tutorial({required this.steps, required this.onSeen});

  final List<TutorialStep> steps;
  final VoidCallback onSeen;

  @override
  State<_Tutorial> createState() => _TutorialState();
}

class _TutorialState extends State<_Tutorial> {
  List<Rect?>? _rects;
  int _step = 0;
  ModalRoute<void>? _route;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  // Runs after every frame the app draws (it schedules none itself), so the
  // highlight follows rotation and content that moves.
  void _measure(Duration _) {
    if (!mounted) return;
    final next = [
      for (final s in widget.steps)
        s.targets.map(_targetRect).nonNulls.firstOrNull,
    ];
    if (next.every((r) => r == null)) {
      // The screen is gone (signed out): close without marking it seen.
      _route?.navigator?.removeRoute(_route!);
      return;
    }
    if (!listEquals(next, _rects)) setState(() => _rects = next);
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  void _finish() {
    widget.onSeen();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _finish(); // system back = Skip
    },
    child: _rects == null ? const SizedBox.expand() : _overlay(context),
  );

  Widget _overlay(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final rects = _rects!;
    final present = [
      for (var i = 0; i < rects.length; i++)
        if (rects[i] != null) i,
    ];
    final current = present.firstWhere(
      (i) => i >= _step,
      orElse: () => present.last,
    );
    final last = current == present.last;
    // A full-width row would otherwise lose its round end off screen.
    final hole = _holeAround(rects[current]!)
        .intersect((Offset.zero & size).deflate(KkjTokens.spacing1 / 2));
    const margin = KkjTokens.spacing4;
    const gap = KkjTokens.spacing7 * 2; // room for the arrow's swing
    final roomBelow = size.height - pad.bottom - margin - gap - hole.bottom;
    final roomAbove = hole.top - gap - margin - pad.top;
    final below = roomBelow >= roomAbove;
    // A tall target can leave no room on either side: the card then keeps a
    // usable height and covers part of the target.
    final height = math.min(
      math.max(
        below ? roomBelow : roomAbove,
        KkjTokens.spacingHitMinAndroid * 3,
      ),
      size.height - pad.vertical - margin * 2,
    );
    final width = math.min(
      KkjTokens.spacingCoverColumnMin * 2,
      size.width - pad.horizontal - margin * 2,
    );
    // Off-centre from the target, toward the middle of the screen.
    final side = hole.center.dx < size.width / 2 ? 1 : -1;
    final left = (hole.center.dx + side * width * 0.45 - width / 2).clamp(
      pad.left + margin,
      size.width - pad.right - margin - width,
    );
    final edge = below ? hole.bottom : hole.top;
    final dir = below ? 1.0 : -1.0;
    final button = TextButton.styleFrom(
      minimumSize: const Size.square(KkjTokens.spacingHitMinAndroid),
    );
    final text = widget.steps[current].text;
    final count = '${present.indexOf(current) + 1}/${present.length}';

    // The corner the label takes; it moves down when the target is in it.
    final labelUp = !hole.overlaps(
      Rect.fromLTWH(pad.left + margin, pad.top + margin, 120, 32),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: ClipPath(
            clipper: _Around(hole),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: KkjTokens.spacing1,
                sigmaY: KkjTokens.spacing1,
              ),
              child: ColoredBox(color: Kk.colorScrim),
            ),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(
            key: const Key('tutorialHighlight'),
            painter: _Pointer(
              hole: hole,
              from: Offset(left + width / 2, edge + dir * gap),
              to: Offset(hole.center.dx, edge + dir * KkjTokens.spacing1),
              color: Kk.colorAccent,
              shape: present.indexOf(current),
            ),
          ),
        ),
        Positioned(
          left: pad.left + margin,
          top: labelUp ? pad.top + margin : null,
          bottom: labelUp ? null : pad.bottom + margin,
          child: IgnorePointer(
            child: Semantics(
              header: true,
              child: Text(
                l10n.tutorialLabel,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: KkjLight.colorSurfaceRaised,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: left,
          width: width,
          top: below
              ? math.min(edge + gap, size.height - pad.bottom - margin - height)
              : null,
          bottom: below
              ? null
              : math.min(
                  size.height - edge + gap,
                  size.height - pad.top - margin - height,
                ),
          child: ConstrainedBox(
            // Large text scrolls inside the card instead of leaving the screen.
            constraints: BoxConstraints(maxHeight: height),
            child: Material(
              color: Kk.componentsPopoverBackground.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(
                  KkjLight.componentsPopoverPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      liveRegion: true,
                      label: '$count, $text',
                      excludeSemantics: true,
                      child: Text(
                        text,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(height: KkjTokens.spacing2),
                    OverflowBar(
                      alignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          style: button,
                          onPressed: _finish,
                          child: Text(l10n.tutorialSkip),
                        ),
                        FilledButton(
                          // The same in both themes: dark text on the yellow.
                          // Drawn small; the touch target stays 48dp.
                          style: FilledButton.styleFrom(
                            backgroundColor: KkjLight.colorAccent,
                            foregroundColor: KkjLight.colorOnAccent,
                            shape: const StadiumBorder(),
                            minimumSize: const Size(0, KkjTokens.spacing6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: KkjTokens.spacing3,
                            ),
                            tapTargetSize: MaterialTapTargetSize.padded,
                            visualDensity: VisualDensity.standard,
                          ),
                          onPressed: last
                              ? _finish
                              : () => setState(() => _step = current + 1),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                last ? l10n.tutorialDone : l10n.tutorialNext,
                              ),
                              const SizedBox(width: KkjTokens.spacing2),
                              // Read out with the step text above.
                              ExcludeSemantics(child: Text(count)),
                            ],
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
      ],
    );
  }
}

/// Targets no thicker than this are buttons or bars; above it, cards and lists.
const _thin = KkjTokens.spacingHitMinAndroid * 2;

/// The lit area around [target]: a circle for a button, a stadium that holds
/// all of a bar, a plain margin around anything bigger.
Rect _holeAround(Rect target) {
  final r = target.inflate(KkjTokens.spacing1);
  if (target.shortestSide > _thin) return r;
  if (r.longestSide <= r.shortestSide * 1.5) {
    return Rect.fromCircle(center: r.center, radius: r.longestSide / 2);
  }
  // Longer ends so the round caps do not cut the target's corners.
  final cap = r.shortestSide / 2;
  final half = target.shortestSide / 2;
  final extra = cap - math.sqrt(cap * cap - half * half);
  return r.width > r.height
      ? Rect.fromLTRB(r.left - extra, r.top, r.right + extra, r.bottom)
      : Rect.fromLTRB(r.left, r.top - extra, r.right, r.bottom + extra);
}

RRect _round(Rect r) => RRect.fromRectAndRadius(
  r,
  Radius.circular(
    r.shortestSide > _thin + KkjTokens.spacing2
        ? KkjTokens.spacing5
        : r.shortestSide / 2,
  ),
);

/// Everything but the highlighted target.
class _Around extends CustomClipper<Path> {
  _Around(this.hole);

  final Rect hole;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(Offset.zero & size)
    ..addRRect(_round(hole));

  @override
  bool shouldReclip(_Around old) => old.hole != hole;
}

/// The accent outline of the target and the arrow from the card to it.
class _Pointer extends CustomPainter {
  _Pointer({
    required this.hole,
    required this.from,
    required this.to,
    required this.color,
    required this.shape,
  });

  final Rect hole;
  final Offset from, to;
  final Color color;

  /// Which curve: neighbouring steps never share one.
  final int shape;

  /// The first handle of each curve, as shares of the way from [from] to
  /// [to], and how far the last handle stands off the tip.
  static const _shapes = [
    (x: 0.0, y: 0.9, tip: 0.9), // an S
    (x: -0.35, y: 0.7, tip: 0.6), // starts away from the target
    (x: 0.1, y: 0.5, tip: 1.1), // drops in late
  ];

  /// One cubic. The last handle is straight above or below the tip, so the
  /// arrow meets the target square to its edge.
  Path _curve(Size size) {
    final run = to - from;
    final v = _shapes[shape % _shapes.length];
    return Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(
        // Never off the screen.
        (from.dx + run.dx * v.x).clamp(
          KkjTokens.spacing2,
          size.width - KkjTokens.spacing2,
        ),
        from.dy + run.dy * v.y,
        to.dx,
        to.dy - run.dy * v.tip,
        to.dx,
        to.dy,
      );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = KkjTokens.spacing1 / 2
      ..strokeCap = StrokeCap.round;
    final back = from.dy > to.dy ? KkjTokens.spacing2 : -KkjTokens.spacing2;
    canvas
      ..drawRRect(_round(hole), paint)
      ..drawPath(_curve(size), paint)
      ..drawLine(to, to + Offset(-KkjTokens.spacing2, back), paint)
      ..drawLine(to, to + Offset(KkjTokens.spacing2, back), paint);
  }

  @override
  bool shouldRepaint(_Pointer old) =>
      old.hole != hole ||
      old.from != from ||
      old.color != color ||
      old.shape != shape;
}
