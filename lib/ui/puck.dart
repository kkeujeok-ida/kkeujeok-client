import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../model/puck_menu.dart';
import '../model/puck_pos.dart';
import 'kk.dart';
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

enum PuckKind { immediate, open, value }

/// One radial menu item (spec/toolbar-draw.md "Items").
class PuckItem {
  const PuckItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.icon,
    this.enabled = true,
    this.current = false,
  });

  final String id, name;
  final PuckKind kind;
  final bool enabled, current;
  final Widget Function(Color ink) icon;
}

/// The value of a value item at menu time: [start] and the range, in the
/// units the user sees (size as is, opacity 0..100).
typedef PuckRange = ({double start, double lo, double hi, double step});

typedef _Placed = ({PuckItem item, int ring, double angle, Offset off});

/// The floating drawing puck (Story 38.2) with its radial menu (Story 38.4):
/// [icon] on the current [color] at [opacity] (over a checker when below 1),
/// [sizeText] under it. Hold it 600 ms in place, then drag to move it; the
/// position is kept per device ([puckPosProvider]). Press and drag (or tap)
/// opens the menu of [items]; release applies the item under the pointer.
/// Place it in a Stack that fills the viewport; it takes touches only inside
/// its circle, and everything while the menu is open.
class DrawingPuck extends ConsumerStatefulWidget {
  const DrawingPuck({
    super.key,
    this.buttonKey,
    required this.viewport,
    required this.icon,
    required this.color,
    required this.opacity,
    required this.label,
    this.sizeText,
    this.items = const [],
    this.onApply,
    this.rangeOf,
    this.onValue,
    this.valueText,
    this.busy,
  });

  final Size viewport;

  /// The tool glyph in the given ink color.
  final Widget Function(Color ink) icon;
  final Color color;
  final double opacity;
  final String? sizeText;
  final String label;

  /// The menu items in order; empty: no menu.
  final List<PuckItem> items;

  /// A release (or tap) on an immediate or open item.
  final void Function(String id)? onApply;

  /// Current value and range of a value item.
  final PuckRange Function(String id)? rangeOf;

  /// Live write of a value item (also the restore on cancel).
  final void Function(String id, double v)? onValue;

  /// The text of a value item at [v].
  final String Function(String id, double v)? valueText;

  /// True while a stroke is going on: the puck ignores the press.
  final bool Function()? busy;

  static const holdTime = Duration(milliseconds: 600);
  static const peekTime = Duration(milliseconds: 250);
  static const slop = 8.0;
  static const dwellSlop = 10.0;

  /// On the round button itself; the widget's own box is the whole viewport.
  final Key? buttonKey;

  @override
  ConsumerState<DrawingPuck> createState() => DrawingPuckState();
}

class DrawingPuckState extends ConsumerState<DrawingPuck>
    with WidgetsBindingObserver {
  Timer? _hold, _peek, _dwell;
  int? _pointer;
  Offset _down = Offset.zero, _grab = Offset.zero, _last = Offset.zero;
  Offset? _moving; // the centre while in move mode
  bool _menu = false, _tapMode = false;
  Offset _at = Offset.zero; // the menu centre
  List<_Placed> _placed = [];
  String? _hit, _edit, _stepper;
  double _v0 = 0, _v = 0, _y0 = 0;
  Offset _anchor = Offset.zero;
  PuckRange? _range;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hold?.cancel();
    _peek?.cancel();
    _dwell?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) cancel();
  }

  @override
  void didUpdateWidget(DrawingPuck oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Resize or rotation: cancel (the value goes back), the menu closes.
    // After the frame: onValue writes providers and the parent's state.
    if (oldWidget.viewport != widget.viewport && _menu) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) cancel();
      });
    }
  }

  /// Back (Android): closes the menu, restoring a value in an edit state.
  /// True when it did something.
  bool back() {
    if (!_menu) return false;
    cancel();
    return true;
  }

  /// Closes the menu; a value being edited goes back to where it started.
  void cancel() {
    if (!_menu) return;
    final id = _edit ?? _stepper;
    if (id != null) widget.onValue?.call(id, _v0);
    _close();
  }

  Offset _centre() => puckCenter(
    ref.read(puckPosProvider),
    widget.viewport,
    leftHanded: ref.read(leftHandedProvider),
  );

  void _say(String Function(AppLocalizations l) f) {
    if (!mounted) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        f(AppLocalizations.of(context)),
        Directionality.of(context),
      ),
    );
  }

  void _openMenu({required bool tap}) {
    if (_menu || widget.items.isEmpty) return;
    _at = _centre();
    final vp = widget.viewport;
    final arc = puckArc(
      width: vp.width,
      height: vp.height,
      cx: _at.dx,
      cy: _at.dy,
      count: widget.items.length,
      leftHanded: ref.read(leftHandedProvider),
    );
    if (arc.mode == 'noRoom') return;
    final placed = <_Placed>[];
    var n = 0;
    for (var r = 0; r < arc.rings.length; r++) {
      for (final a in arc.rings[r].angles) {
        final rad = a * math.pi / 180, rr = arc.rings[r].radius;
        placed.add((
          item: widget.items[n++],
          ring: r + 1,
          angle: a,
          off: Offset(rr * math.sin(rad), -rr * math.cos(rad)),
        ));
      }
    }
    setState(() {
      _menu = true;
      _tapMode = tap;
      _placed = placed;
      _hit = _edit = _stepper = null;
    });
    _say((l) => l.puckMenuOpened);
  }

  void _close() {
    _dwell?.cancel();
    final was = _menu;
    if (mounted) {
      setState(() {
        _menu = _tapMode = false;
        _hit = _edit = _stepper = null;
      });
    }
    if (was) _say((l) => l.puckMenuClosed);
  }

  void _onDown(PointerDownEvent e) {
    if (_pointer != null) return;
    if (_menu) {
      // Tap mode: the puck centre closes the menu.
      if (_tapMode) cancel();
      return;
    }
    if (widget.busy?.call() ?? false) return;
    _pointer = e.pointer;
    _down = _last = e.position;
    _grab = _centre() - e.position;
    _peek = Timer(DrawingPuck.peekTime, () => _openMenu(tap: false));
    _hold = Timer(DrawingPuck.holdTime, () {
      _peek?.cancel();
      if (_menu) _close();
      unawaited(HapticFeedback.lightImpact());
      setState(() => _moving = _centre());
    });
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    _last = e.position;
    if (_moving != null) {
      setState(() => _moving = puckClamp(e.position + _grab, widget.viewport));
      return;
    }
    if ((e.position - _down).distance > DrawingPuck.slop) {
      _hold?.cancel();
      if (!_menu) {
        _peek?.cancel();
        _openMenu(tap: false);
      }
    }
    if (_menu) _track(e.position);
  }

  String? _hitAt(Offset pos) {
    final off = pos - _at;
    return puckHit(
      [
        for (final p in _placed)
          if (p.item.enabled) (id: p.item.id, ring: p.ring, angle: p.angle),
      ],
      off.dx,
      off.dy,
    );
  }

  void _track(Offset pos) {
    if (_edit != null) {
      final r = _range!;
      final v = puckValue(
        size: _edit == 'size',
        start: _v0,
        dy: pos.dy - _y0,
        lo: r.lo,
        hi: r.hi,
        step: r.step,
      );
      if (v != _v) {
        _v = v;
        widget.onValue?.call(_edit!, v);
        setState(() {});
      }
      return;
    }
    final id = _hitAt(pos);
    if (id != _hit) {
      _dwell?.cancel();
      setState(() => _hit = id);
      _anchor = pos;
      _armDwell(id);
    } else if (id != null && (pos - _anchor).distance > DrawingPuck.dwellSlop) {
      _anchor = pos; // a shaky hand restarts the time
      _dwell?.cancel();
      _armDwell(id);
    }
  }

  void _armDwell(String? id) {
    final item = id == null
        ? null
        : _placed.where((p) => p.item.id == id).firstOrNull?.item;
    if (item == null || item.kind != PuckKind.value) return;
    final secs = ref.read(puckDwellProvider);
    _dwell = Timer(Duration(milliseconds: (secs * 1000).round()), () {
      final r = widget.rangeOf?.call(id!);
      if (r == null || !_menu || _hit != id) return;
      unawaited(HapticFeedback.selectionClick());
      _range = r;
      _v0 = _v = r.start;
      _y0 = _last.dy;
      setState(() => _edit = id);
      _say((l) => l.puckEditing(item.name, widget.valueText!(id!, _v)));
    });
  }

  void _onUp(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    final moved = _moving;
    final hit = _hit;
    final editing = _edit != null;
    _end();
    if (moved != null) {
      // Letting go without moving stores nothing.
      if (moved != _centre()) unawaited(_store(moved));
      return;
    }
    if (!_menu) {
      _openMenu(tap: true); // a quick tap leaves it open
    } else if (editing) {
      _close(); // confirmed: the value is already written
    } else {
      _close();
      if (hit != null) widget.onApply?.call(hit);
    }
  }

  void _onCancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _end();
    cancel();
  }

  Future<void> _store(Offset centre) => ref
      .read(puckPosProvider.notifier)
      .set(PuckPos.of(centre, widget.viewport));

  void _end() {
    _hold?.cancel();
    _peek?.cancel();
    _dwell?.cancel();
    _pointer = null;
    if (mounted) setState(() => _moving = null);
  }

  /// A tap on the barrier in tap mode.
  void _barrierDown(PointerDownEvent e) {
    if (_pointer != null) return; // a second pointer is ignored
    final id = _stepper != null ? null : _hitAt(e.position);
    if (id == null) return cancel();
    _activate(id);
  }

  void _activate(String id) {
    final p = _placed.where((p) => p.item.id == id).firstOrNull;
    if (p == null || !p.item.enabled) return;
    if (p.item.kind == PuckKind.value) {
      final r = widget.rangeOf?.call(id);
      if (r == null) return;
      _range = r;
      _v0 = _v = r.start;
      setState(() => _stepper = id);
    } else {
      _close();
      widget.onApply?.call(id);
    }
  }

  /// `+` / `-` of the stepper: size x or / 1.12 (at least one grid step),
  /// opacity 5.
  void _step(int dir) {
    final id = _stepper;
    final r = _range;
    if (id == null || r == null) return;
    double n;
    if (id == 'size') {
      n = (_v * (dir > 0 ? 1.12 : 1 / 1.12) / r.step).round() * r.step;
      if (dir > 0 && n <= _v) n = _v + r.step;
      if (dir < 0 && n >= _v) n = _v - r.step;
    } else {
      n = _v + dir * 5;
    }
    _v = (n.clamp(r.lo, r.hi) / r.step).round() * r.step;
    widget.onValue?.call(id, _v);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(puckPosProvider);
    ref.watch(leftHandedProvider);
    final c = _moving ?? (_menu ? _at : _centre());
    final ink = puckInk(widget.color, widget.opacity);
    final still = MediaQuery.disableAnimationsOf(context);
    final dur = still ? Duration.zero : const Duration(milliseconds: 100);
    final editing = _edit != null;
    final puck = Positioned(
      left: c.dx - puckRadius,
      top: c.dy - puckRadius,
      width: puckDiameter,
      height: puckDiameter,
      child: Semantics(
        key: widget.buttonKey,
        label: widget.label,
        button: true,
        excludeSemantics: true,
        onTap: () => _openMenu(tap: true),
        customSemanticsActions: {
          for (final (name, d) in [
            (AppLocalizations.of(context).puckMoveUp, const Offset(0, -32)),
            (AppLocalizations.of(context).puckMoveDown, const Offset(0, 32)),
            (AppLocalizations.of(context).puckMoveLeft, const Offset(-32, 0)),
            (AppLocalizations.of(context).puckMoveRight, const Offset(32, 0)),
          ])
            CustomSemanticsAction(label: name): () =>
                unawaited(_store(puckClamp(_centre() + d, widget.viewport))),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: _onCancel,
          child: AnimatedScale(
            scale: _moving != null ? 1.1 : (_menu ? 64 / 56 : 1),
            duration: dur,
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
                    if (editing)
                      Text(
                        widget.valueText?.call(_edit!, _v) ?? '',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(fontSize: 20, color: ink),
                      )
                    else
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
    return Positioned.fill(
      child: Stack(
        children: [
          if (_menu) ...[
            // Takes every touch while open: nothing is drawn under it.
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _barrierDown,
                child: const SizedBox.expand(),
              ),
            ),
            _items(still),
            if (_hit != null && !editing)
              Positioned(
                left: c.dx - 100,
                width: 200,
                top: c.dy - 32 - 8 - 22,
                child: IgnorePointer(
                  child: Text(
                    _placed.firstWhere((p) => p.item.id == _hit).item.name,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 14,
                      color: Kk.colorInkPrimary,
                      shadows: [
                        Shadow(blurRadius: 4, color: Kk.colorSurfaceBase),
                      ],
                    ),
                  ),
                ),
              ),
          ],
          puck,
          if (_stepper != null) _stepperCard(c),
        ],
      ),
    );
  }

  Widget _items(bool still) => Positioned.fill(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: still ? Duration.zero : const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      builder: (context, t, _) => IgnorePointer(
        child: Stack(children: [for (final p in _placed) _item(p, t, still)]),
      ),
    ),
  );

  Widget _item(_Placed p, double t, bool still) {
    final l10n = AppLocalizations.of(context);
    final it = p.item;
    final hot = _hit == it.id;
    final at = _at + p.off * t;
    final fill = hot
        ? Kk.componentsToolSelectedIndicator
        : Kk.colorSurfaceRaised;
    final ink = hot ? puckInk(fill, 1) : Kk.colorInkPrimary;
    final value = it.kind == PuckKind.value && widget.rangeOf != null
        ? widget.valueText?.call(it.id, widget.rangeOf!(it.id).start)
        : null;
    final label = !it.enabled
        ? l10n.puckItemUnavailable(it.name)
        : value != null
        ? l10n.puckItemValue(it.name, value)
        : it.current
        ? l10n.puckItemSelected(it.name)
        : it.name;
    return Positioned(
      left: at.dx - 24,
      top: at.dy - 24,
      width: 48,
      height: 48,
      child: Opacity(
        opacity: t * (it.enabled ? 1 : 0.4),
        child: Semantics(
          label: label,
          button: true,
          selected: it.current,
          enabled: it.enabled,
          excludeSemantics: true,
          onTap: it.enabled ? () => _activate(it.id) : null,
          child: AnimatedScale(
            scale: _edit == it.id ? 1.25 : 1,
            duration: still ? Duration.zero : const Duration(milliseconds: 100),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                border: Border.all(
                  color: hot ? ink : Kk.colorBorderControl,
                  width: hot ? 2 : 1,
                ),
                boxShadow: const [
                  BoxShadow(blurRadius: 2, color: Colors.black26),
                ],
              ),
              child: Center(child: it.icon(ink)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepperCard(Offset c) {
    final l10n = AppLocalizations.of(context);
    final vp = widget.viewport;
    const w = 232.0;
    final left = (c.dx > vp.width / 2 ? c.dx - 40 - w : c.dx + 40)
        .clamp(0.0, math.max(0.0, vp.width - w))
        .toDouble();
    final top = (c.dy - 28)
        .clamp(0.0, math.max(0.0, vp.height - 56))
        .toDouble();
    final id = _stepper!;
    Widget btn(IconData i, int d) => SizedBox.square(
      dimension: 48,
      child: IconButton(icon: Icon(i), onPressed: () => _step(d)),
    );
    return Positioned(
      left: left,
      top: top,
      width: w,
      child: Material(
        elevation: 4,
        color: Kk.colorSurfaceRaised,
        borderRadius: BorderRadius.circular(12),
        child: Semantics(
          value: widget.valueText?.call(id, _v),
          onIncrease: () => _step(1),
          onDecrease: () => _step(-1),
          child: Row(
            children: [
              btn(Icons.remove, -1),
              Expanded(
                child: Text(
                  widget.valueText?.call(id, _v) ?? '',
                  textAlign: TextAlign.center,
                ),
              ),
              btn(Icons.add, 1),
              TextButton(onPressed: _close, child: Text(l10n.puckDone)),
            ],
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
