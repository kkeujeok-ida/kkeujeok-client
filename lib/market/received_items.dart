// Story 65.7: the received items on this device and their removal (spec/
// market.md "Library record"). Local records only: no server call.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/user_icon.dart';
import '../ui/tool_icons_screen.dart' show IconPreview;
import '../ui/custom_assets.dart' show UserImage;
import '../ui/kk.dart';
import '../ui/providers.dart';
import '../ui/received.dart';
import '../ui/snack.dart';
import 'my_products.dart';

const _hit = Size(0, KkjTokens.spacingHitMinAndroid);

/// The paper or cover image; a brush's icon.
Widget _picture(BuildContext context, Map<String, Object?> record) {
  if (record['kind'] == 'diary') {
    return const Center(child: Icon(Icons.menu_book_outlined));
  }
  if (record['kind'] == 'iconpack') {
    // The first icon that may be drawn stands for the pack.
    final first = iconCatalog(const [], [record]).firstOrNull;
    return Center(
      child: first == null
          ? const Icon(Icons.category_outlined)
          : IconPreview(first.icon),
    );
  }
  if (record['kind'] != 'brush') {
    return UserImage((record['assets'] as List).first as String);
  }
  final color = Theme.of(context).colorScheme.onSurface;
  final brush = receivedBrushes([record]).firstOrNull;
  return Center(
    // No icon of its own for a tool this app does not know.
    child: brush == null
        ? Icon(Icons.brush_outlined, color: color)
        : ReceivedBrushIcon(brush, color),
  );
}

class _NewNoteButton extends ConsumerStatefulWidget {
  const _NewNoteButton(this.record);

  final Map<String, Object?> record;

  @override
  ConsumerState<_NewNoteButton> createState() => _NewNoteButtonState();
}

class _NewNoteButtonState extends ConsumerState<_NewNoteButton> {
  bool _busy = false;

  Future<void> _create() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final library = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(libraryProvider.notifier);
    setState(() => _busy = true);
    var text = l.marketFailed;
    try {
      text = await library.createFromDiary(widget.record)
          ? l.marketDiaryCreated
          : l.marketDiaryNoFile;
    } catch (_) {}
    messenger.showSnackBar(appSnackBar(content: Text(text)));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FilledButton(
      style: FilledButton.styleFrom(minimumSize: _hit),
      onPressed: _busy ? null : _create,
      child: Text(_busy ? l.marketDiaryCreating : l.marketDiaryNewNote),
    );
  }
}

class ReceivedItemsScreen extends ConsumerWidget {
  const ReceivedItemsScreen({super.key});

  Future<void> _open(BuildContext context, Map<String, Object?> record) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialog) => MarketPopup(
        title: record['name'] as String,
        gallery: marketFrame(_picture(dialog, record)),
        info: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(marketKindName(l, record['kind'] as String)),
            const SizedBox(height: KkjTokens.spacing4),
            if (record['kind'] == 'diary') ...[
              _NewNoteButton(record),
              const SizedBox(height: KkjTokens.spacing2),
            ],
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: _hit),
              onPressed: () async {
                final navigator = Navigator.of(dialog);
                if (await _confirm(dialog)) navigator.pop(true);
              },
              child: Text(l.marketRemove),
            ),
          ],
        ),
      ),
    );
    if (remove != true) return;
    final id = record['productId'] as String;
    try {
      await container.read(librarySyncProvider).remove(id);
      // A brush received again starts enabled.
      if (record['kind'] == 'brush') {
        container.read(toolsOffProvider.notifier).set(id, false);
      }
      container.invalidate(libraryRecordsProvider);
    } catch (_) {
      messenger.showSnackBar(appSnackBar(content: Text(l.marketFailed)));
    }
  }

  Future<bool> _confirm(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        content: Text(l.marketRemoveBody),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: _hit),
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: _hit,
              backgroundColor: Kk.componentsButtonDestructiveBackground,
              foregroundColor: Kk.componentsButtonDestructiveText,
            ),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l.marketRemove),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final records = ref.watch(libraryRecordsProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(l.marketReceivedItems)),
      body: SafeArea(
        child: records == null
            ? const SizedBox.shrink()
            : records.isEmpty
            ? Center(child: Text(l.marketReceivedEmpty))
            : LayoutBuilder(builder: (_, c) => _grid(records, c.maxWidth)),
      ),
    );
  }

  Widget _grid(List<Map<String, Object?>> records, double width) {
    const gap = KkjTokens.spacing5;
    final columns = marketColumns(width - 2 * KkjTokens.spacing4);
    return ListView.builder(
      padding: const EdgeInsets.all(KkjTokens.spacing4),
      itemCount: (records.length + columns - 1) ~/ columns,
      itemBuilder: (context, row) {
        final cells = records.skip(row * columns).take(columns).toList();
        return Padding(
          padding: const EdgeInsets.only(bottom: gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < columns; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(
                  child: i < cells.length
                      ? _card(context, cells[i])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _card(BuildContext context, Map<String, Object?> record) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = record['name'] as String;
    final kind = marketKindName(l, record['kind'] as String);
    void open() => unawaited(_open(context, record));
    return Semantics(
      key: ValueKey(record['productId']),
      button: true,
      container: true,
      excludeSemantics: true,
      label: '$name, $kind',
      onTap: open,
      child: InkWell(
        borderRadius: BorderRadius.circular(KkjTokens.roundedMd),
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            marketFrame(_picture(context, record)),
            const SizedBox(height: KkjTokens.spacing1),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
            ),
            Text(
              kind,
              style: theme.textTheme.bodySmall?.copyWith(
                color: Kk.colorInkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
