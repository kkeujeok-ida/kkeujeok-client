import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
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
    this.leftHanded = false,
    this.anchor,
  });

  final int tolerance, gap;
  final void Function(int tolerance, int gap) onChanged;
  final bool leftHanded;
  final PenBubbleAnchor Function()? anchor;

  @override
  State<FillDialog> createState() => _FillDialogState();
}

class _FillDialogState extends State<FillDialog> {
  late int _tol = widget.tolerance, _gap = widget.gap;

  Widget _row(String label, int value, int max, void Function(int) set) =>
      Row(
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
          SizedBox(
            width: 32,
            child: Text('$value', textAlign: TextAlign.end),
          ),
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
                _row(l10n.fillTolerance, _tol, 255, (v) => _tol = v),
                _row(l10n.fillGap, _gap, fillGapMax, (v) => _gap = v),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
