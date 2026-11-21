import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import 'kk.dart';
import 'pen_color_picker.dart';
import 'pen_toolbar.dart' show PenBubble, PenBubbleAnchor;

/// Largest gap (px) the paint bucket closes; spec/fill.md leaves N to the client.
const fillGapMax = 8;

/// Paint bucket options popover (a speech bubble like the eraser's): tolerance
/// and gap closing. The sliders keep their values in the caller.
class FillDialog extends StatefulWidget {
  const FillDialog({
    super.key,
    required this.tolerance,
    required this.gap,
    required this.onChanged,
    this.allVisible = false,
    this.onSource,
    this.leftHanded = false,
    this.anchor,
    this.color,
    this.colors = const [],
    this.onColor,
  });

  final int tolerance, gap;

  /// The bucket's own color (spec/fill.md), the colors offered and the pick.
  final String? color;
  final List<String> colors;
  final ValueChanged<String>? onColor;

  /// Region source (Story 37.10): all visible layers, or the active layer.
  final bool allVisible;
  final ValueChanged<bool>? onSource;
  final void Function(int tolerance, int gap) onChanged;
  final bool leftHanded;
  final PenBubbleAnchor Function()? anchor;

  @override
  State<FillDialog> createState() => _FillDialogState();
}

class _FillDialogState extends State<FillDialog> {
  late int _tol = widget.tolerance, _gap = widget.gap;
  late bool _all = widget.allVisible;
  late String? _color = widget.color;

  void _pickColor(String hex) {
    setState(() => _color = hex);
    widget.onColor?.call(hex);
  }

  Widget _swatch(String hex) => Semantics(
    button: true,
    selected: _color == hex,
    label: hex.toUpperCase(),
    excludeSemantics: true,
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: () => _pickColor(hex),
      child: Container(
        width: KkjTokens.spacingHitMinAndroid,
        height: KkjTokens.spacingHitMinAndroid,
        alignment: Alignment.center,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color(int.parse('ff${hex.substring(1)}', radix: 16)),
            border: Border.all(
              color: _color == hex ? Kk.colorAccent : Kk.colorBorderControl,
              width: _color == hex ? 3 : 1,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _row(String label, int value, int max, void Function(int) set) => Row(
    children: [
      SizedBox(width: 72, child: Text(label)),
      Expanded(
        child: Slider(
          value: value.toDouble(),
          min: 0,
          max: max.toDouble(),
          divisions: max,
          label: '$value',
          semanticFormatterCallback: (v) => '${v.round()}',
          onChanged: (v) {
            setState(() => set(v.round()));
            widget.onChanged(_tol, _gap);
          },
        ),
      ),
      SizedBox(width: 32, child: Text('$value', textAlign: TextAlign.end)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: PenBubble(
        anchor: widget.anchor,
        leftHanded: widget.leftHanded,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Padding(
            padding: const EdgeInsets.all(KkjLight.componentsPopoverPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.fillOptionsTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: KkjTokens.spacing2),
                if (widget.onColor != null) ...[
                  Text(
                    l10n.fillColor,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Wrap(
                    children: [
                      for (final hex in widget.colors) _swatch(hex),
                      Semantics(
                        button: true,
                        label: l10n.colorCustom,
                        excludeSemantics: true,
                        child: IconButton(
                          tooltip: l10n.colorCustom,
                          icon: const Icon(Icons.palette_outlined),
                          constraints: const BoxConstraints(
                            minWidth: KkjTokens.spacingHitMinAndroid,
                            minHeight: KkjTokens.spacingHitMinAndroid,
                          ),
                          onPressed: () async {
                            final hex = await showPenColorPicker(
                              context,
                              _color ?? '#000000',
                            );
                            if (hex != null && mounted) {
                              _pickColor(hex.toLowerCase());
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                _row(l10n.fillTolerance, _tol, 255, (v) => _tol = v),
                _row(l10n.fillGap, _gap, fillGapMax, (v) => _gap = v),
                if (widget.onSource != null) ...[
                  const SizedBox(height: KkjTokens.spacing2),
                  Semantics(
                    container: true,
                    label: l10n.fillSource,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(l10n.fillSourceLayer),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(l10n.fillSourceAll),
                        ),
                      ],
                      selected: {_all},
                      onSelectionChanged: (s) {
                        setState(() => _all = s.first);
                        widget.onSource!(_all);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
