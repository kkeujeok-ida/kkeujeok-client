import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../model/pen.dart';
import '../model/tool_visibility.dart';
import 'pen_toolbar.dart' show puckGlyph, puckToolName;
import 'providers.dart';
import 'received.dart';

/// Settings: turn each pen kind and tool on or off (spec/tool-visibility.md).
class ToolVisibilityScreen extends ConsumerWidget {
  const ToolVisibilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final off = ref.watch(toolsOffProvider);
    final color = Theme.of(context).colorScheme.onSurface;
    Widget row(String id) {
      final on = !isToolOff(off, id);
      final last = on && !canDisable(off, id); // the only pen kind on
      return SwitchListTile(
        key: ValueKey(id),
        secondary: SizedBox.square(
          dimension: 24,
          child: Center(child: puckGlyph(id, color)),
        ),
        title: Text(puckToolName(l10n, id)),
        subtitle: last ? Text(l10n.toolVisibilityLastPen) : null,
        value: on,
        onChanged: last
            ? null
            : (v) => ref.read(toolsOffProvider.notifier).set(id, !v),
      );
    }

    final received = receivedBrushes(
      ref.watch(libraryRecordsProvider).value ?? const [],
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.toolVisibilityTitle)),
      // Built in full: 21 rows, and each stays reachable by a screen reader.
      body: SingleChildScrollView(
        child: Column(
          children: [
            for (final id in penTools) row(id),
            for (final b in received)
              SwitchListTile(
                key: ValueKey(b.id),
                secondary: SizedBox.square(
                  dimension: 24,
                  child: Center(child: ReceivedBrushIcon(b, color)),
                ),
                title: Text(b.name),
                value: !off.contains(b.id),
                onChanged: (v) =>
                    ref.read(toolsOffProvider.notifier).set(b.id, !v),
              ),
            const Divider(),
            for (final id in otherTools) row(id),
          ],
        ),
      ),
    );
  }
}
