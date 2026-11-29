// Story 64.11: my products (spec/market.md `GET /v1/me/products`, `PATCH`,
// `DELETE`). Signed photo URLs live in this screen's state only; they expire
// after 10 minutes, so a failed image offers a new list.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../ui/kk.dart';
import '../ui/snack.dart';
import 'api.dart';
import 'upload_dialog.dart';
import 'upload_sources.dart' show MarketKind;

const _hit = Size(0, KkjTokens.spacingHitMinAndroid);
const _cardMinWidth = 224.0; // DESIGN.md market-card.width-min
const _columnsMax = 5;
const _infoWidth = 380.0; // DESIGN.md market-popup.info-width

/// The screen behind must handle these: sign-in or terms.
const _leaveCodes = {'unauthorized', 'termsRequired'};

/// How the detail popup closed.
enum _Closed { edit, replace, deleted, gone, leave }

/// Grid columns for a content width of [inner].
int marketColumns(double inner) =>
    ((inner + KkjTokens.spacing5) / (_cardMinWidth + KkjTokens.spacing5))
        .floor()
        .clamp(1, _columnsMax);

/// A product photo by its signed URL, or a plain box when it cannot be loaded.
class MarketPhoto extends StatelessWidget {
  const MarketPhoto(
    this.url, {
    super.key,
    required this.label,
    required this.cacheWidth,
    this.onError,
  });

  final String url;
  final String label;
  final int cacheWidth;
  final VoidCallback? onError;

  @override
  Widget build(BuildContext context) => Image.network(
    url,
    key: ValueKey(url),
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
    cacheWidth: cacheWidth,
    semanticLabel: label,
    // Also keeps the URL out of the error log.
    errorBuilder: (context, _, _) {
      if (onError case final report?) {
        WidgetsBinding.instance.addPostFrameCallback((_) => report());
      }
      return Semantics(
        label: label,
        image: true,
        child: ColoredBox(
          color: Kk.colorSurfaceSunken,
          child: const Center(child: Icon(Icons.broken_image_outlined)),
        ),
      );
    },
  );
}

/// The 4:3 frame of a card and of the detail's big photo.
Widget marketFrame(Widget? child) => AspectRatio(
  aspectRatio: 4 / 3,
  child: Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Kk.colorSurfaceSunken,
      borderRadius: BorderRadius.circular(KkjTokens.roundedMd),
    ),
    foregroundDecoration: BoxDecoration(
      border: Border.all(color: Kk.colorBorderHairline),
      borderRadius: BorderRadius.circular(KkjTokens.roundedMd),
    ),
    child: child,
  ),
);

List<String> _counts(AppLocalizations l, MarketProduct p) => [
  l.marketMineDownloads(p.downloads),
  l.marketMineLikes(p.likes),
  if (p.hidden) l.marketMineHidden,
];

/// Download and like counts as icons with numbers; the words are what a
/// screen reader says.
class MarketCounts extends StatelessWidget {
  const MarketCounts({
    super.key,
    required this.downloads,
    required this.likes,
    this.hidden = false,
    this.style,
  });

  final int downloads, likes;
  final bool hidden;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = style ?? DefaultTextStyle.of(context).style;
    Widget one(IconData icon, String label, int n) => Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: KkjTokens.spacing1,
        children: [
          Icon(icon, size: 16, color: text.color),
          Text('$n', style: text),
        ],
      ),
    );
    return Wrap(
      spacing: KkjTokens.spacing3,
      children: [
        one(
          Icons.download_outlined,
          l.marketMineDownloads(downloads),
          downloads,
        ),
        one(Icons.favorite_border, l.marketMineLikes(likes), likes),
        if (hidden) Text(l.marketMineHidden, style: text),
      ],
    );
  }
}

String marketKindName(AppLocalizations l, String kind) => switch (kind) {
  'brush' => l.marketUploadKindBrush,
  'paper' => l.marketUploadKindPaper,
  'cover' => l.marketUploadKindCover,
  'diary' => l.marketUploadKindDiary,
  'iconpack' => l.marketUploadKindIconpack,
  _ => kind,
};

String _megabytes(int bytes) {
  final text = (bytes / 1048576).toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}

Widget marketPhotoFailed(AppLocalizations l, VoidCallback? onRetry) => Wrap(
  crossAxisAlignment: WrapCrossAlignment.center,
  spacing: KkjTokens.spacing3,
  children: [
    Semantics(
      liveRegion: true,
      container: true,
      child: Text(l.marketMinePhotoFailed),
    ),
    TextButton(
      style: TextButton.styleFrom(minimumSize: _hit),
      onPressed: onRetry,
      child: Text(l.retry),
    ),
  ],
);

/// Pops true when the market screen must load again.
class MyProductsScreen extends StatefulWidget {
  const MyProductsScreen({super.key, required this.api, required this.blocked});

  final MarketApi api;
  final bool blocked;

  @override
  State<MyProductsScreen> createState() => _MyProductsScreenState();
}

class _MyProductsScreenState extends State<MyProductsScreen> {
  List<MarketProduct>? _items;
  String? _next;
  late bool _blocked = widget.blocked;
  ({int used, int quota})? _usage;
  bool _busy = false;

  /// `more`: a next page failed, so the shown ones stay as they are.
  ({String code, bool more})? _failed;
  bool _broken = false;
  int _seq = 0; // only the newest list answer counts

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  void _leave() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    navigator.popUntil((r) => r == route);
    navigator.pop(true);
  }

  /// The usage line is extra: its failure does not hide the products.
  Future<void> _loadMe() async {
    try {
      final me = await widget.api.me();
      if (!mounted) return;
      setState(() {
        _blocked = me.blocked;
        _usage = (used: me.usedBytes, quota: me.quotaBytes);
      });
    } on MarketException catch (_) {}
  }

  /// Without [cursor], loads again at least as many as are shown (new signed
  /// URLs, same place), and on until [seek] is among them.
  Future<void> _load([String? cursor, String? seek]) async {
    if (!mounted) return;
    final mine = ++_seq;
    final wanted = _items?.length ?? 0;
    setState(() {
      _busy = true;
      _failed = null;
    });
    if (cursor == null) unawaited(_loadMe());
    try {
      var page = await widget.api.myProducts(cursor);
      final items = [...page.items];
      while (cursor == null &&
          page.nextCursor != null &&
          (items.length < wanted ||
              seek != null && !items.any((p) => p.productId == seek))) {
        page = await widget.api.myProducts(page.nextCursor);
        items.addAll(page.items);
      }
      if (!mounted || mine != _seq) return;
      setState(() {
        _items = {
          for (final p in [if (cursor != null) ...?_items, ...items])
            p.productId: p,
        }.values.toList();
        _next = page.nextCursor;
        if (cursor == null) _broken = false;
        _busy = false;
      });
    } on MarketException catch (e) {
      if (!mounted || mine != _seq) return;
      if (_leaveCodes.contains(e.code)) return _leave();
      setState(() {
        _failed = (code: e.code, more: cursor != null);
        _busy = false;
      });
    }
  }

  void _onBroken() {
    if (mounted && !_broken) setState(() => _broken = true);
  }

  /// Loads again; [old] as it is now. Null (gone) only when the list was read
  /// to its end without it.
  Future<MarketProduct?> _reloadProduct(MarketProduct old) async {
    await _load(null, old.productId);
    if (!mounted) return old;
    return _items?.where((p) => p.productId == old.productId).firstOrNull ??
        (_next == null && _failed == null ? null : old);
  }

  void _notify(String text) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar(content: Text(text)));

  /// The product left the list: take it out, say so, and load again.
  void _drop(String id, String notice) {
    setState(() => _items?.removeWhere((p) => p.productId == id));
    _notify(notice);
    unawaited(_load());
  }

  Future<void> _open(MarketProduct product) async {
    final l = AppLocalizations.of(context);
    final closed = await showDialog<_Closed>(
      context: context,
      builder: (_) => _Detail(
        api: widget.api,
        product: product,
        blocked: _blocked,
        reload: () => _reloadProduct(product),
      ),
    );
    if (!mounted) return;
    switch (closed) {
      case _Closed.edit:
        await _editProduct(
          _items?.where((p) => p.productId == product.productId).firstOrNull ??
              product,
        );
      case _Closed.replace:
        await _replaceFile(
          _items?.where((p) => p.productId == product.productId).firstOrNull ??
              product,
        );
      case _Closed.deleted:
        _drop(product.productId, l.marketMineDeleted);
      case _Closed.gone:
        _drop(product.productId, l.marketErrorNotFound);
      case _Closed.leave:
        _leave();
      case null:
    }
  }

  Future<void> _editProduct(MarketProduct product) async {
    final l = AppLocalizations.of(context);
    final result = await showDialog<Object>(
      context: context,
      builder: (_) => UploadDialog(
        api: widget.api,
        edit: product,
        reload: () => _reloadProduct(product),
      ),
    );
    if (!mounted) return;
    if (result is MarketProduct) {
      _saved(result, l.marketMineSaved);
    } else if (result == UploadResult.gone) {
      _drop(product.productId, l.marketErrorNotFound);
    } else if (result == UploadResult.stale) {
      await _load(); // leaves for new terms; reads a new block
    }
  }

  void _saved(MarketProduct result, String notice) {
    setState(() {
      _seq++; // a list asked for before the save would bring the old one back
      _busy = false;
      _items = [
        for (final p in _items ?? const <MarketProduct>[])
          p.productId == result.productId ? result : p,
      ];
    });
    _notify(notice);
    unawaited(_loadMe());
  }

  Future<void> _replaceFile(MarketProduct product) async {
    final l = AppLocalizations.of(context);
    final result = await showDialog<Object>(
      context: context,
      builder: (_) => UploadDialog(
        api: widget.api,
        replace: product,
        reload: () => _reloadProduct(product),
      ),
    );
    if (!mounted) return;
    if (result is MarketProduct) {
      _saved(result, l.marketReplaceDone);
    } else if (result == UploadResult.unapplied) {
      _notify(l.marketReplaceUnapplied);
      await _load();
    } else if (result == UploadResult.gone) {
      _drop(product.productId, l.marketErrorNotFound);
    } else if (result == UploadResult.stale) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.marketMine)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => _body(l, constraints.maxWidth),
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l, double width) {
    const gap = KkjTokens.spacing5;
    final inner = width - 2 * KkjTokens.spacing4;
    final columns = marketColumns(inner);
    final cacheWidth = math.max(
      1,
      (inner / columns * MediaQuery.devicePixelRatioOf(context)).round(),
    );
    final items = _items;
    final failed = _failed;
    Widget row(List<Widget> cells) => Padding(
      padding: const EdgeInsets.only(bottom: gap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < columns; i++) ...[
            if (i > 0) const SizedBox(width: gap),
            Expanded(
              child: i < cells.length ? cells[i] : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
    Widget live(String text) => Semantics(
      liveRegion: true,
      container: true,
      child: Text(text, textAlign: TextAlign.center),
    );
    final failedText = failed == null
        ? null
        : failed.code == 'offline'
        ? l.marketOffline
        : l.marketFailed;
    final head = <Widget>[
      if (_usage case final u?)
        Padding(
          padding: const EdgeInsets.only(bottom: KkjTokens.spacing4),
          child: Text(
            l.marketMineUsage(_megabytes(u.used), _megabytes(u.quota)),
          ),
        ),
      if (_broken) marketPhotoFailed(l, _busy ? null : _load),
      if (failed != null && !failed.more) ...[
        live(failedText!),
        Center(
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: _hit),
            onPressed: _load,
            child: Text(l.retry),
          ),
        ),
        const SizedBox(height: KkjTokens.spacing4),
      ],
      if (items == null && _busy)
        Semantics(
          label: l.marketLoading,
          liveRegion: true,
          container: true,
          child: row([for (var i = 0; i < columns; i++) marketFrame(null)]),
        ),
      if (items != null && items.isEmpty && _next == null)
        Text(l.marketMineEmpty, textAlign: TextAlign.center),
    ];
    final rows = ((items?.length ?? 0) + columns - 1) ~/ columns;
    final tail = <Widget>[
      if (failed != null && failed.more) live(failedText!),
      if (_next case final next?)
        Center(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: _hit),
            onPressed: _busy ? null : () => _load(next),
            child: Text(failed?.more == true ? l.retry : l.marketMineMore),
          ),
        ),
    ];
    return ListView.builder(
      padding: const EdgeInsets.all(KkjTokens.spacing4),
      itemCount: head.length + rows + tail.length,
      itemBuilder: (context, i) {
        if (i < head.length) return head[i];
        final r = i - head.length;
        if (r >= rows) return tail[r - rows];
        return row([
          for (final p in items!.skip(r * columns).take(columns))
            _card(l, p, cacheWidth),
        ]);
      },
    );
  }

  Widget _card(AppLocalizations l, MarketProduct p, int cacheWidth) {
    final theme = Theme.of(context);
    final counts = _counts(l, p);
    return Semantics(
      key: ValueKey(p.productId),
      button: true,
      container: true,
      excludeSemantics: true,
      label: [p.title, marketKindName(l, p.kind), ...counts].join(', '),
      onTap: () => _open(p),
      child: InkWell(
        borderRadius: BorderRadius.circular(KkjTokens.roundedMd),
        onTap: () => _open(p),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            marketFrame(
              p.photos.isEmpty
                  ? null
                  : MarketPhoto(
                      p.photos.first.url,
                      label: l.marketUploadPhotoAlt(
                        p.title,
                        1,
                        p.photos.length,
                      ),
                      cacheWidth: cacheWidth,
                      onError: _onBroken,
                    ),
            ),
            const SizedBox(height: KkjTokens.spacing1),
            Text(
              p.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
            ),
            MarketCounts(
              downloads: p.downloads,
              likes: p.likes,
              hidden: p.hidden,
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

/// The owner's detail popup.
class _Detail extends StatefulWidget {
  const _Detail({
    required this.api,
    required this.product,
    required this.blocked,
    required this.reload,
  });

  final MarketApi api;
  final MarketProduct product;
  final bool blocked;

  /// Loads the list again; this product in it, null when it is gone.
  final Future<MarketProduct?> Function() reload;

  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  late MarketProduct _product = widget.product;
  bool _broken = false;
  bool _reloading = false;

  void _onBroken() {
    if (mounted && !_broken) setState(() => _broken = true);
  }

  Future<void> _reload() async {
    setState(() => _reloading = true);
    final found = await widget.reload();
    if (!mounted || ModalRoute.of(context)?.isActive != true) return;
    if (found == null) {
      Navigator.of(context).pop(_Closed.gone);
      return;
    }
    setState(() {
      _product = found;
      _reloading = false;
      _broken = false; // a photo that fails again says so again
    });
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    final closed = await showDialog<_Closed>(
      context: context,
      builder: (_) =>
          _DeleteDialog(api: widget.api, productId: _product.productId),
    );
    if (closed != null && route.isActive) navigator.pop(closed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = _product;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(marketKindName(l, p.kind)),
        MarketCounts(downloads: p.downloads, likes: p.likes, hidden: p.hidden),
        if (p.description.isNotEmpty) ...[
          const SizedBox(height: KkjTokens.spacing3),
          Text(p.description),
        ],
        if (widget.blocked) ...[
          const SizedBox(height: KkjTokens.spacing3),
          Text(l.marketMineBlocked),
        ],
        const SizedBox(height: KkjTokens.spacing4),
        Wrap(
          spacing: KkjTokens.spacing3,
          runSpacing: KkjTokens.spacing3,
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: _hit),
              onPressed: widget.blocked
                  ? null
                  : () => Navigator.of(context).pop(_Closed.edit),
              child: Text(l.marketMineEdit),
            ),
            // A kind this app does not know has no file to pick.
            if (MarketKind.values.any((k) => k.name == p.kind))
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: _hit),
                onPressed: widget.blocked
                    ? null
                    : () => Navigator.of(context).pop(_Closed.replace),
                child: Text(l.marketReplaceFile),
              ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: _hit),
              onPressed: _delete,
              child: Text(l.marketMineDelete),
            ),
          ],
        ),
      ],
    );
    return MarketPopup(
      title: p.title,
      banner: _broken
          ? marketPhotoFailed(l, _reloading ? null : _reload)
          : null,
      gallery: MarketGallery(
        title: p.title,
        photos: p.photos,
        onError: _onBroken,
      ),
      info: info,
    );
  }
}

/// A big photo with a thumbnail row.
class MarketGallery extends StatefulWidget {
  const MarketGallery({
    super.key,
    required this.title,
    required this.photos,
    required this.onError,
  });

  final String title;
  final List<({String id, String url})> photos;
  final VoidCallback onError;

  @override
  State<MarketGallery> createState() => _MarketGalleryState();
}

class _MarketGalleryState extends State<MarketGallery> {
  int _shown = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final photos = widget.photos;
    final shown = _shown < photos.length ? _shown : 0;
    final cacheWidth = math.max(
      1,
      (MediaQuery.sizeOf(context).width *
              MediaQuery.devicePixelRatioOf(context))
          .round(),
    );
    String alt(int i) =>
        l.marketUploadPhotoAlt(widget.title, i + 1, photos.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        marketFrame(
          photos.isEmpty
              ? null
              : MarketPhoto(
                  photos[shown].url,
                  label: alt(shown),
                  cacheWidth: cacheWidth,
                  onError: widget.onError,
                ),
        ),
        if (photos.length > 1) ...[
          const SizedBox(height: KkjTokens.spacing3),
          Wrap(
            spacing: KkjTokens.spacing2,
            runSpacing: KkjTokens.spacing2,
            children: [
              for (final (i, photo) in photos.indexed)
                Semantics(
                  button: true,
                  container: true,
                  excludeSemantics: true,
                  selected: i == shown,
                  label: l.marketMineShowPhoto(i + 1),
                  onTap: () => setState(() => _shown = i),
                  child: InkWell(
                    onTap: () => setState(() => _shown = i),
                    child: Container(
                      width: KkjTokens.spacing7,
                      height: KkjTokens.spacing7,
                      foregroundDecoration: BoxDecoration(
                        border: Border.all(
                          color: i == shown
                              ? theme.colorScheme.primary
                              : Kk.colorBorderHairline,
                          width: i == shown ? 2 : 1,
                        ),
                      ),
                      child: MarketPhoto(
                        photo.url,
                        label: alt(i),
                        cacheWidth: 200,
                        onError: widget.onError,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Near full screen; ×, a tap outside and Android back close it.
class MarketPopup extends StatelessWidget {
  const MarketPopup({
    super.key,
    required this.title,
    this.banner,
    required this.gallery,
    required this.info,
  });

  final String title;
  final Widget? banner;
  final Widget gallery, info;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: KkjTokens.spacing6,
        vertical: KkjTokens.spacing5,
      ),
      child: SizedBox(
        width: double.maxFinite,
        height: double.maxFinite,
        child: Padding(
          padding: const EdgeInsets.all(KkjTokens.spacing5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l.marketUploadClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              ?banner,
              Expanded(
                child: SingleChildScrollView(
                  child: LayoutBuilder(
                    builder: (context, c) => c.maxWidth < _infoWidth * 2
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              gallery,
                              const SizedBox(height: KkjTokens.spacing5),
                              info,
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: gallery),
                              const SizedBox(width: KkjTokens.spacing5),
                              SizedBox(width: _infoWidth, child: info),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The delete confirm; it stays through a failure, and while the request runs.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.api, required this.productId});

  final MarketApi api;
  final String productId;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _remove() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    _Closed closed;
    try {
      await widget.api.remove(widget.productId);
      closed = _Closed.deleted;
    } on MarketException catch (e) {
      if (!mounted) return;
      if (e.code == 'notFound' || e.code == 'notOwner') {
        closed = _Closed.gone;
      } else if (_leaveCodes.contains(e.code)) {
        closed = _Closed.leave;
      } else {
        setState(() {
          _error = e.code;
          _busy = false;
        });
        return;
      }
    }
    if (mounted) Navigator.of(context).pop(closed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // A delete on the way keeps the popup, so that its answer is not lost.
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.marketMineDeleteBody),
            if (_error case final code?)
              Semantics(
                liveRegion: true,
                container: true,
                child: Text(
                  code == 'rateLimited'
                      ? l.marketRateLimited
                      : uploadErrorText(l, code),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (_busy) LinearProgressIndicator(semanticsLabel: l.marketLoading),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: _hit),
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: _hit,
              backgroundColor: Kk.componentsButtonDestructiveBackground,
              foregroundColor: Kk.componentsButtonDestructiveText,
            ),
            onPressed: _busy ? null : _remove,
            child: Text(l.marketMineDelete),
          ),
        ],
      ),
    );
  }
}
