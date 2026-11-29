import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/pen.dart';
import 'pen_color_picker.dart';
import 'pen_toolbar.dart'
    show PenBubble, PenBubbleAnchor, PenSwatches, penColorName;
import 'providers.dart';

/// A sticky's ⋯ bubble: its color and delete. A color is applied at once and
/// the bubble stays; delete asks nothing (undo brings the sticky back).
class StickyDialog extends ConsumerStatefulWidget {
  const StickyDialog({
    super.key,
    required this.color,
    required this.onColor,
    required this.onDelete,
    this.anchor,
  });

  final String color;

  /// False when the color was not applied.
  final bool Function(String color) onColor;
  final VoidCallback onDelete;
  final PenBubbleAnchor Function()? anchor;

  @override
  ConsumerState<StickyDialog> createState() => _StickyDialogState();
}

class _StickyDialogState extends ConsumerState<StickyDialog> {
  late String _color = widget.color;

  void _pick(String c) {
    if (c != _color && widget.onColor(c)) setState(() => _color = c);
  }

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
        leftHanded: ref.watch(leftHandedProvider),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Padding(
            padding: const EdgeInsets.all(KkjLight.componentsPopoverPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: KkjTokens.spacing3,
              children: [
                PenSwatches(
                  colors: [
                    for (final hex in ref.watch(penPaletteProvider)['sticky']!)
                      (
                        colorNameKeyFor(hex) == 'custom'
                            ? l10n.customColorSlotLabel(hex.toUpperCase())
                            : penColorName(l10n, colorNameKeyFor(hex)),
                        hex,
                        _color == hex,
                      ),
                  ],
                  onPick: _pick,
                  onCustom: () async {
                    final hex = await showPenColorPicker(context, _color);
                    if (hex != null && mounted) _pick(hex.toLowerCase());
                  },
                ),
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l10n.stickyDelete),
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onDelete();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
