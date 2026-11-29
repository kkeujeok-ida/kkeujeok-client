// The laser pointer (spec/laser.md): a screen overlay only. Nothing here
// touches the note, the history or sync.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import 'kk.dart';
import 'pen_toolbar.dart'
    show PenBubble, PenBubbleAnchor, penColorName, PenSwatches;
import 'providers.dart';

enum LaserMode { tracker, pointer }

/// The glow colors; the core is always white.
enum LaserColor {
  red(Color(0xFFFF3B30)),
  green(Color(0xFF34C759)),
  blue(Color(0xFF0A84FF)),
  yellow(Color(0xFFFFD60A));

  const LaserColor(this.value);
  final Color value;
}

class LaserSettings {
  const LaserSettings({
    this.mode = LaserMode.tracker,
    this.color = LaserColor.red,
  });

  /// Unknown stored names fall back to tracker and red.
  factory LaserSettings.parse(Object? mode, Object? color) => LaserSettings(
    mode: LaserMode.values.asNameMap()[mode] ?? LaserMode.tracker,
    color: LaserColor.values.asNameMap()[color] ?? LaserColor.red,
  );

  final LaserMode mode;
  final LaserColor color;

  LaserSettings copyWith({LaserMode? mode, LaserColor? color}) =>
      LaserSettings(mode: mode ?? this.mode, color: color ?? this.color);
}

/// One press: points in the coordinates of the page it started on (document
/// coordinates when [pageId] is null: a press outside every page).
class LaserStroke {
  LaserStroke(this.pageId, this.points);
  final String? pageId;
  final List<Offset> points;
}

/// What the laser shows. Tracker strokes stay until the last release, then
/// fade out together; pointer mode keeps only the current spot while pressed.
class LaserTrail extends ChangeNotifier {
  LaserTrail(TickerProvider vsync) {
    _fade =
        AnimationController(
            vsync: vsync,
            duration: fadeTime,
            // The fade carries meaning: it is not cut short by "no animations".
            animationBehavior: AnimationBehavior.preserve,
          )
          ..addListener(notifyListeners)
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed) clear();
          });
  }

  /// From the release to gone: the first half holds, the second fades.
  static const fadeTime = Duration(seconds: 1);

  late final AnimationController _fade;
  final strokes = <LaserStroke>[];
  int? _pointer;
  bool _tracker = true;
  Offset _origin = Offset.zero;

  int? get pointer => _pointer;
  double get opacity => _fade.value < 0.5 ? 1 : 2 * (1 - _fade.value);

  /// [at] and later points are document coordinates; [origin] is the top-left
  /// of the page [pageId].
  void down(
    int pointer,
    String? pageId,
    Offset origin,
    Offset at,
    LaserMode mode,
  ) {
    cancel();
    _fade.stop();
    _fade.value = 0;
    _tracker = mode == LaserMode.tracker;
    if (!_tracker) strokes.clear();
    _pointer = pointer;
    _origin = origin;
    strokes.add(LaserStroke(pageId, [at - origin]));
    notifyListeners();
  }

  void move(Offset at) {
    if (_pointer == null) return;
    final points = strokes.last.points;
    if (!_tracker) points.clear();
    points.add(at - _origin);
    notifyListeners();
  }

  void up() {
    if (_pointer == null) return;
    _pointer = null;
    if (!_tracker) return clear();
    unawaited(_fade.forward(from: 0));
  }

  /// Drops the press in progress; earlier strokes fade as after a release.
  void cancel() {
    if (_pointer == null) return;
    _pointer = null;
    strokes.removeLast();
    if (strokes.isNotEmpty) unawaited(_fade.forward(from: 0));
    notifyListeners();
  }

  void clear() {
    _pointer = null;
    _fade.stop();
    _fade.value = 0;
    strokes.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }
}

/// Draws the trail: a colored glow with a white core, the same width at every
/// zoom.
class LaserPainter extends CustomPainter {
  LaserPainter(this.trail, this.color, this.toScreen) : super(repaint: trail);
  final LaserTrail trail;
  final Color Function() color;

  /// Null when the stroke's page is gone.
  final Offset? Function(String? pageId, Offset local) toScreen;

  @override
  void paint(Canvas canvas, Size size) {
    if (trail.strokes.isEmpty) return;
    final alpha = trail.opacity;
    final paths = <Path>[];
    final dots = <Offset>[];
    for (final s in trail.strokes) {
      final pts = [for (final p in s.points) ?toScreen(s.pageId, p)];
      if (pts.length == 1) dots.add(pts.first);
      if (pts.length > 1) paths.add(Path()..addPolygon(pts, false));
    }
    void draw(Color c, double width, double dot, MaskFilter? blur) {
      final line = Paint()
        ..color = c.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = blur;
      final fill = Paint()
        ..color = c.withValues(alpha: alpha)
        ..maskFilter = blur;
      for (final p in paths) {
        canvas.drawPath(p, line);
      }
      for (final d in dots) {
        canvas.drawCircle(d, dot, fill);
      }
    }

    draw(color(), 10, 9, const MaskFilter.blur(BlurStyle.normal, 4));
    draw(Colors.white, 3, 3.5, null);
  }

  @override
  bool shouldRepaint(LaserPainter old) => true;
}

/// Laser settings popover (the eraser's speech bubble): mode and glow color,
/// stored at once.
class LaserDialog extends ConsumerWidget {
  const LaserDialog({super.key, this.anchor});

  final PenBubbleAnchor Function()? anchor;

  static const _cell = 48.0;

  static String _hex(LaserColor c) =>
      '#${(c.value.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(laserSettingsProvider);
    final notifier = ref.read(laserSettingsProvider.notifier);

    Widget choice(
      String label,
      bool active,
      VoidCallback onTap,
      Widget child,
    ) => Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: active,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: _cell, minHeight: _cell),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: active ? Kk.colorAccentSoft : null,
              borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
              border: Border.all(color: Kk.colorBorderControl),
            ),
            child: Center(widthFactor: 1, heightFactor: 1, child: child),
          ),
        ),
      ),
    );

    Widget group(List<Widget> children) => Semantics(
      container: true,
      role: SemanticsRole.radioGroup,
      child: Row(spacing: KkjTokens.spacing2, children: children),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: PenBubble(
        anchor: anchor,
        leftHanded: ref.watch(leftHandedProvider),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Padding(
            padding: const EdgeInsets.all(KkjLight.componentsPopoverPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: KkjTokens.spacing3,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.laserOptionsTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                group([
                  for (final m in LaserMode.values)
                    Expanded(
                      child: choice(
                        m == LaserMode.tracker
                            ? l10n.laserModeTracker
                            : l10n.laserModePointer,
                        s.mode == m,
                        () => notifier.setMode(m),
                        Text(
                          m == LaserMode.tracker
                              ? l10n.laserModeTracker
                              : l10n.laserModePointer,
                        ),
                      ),
                    ),
                ]),
                PenSwatches(
                  colors: [
                    for (final c in LaserColor.values)
                      (penColorName(l10n, c.name), _hex(c), s.color == c),
                  ],
                  onPick: (hex) => notifier.setColor(
                    LaserColor.values.firstWhere((c) => _hex(c) == hex),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
