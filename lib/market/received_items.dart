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
import 'api.dart';
import 'my_products.dart';
import 'receive.dart';

const _hit = Size(0, KkjTokens.spacingHitMinAndroid);

/// Receives (or with [update] rewrites) [card] and tells the app about it.
Future<void> receiveInto(
  ProviderContainer container,
  MarketApi api,
  MarketCard card, {
  bool update = false,
}) async {
  final record = await receiveProduct(
    api,
    card,
    assets: container.read(assetStoreProvider),
    library: container.read(libraryStoreProvider),
    adoptAccount: container.read(adoptAccountProvider),
    account: () => container.read(authGatewayProvider).account?.sub,
    update: update,
  );
  for (final h in record['assets'] as List) {
    container.read(assetSyncProvider).markLocal(h as String);
  }
  // A brush turned off before a removal elsewhere starts enabled again.
  if (!update && card.kind == 'brush') {
    container.read(toolsOffProvider.notifier).set(card.productId, false);
  }
  container.invalidate(libraryRecordsProvider);
  final flushed = container.read(librarySyncProvider).flush();
  // An update of an item removed elsewhere takes the record away.
  unawaited(
    update
        ? flushed.then((_) => container.invalidate(libraryRecordsProvider))
        : flushed,
  );
}

/// The server versions answered, and the updates running now.
typedef ProductUpdates = ({Map<String, int> latest, Set<String> busy});

class ProductUpdatesNotifier extends Notifier<ProductUpdates> {
  @override
  ProductUpdates build() => (latest: const {}, busy: const {});

  /// `GET /v1/versions` in chunks of 100. A failure offers nothing.
  Future<void> check(MarketApi api, List<String> ids) async {
    state = (
      latest: {...state.latest}..removeWhere((id, _) => ids.contains(id)),
      busy: state.busy,
    );
    try {
      for (var i = 0; i < ids.length; i += 100) {
        final found = await api.versions(ids.skip(i).take(100).toList());
        if (!ref.mounted) return;
        state = (latest: {...state.latest, ...found}, busy: state.busy);
      }
    } on MarketException catch (_) {}
  }

  void busy(String id, bool on) => state = (
    latest: state.latest,
    busy: on ? {...state.busy, id} : ({...state.busy}..remove(id)),
  );
}

final productUpdatesProvider =
    NotifierProvider<ProductUpdatesNotifier, ProductUpdates>(
      ProductUpdatesNotifier.new,
    );

/// The new-version mark and [update] button of a received item; nothing when
/// the server has no greater version than the record.
class ProductUpdate extends ConsumerStatefulWidget {
  const ProductUpdate({
    super.key,
    required this.api,
    required this.productId,
    this.onError,
  });

  final MarketApi api;
  final String productId;

  /// True: the caller handled the error.
  final bool Function(MarketException)? onError;

  @override
  ConsumerState<ProductUpdate> createState() => _ProductUpdateState();
}

class _ProductUpdateState extends ConsumerState<ProductUpdate> {
  String? _error;
  bool _signedOut = false;

  Future<void> _signIn() async {
    var ok = false;
    try {
      ok = await widget.api.signIn();
    } on MarketException catch (_) {}
    if (!mounted || !ok) return;
    setState(() {
      _error = null;
      _signedOut = false;
    });
  }

  Future<void> _update() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final updates = container.read(productUpdatesProvider.notifier);
    final id = widget.productId;
    setState(() {
      _error = null;
      _signedOut = false;
    });
    updates.busy(id, true);
    try {
      final card = (await widget.api.detail(id)).card;
      await receiveInto(container, widget.api, card, update: true);
      messenger.showSnackBar(appSnackBar(content: Text(l.marketUpdated)));
    } on MarketException catch (e) {
      final text = switch (e.code) {
        'offline' => l.marketOffline,
        'invalidFile' => l.marketReceiveInvalid,
        'notFound' => l.marketErrorNotFound,
        'unauthorized' => l.marketSignInAgain,
        _ => l.marketUpdateFailed,
      };
      if (!mounted) {
        messenger.showSnackBar(appSnackBar(content: Text(text)));
      } else if (widget.onError?.call(e) != true) {
        setState(() {
          _error = text;
          _signedOut = e.code == 'unauthorized';
        });
      }
    } finally {
      updates.busy(id, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final updates = ref.watch(productUpdatesProvider);
    final record = ref
        .watch(libraryRecordsProvider)
        .value
        ?.where((r) => r['productId'] == widget.productId)
        .firstOrNull;
    if (record == null ||
        (updates.latest[widget.productId] ?? 0) <= (record['version'] as num)) {
      return const SizedBox.shrink();
    }
    final busy = updates.busy.contains(widget.productId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.marketNewVersion, style: theme.textTheme.labelMedium),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: _hit),
          onPressed: busy ? null : _update,
          child: Text(busy ? l.marketUpdating : l.marketUpdate),
        ),
        if (_error case final text?)
          Semantics(
            liveRegion: true,
            container: true,
            child: Text(text, style: TextStyle(color: theme.colorScheme.error)),
          ),
        if (_signedOut)
          TextButton(
            style: TextButton.styleFrom(minimumSize: _hit),
            onPressed: _signIn,
            child: Text(l.signInWithGoogle),
          ),
        const SizedBox(height: KkjTokens.spacing2),
      ],
    );
  }
}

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

class ReceivedItemsScreen extends ConsumerStatefulWidget {
  const ReceivedItemsScreen({super.key, this.api});

  /// For new versions; without it nothing is asked.
  final MarketApi? api;

  @override
  ConsumerState<ReceivedItemsScreen> createState() =>
      _ReceivedItemsScreenState();
}

class _ReceivedItemsScreenState extends ConsumerState<ReceivedItemsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(_check());
  }

  /// Runs behind the list: it never waits for the server.
  Future<void> _check() async {
    final api = widget.api;
    if (api == null) return;
    final records = (await ref.read(libraryStoreProvider).read()).records;
    if (!mounted || records.isEmpty) return;
    await ref.read(productUpdatesProvider.notifier).check(api, [
      for (final r in records) r['productId'] as String,
    ]);
  }

  Future<void> _open(BuildContext context, Map<String, Object?> record) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final opened = record;
    final remove = await showDialog<bool>(
      context: context,
      // Watched, so that an update shows in the open popup.
      builder: (_) => Consumer(
        builder: (dialog, ref, _) {
          final record =
              ref
                  .watch(libraryRecordsProvider)
                  .value
                  ?.where((r) => r['productId'] == opened['productId'])
                  .firstOrNull ??
              opened;
          return MarketPopup(
            title: record['name'] as String,
            gallery: marketFrame(_picture(dialog, record)),
            info: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(marketKindName(l, record['kind'] as String)),
                const SizedBox(height: KkjTokens.spacing4),
                if (widget.api case final api?)
                  ProductUpdate(
                    api: api,
                    productId: record['productId'] as String,
                  ),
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
          );
        },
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
  Widget build(BuildContext context) {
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
    final tile = Semantics(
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
    return Column(
      key: ValueKey(record['productId']),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        if (widget.api case final api?)
          ProductUpdate(api: api, productId: record['productId'] as String),
      ],
    );
  }
}
