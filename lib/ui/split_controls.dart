import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/brush.dart';
import '../model/pen.dart';
import '../model/pen_palette.dart';
import '../render/page_painter.dart' show parseColor;
import 'kk.dart';
import 'pen_color_picker.dart';
import 'pen_toolbar.dart';
import 'providers.dart';

const _cell = 34.0, _percentAlong = 44.0;
const _dividerAlong = 2 * KkjLight.componentsToolbarGroupGap + 1;

/// Color cells, width cells and opacity of the current split pen
/// (spec/toolbar-split.md), in place of the slot [+].
class SplitControls extends ConsumerStatefulWidget {
  const SplitControls({
    super.key,
    required this.vertical,
    required this.extent,
    required this.anchorOf,
  });

  final bool vertical;

  /// Room along the bar; longer content scrolls.
  final double extent;

  /// The bubble anchor of the button holding [key].
  final PenBubbleAnchor Function() Function(GlobalKey key) anchorOf;

  /// Natural length along the bar with [colors] color cells.
  static double along(int colors) =>
      (colors + 4) * _cell + _percentAlong + 2 * _dividerAlong;

  @override
  ConsumerState<SplitControls> createState() => _SplitControlsState();
}

class _SplitControlsState extends ConsumerState<SplitControls> {
  // Held here: a new key per build would remount the button (focus, anchor).
  final _widthKeys = [GlobalKey(), GlobalKey(), GlobalKey()];
  final _opacityKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final SplitControls(:vertical, :extent, :anchorOf) = widget;
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(splitPensProvider);
    final map = (state['pens'] as List)[state['selected'] as int] as Map;
    final tool = map['tool'] as String;
    final color = map['color'] as String;
    final family = paletteFamily(tool);
    final colors = ((state['colors'] as Map)[family] as List).cast<String>();
    final widths = (map['widths'] as List).cast<num>();
    final widthIndex = map['widthIndex'] as int;
    final notifier = ref.read(splitPensProvider.notifier);
    final canFade = family == 'pen';
    final percent =
        '${(brushResolve(tool, map['brush']).opacity * 100).round()}%';

    // Read now: the toolbar may be gone (keyboard) when a picker returns.
    final used = ref.read(recentPenColorsProvider.notifier).useColor;

    Future<void> editColor(int i) async {
      final hex = await showPenColorPicker(
        context,
        colors[i],
        canDelete: colors.length > 1,
      );
      if (hex == null) return;
      if (hex.isEmpty) {
        notifier.apply({'type': 'deleteColor', 'index': i});
        return;
      }
      notifier.apply({'type': 'editColor', 'index': i, 'color': hex});
      used(hex);
    }

    Future<void> addColor() async {
      final hex = await showPenColorPicker(context, color);
      if (hex == null) return;
      notifier.apply({'type': 'addColor', 'color': hex});
      used(hex);
    }

    Widget button({
      required String label,
      required Widget child,
      required VoidCallback? onTap,
      bool? selected,
      double along = _cell,
      Key? key,
    }) => Semantics(
      key: key,
      button: true,
      enabled: onTap != null,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
        child: SizedBox(
          width: vertical ? _cell : along,
          height: vertical ? along : _cell,
          child: Center(child: child),
        ),
      ),
    );

    Widget divider() => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: vertical ? 0 : KkjLight.componentsToolbarGroupGap,
        vertical: vertical ? KkjLight.componentsToolbarGroupGap : 0,
      ),
      child: SizedBox(
        width: vertical ? 18 : 1,
        height: vertical ? 1 : 18,
        child: ColoredBox(color: Kk.colorBorderHairline),
      ),
    );

    String colorName(String hex) {
      final key = colorNameKeyFor(hex);
      return key == 'custom' ? hex.toUpperCase() : penColorName(l10n, key);
    }

    Widget colorCell(int i) {
      final on = colors[i] == color;
      return button(
        label: l10n.splitColorLabel(colorName(colors[i])),
        selected: on,
        onTap: on
            ? () => editColor(i)
            : () => notifier.apply({'type': 'selectColor', 'index': i}),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: 2,
              color: on
                  ? Kk.componentsPenSlotSelectedIndicator
                  : Colors.transparent,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: parseColor(colors[i]),
                border: Border.all(color: Kk.colorBorderControl),
              ),
              child: const SizedBox.square(dimension: 20),
            ),
          ),
        ),
      );
    }

    Widget widthCell(int i) {
      final on = i == widthIndex;
      final key = _widthKeys[i];
      final w = widths[i].toDouble();
      return button(
        key: key,
        label: l10n.splitWidthLabel(w.toStringAsFixed(1)),
        selected: on,
        onTap: on
            ? () => _bubble(
                context,
                anchorOf(key),
                l10n.brushWidth,
                (ref) => _WidthEditor(ref),
              )
            : () => notifier.apply({'type': 'selectWidth', 'index': i}),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: on ? Kk.colorAccentSoft : null,
            borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
          ),
          child: SizedBox.square(
            dimension: 30,
            child: Center(
              child: Container(
                width: 22,
                height: (canFade ? w * 2 : w).clamp(2, 20),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurface,
                  borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: vertical
          ? BoxConstraints(maxHeight: extent)
          : BoxConstraints(maxWidth: extent),
      child: SingleChildScrollView(
        scrollDirection: vertical ? Axis.vertical : Axis.horizontal,
        child: Flex(
          direction: vertical ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          children: [
            divider(),
            for (var i = 0; i < colors.length; i++) colorCell(i),
            button(
              label: l10n.splitAddColor,
              onTap: colors.length < 8 ? addColor : null,
              child: Icon(
                Icons.add_circle_outline,
                size: 22,
                color: colors.length < 8
                    ? Kk.componentsPenSlotAddIcon
                    : Kk.colorInkDisabled,
              ),
            ),
            divider(),
            for (var i = 0; i < 3; i++) widthCell(i),
            button(
              key: _opacityKey,
              along: _percentAlong,
              label: l10n.splitOpacityLabel(percent),
              onTap: canFade
                  ? () => _bubble(
                      context,
                      anchorOf(_opacityKey),
                      l10n.brushOpacity,
                      (ref) => _OpacitySlider(ref),
                    )
                  : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  percent,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: canFade ? null : Kk.colorInkDisabled),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A value editor in the pen bubble, pointing at its button.
  void _bubble(
    BuildContext context,
    PenBubbleAnchor Function() anchor,
    String label,
    Widget Function(WidgetRef ref) body,
  ) {
    showDialog<void>(
      context: context,
      useSafeArea: false, // the bubble is placed in window coordinates
      builder: (dialog) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(dialog).maybePop(),
        },
        child: Consumer(
          builder: (_, ref, _) => PenBubble(
            anchor: anchor,
            leftHanded: ref.watch(leftHandedProvider),
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: label,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Padding(
                  padding: const EdgeInsets.all(
                    KkjLight.componentsPopoverPadding,
                  ),
                  child: body(ref),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Map _current(WidgetRef ref) {
  final state = ref.watch(splitPensProvider);
  return (state['pens'] as List)[state['selected'] as int] as Map;
}

class _WidthEditor extends StatelessWidget {
  const _WidthEditor(this.ref);

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final pen = _current(ref);
    final (lo, hi) = penWidthRange(pen['tool'] as String);
    final w = (pen['width'] as num).toDouble();
    void set(double v) => ref.read(splitPensProvider.notifier).apply({
      'type': 'editWidth',
      'value': v,
    });
    return PenSliderRow(
      name: AppLocalizations.of(context).brushWidth,
      valueText: w.toStringAsFixed(1),
      value: w,
      min: lo,
      max: hi,
      divisions: ((hi - lo) * 10).round(),
      onChanged: set,
      onStep: (d) => set(w + d / 10),
    );
  }
}

class _OpacitySlider extends StatelessWidget {
  const _OpacitySlider(this.ref);

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final pen = _current(ref);
    final v = brushResolve(pen['tool'], pen['brush']).opacity.clamp(0.05, 1.0);
    return SizedBox(
      width: 240,
      // A bare Slider takes all the height the bubble offers.
      height: kMinInteractiveDimension,
      child: Slider(
        value: v,
        min: 0.05,
        max: 1,
        divisions: 95,
        label: '${(v * 100).round()}%',
        semanticFormatterCallback: (x) =>
            '${AppLocalizations.of(context).brushOpacity} ${(x * 100).round()}%',
        onChanged: (x) => ref.read(splitPensProvider.notifier).apply({
          'type': 'setOpacity',
          'value': x,
        }),
      ),
    );
  }
}
