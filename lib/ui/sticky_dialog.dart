import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/sticky.dart';
import 'kk.dart';
import 'pen_toolbar.dart' show PenBubble, PenBubbleAnchor, penColorName;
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (name, value) in stickyColors)
                      Semantics(
                        button: true,
                        inMutuallyExclusiveGroup: true,
                        checked: _color == value,
                        label: penColorName(l10n, name),
                        onTap: () => _pick(value),
                        excludeSemantics: true,
                        child: InkResponse(
                          onTap: () => _pick(value),
                          child: SizedBox.square(
                            dimension: 48,
                            child: Center(
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(
                                    0xFF000000 |
                                        int.parse(
                                          value.substring(1),
                                          radix: 16,
                                        ),
                                  ),
                                  border: Border.all(
                                    color: Kk.colorBorderControl,
                                  ),
                                ),
                                child: _color == value
                                    ? const Icon(
                                        Icons.check,
                                        size: 20,
                                        color: Colors.black87,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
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
