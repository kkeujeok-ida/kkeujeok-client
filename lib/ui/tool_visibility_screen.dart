import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../model/pen.dart';
import '../model/tool_visibility.dart';
import '../model/toolbar_options.dart';
import 'pen_toolbar.dart' show puckGlyph, puckToolName;
import 'providers.dart';
import 'received.dart';

/// The editor's ⋯ menu: the same switches in a small panel at the top corner
/// of the more button ([left] for left-handed), the note still visible.
Future<void> showToolVisibilityPanel(
  BuildContext context, {
  required bool left,
}) => showDialog<void>(
  context: context,
  barrierColor: Colors.transparent,
  builder: (context) => SafeArea(
    child: Align(
      alignment: left ? Alignment.topLeft : Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 56, 8, 8),
        child: SizedBox(
          width: 280,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: AppLocalizations.of(context).toolVisibilityTitle,
              child: const SingleChildScrollView(
                child: Column(
                  children: [_ToolAreaChoice(), ToolVisibilityList()],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The current toolbar style's tool area, the same value as in settings.
class _ToolAreaChoice extends ConsumerWidget {
  const _ToolAreaChoice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        segments: [
          ButtonSegment(value: 'inline', label: Text(l10n.toolAreaInline)),
          ButtonSegment(value: 'popup', label: Text(l10n.toolAreaPopup)),
        ],
        selected: {toolAreaOf(ref.watch(toolbarOptionsProvider))},
        onSelectionChanged: (v) =>
            ref.read(toolbarOptionsProvider.notifier).setToolArea(v.first),
      ),
    );
  }
}

/// Settings: turn each pen kind and tool on or off (spec/tool-visibility.md).
class ToolVisibilityScreen extends StatelessWidget {
  const ToolVisibilityScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(AppLocalizations.of(context).toolVisibilityTitle),
    ),
    // Built in full: 21 rows, and each stays reachable by a screen reader.
    body: const SingleChildScrollView(child: ToolVisibilityList()),
  );
}

class ToolVisibilityList extends ConsumerWidget {
  const ToolVisibilityList({super.key});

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

    return Column(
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
            onChanged: (v) => ref.read(toolsOffProvider.notifier).set(b.id, !v),
          ),
        const Divider(),
        for (final id in otherTools) row(id),
      ],
    );
  }
}
