import 'dart:convert' show jsonEncode;
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kk.dart';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/brush.dart';
import '../model/brush_advanced.dart';
import '../model/eraser.dart';
import '../model/pen.dart';
import '../model/pen_palette.dart';
import '../model/shape.dart' show shapeKinds;
import '../render/page_painter.dart'
    show
        StampBatch,
        StrokePathCache,
        applyGrain,
        brushDraw,
        customGrain,
        fillStroke,
        parseColor,
        stampsOf,
        strokeBox;
import '../render/stroke_outline.dart';
import 'library_fab.dart' show kkjShadow;
import 'pen_advanced.dart';
import 'pen_color_picker.dart';
import 'providers.dart';

/// The floating rounded bar: handle (drag to move, tap for the position menu) | pen slots
/// (scroll, reorder) | [+] | undo/redo | tools. Tapping the selected slot
/// opens the pen edit popover.
/// Touch size of a toolbar button: tighter than the 48 dp default so the bar is short.
const _hit = 34.0;
const _icon = 20.0;

/// A button as small as its icon: no 48 dp tap-target padding around it.
final _compact = IconButton.styleFrom(
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: EdgeInsets.zero,
  minimumSize: const Size(_hit, _hit),
);

class PenToolbar extends StatefulWidget {
  const PenToolbar({
    super.key,
    required this.slots,
    this.selectedSlot = 0,
    this.maxSlotsWidth = double.infinity,
    this.maxSlotsExtent,
    this.vertical = false,
    this.fromRight = false,
    this.handleKey,
    this.onHandleTap,
    this.onHandleLongPressStart,
    this.onHandleLongPressMoveUpdate,
    this.onHandleLongPressEnd,
    this.onHandleLongPressCancel,
    this.canUndo = false,
    this.canRedo = false,
    this.onUndo,
    this.onRedo,
    this.onSlotTap,
    this.onAdd,
    this.onMove,
    this.slotFocus,
    this.eraserSelected = false,
    this.eraserMode = EraserMode.stroke,
    this.eraserKey,
    this.onEraser,
    this.lassoSelected = false,
    this.onLasso,
    this.textSelected = false,
    this.onText,
    this.shapeSelected = false,
    this.shapeKey,
    this.onShape,
    this.fillSelected = false,
    this.fillKey,
    this.onFill,
    this.eyedropperSelected = false,
    this.eyedropperKey,
    this.onEyedropper,
    this.onImage,
  });

  /// Width of everything but the slot list: padding, grip, [+], the divider,
  /// undo, redo, eraser, lasso, text and image. These never shrink or fold away.
  static const fixedWidth = 379.0;

  /// The same for the vertical bar (the [+] is 34 tall, not 48).
  static const fixedHeight = 365.0;

  /// Length of one slot along a horizontal bar (tighter than the 48 dp cell
  /// the vertical bar is wide).
  static const slotAlong = 42.0;

  /// Width of the vertical bar: one slot cell.
  static const verticalWidth = KkjLight.componentsPenSlotHitSize;

  final List<Pen> slots;
  final int selectedSlot;

  /// Most width the slot list may take; wider lists scroll inside it.
  final double maxSlotsWidth;

  /// Vertical bar: most height the slot list may take (else [maxSlotsWidth]).
  final double? maxSlotsExtent;

  /// Laid out top to bottom (docked left or right).
  final bool vertical;

  /// Vertical bar on the right half: nibs come in from the right edge.
  final bool fromRight;

  /// Anchors the position menu.
  final GlobalKey? handleKey;
  final VoidCallback? onHandleTap;
  final void Function(Offset global)? onHandleLongPressStart;
  final void Function(Offset global)? onHandleLongPressMoveUpdate;
  final void Function(Offset global)? onHandleLongPressEnd;
  final VoidCallback? onHandleLongPressCancel;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;

  /// A tap on slot `i`; the editor picks it, or opens its popover if picked.
  final void Function(int i)? onSlotTap;
  final VoidCallback? onAdd;

  /// Slot `from` was dropped at `to` (the index it ends up at).
  final void Function(int from, int to)? onMove;
  final FocusNode? slotFocus;
  final bool eraserSelected;
  final EraserMode eraserMode;
  final GlobalKey? eraserKey; // anchors the eraser bubble
  final VoidCallback? onEraser;
  final bool lassoSelected;
  final VoidCallback? onLasso;
  final bool textSelected;
  final VoidCallback? onText;

  /// [도형]: the shape tool. A tap picks it; on the picked one the editor opens
  /// [ShapeToolDialog]. [shapeKey] marks the button for the bubble's anchor.
  final bool shapeSelected;
  final GlobalKey? shapeKey;
  final VoidCallback? onShape;

  /// [페인트통]: a tap picks the tool; on the picked one the editor opens its popover.
  final bool fillSelected;
  final GlobalKey? fillKey;
  final VoidCallback? onFill;

  /// [스포이트]: a tap picks the tool; a press on the page reads one colour.
  final bool eyedropperSelected;
  final GlobalKey? eyedropperKey;
  final VoidCallback? onEyedropper;

  /// [이미지]: opens the gallery / camera choice. Null disables it.
  final VoidCallback? onImage;

  @override
  State<PenToolbar> createState() => _PenToolbarState();
}

class _PenToolbarState extends State<PenToolbar> {
  static const _slotW = KkjLight.componentsPenSlotHitSize;
  static const _arrowW = 28.0;
  static const _fade = 20.0;

  final _scroll = ScrollController();
  final _bar = GlobalKey();
  Offset? _pointer; // last pointer position while a slot is dragged

  bool get _v => widget.vertical;

  // Along the bar a slot is 48 dp wide, or 34 dp tall when vertical.
  double get _item => _v ? _hit : PenToolbar.slotAlong;
  double get _viewW => math.max(
    _v ? widget.maxSlotsExtent ?? widget.maxSlotsWidth : widget.maxSlotsWidth,
    _item,
  );
  double get _width => math.min(widget.slots.length * _item, _viewW);
  double get _maxExtent => math.max(0, widget.slots.length * _item - _width);

  @override
  void didUpdateWidget(PenToolbar old) {
    super.didUpdateWidget(old);
    if (old.selectedSlot != widget.selectedSlot ||
        old.vertical != widget.vertical ||
        old.slots.length != widget.slots.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _goTo(double to) {
    if (!_scroll.hasClients) return;
    to = to.clamp(0.0, _maxExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(
        to,
        duration: KkjLight.componentsPenSlotSelectedDuration,
        curve: Curves.easeOut,
      );
    }
  }

  /// Scrolls just far enough that the selected slot is fully in view.
  void _reveal() {
    if (!mounted || !_scroll.hasClients) return;
    final left = widget.selectedSlot * _item, off = _scroll.offset;
    if (left < off) {
      _goTo(left);
    } else if (left + _item > off + _width) {
      _goTo(left + _item - _width);
    }
  }

  bool _insideBar() {
    final box = _bar.currentContext?.findRenderObject() as RenderBox?;
    final at = _pointer;
    if (box == null || !box.attached || at == null) return true;
    return (box.localToGlobal(Offset.zero) & box.size).contains(at);
  }

  void _reorder(int from, int to) {
    // Dropped outside the toolbar: the slot goes back where it was.
    if (_insideBar()) widget.onMove?.call(from, to);
  }

  Widget _slot(BuildContext context, int i, AppLocalizations l10n) {
    final pen = widget.slots[i];
    final active =
        !widget.eraserSelected &&
        !widget.lassoSelected &&
        !widget.textSelected &&
        !widget.shapeSelected &&
        !widget.fillSelected;
    final selected = active && i == widget.selectedSlot;
    final color = _colorName(l10n, pen);
    final width = pen.width.toStringAsFixed(1);
    return ReorderableDelayedDragStartListener(
      key: ObjectKey(pen), // each slot is its own Pen object
      index: i,
      child: Semantics(
        label:
            switch (pen.tool) {
              'highlighter' => l10n.highlighterSlotLabel(color, width),
              'pen' => l10n.penSlotLabel(color, width),
              _ => l10n.kindSlotLabel(_kindName(l10n, pen.tool), color, width),
            } +
            (pen.lineMode ? ', ${l10n.lineDrawOn}' : ''),
        button: true,
        selected: selected,
        onTap: () => widget.onSlotTap?.call(i),
        customSemanticsActions: {
          if (i > 0)
            CustomSemanticsAction(label: l10n.moveSlotEarlier): () =>
                widget.onMove?.call(i, i - 1),
          if (i < widget.slots.length - 1)
            CustomSemanticsAction(label: l10n.moveSlotLater): () =>
                widget.onMove?.call(i, i + 1),
        },
        excludeSemantics: true,
        child: InkResponse(
          focusNode: i == widget.selectedSlot ? widget.slotFocus : null,
          onTap: () => widget.onSlotTap?.call(i),
          containedInkWell: true,
          highlightShape: BoxShape.rectangle,
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          highlightColor: Colors.transparent,
          borderRadius: BorderRadius.circular(
            KkjLight.componentsToolbarRounded,
          ),
          child: _PenSlot(
            pen: pen,
            selected: selected,
            vertical: _v,
            fromRight: widget.fromRight,
          ),
        ),
      ),
    );
  }

  Widget _slots(AppLocalizations l10n) {
    return AnimatedBuilder(
      animation: _scroll,
      builder: (context, _) {
        final off = _scroll.hasClients ? _scroll.offset : 0.0;
        final more = _maxExtent > 0;
        final back = more && off > 0.5;
        final fwd = more && off < _maxExtent - 0.5;
        final v = _v;
        return SizedBox(
          width: v ? _slotW : _width,
          height: v ? _width : _hit,
          child: Stack(
            children: [
              // The edge that has more behind it fades out.
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => LinearGradient(
                  begin: v ? Alignment.topCenter : Alignment.centerLeft,
                  end: v ? Alignment.bottomCenter : Alignment.centerRight,
                  colors: [
                    back ? Colors.transparent : Colors.black,
                    Colors.black,
                    Colors.black,
                    fwd ? Colors.transparent : Colors.black,
                  ],
                  stops: [0, _fade / _width, 1 - _fade / _width, 1],
                ).createShader(r),
                child: Listener(
                  onPointerDown: (e) => _pointer = e.position,
                  onPointerMove: (e) => _pointer = e.position,
                  child: ReorderableListView.builder(
                    scrollController: _scroll,
                    scrollDirection: v ? Axis.vertical : Axis.horizontal,
                    buildDefaultDragHandles: false,
                    padding: EdgeInsets.zero,
                    itemExtent: _item,
                    itemCount: widget.slots.length,
                    onReorderItem: _reorder,
                    itemBuilder: (c, i) => _slot(c, i, l10n),
                  ),
                ),
              ),
              if (back)
                Positioned(
                  left: 0,
                  top: 0,
                  child: _ScrollArrow(
                    vertical: v,
                    icon: v ? Icons.expand_less : Icons.chevron_left,
                    tooltip: l10n.scrollSlotsBack,
                    onTap: () => _goTo(off - _item),
                  ),
                ),
              if (fwd)
                Positioned(
                  right: v ? null : 0,
                  left: v ? 0 : null,
                  bottom: v ? 0 : null,
                  top: v ? null : 0,
                  child: _ScrollArrow(
                    vertical: v,
                    icon: v ? Icons.expand_more : Icons.chevron_right,
                    tooltip: l10n.scrollSlotsForward,
                    onTap: () => _goTo(off + _item),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final v = _v;
    return DecoratedBox(
      key: _bar,
      decoration: BoxDecoration(
        color: Kk.componentsToolbarBackground,
        borderRadius: BorderRadius.circular(KkjLight.componentsToolbarRounded),
        boxShadow: kkjShadow(Kk.componentsToolbarShadow),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: v ? KkjLight.componentsToolbarPaddingInline : 0,
          horizontal: v ? 0 : KkjLight.componentsToolbarPaddingInline,
        ),
        child: Flex(
          direction: v ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          children: [
            _Handle(widget: widget, vertical: v),
            _slots(l10n),
            IconButton(
              tooltip: l10n.addPenSlot,
              constraints: BoxConstraints(
                minWidth: v ? _hit : KkjLight.componentsPenSlotAddSize,
                minHeight: _hit,
              ),
              iconSize: _icon,
              style: _compact.copyWith(
                minimumSize: WidgetStatePropertyAll(
                  Size(v ? _hit : KkjLight.componentsPenSlotAddSize, _hit),
                ),
              ),
              color: Kk.componentsPenSlotAddIcon,
              icon: const Icon(Icons.add),
              onPressed: widget.onAdd,
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: v ? 0 : KkjLight.componentsToolbarGroupGap,
                vertical: v ? KkjLight.componentsToolbarGroupGap : 0,
              ),
              child: SizedBox(
                width: v ? 18 : 1,
                height: v ? 1 : 18,
                child: ColoredBox(color: Kk.colorBorderHairline),
              ),
            ),
            Builder(
              builder: (_) {
                final partial = widget.eraserMode == EraserMode.partial;
                final mode = partial
                    ? l10n.eraserModePartial
                    : l10n.eraserModeStroke;
                return Semantics(
                  value: mode,
                  child: IconButton(
                    key: widget.eraserKey,
                    tooltip: '${l10n.eraserTool} ($mode)',
                    isSelected: widget.eraserSelected,
                    constraints: const BoxConstraints(
                      minWidth: _hit,
                      minHeight: _hit,
                    ),
                    style: _compact.copyWith(
                      backgroundColor: WidgetStatePropertyAll(
                        widget.eraserSelected ? Kk.colorAccentSoft : null,
                      ),
                    ),
                    iconSize: _icon,
                    icon: _EraserIcon(partial: partial),
                    onPressed: widget.onEraser,
                  ),
                );
              },
            ),
            IconButton(
              tooltip: l10n.lassoTool,
              isSelected: widget.lassoSelected,
              constraints: const BoxConstraints(
                minWidth: _hit,
                minHeight: _hit,
              ),
              style: _compact.copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  widget.lassoSelected ? Kk.colorAccentSoft : null,
                ),
              ),
              iconSize: _icon,
              icon: const Icon(Icons.highlight_alt),
              onPressed: widget.onLasso,
            ),
            IconButton(
              tooltip: l10n.textTool,
              isSelected: widget.textSelected,
              constraints: const BoxConstraints(
                minWidth: _hit,
                minHeight: _hit,
              ),
              style: _compact.copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  widget.textSelected ? Kk.colorAccentSoft : null,
                ),
              ),
              iconSize: _icon,
              icon: const Icon(Icons.text_fields),
              onPressed: widget.onText,
            ),
            IconButton(
              key: widget.shapeKey,
              tooltip: l10n.shapeTool,
              isSelected: widget.shapeSelected,
              constraints: const BoxConstraints(
                minWidth: _hit,
                minHeight: _hit,
              ),
              style: _compact.copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  widget.shapeSelected ? Kk.colorAccentSoft : null,
                ),
              ),
              iconSize: _icon,
              // Each shape is filled with the toolbar face (the accent soft
              // when selected) so the one in front hides the overlap.
              icon: _ToolGlyph(
                _shapesD,
                fill: widget.shapeSelected
                    ? Color.alphaBlend(
                        Kk.colorAccentSoft,
                        Kk.componentsToolbarBackground,
                      )
                    : Kk.componentsToolbarBackground,
              ),
              onPressed: widget.onShape,
            ),
            IconButton(
              key: widget.fillKey,
              tooltip: l10n.fillTool,
              isSelected: widget.fillSelected,
              constraints: const BoxConstraints(
                minWidth: _hit,
                minHeight: _hit,
              ),
              style: _compact.copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  widget.fillSelected ? Kk.colorAccentSoft : null,
                ),
              ),
              iconSize: _icon,
              icon: const Icon(Icons.format_color_fill),
              onPressed: widget.onFill,
            ),
            IconButton(
              key: widget.eyedropperKey,
              tooltip: l10n.eyedropperTool,
              isSelected: widget.eyedropperSelected,
              constraints: const BoxConstraints(
                minWidth: _hit,
                minHeight: _hit,
              ),
              style: _compact.copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  widget.eyedropperSelected ? Kk.colorAccentSoft : null,
                ),
              ),
              iconSize: _icon,
              icon: const Icon(Icons.colorize),
              onPressed: widget.onEyedropper,
            ),
            IconButton(
              tooltip: l10n.imageTool,
              constraints: const BoxConstraints(
                minWidth: _hit,
                minHeight: _hit,
              ),
              disabledColor: Kk.colorInkDisabled,
              iconSize: _icon,
              style: _compact,
              icon: const Icon(Icons.image_outlined),
              onPressed: widget.onImage,
            ),
          ],
        ),
      ),
    );
  }
}

String _shapeName(AppLocalizations l10n, String kind) => switch (kind) {
  'triangle' => l10n.shapeTriangle,
  'circle' => l10n.shapeCircle,
  _ => l10n.shapeRect,
};

/// The ko/en name of a palette color key (`custom` for any other color).
String penColorName(AppLocalizations l10n, String key) => switch (key) {
  'black' => l10n.colorBlack,
  'darkGray' => l10n.colorDarkGray,
  'red' => l10n.colorRed,
  'orange' => l10n.colorOrange,
  'yellow' => l10n.colorYellow,
  'green' => l10n.colorGreen,
  'teal' => l10n.colorTeal,
  'blue' => l10n.colorBlue,
  'indigo' => l10n.colorIndigo,
  'purple' => l10n.colorPurple,
  'pink' => l10n.colorPink,
  'brown' => l10n.colorBrown,
  'sky' => l10n.colorSky,
  'lavender' => l10n.colorLavender,
  _ => l10n.colorCustom,
};

String _colorName(AppLocalizations l10n, Pen pen) =>
    penColorName(l10n, pen.colorNameKey);

class _ScrollArrow extends StatelessWidget {
  const _ScrollArrow({
    required this.vertical,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final bool vertical;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tooltip,
    button: true,
    onTap: onTap,
    excludeSemantics: true,
    child: Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: vertical ? _PenToolbarState._slotW : _PenToolbarState._arrowW,
          height: vertical ? _PenToolbarState._arrowW : _hit,
          child: Icon(icon, size: 18, color: Kk.componentsPenSlotAddIcon),
        ),
      ),
    ),
  );
}

// shortcut: `canUndo`/`onUndo` stay on PenToolbar only as the history source
// the tests read; the buttons live in the editor corner. Drop when tests move.
/// The handle: long-press and drag moves the bar, a tap opens the position
/// menu (also a TalkBack custom action).
class _Handle extends StatelessWidget {
  const _Handle({required this.widget, required this.vertical});

  final PenToolbar widget;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).toolbarMove;
    return Semantics(
      button: true,
      label: label,
      onTap: widget.onHandleTap,
      customSemanticsActions: {
        if (widget.onHandleTap != null)
          CustomSemanticsAction(label: label): widget.onHandleTap!,
      },
      excludeSemantics: true,
      child: GestureDetector(
        key: widget.handleKey,
        behavior: HitTestBehavior.opaque,
        onTap: widget.onHandleTap,
        onLongPressStart: (d) =>
            widget.onHandleLongPressStart?.call(d.globalPosition),
        onLongPressMoveUpdate: (d) =>
            widget.onHandleLongPressMoveUpdate?.call(d.globalPosition),
        onLongPressEnd: (d) =>
            widget.onHandleLongPressEnd?.call(d.globalPosition),
        onLongPressCancel: widget.onHandleLongPressCancel,
        child: SizedBox.square(
          dimension: _hit,
          child: Icon(
            vertical ? Icons.more_horiz : Icons.more_vert,
            color: Kk.componentsToolbarGripGlyph,
          ),
        ),
      ),
    );
  }
}

/// A dashed toolbar-shaped outline: where a drag would dock the bar.
class SnapOutline extends StatelessWidget {
  const SnapOutline({super.key, required this.highlighted});

  final bool highlighted;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _DashPainter(highlighted),
      ),
    ),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.on);

  final bool on;

  @override
  void paint(Canvas canvas, Size s) {
    final rr = RRect.fromRectAndRadius(
      (Offset.zero & s).deflate(1),
      const Radius.circular(KkjLight.componentsToolbarRounded),
    );
    if (on) {
      canvas.drawRRect(rr, Paint()..color = Kk.colorAccentSoft);
    }
    final paint = Paint()
      ..color = on ? Kk.colorAccent : Kk.colorBorderControl
      ..style = PaintingStyle.stroke
      ..strokeWidth = on ? 2 : 1.5;
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.on != on;
}

class _PenSlot extends StatelessWidget {
  const _PenSlot({
    required this.pen,
    required this.selected,
    required this.vertical,
    required this.fromRight,
  });

  final Pen pen;
  final bool selected;
  final bool vertical;
  final bool fromRight;

  static const _w = KkjLight.componentsPenSlotHitSize;
  static const _nibW = 16.0;
  static const _nibH = 28.8;
  static const _rulerW = 6.4; // 8 units of the 20 x 36 glyph box at 0.8

  @override
  Widget build(BuildContext context) {
    final icon = penIcon(
      pen.tool,
      pen.color,
      pen.width,
      pen.brush?['texture'] as String?,
    );
    final nib = CustomPaint(
      size: const Size(_nibW, _nibH),
      painter: _ToolGlyphPainter(
        Theme.of(context).colorScheme.onSurface,
        [_glyphD(icon.silhouette)],
        20,
        36,
        null,
        parseColor(icon.bodyColor),
        icon.bandStep,
        icon.grain,
      ),
    );
    // Straight-line drawing is on: a ruler drawn in the nib's own frame, glued
    // to its right edge, same line width, no top line, so the two read as one
    // icon and turn together (spec/shape.md "Shape tool bar").
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final nibWithRuler = pen.lineMode
        ? Semantics(
            label: AppLocalizations.of(context).lineDrawOn,
            child: SizedBox(
              width: _nibW + _rulerW,
              height: _nibH,
              child: Stack(
                children: [
                  nib,
                  CustomPaint(
                    size: const Size(_nibW + _rulerW, _nibH),
                    painter: _ToolGlyphPainter(
                      onSurface,
                      const [_rulerD],
                      20 + _rulerW / 0.8,
                      36,
                    ),
                  ),
                ],
              ),
            ),
          )
        : nib;
    final nibBox = pen.lineMode ? _nibW + _rulerW : _nibW;
    // Width number at the nib's lower right (spec/tool-icons.md).
    final number = Text(
      pen.width.toStringAsFixed(1),
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: 9,
        height: 1,
        letterSpacing: -0.2,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
    final lift = selected ? KkjLight.componentsPenSlotSelectedOffset : 0.0;
    final indicator = DecoratedBox(
      decoration: BoxDecoration(
        color: Kk.componentsPenSlotSelectedIndicator,
        borderRadius: BorderRadius.circular(
          KkjLight.componentsPenSlotSelectedRounded,
        ),
      ),
      child: SizedBox(
        width: vertical
            ? KkjLight.componentsPenSlotSelectedHeight
            : KkjLight.componentsPenSlotSelectedWidth,
        height: vertical
            ? KkjLight.componentsPenSlotSelectedWidth
            : KkjLight.componentsPenSlotSelectedHeight,
      ),
    );
    if (vertical) {
      // Docked at a side: the nib lies on its side and comes in from the
      // edge, tip toward the screen center.
      const edge = -8.0;
      const gap = _nibH + edge + 1;
      return SizedBox(
        width: _w,
        height: _hit,
        child: ClipRect(
          child: Stack(
            children: [
              PositionedDirectional(
                start: fromRight ? null : edge + lift,
                end: fromRight ? edge + lift : null,
                top: (_hit - nibBox) / 2 - 3,
                child: RotatedBox(
                  quarterTurns: fromRight ? 1 : 3,
                  child: nibWithRuler,
                ),
              ),
              Positioned(
                left: fromRight ? null : gap + lift,
                right: fromRight ? gap + lift : null,
                bottom: 4,
                child: number,
              ),
              if (selected)
                Positioned(
                  left: fromRight ? 0 : null,
                  right: fromRight ? null : 0,
                  top: (_hit - KkjLight.componentsPenSlotSelectedWidth) / 2,
                  child: indicator,
                ),
            ],
          ),
        ),
      );
    }
    const along = PenToolbar.slotAlong;
    final pairW = nibBox + 1 + 14; // nib, gap, a "1.5"-sized number
    final left = (along - pairW) / 2;
    return SizedBox(
      width: along,
      height: _hit,
      child: ClipRect(
        child: Stack(
          children: [
            // The nib hangs from the toolbar's top edge: its top is cut off,
            // and the selected pen sits `selected-offset` lower.
            Positioned(left: left, top: -8 + lift, child: nibWithRuler),
            Positioned(left: left + nibBox + 1, bottom: 3, child: number),
            if (selected)
              Positioned(
                left: (along - KkjLight.componentsPenSlotSelectedWidth) / 2,
                bottom: 0,
                child: indicator,
              ),
          ],
        ),
      ),
    );
  }
}

// Shapes from spec/tool-icons.md: absolute M L H V Z only.
const _penD = 'M3 0V22.3L10 36L17 22.3V0M3 22.3H17';
const _highlighterD = 'M3 0V36L17 28V0M3 22.3H17';
const _fountainD = 'M3 0V18L10 36L17 18V0M3 18H17M10 18V26';
const _pencilD = 'M3 0V28L10 36L17 28V0ZM3 6H17M3 28H17';
// The ruler of straight-line drawing: no top line, left edge shared with the nib.
const _rulerD = 'M17 0V30H25V0M17 6H21M17 12H21M17 18H21M17 24H21';
const _tapeD = 'M3 8H17V28H3ZM7 14H13M7 22H13';
// spec/tool-icons.md#brush-nibs
const _nibD = {
  'airbrush': 'M5 0V12L8 18H12L15 12V0M3 22H17M6 26H14M9 30H11',
  'marker': 'M3 0V30H17V0M3 22H17M3 30L6 36H14L17 30',
  'paintbrush': 'M5 0V16L10 36L15 16V0M5 16H15',
  'watercolor': 'M5 0V14L3 24L10 36L17 24L15 14V0M5 14H15',
  'crayon': 'M4 0V28L7 36H13L16 28V0M4 22H16M4 28H16',
  'charcoal': 'M5 0V20L3 30L7 36L12 33L17 36V0M5 20H17',
  'spray':
      'M6 0V10H14V0M4 10H16V22H4ZM8 28H9M11 30H12M10 34H11M7 33H8M13 26H14',
};

String _glyphD(String tool) => switch (tool) {
  'highlighter' => _highlighterD,
  'fountain' => _fountainD,
  'pencil' => _pencilD,
  'tape' => _tapeD,
  _ => _nibD[tool] ?? _penD,
};
const _eraserD = 'M15 3.5L20.5 9L10 19.5L4.5 14ZM8.7 9.8L14.2 15.3';
const _eraserPartialD = 'M3 22H7M10 22H14M17 22H21';
// Triangle, square and circle overlapped, back to front (the circle is a
// 16-gon: M L H V Z only).
const _shapesD = [
  'M10 3L16.5 14H3.5Z',
  'M3 10H12V19H3Z',
  'M21.5 15L21.04 17.3L19.74 19.24L17.8 20.54L15.5 21L13.2 20.54L11.26 19.24'
      'L9.96 17.3L9.5 15L9.96 12.7L11.26 10.76L13.2 9.46L15.5 9L17.8 9.46'
      'L19.74 10.76L21.04 12.7Z',
];
const _shapeGlyphD = {
  'triangle': 'M12 3L21 20H3Z',
  'rect': 'M4 4H20V20H4Z',
  'circle':
      'M20 12L19.4 15.1L17.7 17.7L15.1 19.4L12 20L8.9 19.4L6.3 17.7L4.6 15.1'
      'L4 12L4.6 8.9L6.3 6.3L8.9 4.6L12 4L15.1 4.6L17.7 6.3L19.4 8.9Z',
};

Path _svgPath(String d, double scale) {
  final path = Path();
  var x = 0.0, y = 0.0;
  for (final m in RegExp(r'([MLHVZ])([^MLHVZ]*)').allMatches(d)) {
    final n = RegExp(r'-?[\d.]+')
        .allMatches(m[2]!)
        .map((e) => double.parse(e[0]!) * scale)
        .toList();
    switch (m[1]) {
      case 'M':
        path.moveTo(x = n[0], y = n[1]);
      case 'L':
        path.lineTo(x = n[0], y = n[1]);
      case 'H':
        path.lineTo(x = n[0], y);
      case 'V':
        path.lineTo(x, y = n[0]);
      default:
        path.close();
    }
  }
  return path;
}

/// Draws spec/tool-icons.md shapes scaled to fit [size] from a [vw] x [vh] box.
class _ToolGlyphPainter extends CustomPainter {
  _ToolGlyphPainter(
    this.color,
    this.ds,
    this.vw,
    this.vh, [
    this.fill,
    this.body,
    this.band = 0,
    this.grain = false,
  ]);

  final Color color;
  final Color? body; // pen slot: the nib body in the pen color (pen-icon.md)
  final int band; // width step 1..5, 0 = none
  final bool grain;
  final Color? fill; // each path is filled first, so it hides what is behind
  final List<String> ds;
  final double vw, vh;

  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / vw;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75 * k
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    for (final d in ds) {
      final path = _svgPath(d, k);
      if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
      if (body != null) canvas.drawPath(path, Paint()..color = body!);
      canvas.drawPath(path, paint);
    }
    final ink = Paint()..color = color;
    if (band > 0) {
      canvas.drawRect(
        Rect.fromLTWH(3 * k, 10 * k, 14 * k, band * 1.5 * k),
        ink,
      );
    }
    if (grain) {
      for (final (x, y) in const [
        (6, 20),
        (10, 21),
        (14, 20),
        (8, 25),
        (12, 25),
      ]) {
        canvas.drawCircle(Offset(x * k, y * k), k, ink);
      }
    }
  }

  @override
  bool shouldRepaint(_ToolGlyphPainter old) =>
      old.color != color ||
      old.fill != fill ||
      old.body != body ||
      old.band != band ||
      old.grain != grain ||
      old.ds.join() != ds.join();
}

/// A 24 x 24 spec/tool-icons.md glyph in the surrounding icon color.
class _ToolGlyph extends StatelessWidget {
  const _ToolGlyph(this.ds, {this.fill});

  final List<String> ds;
  final Color? fill;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(_icon),
    painter: _ToolGlyphPainter(
      IconTheme.of(context).color ?? Colors.black,
      ds,
      24,
      24,
      fill,
    ),
  );
}

/// The eraser icon of spec/tool-icons.md, in the surrounding icon color.
class _EraserIcon extends StatelessWidget {
  const _EraserIcon({required this.partial});

  final bool partial;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color ?? Colors.black;
    return CustomPaint(
      size: const Size.square(_icon),
      painter: _ToolGlyphPainter(
        color,
        [_eraserD, if (partial) _eraserPartialD],
        24,
        24,
      ),
    );
  }
}

const _cell = 48.0;

/// The pen edit popover (UX-DR18): tool switch, name, palette, recent colors,
/// thickness, pressure, preview, delete. Reads and writes slot [index]
/// through [penSlotsProvider], so every change is stored at once; the canvas
/// below gets no input while it is open.
class PenEditDialog extends ConsumerStatefulWidget {
  const PenEditDialog({
    super.key,
    this.index = 0,
    this.anchor,
    this.shapeKind,
    this.onPickShape,
  });

  final int index;

  /// Non-null: the shape tool's own pen (spec/shape.md "Shape tool bar"), not
  /// slot [index]: a kind row, then color, width and opacity only.
  final String? shapeKind;
  final void Function(String kind)? onPickShape;

  /// Where the tool button and its toolbar are, read at every layout so a
  /// rotation re-places the bubble. Null: centered, no tail.
  final PenBubbleAnchor Function()? anchor;

  @override
  ConsumerState<PenEditDialog> createState() => _PenEditDialogState();
}

class _PenEditDialogState extends ConsumerState<PenEditDialog> {
  bool _advanced =
      false; // advanced columns + preset labels, right of the bubble
  bool _library = false; // the preset labels alone (Story 53.5)
  late String _kind = widget.shapeKind ?? 'rect';

  @override
  Widget build(BuildContext context) {
    final anchor = widget.anchor;
    final l10n = AppLocalizations.of(context);
    final slots = ref.watch(penSlotsProvider);
    final i = widget.index.clamp(0, slots.length - 1); // closing: may be gone
    final isShape = widget.shapeKind != null;
    final pen = isShape ? ref.watch(shapePenProvider) : slots[i];
    final recent = ref.watch(recentPenColorsProvider);
    final canDelete = slots.length > 1;
    final on = pen.usePressure;
    final notifier = ref.read(penSlotsProvider.notifier);
    final shapeNotifier = ref.read(shapePenProvider.notifier);
    final theme = Theme.of(context);
    void pickKind(String k) {
      widget.onPickShape?.call(k);
      setState(() => _kind = k);
    }

    void toggle(bool v) => notifier.setUsePressure(i, v);
    void setWidth(double v) =>
        isShape ? shapeNotifier.setWidth(v) : notifier.setWidth(i, v);
    void pick(String hex) {
      isShape ? shapeNotifier.setColor(hex) : notifier.setColor(i, hex);
      ref.read(recentPenColorsProvider.notifier).useColor(hex);
    }

    Future<void> custom() async {
      final hex = await showPenColorPicker(context, pen.color);
      if (!context.mounted) return;
      if (hex != null) pick(hex);
    }

    Widget switchRow(String label, bool value, void Function(bool) set) =>
        PenSwitchRow(label: label, value: value, onChanged: set);

    final (lo, hi) = penWidthRange(pen.tool);
    final width = pen.width.clamp(lo, hi);
    final widthText = width.toStringAsFixed(1);
    final palette = [
      for (final hex in ref.watch(penPaletteProvider)[paletteFamily(pen.tool)]!)
        PaletteColor(hex, colorNameKeyFor(hex)),
    ];

    String label(String hex) {
      final key = colorNameKeyFor(hex);
      return key == 'custom'
          ? l10n.customColorSlotLabel(hex.toUpperCase())
          : penColorName(l10n, key);
    }

    final cells = <Widget>[
      for (var k = 0; k < palette.length; k++)
        _ColorCell(
          hex: palette[k].hex,
          label: label(palette[k].hex),
          selected: pen.color.toLowerCase() == palette[k].hex,
          onTap: () => pick(palette[k].hex),
          corners: _corners(palette.length + 1, k),
        ),
      _ColorCell(
        label: l10n.colorCustom,
        selected: false,
        onTap: custom,
        corners: _corners(palette.length + 1, palette.length),
      ),
    ];

    Widget switchButton(String tool, String text) {
      final active = pen.tool == tool;
      return Expanded(
        child: Semantics(
          button: true,
          inMutuallyExclusiveGroup: true,
          checked: active,
          label: text,
          onTap: () => notifier.setTool(i, tool),
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
            onTap: () => notifier.setTool(i, tool),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _cell),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: active ? Kk.colorAccentSoft : null,
                  borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
                ),
                child: Center(
                  child: CustomPaint(
                    size: const Size(12, 21.6),
                    painter: _ToolGlyphPainter(
                      theme.colorScheme.onSurface,
                      [_glyphD(tool)],
                      20,
                      36,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // One icon button of the shape kind row (icon only; the name is semantics).
    Widget shapeButton(String k) => Expanded(
      child: Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: _kind == k,
        label: _shapeName(l10n, k),
        onTap: () => pickKind(k),
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
          onTap: () => pickKind(k),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _kind == k ? Kk.colorAccentSoft : null,
              borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
            ),
            child: SizedBox(
              height: _cell,
              child: Center(
                child: CustomPaint(
                  size: const Size.square(_icon),
                  painter: _ToolGlyphPainter(
                    theme.colorScheme.onSurface,
                    [_shapeGlyphD[k]!],
                    24,
                    24,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Widget stepper(IconData icon, String tip, bool enabled, VoidCallback f) =>
        IconButton(
          tooltip: tip,
          // Narrow and short: the slider gets the width (hit area 32 x 40).
          constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
          padding: EdgeInsets.zero,
          iconSize: 22,
          icon: Icon(icon),
          disabledColor: Kk.colorInkDisabled,
          onPressed: enabled ? f : null,
        );

    // One line: label | value | slider | < > (spec/brush.md "Basic settings
    // rows"); the values line up in one column.
    Widget sliderRow({
      required String name,
      required String valueText,
      required double value,
      required double min,
      required double max,
      required int divisions,
      required ValueChanged<double> onChanged,
      required void Function(int) onStep,
      String? decTip,
      String? incTip,
    }) => Row(
      children: [
        SizedBox(
          width: 56,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(name),
          ),
        ),
        SizedBox(width: 40, child: Text(valueText, textAlign: TextAlign.end)),
        Expanded(
          child: SizedBox(
            height: 40,
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              semanticFormatterCallback: (_) => valueText,
              onChanged: onChanged,
            ),
          ),
        ),
        stepper(
          Icons.chevron_left,
          decTip ?? '$name -',
          value > min + 1e-9,
          () => onStep(-1),
        ),
        stepper(
          Icons.chevron_right,
          incTip ?? '$name +',
          value < max - 1e-9,
          () => onStep(1),
        ),
      ],
    );

    final tex = brushResolve(pen.tool, pen.brush);
    void setBrush(Map<String, Object?> patch) {
      final b = patchBrush(pen.tool, pen.brush, patch);
      isShape ? shapeNotifier.setBrush(b) : notifier.setBrush(i, b);
    }

    void del() => Navigator.of(context).pop(true);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: PenBubble(
        anchor: anchor,
        leftHanded: ref.watch(leftHandedProvider),
        extra: isShape
            ? null
            : _advanced && pen.tool != 'tape'
            ? PenAdvancedSide(index: i)
            : _library
            ? PenLibrarySide(index: i)
            : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(KkjLight.componentsPopoverPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  role: SemanticsRole.radioGroup,
                  child: Row(
                    children: [
                      if (isShape)
                        for (final k in shapeKinds) shapeButton(k)
                      else
                        for (final k in _kindRow1)
                          switchButton(k, _kindName(l10n, k)),
                    ],
                  ),
                ),
                if (!isShape)
                  Row(
                    children: [
                      for (final k in _kindRow2)
                        switchButton(k, _kindName(l10n, k)),
                    ],
                  ),
                const SizedBox(height: KkjTokens.spacing3),
                Row(
                  children: [
                    if (!isShape)
                      Semantics(
                        header: true,
                        child: Text(
                          _kindName(l10n, pen.tool),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    if (!isShape && pen.tool != 'tape')
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Semantics(
                            button: true,
                            expanded: _advanced,
                            child: TextButton(
                              onPressed: () => setState(() {
                                _advanced = !_advanced;
                                if (_advanced) _library = false;
                              }),
                              child: Text(
                                l10n.brushAdvanced,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (!isShape)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Semantics(
                      button: true,
                      expanded: _library,
                      child: TextButton.icon(
                        icon: const Icon(Icons.collections_bookmark_outlined),
                        label: Text(l10n.brushLibrary),
                        onPressed: () => setState(() {
                          _library = !_library;
                          if (_library) _advanced = false;
                        }),
                      ),
                    ),
                  ),
                sliderRow(
                  name: l10n.brushWidth,
                  valueText: widthText,
                  value: width,
                  min: lo,
                  max: hi,
                  divisions: ((hi - lo) * 10).round(),
                  onChanged: setWidth,
                  onStep: (d) => setWidth(width + d / 10),
                  decTip: l10n.widthDecrease,
                  incTip: l10n.widthIncrease,
                ),
                if (pen.tool != 'highlighter' && pen.tool != 'tape')
                  sliderRow(
                    name: l10n.brushOpacity,
                    valueText: '${(tex.opacity * 100).round()}%',
                    value: tex.opacity.clamp(0.05, 1.0),
                    min: 0.05,
                    max: 1,
                    divisions: 19,
                    onChanged: (x) =>
                        setBrush({'opacity': (x * 100).round() / 100}),
                    onStep: (d) => setBrush({
                      'opacity':
                          ((tex.opacity.clamp(0.05, 1.0) + d * 0.05) * 100)
                              .round() /
                          100,
                    }),
                  ),
                const SizedBox(height: KkjTokens.spacing2),
                _ColorGrid(cells),
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: KkjTokens.spacing3),
                  Text(l10n.recentColors, style: theme.textTheme.labelMedium),
                  const SizedBox(height: KkjTokens.spacing1),
                  _ColorGrid([
                    for (var k = 0; k < recent.length; k++)
                      _ColorCell(
                        hex: recent[k],
                        label: label(recent[k]),
                        selected: pen.color.toLowerCase() == recent[k],
                        onTap: () => pick(recent[k]),
                        corners: _corners(recent.length, k),
                      ),
                  ]),
                ],
                if (!isShape) ...[
                  switchRow(l10n.usePressure, on, toggle),
                  switchRow(
                    l10n.lineDraw,
                    pen.lineMode,
                    (v) => notifier.setLineMode(i, v),
                  ),
                ],
                const SizedBox(height: KkjTokens.spacing3),
                ExcludeSemantics(
                  child: SizedBox(height: 64, child: _PenPreview(pen)),
                ),
                if (!isShape) Divider(color: Kk.colorBorderHairline),
                // Closes the popover; the editor removes the slot and offers
                // to undo. The last slot cannot go.
                if (!isShape)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Semantics(
                      button: true,
                      enabled: canDelete,
                      onTap: canDelete ? del : null,
                      excludeSemantics: true,
                      label: l10n.deletePenSlot,
                      child: InkWell(
                        onTap: canDelete ? del : null,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: _cell),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.delete_outline,
                                color: canDelete
                                    ? theme.colorScheme.error
                                    : Kk.colorInkDisabled,
                              ),
                              const SizedBox(width: KkjTokens.spacing1),
                              Text(
                                l10n.deletePenSlot,
                                style: TextStyle(
                                  color: canDelete
                                      ? theme.colorScheme.error
                                      : Kk.colorInkDisabled,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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

/// The shape tool's popover (spec/shape.md "Shape tool bar"): the shape kind
/// row, then the basic pen settings of the shape tool's own pen. Stays open
/// on a pick.
class ShapeToolDialog extends StatelessWidget {
  const ShapeToolDialog({
    super.key,
    required this.kind,
    required this.onPick,
    this.anchor,
  });

  final String kind;
  final void Function(String kind) onPick;
  final PenBubbleAnchor Function()? anchor;

  @override
  Widget build(BuildContext context) =>
      PenEditDialog(shapeKind: kind, onPickShape: onPick, anchor: anchor);
}

/// Where the pen bubble points: the tool button [tool], on the toolbar [bar].
class PenBubbleAnchor {
  const PenBubbleAnchor(this.tool, this.bar, {required this.vertical});
  final Rect tool, bar;
  final bool vertical;
}

/// Which side of the toolbar the bubble opens on, the bubble's top-left, and
/// where the tail sits along that edge.
class PenBubblePlacement {
  const PenBubblePlacement(this.side, this.topLeft, this.tail);
  final AxisDirection side; // the side of the bar: down = below it
  final Offset topLeft;
  final double?
  tail; // tail centre along the bubble's edge, from its start; null: no tail
}

const penBubbleGap = 12.0; // bar to bubble; the tail takes 8 of it
const penBubbleMargin = 8.0; // bubble to window edge
const _tailLen = 8.0, _tailBase = 16.0;

/// The rules of spec/toolbar-orientation.md: horizontal bar: below it, above
/// when the bar is in the lower half; vertical bar: beside it, on the side
/// away from the window's nearer edge. The bubble is pulled inside the window,
/// the tail keeps pointing at the tool.
AxisDirection penBubbleSide(
  PenBubbleAnchor a,
  Size win, {
  bool leftHanded = false,
}) {
  final s = a.vertical
      ? (a.bar.center.dx < win.width / 2
            ? AxisDirection.right
            : AxisDirection.left)
      : (a.bar.center.dy <= win.height / 2
            ? AxisDirection.down
            : AxisDirection.up);
  // Left-handed: the opposite side of the bar (the fit below keeps it inside).
  return leftHanded ? flipAxisDirection(s) : s;
}

PenBubblePlacement placePenBubble(
  PenBubbleAnchor a,
  Size bubble,
  Size win, {
  bool leftHanded = false,
}) {
  final p = _place(
    a,
    bubble,
    win,
    penBubbleSide(a, win, leftHanded: leftHanded),
  );
  if (!leftHanded) return p;
  // Left-handed: the opposite side has no room (a bar docked at that window
  // edge): the pulled bubble would cover the bar, so use the normal side.
  return (p.topLeft & bubble).overlaps(a.bar)
      ? _place(a, bubble, win, penBubbleSide(a, win))
      : p;
}

PenBubblePlacement _place(
  PenBubbleAnchor a,
  Size bubble,
  Size win,
  AxisDirection side,
) {
  const m = penBubbleMargin, edge = _tailBase / 2 + 8;
  double fit(double v, double size, double max) =>
      v.clamp(m, math.max(m, max - m - size)).toDouble();
  final double left, top, c, start, len;
  if (a.vertical) {
    top = fit(a.tool.center.dy - bubble.height / 2, bubble.height, win.height);
    left = fit(
      side == AxisDirection.right
          ? a.bar.right + penBubbleGap
          : a.bar.left - penBubbleGap - bubble.width,
      bubble.width,
      win.width,
    );
    (c, start, len) = (a.tool.center.dy, top, bubble.height);
  } else {
    left = fit(a.tool.center.dx - bubble.width / 2, bubble.width, win.width);
    top = fit(
      side == AxisDirection.down
          ? a.bar.bottom + penBubbleGap
          : a.bar.top - penBubbleGap - bubble.height,
      bubble.height,
      win.height,
    );
    (c, start, len) = (a.tool.center.dx, left, bubble.width);
  }
  final rect = Offset(left, top) & bubble;
  final tip = switch (side) {
    AxisDirection.down => rect.top - _tailLen,
    AxisDirection.up => rect.bottom + _tailLen,
    AxisDirection.right => rect.left - _tailLen,
    AxisDirection.left => rect.right + _tailLen,
  };
  // The pulled bubble covers the bar, or the tail would leave the window: no
  // tail rather than a wrong one.
  final hide =
      rect.overlaps(a.bar) ||
      tip < 0 ||
      tip > (a.vertical ? win.width : win.height);
  return PenBubblePlacement(
    side,
    Offset(left, top),
    hide
        ? null
        : (c - start).clamp(edge, math.max(edge, len - edge)).toDouble(),
  );
}

/// The pen popover as a speech bubble with a tail toward the tool button.
/// The anchor is read after a frame (the toolbar is laid out by then), again
/// whenever the window size changes; until then nothing shows.
class PenBubble extends StatefulWidget {
  const PenBubble({
    super.key,
    required this.anchor,
    required this.child,
    required this.leftHanded,
    this.extra,
  });
  final PenBubbleAnchor Function()? anchor;
  final bool leftHanded;
  final Widget child;

  /// Laid out beside the bubble, outside it (advanced columns, presets).
  final Widget? extra;

  @override
  State<PenBubble> createState() => _PenBubbleState();
}

class _PenBubbleState extends State<PenBubble> {
  PenBubbleAnchor? _a;
  Size? _size;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(
      context,
    ); // a new window size places it again
    if (size != _size) _a = null; // no jump to a stale spot meanwhile
    _size = size;
    if (widget.anchor == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _a = widget.anchor!());
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.anchor != null && _a == null) return const SizedBox.shrink();
    final layout = _BubbleLayout(_a, widget.leftHanded);
    final extra = widget.extra;
    return CustomMultiChildLayout(
      delegate: layout,
      children: [
        LayoutId(
          id: #bubble,
          child: Material(
            color: Kk.componentsPopoverBackground,
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                KkjLight.componentsPopoverRounded,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: widget.child,
          ),
        ),
        if (extra != null) LayoutId(id: #extra, child: extra),
        if (_a != null)
          LayoutId(
            id: #tail,
            child: ExcludeSemantics(
              child: CustomPaint(painter: _TailPainter(layout)),
            ),
          ),
      ],
    );
  }
}

class _BubbleLayout extends MultiChildLayoutDelegate {
  _BubbleLayout(this.anchor, this.leftHanded);
  final PenBubbleAnchor? anchor;
  final bool leftHanded;
  AxisDirection side =
      AxisDirection.down; // set by performLayout, read by the tail painter

  @override
  void performLayout(Size size) {
    final box = layoutChild(
      #bubble,
      BoxConstraints(
        maxWidth: math.max(0, size.width - penBubbleMargin * 2),
        maxHeight: math.max(0, size.height - penBubbleMargin * 2),
      ),
    );
    final a = anchor;
    if (a == null) {
      final tl = Offset(
        (size.width - box.width) / 2,
        (size.height - box.height) / 2,
      );
      positionChild(#bubble, tl);
      _placeExtra(size, tl, box, null);
      return;
    }
    final p = placePenBubble(a, box, size, leftHanded: leftHanded);
    side = p.side;
    positionChild(#bubble, p.topLeft);
    _placeExtra(size, p.topLeft, box, p.side);
    if (!hasChild(#tail)) return;
    final tail = p.tail;
    if (tail == null) {
      layoutChild(#tail, BoxConstraints.tight(Size.zero)); // nothing to paint
      return;
    }
    final horiz = p.side == AxisDirection.down || p.side == AxisDirection.up;
    final t = layoutChild(
      #tail,
      BoxConstraints.tight(
        horiz
            ? const Size(_tailBase, _tailLen)
            : const Size(_tailLen, _tailBase),
      ),
    );
    positionChild(#tail, switch (p.side) {
      AxisDirection.down => Offset(
        p.topLeft.dx + tail - t.width / 2,
        p.topLeft.dy - t.height,
      ),
      AxisDirection.up => Offset(
        p.topLeft.dx + tail - t.width / 2,
        p.topLeft.dy + box.height,
      ),
      AxisDirection.right => Offset(
        p.topLeft.dx - t.width,
        p.topLeft.dy + tail - t.height / 2,
      ),
      AxisDirection.left => Offset(
        p.topLeft.dx + box.width,
        p.topLeft.dy + tail - t.height / 2,
      ),
    });
  }

  /// The extra panel beside the bubble: right of it, or left when there is no
  /// room (or the tail faces right). It scrolls inside the window margin.
  void _placeExtra(Size size, Offset tl, Size box, AxisDirection? side) {
    if (!hasChild(#extra)) return;
    const gap = 8.0;
    final right = size.width - (tl.dx + box.width) - gap - penBubbleMargin;
    final left = tl.dx - gap - penBubbleMargin;
    final onRight = side == AxisDirection.left
        ? false
        : side == AxisDirection.right || right >= 240 || right >= left;
    final avail = math.max(0.0, onRight ? right : left);
    // Top edge level with the bubble's; it scrolls inside the room below.
    // Too little room below (a bubble low in the window): the old fit.
    final below = size.height - tl.dy - penBubbleMargin;
    final aligned = below >= 240;
    final e = layoutChild(
      #extra,
      BoxConstraints(
        maxWidth: avail,
        maxHeight: aligned
            ? below
            : math.max(0, size.height - penBubbleMargin * 2),
      ),
    );
    final top = aligned
        ? tl.dy
        : tl.dy
              .clamp(
                penBubbleMargin,
                math.max(
                  penBubbleMargin,
                  size.height - penBubbleMargin - e.height,
                ),
              )
              .toDouble();
    positionChild(
      #extra,
      Offset(onRight ? tl.dx + box.width + gap : tl.dx - gap - e.width, top),
    );
  }

  @override
  bool shouldRelayout(_BubbleLayout old) => true;
}

/// A triangle on the bubble's edge facing the bar, pointing at it. The side is
/// the one the layout placed with, read at paint time.
class _TailPainter extends CustomPainter {
  _TailPainter(this.layout);
  final _BubbleLayout layout;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    switch (layout.side) {
      case AxisDirection.down: // bubble below the bar: tip points up
        path.addPolygon([
          Offset(0, size.height),
          Offset(size.width / 2, 0),
          Offset(size.width, size.height),
        ], true);
      case AxisDirection.up:
        path.addPolygon([
          Offset.zero,
          Offset(size.width / 2, size.height),
          Offset(size.width, 0),
        ], true);
      case AxisDirection.right:
        path.addPolygon([
          Offset(size.width, 0),
          Offset(0, size.height / 2),
          Offset(size.width, size.height),
        ], true);
      case AxisDirection.left:
        path.addPolygon([
          Offset.zero,
          Offset(size.width, size.height / 2),
          Offset(0, size.height),
        ], true);
    }
    canvas.drawPath(path, Paint()..color = Kk.componentsPopoverBackground);
  }

  @override
  bool shouldRepaint(_TailPainter old) => true;
}

/// The pen settings' palette (family `pen`), its custom-colour chip and the
/// recent colours, for other popovers (the paint bucket) to reuse as is.
class PenPaletteGrid extends ConsumerWidget {
  const PenPaletteGrid({super.key, required this.color, required this.onPick});
  final String color;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = ref.watch(penPaletteProvider)[paletteFamily('pen')]!;
    final recent = ref.watch(recentPenColorsProvider);
    String label(String hex) {
      final key = colorNameKeyFor(hex);
      return key == 'custom'
          ? l10n.customColorSlotLabel(hex.toUpperCase())
          : penColorName(l10n, key);
    }

    _ColorCell cell(String hex) => _ColorCell(
      hex: hex,
      label: label(hex),
      selected: color.toLowerCase() == hex,
      onTap: () => onPick(hex),
      corners: _corners(0, 0),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ColorGrid([
          for (final hex in palette) cell(hex),
          _ColorCell(
            label: l10n.colorCustom,
            selected: false,
            onTap: () async {
              final hex = await showPenColorPicker(context, color);
              if (hex != null) onPick(hex);
            },
            corners: _corners(0, 0),
          ),
        ]),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: KkjTokens.spacing3),
          Text(
            l10n.recentColors,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: KkjTokens.spacing1),
          _ColorGrid([for (final hex in recent) cell(hex)]),
        ],
      ],
    );
  }
}

/// Corners of one swatch: they are separate chips, so all four are rounded.
/// Colour cells in rows that fill the width: the spare width is shared out
/// evenly, so the left and right margins match and the gaps stay as small as
/// the vertical one.
class _ColorGrid extends StatelessWidget {
  const _ColorGrid(this.cells);
  final List<Widget> cells;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final w = c.maxWidth.isFinite ? c.maxWidth : paletteCell * 8;
      final per = math.max(1, (w / paletteCell).floor());
      return Wrap(
        children: [
          for (final cell in cells)
            SizedBox(
              width: w / per,
              height: paletteCell,
              child: Center(child: cell),
            ),
        ],
      );
    },
  );
}

BorderRadius _corners(int n, int at) =>
    BorderRadius.circular(KkjTokens.roundedSm);

/// One 38 x 48 dp palette, recent or custom-color cell. [hex] null is the rainbow
/// custom-color chip.
class _ColorCell extends StatelessWidget {
  const _ColorCell({
    this.hex,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.corners,
  });

  final String? hex;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final BorderRadius corners;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      borderRadius: corners,
      onTap: onTap,
      child: SizedBox(
        width: paletteCell, // swatch + 4: the gap is 4 both ways
        height: paletteCell,
        child: Center(
          child: SizedBox.square(
            dimension: paletteSwatch,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: corners,
                color: hex == null ? null : parseColor(hex),
                gradient: hex == null
                    ? const SweepGradient(
                        colors: [
                          Color(0xFFFF0000),
                          Color(0xFFFFFF00),
                          Color(0xFF00FF00),
                          Color(0xFF00FFFF),
                          Color(0xFF0000FF),
                          Color(0xFFFF00FF),
                          Color(0xFFFF0000),
                        ],
                      )
                    : null,
              ),
              child: selected
                  ? Padding(
                      padding: const EdgeInsets.all(3),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Kk.componentsPopoverBackground,
                            width: 2,
                          ),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: Kk.colorAccent, width: 2),
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    ),
  );
}

// The kind buttons of the pen popover, two rows (spec/brush-kinds.md).
const _kindRow1 = [
  'pen',
  'highlighter',
  'fountain',
  'pencil',
  'tape',
  'marker',
];
const _kindRow2 = [
  'airbrush',
  'paintbrush',
  'watercolor',
  'crayon',
  'charcoal',
  'spray',
];

/// Name of a puck tool: a pen kind, or one of eraser, shape, fill, pick,
/// lasso, text.
String puckToolName(AppLocalizations l10n, String tool) => switch (tool) {
  'eraser' => l10n.eraserTool,
  'shape' => l10n.shapeTool,
  'fill' => l10n.fillTool,
  'pick' => l10n.eyedropperTool,
  'lasso' => l10n.lassoTool,
  'text' => l10n.textTool,
  _ => _kindName(l10n, tool),
};

/// The 24 dp glyph of a puck [tool] (see [puckToolName]) in [color]: the
/// outline only, so it reads on any fill (spec/toolbar-draw.md "Look").
Widget puckGlyph(String tool, Color color) {
  Widget paint(List<String> ds) => CustomPaint(
    size: const Size.square(24),
    painter: _ToolGlyphPainter(color, ds, 24, 24),
  );
  return switch (tool) {
    'eraser' => paint([_eraserD]),
    'shape' => paint(_shapesD),
    'fill' => Icon(Icons.format_color_fill, size: 24, color: color),
    'pick' => Icon(Icons.colorize, size: 24, color: color),
    'lasso' => Icon(Icons.highlight_alt, size: 24, color: color),
    'text' => Icon(Icons.text_fields, size: 24, color: color),
    _ => CustomPaint(
      size: const Size(24 * 20 / 36, 24),
      painter: _ToolGlyphPainter(
        color,
        [_glyphD(penIcon(tool, '#000000', 1).silhouette)],
        20,
        36,
      ),
    ),
  };
}

String _kindName(AppLocalizations l10n, String tool) => switch (tool) {
  'highlighter' => l10n.toolHighlighter,
  'fountain' => l10n.toolFountain,
  'pencil' => l10n.toolPencil,
  'tape' => l10n.toolTape,
  'airbrush' => l10n.toolAirbrush,
  'marker' => l10n.toolMarker,
  'paintbrush' => l10n.toolPaintbrush,
  'watercolor' => l10n.toolWatercolor,
  'crayon' => l10n.toolCrayon,
  'charcoal' => l10n.toolCharcoal,
  'spray' => l10n.toolSpray,
  _ => l10n.toolPen,
};

const _previewW = 280.0, _previewH = 64.0, _previewScale = 3.0;
const _previewAmp = 12.0, _previewMargin = 24.0; // margin: room for the caps

/// A wave stroke whose pressure rises and falls, drawn through
/// [strokeOutline] with the pen's `usePressure`; flat when it is off. Built in
/// a fixed box and scaled to the paint size, clipped to it.
class PenPreviewPainter extends CustomPainter {
  PenPreviewPainter(this.pen, {this.cache})
    : polygon = pen.isHighlighter ? const [] : _polygon(pen),
      rects = pen.isHighlighter ? _rects(pen) : const [],
      stroke = _stroke(pen),
      super(repaint: cache?.textures);

  final Pen pen;

  /// Owns the stamp images; with it the preview shows stamps, tips and grain.
  final StrokePathCache? cache;

  /// The wave as a stroke of the pen, for the stamp and grain drawing.
  final Map<String, dynamic>? stroke;

  static Map<String, dynamic>? _stroke(Pen pen) =>
      pen.tool == 'highlighter' || pen.tool == 'tape'
      ? null
      : {
          'id': 'preview',
          'type': 'stroke',
          'tool': pen.tool,
          'color': pen.color,
          'width': _width(pen),
          'usePressure': pen.usePressure,
          if (pen.brush != null) 'brush': pen.brush,
          'points': _points(pen),
        };

  static double _width(Pen pen) => math.min(
    pen.width * _previewScale,
    math.min(
      (_previewH / 2 - 2 - _previewAmp) / 0.875,
      (_previewMargin - 2) / 0.875,
    ),
  );

  static List<List<num>> _points(Pen pen) =>
      stabilizePoints(pen.brush?['stabilizer'], [
        for (var i = 0; i <= 40; i++)
          [
            _previewMargin + (_previewW - 2 * _previewMargin) * i / 40,
            _previewH / 2 + _previewAmp * math.sin(2 * math.pi * i / 40),
            0.1 + 0.8 * math.sin(math.pi * i / 40),
            i * 10,
          ],
      ]);
  final List<List<double>> polygon;
  final List<List<List<double>>> rects;

  static List<List<double>> _polygon(Pen pen) =>
      strokeOutlineFor(pen.tool, _width(pen), pen.usePressure, [
        for (final p in _points(pen)) [for (final n in p) n.toDouble()],
      ]);

  static List<List<List<double>>> _rects(Pen pen) {
    const n = 40;
    return highlighterPolygons(math.min(pen.width, 28), [
      for (var i = 0; i <= n; i++)
        [
          _previewMargin + (_previewW - 2 * _previewMargin) * i / n,
          _previewH / 2 + _previewAmp * math.sin(2 * math.pi * i / n),
          0.5,
          i * 10,
        ],
    ]);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width / _previewW, size.height / _previewH);
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(
        (size.width - _previewW * s) / 2,
        (size.height - _previewH * s) / 2,
      )
      ..scale(s);
    // On paper, as it will look on a page (a highlighter multiplies).
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _previewW, _previewH),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    // A blend mode shows against grey as well, where screen/lighten would vanish.
    final blend = pen.isHighlighter || pen.tool == 'tape'
        ? 'normal'
        : brushBlend(pen.tool, pen.brush);
    if (blend != 'normal') {
      canvas.drawRect(
        const Rect.fromLTWH(_previewW / 2, 0, _previewW / 2, _previewH),
        Paint()..color = const Color(0xFF808080),
      );
      canvas.saveLayer(
        const Rect.fromLTWH(0, 0, _previewW, _previewH),
        Paint()..blendMode = BlendMode.values.byName(brushBlends[blend]!.$1),
      );
    }
    _paintStroke(canvas);
    if (blend != 'normal') canvas.restore();
  }

  void _paintStroke(Canvas canvas) {
    final st = stroke, c = cache;
    if (st != null && c != null) {
      if (brushDraw(st).grain) {
        final im = c.stampImages(st);
        if (im != null) {
          StampBatch(parseColor(pen.color), 1)
            ..add(stampsOf(st))
            ..paint(canvas, im);
          return;
        }
      }
      final gr = customGrain(st);
      if (gr != null) {
        final box = strokeBox(st);
        canvas.saveLayer(box, Paint());
        fillStroke(canvas, outlinePath(polygon), pen.color);
        applyGrain(canvas, box, gr);
        canvas.restore();
        return;
      }
    }
    fillStroke(
      canvas,
      pen.isHighlighter
          ? highlighterPath(rects)
          : outlinePath(
              polygon,
              flat: pen.tool == 'tape' || pen.tool == 'marker',
            ),
      pen.color,
      highlighter: pen.isHighlighter,
    );
  }

  @override
  bool shouldRepaint(PenPreviewPainter old) =>
      old.pen.tool != pen.tool ||
      old.pen.usePressure != pen.usePressure ||
      old.pen.color != pen.color ||
      old.pen.width != pen.width ||
      jsonEncode(old.pen.brush) != jsonEncode(pen.brush);
}

/// The preview of [pen], with its own stamp images (loaded once).
class _PenPreview extends StatefulWidget {
  const _PenPreview(this.pen);

  final Pen pen;

  @override
  State<_PenPreview> createState() => _PenPreviewState();
}

class _PenPreviewState extends State<_PenPreview> {
  final _cache = StrokePathCache();

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: PenPreviewPainter(widget.pen, cache: _cache));
}
