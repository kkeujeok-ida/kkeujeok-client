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
import '../model/tool_icon.dart';
import '../model/pen_palette.dart';
import '../model/shape.dart' show shapeKinds;
import '../model/tool_visibility.dart';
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
import '../render/tool_icons.dart';
import 'library_fab.dart' show kkjShadow;
import 'pen_advanced.dart';
import 'pen_color_picker.dart';
import 'providers.dart';
import 'received.dart';
import 'split_controls.dart';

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
    this.addKey,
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
    this.laserSelected = false,
    this.laserKey,
    this.onLaser,
    this.stickySelected = false,
    this.onSticky,
    this.onImage,
    this.hidden = const {},
    this.toolsPopup = false,
    this.toolsKey,
    this.leftHanded = false,
    this.splitExtent,
  });

  /// Width of everything but the slot list: padding, grip, [+], the divider,
  /// undo, redo, eraser, lasso, text, laser, sticky and image. These never
  /// shrink or fold away.
  static const fixedWidth = 447.0;

  /// The same for the vertical bar (the [+] is 34 tall, not 48).
  static const fixedHeight = 433.0;

  /// Length of one slot along a horizontal bar (tighter than the 48 dp cell
  /// the vertical bar is wide).
  static const slotAlong = 32.0;

  /// Width of the vertical bar: one slot cell.
  static const verticalWidth = KkjLight.componentsPenSlotHitSize;

  /// How much shorter the bar is for each button left out.
  static const buttonAlong = _hit;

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
  final GlobalKey? addKey; // anchors the add-pen bubble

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

  /// [레이저]: a tap picks the tool; on the picked one the editor opens its
  /// settings. Never disabled: pointing changes nothing.
  final bool laserSelected;
  final GlobalKey? laserKey;
  final VoidCallback? onLaser;

  /// [스티커 메모]: a tap picks the tool; it has no settings. Null disables it.
  final bool stickySelected;
  final VoidCallback? onSticky;

  /// [이미지]: opens the gallery / camera choice. Null disables it.
  final VoidCallback? onImage;

  /// Tool ids (spec/tool-visibility.md) whose buttons are left out.
  final Set<String> hidden;

  /// The tools sit behind one button (`toolArea: popup`, spec/toolbar-split.md).
  final bool toolsPopup;
  final GlobalKey? toolsKey; // anchors the tool bubble and tool settings
  final bool leftHanded;

  /// Non-null: the split toolbar. [slots] are its pens (no reorder), and
  /// [SplitControls] follow the [+] in this much room.
  final double? splitExtent;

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
        !widget.fillSelected &&
        !widget.laserSelected &&
        !widget.stickySelected;
    final selected = active && i == widget.selectedSlot;
    final color = _colorName(l10n, pen);
    final width = pen.width.toStringAsFixed(1);
    final split = widget.splitExtent != null;
    final item = Semantics(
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
        if (!split && i > 0)
          CustomSemanticsAction(label: l10n.moveSlotEarlier): () =>
              widget.onMove?.call(i, i - 1),
        if (!split && i < widget.slots.length - 1)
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
        borderRadius: BorderRadius.circular(KkjLight.componentsToolbarRounded),
        child: _PenSlot(
          pen: pen,
          selected: selected,
          vertical: _v,
          fromRight: widget.fromRight,
        ),
      ),
    );
    // Split pens are rebuilt each time, so they are keyed by place.
    if (split) return KeyedSubtree(key: ValueKey(i), child: item);
    return ReorderableDelayedDragStartListener(
      key: ObjectKey(pen), // each slot is its own Pen object
      index: i,
      child: item,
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

  /// The tool buttons, on the bar or in the popup bubble ([inBubble]: no
  /// anchor keys, and a tap closes the bubble before it acts).
  List<Widget> _tools(AppLocalizations l10n, {BuildContext? inBubble}) {
    VoidCallback? tap(VoidCallback? f) => inBubble == null || f == null
        ? f
        : () {
            Navigator.of(inBubble).pop();
            f();
          };
    return [
      if (!widget.hidden.contains('eraser'))
        Builder(
          builder: (_) {
            final partial = widget.eraserMode == EraserMode.partial;
            final mode = partial
                ? l10n.eraserModePartial
                : l10n.eraserModeStroke;
            return Semantics(
              value: mode,
              child: IconButton(
                key: inBubble != null ? null : widget.eraserKey,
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
                onPressed: tap(widget.onEraser),
              ),
            );
          },
        ),
      if (!widget.hidden.contains('lasso'))
        IconButton(
          tooltip: l10n.lassoTool,
          isSelected: widget.lassoSelected,
          constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
          style: _compact.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              widget.lassoSelected ? Kk.colorAccentSoft : null,
            ),
          ),
          iconSize: _icon,
          icon: const Icon(Icons.highlight_alt),
          onPressed: tap(widget.onLasso),
        ),
      if (!widget.hidden.contains('text'))
        IconButton(
          tooltip: l10n.textTool,
          isSelected: widget.textSelected,
          constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
          style: _compact.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              widget.textSelected ? Kk.colorAccentSoft : null,
            ),
          ),
          iconSize: _icon,
          icon: const Icon(Icons.text_fields),
          onPressed: tap(widget.onText),
        ),
      if (!widget.hidden.contains('shape'))
        IconButton(
          key: inBubble != null ? null : widget.shapeKey,
          tooltip: l10n.shapeTool,
          isSelected: widget.shapeSelected,
          constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
          style: _compact.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              widget.shapeSelected ? Kk.colorAccentSoft : null,
            ),
          ),
          iconSize: _icon,
          // Each shape is filled with the toolbar face (the accent soft
          // when selected) so the one in front hides the overlap.
          icon: _ToolGlyph(
            'shapes',
            fill: widget.shapeSelected
                ? Color.alphaBlend(
                    Kk.colorAccentSoft,
                    Kk.componentsToolbarBackground,
                  )
                : Kk.componentsToolbarBackground,
          ),
          onPressed: tap(widget.onShape),
        ),
      if (!widget.hidden.contains('fill'))
        IconButton(
          key: inBubble != null ? null : widget.fillKey,
          tooltip: l10n.fillTool,
          isSelected: widget.fillSelected,
          constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
          style: _compact.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              widget.fillSelected ? Kk.colorAccentSoft : null,
            ),
          ),
          iconSize: _icon,
          icon: const Icon(Icons.format_color_fill),
          onPressed: tap(widget.onFill),
        ),
      if (!widget.hidden.contains('pick'))
        IconButton(
          key: inBubble != null ? null : widget.eyedropperKey,
          tooltip: l10n.eyedropperTool,
          isSelected: widget.eyedropperSelected,
          constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
          style: _compact.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              widget.eyedropperSelected ? Kk.colorAccentSoft : null,
            ),
          ),
          iconSize: _icon,
          icon: const Icon(Icons.colorize),
          onPressed: tap(widget.onEyedropper),
        ),
      if (!widget.hidden.contains('laser'))
        IconButton(
          key: inBubble != null ? null : widget.laserKey,
          tooltip: l10n.laserTool,
          isSelected: widget.laserSelected,
          constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
          style: _compact.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              widget.laserSelected ? Kk.colorAccentSoft : null,
            ),
          ),
          iconSize: _icon,
          icon: const Icon(Icons.flare),
          onPressed: tap(widget.onLaser),
        ),
      if (!widget.hidden.contains('sticky'))
        IconButton(
          tooltip: l10n.stickyTool,
          isSelected: widget.stickySelected,
          constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
          disabledColor: Kk.colorInkDisabled,
          style: _compact.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              widget.stickySelected ? Kk.colorAccentSoft : null,
            ),
          ),
          iconSize: _icon,
          icon: const Icon(Icons.sticky_note_2_outlined),
          onPressed: tap(widget.onSticky),
        ),
      if (!widget.hidden.contains('image'))
        IconButton(
          tooltip: l10n.imageTool,
          constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
          disabledColor: Kk.colorInkDisabled,
          iconSize: _icon,
          style: _compact,
          icon: const Icon(Icons.image_outlined),
          onPressed: tap(widget.onImage),
        ),
    ];
  }

  /// The one button that stands for the tools: a menu glyph while a pen is
  /// picked, else the picked tool's glyph.
  Widget _toolsButton(AppLocalizations l10n) {
    final w = widget;
    final partial = w.eraserMode == EraserMode.partial;
    final (String? name, Widget icon) = w.eraserSelected
        ? (
            '${l10n.eraserTool} (${partial ? l10n.eraserModePartial : l10n.eraserModeStroke})',
            _EraserIcon(partial: partial),
          )
        : w.lassoSelected
        ? (l10n.lassoTool, const Icon(Icons.highlight_alt))
        : w.textSelected
        ? (l10n.textTool, const Icon(Icons.text_fields))
        : w.shapeSelected
        ? (
            l10n.shapeTool,
            _ToolGlyph(
              'shapes',
              fill: Color.alphaBlend(
                Kk.colorAccentSoft,
                Kk.componentsToolbarBackground,
              ),
            ),
          )
        : w.fillSelected
        ? (l10n.fillTool, const Icon(Icons.format_color_fill))
        : w.eyedropperSelected
        ? (l10n.eyedropperTool, const Icon(Icons.colorize))
        : w.laserSelected
        ? (l10n.laserTool, const Icon(Icons.flare))
        : w.stickySelected
        ? (l10n.stickyTool, const Icon(Icons.sticky_note_2_outlined))
        : (null, const Icon(Icons.menu));
    return Semantics(
      value: name ?? '',
      child: IconButton(
        key: w.toolsKey,
        tooltip: l10n.toolsButton,
        isSelected: name != null,
        constraints: const BoxConstraints(minWidth: _hit, minHeight: _hit),
        style: _compact.copyWith(
          backgroundColor: WidgetStatePropertyAll(
            name != null ? Kk.colorAccentSoft : null,
          ),
        ),
        iconSize: _icon,
        icon: icon,
        onPressed: _openTools,
      ),
    );
  }

  /// Where a bubble of the button holding [key] points, read at each layout.
  PenBubbleAnchor Function() _anchorOf(GlobalKey? key) {
    var last = PenBubbleAnchor(Rect.zero, Rect.zero, vertical: _v);
    return () {
      Rect? rect(GlobalKey? key) {
        final box = key?.currentContext?.findRenderObject() as RenderBox?;
        return box != null && box.attached
            ? box.localToGlobal(Offset.zero) & box.size
            : null;
      }

      final bar = mounted ? rect(_bar) : null;
      if (bar == null) return last;
      return last = PenBubbleAnchor(rect(key) ?? bar, bar, vertical: _v);
    };
  }

  /// The bubble with every tool, a row (a column beside a vertical bar).
  void _openTools() {
    final anchor = _anchorOf(widget.toolsKey);
    final l10n = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      useSafeArea: false, // the bubble is placed in window coordinates
      builder: (dialog) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(dialog).maybePop(),
        },
        child: PenBubble(
          anchor: anchor,
          leftHanded: widget.leftHanded,
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: l10n.toolsButton,
            child: SingleChildScrollView(
              scrollDirection: _v ? Axis.vertical : Axis.horizontal,
              padding: const EdgeInsets.all(
                KkjLight.componentsToolbarPaddingInline,
              ),
              child: Flex(
                direction: _v ? Axis.vertical : Axis.horizontal,
                mainAxisSize: MainAxisSize.min,
                children: _tools(l10n, inBubble: dialog),
              ),
            ),
          ),
        ),
      ),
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
              key: widget.addKey,
              tooltip: widget.splitExtent == null
                  ? l10n.addPenSlot
                  : l10n.addPen,
              disabledColor: Kk.colorInkDisabled,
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
            if (widget.splitExtent case final extent?)
              SplitControls(vertical: v, extent: extent, anchorOf: _anchorOf),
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
            if (!widget.toolsPopup)
              ..._tools(l10n)
            else if (!otherTools.every(widget.hidden.contains))
              _toolsButton(l10n),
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
  'white' => l10n.colorWhite,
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

class _PenSlot extends ConsumerWidget {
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
  static const _nibW = 16.32;
  static const _nibH = 24.48;
  static const _rulerW = 5.44; // 8 units of the 24 x 36 glyph box at 0.68
  static const _edge = -3.0; // an unselected nib's start past the dock edge

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(userIconsProvider); // a read from Drive repaints here too
    final mine = slotBrush(
      ref.watch(libraryRecordsProvider).value ?? const [],
      pen,
    );
    final icon = penIcon(
      pen.tool,
      pen.color,
      pen.width,
      pen.brush?['texture'] as String?,
    );
    final nib = CustomPaint(
      size: const Size(_nibW, _nibH),
      painter: ToolIconPainter(
        icon.silhouette,
        Theme.of(context).colorScheme.onSurface,
        body: parseColor(icon.bodyColor),
        grain: icon.grain,
        custom: mine?.icon,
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
                    painter: ToolIconPainter('ruler', onSurface),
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
    const offset = KkjLight.componentsPenSlotSelectedOffset;
    final lift = selected ? offset : 0.0;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : KkjLight.componentsPenSlotSelectedDuration;
    const e = KkjLight.componentsPenSlotSelectedEasing;
    final curve = Cubic(e[0], e[1], e[2], e[3]);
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
      const gap = _nibH + _edge + 1;
      return SizedBox(
        width: _w,
        height: _hit,
        child: ClipRect(
          child: Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: duration,
                curve: curve,
                start: fromRight ? null : _edge + lift,
                end: fromRight ? _edge + lift : null,
                top: (_hit - nibBox) / 2 - 3,
                child: RotatedBox(
                  quarterTurns: fromRight ? 1 : 3,
                  child: nibWithRuler,
                ),
              ),
              AnimatedPositioned(
                duration: duration,
                curve: curve,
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
            // The nib hangs from the toolbar's top edge; the selected pen and
            // its number sit `selected-offset` lower.
            AnimatedPositioned(
              duration: duration,
              curve: curve,
              left: left,
              top: _edge + lift,
              child: nibWithRuler,
            ),
            AnimatedPositioned(
              duration: duration,
              curve: curve,
              left: left + nibBox + 1,
              bottom: 3 + offset - lift,
              child: number,
            ),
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

/// A 24 x 24 spec/tool-icons.md glyph in the surrounding icon color.
class _ToolGlyph extends StatelessWidget {
  const _ToolGlyph(this.id, {this.fill});

  final String id;
  final Color? fill;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(_icon),
    painter: ToolIconPainter(
      id,
      IconTheme.of(context).color ?? Colors.black,
      face: fill,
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
      painter: ToolIconPainter(partial ? 'eraser-partial' : 'eraser', color),
    );
  }
}

const _cell = 48.0;

/// One line: label | value | slider | < > (spec/brush.md "Basic settings
/// rows"); the values line up in one column. Also the eraser's size row.
class PenSliderRow extends StatelessWidget {
  const PenSliderRow({
    super.key,
    required this.name,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.onStep,
    this.decTip,
    this.incTip,
  });

  final String name;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final void Function(int) onStep;
  final String? decTip;
  final String? incTip;

  @override
  Widget build(BuildContext context) {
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

    return Row(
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
  }
}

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
    this.split = false,
  });

  final int index;

  /// A split pen: color, width and opacity are on the toolbar, not here. Open
  /// it under a [SplitPenSlotsNotifier] override.
  final bool split;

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
    final off = ref.watch(toolsOffProvider);
    final kindsOn = enabledPens(off);
    // A brush of a kind that is off would hide the slot, like a preset.
    final records = ref.watch(libraryRecordsProvider).value ?? const [];
    final mine = isShape ? null : slotBrush(records, pen);
    final received = [
      for (final b in receivedBrushes(records))
        if (!off.contains(b.id) && kindsOn.contains(b.preset.tool)) b,
    ];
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

    Widget switchButton(String tool, String text) => _KindButton(
      tool: tool,
      label: text,
      active: mine == null && pen.tool == tool,
      onTap: () => notifier.setTool(i, tool),
    );

    // Icon only, like the kinds; the name is semantics.
    Widget receivedButton(ReceivedBrush b) {
      final active = mine?.id == b.id;
      void pickIt() => notifier.pickReceived(i, b.preset);
      return Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: active,
        label: b.name,
        onTap: pickIt,
        excludeSemantics: true,
        child: Tooltip(
          message: b.name,
          child: InkWell(
            borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
            onTap: pickIt,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: active ? Kk.colorAccentSoft : null,
                borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
              ),
              child: SizedBox(
                width: _cell,
                height: _cell,
                child: Center(
                  child: ReceivedBrushIcon(b, theme.colorScheme.onSurface),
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
                  painter: ToolIconPainter(
                    'shape-$k',
                    theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final tex = brushResolve(pen.tool, pen.brush);
    void setBrush(Map<String, Object?> patch) {
      final b = patchBrush(pen.tool, pen.brush, patch);
      isShape ? shapeNotifier.setBrush(b) : notifier.setBrush(i, b);
    }

    void del() => Navigator.of(context).pop(true);
    final deleteLabel = widget.split ? l10n.deletePen : l10n.deletePenSlot;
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
                        for (final k in _kindRow1.where(kindsOn.contains))
                          switchButton(k, _kindName(l10n, k)),
                    ],
                  ),
                ),
                if (!isShape)
                  Row(
                    children: [
                      for (final k in _kindRow2.where(kindsOn.contains))
                        switchButton(k, _kindName(l10n, k)),
                    ],
                  ),
                if (!isShape && received.isNotEmpty)
                  Wrap(
                    spacing: KkjTokens.spacing2,
                    children: [for (final b in received) receivedButton(b)],
                  ),
                const SizedBox(height: KkjTokens.spacing3),
                Row(
                  children: [
                    if (!isShape)
                      Semantics(
                        header: true,
                        child: Text(
                          mine?.name ?? _kindName(l10n, pen.tool),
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
                if (!widget.split) ...[
                  PenSliderRow(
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
                    PenSliderRow(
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
                      label: deleteLabel,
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
                                deleteLabel,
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

/// One icon button of a pen kind row (icon only; the name is semantics).
class _KindButton extends StatelessWidget {
  const _KindButton({
    required this.tool,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String tool, label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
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
          constraints: const BoxConstraints(minHeight: _cell),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: active ? Kk.colorAccentSoft : null,
              borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
            ),
            child: Center(
              child: CustomPaint(
                size: const Size(14.4, 21.6),
                painter: ToolIconPainter(
                  penIcon(tool, '#000000', 1).silhouette,
                  Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The split toolbar's [+] bubble (spec/toolbar-split.md): the kind icons, the
/// picked kind's name and [Add]. Pops the kind.
class AddPenDialog extends ConsumerStatefulWidget {
  const AddPenDialog({super.key, this.anchor});

  final PenBubbleAnchor Function()? anchor;

  @override
  ConsumerState<AddPenDialog> createState() => _AddPenDialogState();
}

class _AddPenDialogState extends ConsumerState<AddPenDialog> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final on = enabledPens(ref.watch(toolsOffProvider));
    final kind = on.contains(_picked) ? _picked! : on.first;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: PenBubble(
        anchor: widget.anchor,
        leftHanded: ref.watch(leftHandedProvider),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: l10n.addPen,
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
                    child: Column(
                      children: [
                        for (final row in [_kindRow1, _kindRow2])
                          Row(
                            children: [
                              for (final k in row.where(on.contains))
                                _KindButton(
                                  tool: k,
                                  label: _kindName(l10n, k),
                                  active: k == kind,
                                  onTap: () => setState(() => _picked = k),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KkjTokens.spacing3),
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _kindName(l10n, kind),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(kind),
                        child: Text(l10n.addPenConfirm),
                      ),
                    ],
                  ),
                ],
              ),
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

/// A fixed list of colors drawn as the pen palette's cells.
class PenSwatches extends StatelessWidget {
  const PenSwatches({
    super.key,
    required this.colors,
    required this.onPick,
    this.onCustom,
  });

  /// Adds the rainbow custom-color cell after the colors.
  final VoidCallback? onCustom;

  /// (label, `#rrggbb`, selected)
  final List<(String, String, bool)> colors;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    children: [
      for (final (label, hex, selected) in colors)
        _ColorCell(
          hex: hex,
          label: label,
          selected: selected,
          onTap: () => onPick(hex),
          corners: _corners(0, 0),
        ),
      if (onCustom case final custom?)
        _ColorCell(
          label: AppLocalizations.of(context).colorCustom,
          selected: false,
          onTap: custom,
          corners: _corners(0, 0),
        ),
    ],
  );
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

/// Name of a pen kind or a tool.
String puckToolName(AppLocalizations l10n, String tool) => switch (tool) {
  'eraser' => l10n.eraserTool,
  'shape' => l10n.shapeTool,
  'fill' => l10n.fillTool,
  'pick' => l10n.eyedropperTool,
  'lasso' => l10n.lassoTool,
  'text' => l10n.textTool,
  'image' => l10n.imageTool,
  'laser' => l10n.laserTool,
  'sticky' => l10n.stickyTool,
  _ => _kindName(l10n, tool),
};

/// The 24 dp glyph of a puck [tool] (see [puckToolName]) in [color]: the
/// outline only, so it reads on any fill (spec/toolbar-draw.md "Look").
Widget puckGlyph(String tool, Color color, [ToolIcon? custom]) {
  Widget paint(String id) => CustomPaint(
    size: const Size.square(24),
    painter: ToolIconPainter(id, color),
  );
  return switch (tool) {
    'eraser' => paint('eraser'),
    'shape' => paint('shapes'),
    'fill' => Icon(Icons.format_color_fill, size: 24, color: color),
    'pick' => Icon(Icons.colorize, size: 24, color: color),
    'lasso' => Icon(Icons.highlight_alt, size: 24, color: color),
    'text' => Icon(Icons.text_fields, size: 24, color: color),
    'image' => Icon(Icons.image_outlined, size: 24, color: color),
    'laser' => Icon(Icons.flare, size: 24, color: color),
    'sticky' => Icon(Icons.sticky_note_2_outlined, size: 24, color: color),
    _ => CustomPaint(
      size: const Size(24 * 24 / 36, 24),
      painter: ToolIconPainter(
        penIcon(tool, '#000000', 1).silhouette,
        color,
        custom: custom,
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
