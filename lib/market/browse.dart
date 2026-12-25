// Story 65.4: browsing (spec/market.md Browse): kind tabs, the four rows, the
// list grid with sort and search, the detail popup with like. Signed photo URLs
// live in widget state only.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../ui/kk.dart';
import '../ui/providers.dart';
import '../ui/snack.dart';
import 'api.dart';
import 'comments.dart';
import 'my_products.dart';
import 'received_items.dart';
import 'report_dialog.dart';

const _hit = Size(0, KkjTokens.spacingHitMinAndroid);
const _gap = KkjTokens.spacing5;
const _cardMinWidth = 224.0; // DESIGN.md market-card.width-min
const _sidebarFrom = 720.0, _sidebarWidth = 200.0; // as in settings
const _queryMax = 100; // code points (spec/market.md `q`)

/// The market screen must handle these: sign-in or terms.
const _leaveCodes = {'unauthorized', 'termsRequired'};

class MarketBrowse extends StatefulWidget {
  const MarketBrowse({
    super.key,
    required this.api,
    required this.blocked,
    required this.query,
    required this.onLeave,
    required this.onNickname,
    this.listKey,
    this.cardKey,
    this.onLoaded,
  });

  final MarketApi api;
  final bool blocked;

  /// Tutorial targets: the list and its first card, set only with products.
  final Key? listKey, cardKey;

  /// A product read ended, with products or a failure.
  final VoidCallback? onLoaded;

  /// A nickname was set from a comment.
  final ValueChanged<String> onNickname;

  /// The submitted search text; null or blank does not filter.
  final String? query;
  final void Function(MarketException) onLeave;

  @override
  State<MarketBrowse> createState() => _MarketBrowseState();
}

class _MarketBrowseState extends State<MarketBrowse> {
  String? _kind; // null: all
  String _sort = 'new';
  bool _list = false; // the grid of all kinds, from [Show more]

  void _select(String? kind, {String sort = 'new', bool list = false}) =>
      setState(() {
        _kind = kind;
        _sort = sort;
        _list = list;
      });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = widget.query ?? '';
    final q = text.trim().isEmpty
        ? null
        : String.fromCharCodes(text.runes.take(_queryMax));
    final grid = _list || _kind != null || q != null;
    final wide = MediaQuery.sizeOf(context).width >= _sidebarFrom;
    Widget tab(String? kind, String label) {
      final selected = kind == _kind;
      final mark = selected ? Kk.colorAccent : Colors.transparent;
      return Semantics(
        selected: selected,
        child: TextButton(
          style: TextButton.styleFrom(
            minimumSize: _hit,
            alignment: wide ? Alignment.centerLeft : Alignment.center,
            foregroundColor: selected
                ? Kk.colorInkPrimary
                : Kk.colorInkSecondary,
            backgroundColor: wide && selected ? Kk.colorAccentSoft : null,
          ),
          onPressed: () => _select(kind),
          child: wide
              ? Text(label)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label),
                    Container(
                      width: KkjTokens.spacing4,
                      height: 3,
                      color: mark,
                    ),
                  ],
                ),
        ),
      );
    }

    final tabs = [
      tab(null, l.marketTabAll),
      tab('brush', l.marketUploadKindBrush),
      tab('paper', l.marketUploadKindPaper),
      tab('cover', l.marketUploadKindCover),
      tab('diary', l.marketUploadKindDiary),
      tab('iconpack', l.marketUploadKindIconpack),
    ];
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!wide)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing4),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Kk.colorBorderHairline)),
            ),
            child: Wrap(spacing: KkjTokens.spacing3, children: tabs),
          ),
        if (widget.blocked)
          Padding(
            padding: const EdgeInsets.only(top: KkjTokens.spacing3),
            child: Text(l.marketErrorBlocked, textAlign: TextAlign.center),
          ),
        if (grid)
          Align(
            alignment: Alignment.centerRight,
            child: PopupMenuButton<String>(
              initialValue: _sort,
              onSelected: (v) => setState(() => _sort = v),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'new', child: Text(l.marketSortNew)),
                PopupMenuItem(
                  value: 'popular',
                  child: Text(l.marketSortPopular),
                ),
              ],
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: KkjTokens.spacingHitMinAndroid,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: KkjTokens.spacing4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _sort == 'new' ? l.marketSortNew : l.marketSortPopular,
                    ),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          // A new key per query: answers to the old one find no state.
          child: _Results(
            key: ValueKey((grid, _kind, q, _sort)),
            api: widget.api,
            blocked: widget.blocked,
            grid: grid,
            kind: _kind,
            query: q,
            sort: _sort,
            onMore: (kind, sort) => _select(kind, sort: sort, list: true),
            onLeave: widget.onLeave,
            onNickname: widget.onNickname,
            listKey: widget.listKey,
            cardKey: widget.cardKey,
            onLoaded: widget.onLoaded,
          ),
        ),
      ],
    );
    // The same subtree either way, so a rotation keeps the loaded pages.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          SizedBox(
            width: _sidebarWidth,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(KkjTokens.spacing3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: tabs,
              ),
            ),
          ),
        Expanded(key: const ValueKey('market-main'), child: main),
      ],
    );
  }
}

/// How the detail popup closed, besides by the person.
enum _Closed { gone, leaveSignIn, leaveTerms }

/// The four rows, or one query's grid.
class _Results extends StatefulWidget {
  const _Results({
    super.key,
    required this.api,
    required this.blocked,
    required this.grid,
    required this.kind,
    required this.query,
    required this.sort,
    required this.onMore,
    required this.onLeave,
    required this.onNickname,
    required this.listKey,
    required this.cardKey,
    required this.onLoaded,
  });

  final ValueChanged<String> onNickname;
  final Key? listKey, cardKey;
  final VoidCallback? onLoaded;
  final MarketApi api;
  final bool blocked, grid;
  final String? kind, query;
  final String sort;
  final void Function(String? kind, String sort) onMore;
  final void Function(MarketException) onLeave;

  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  MarketMain? _main;
  List<MarketCard>? _items;
  String? _next;
  bool _busy = false;

  /// `more`: a next page failed.
  ({String code, bool more})? _failed;
  bool _broken = false;
  int _seq = 0; // only the newest answer counts

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// Without [cursor], a grid reads again at least as many as are shown.
  Future<void> _load([String? cursor]) async {
    if (!mounted) return;
    final mine = ++_seq;
    final wanted = _items?.length ?? 0;
    setState(() {
      _busy = true;
      _failed = null;
    });
    try {
      MarketMain? main;
      final cards = <MarketCard>[];
      String? next;
      if (widget.grid) {
        var from = cursor;
        do {
          final page = await widget.api.products(
            kind: widget.kind,
            q: widget.query,
            sort: widget.sort,
            cursor: from,
          );
          cards.addAll(page.items);
          from = next = page.nextCursor;
        } while (cursor == null && next != null && cards.length < wanted);
      } else {
        main = await widget.api.market();
      }
      if (!mounted || mine != _seq) return;
      setState(() {
        _main = main;
        if (widget.grid) {
          // Items may move between pages: a repeated productId is dropped.
          _items = {
            for (final c in [if (cursor != null) ...?_items, ...cards])
              c.productId: c,
          }.values.toList();
          _next = next;
        }
        if (cursor == null) _broken = false;
        _busy = false;
      });
      widget.onLoaded?.call();
    } on MarketException catch (e) {
      if (!mounted || mine != _seq) return;
      if (_leaveCodes.contains(e.code)) return widget.onLeave(e);
      setState(() {
        _failed = (code: e.code, more: cursor != null);
        _busy = false;
      });
      widget.onLoaded?.call();
    }
  }

  void _onBroken() {
    if (mounted && !_broken) setState(() => _broken = true);
  }

  Future<void> _open(MarketCard card) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final closed = await showDialog<_Closed>(
      context: context,
      // The Scaffold shows a snackbar over the popup; it would also swallow
      // the outside tap, hence the dismiss layer.
      builder: (context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
            _Detail(
              api: widget.api,
              card: card,
              blocked: widget.blocked,
              onNickname: widget.onNickname,
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (closed) {
      case _Closed.gone:
        messenger.showSnackBar(
          appSnackBar(content: Text(l.marketErrorNotFound)),
        );
        await _load();
      case _Closed.leaveSignIn:
        widget.onLeave(const MarketException('unauthorized'));
      case _Closed.leaveTerms:
        widget.onLeave(const MarketException('termsRequired'));
      case null:
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _body(context, constraints.maxWidth - 2 * KkjTokens.spacing4),
  );

  Widget _body(BuildContext context, double inner) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final columns = marketColumns(inner);
    // Carousel cards fill the width with five; narrower, the row scrolls.
    final cardWidth = widget.grid
        ? (inner - (columns - 1) * _gap) / columns
        : math.max(_cardMinWidth, (inner - 4 * _gap) / 5);
    final cacheWidth = math.max(
      1,
      (cardWidth * MediaQuery.devicePixelRatioOf(context)).round(),
    );
    Widget card(MarketCard c) => _CardTile(
      key: ValueKey(c.productId),
      card: c,
      cacheWidth: cacheWidth,
      onOpen: () => _open(c),
      onError: _onBroken,
    );
    Widget live(String text) => Semantics(
      liveRegion: true,
      container: true,
      child: Text(text, textAlign: TextAlign.center),
    );
    Widget gridRow(List<Widget> cells) => Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < columns; i++) ...[
            if (i > 0) const SizedBox(width: _gap),
            Expanded(
              child: i < cells.length ? cells[i] : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
    final failed = _failed;
    final failedText = failed == null
        ? null
        : failed.code == 'offline'
        ? l.marketOffline
        : l.marketFailed;
    final main = _main;
    final items = _items;
    final loading = widget.grid ? items == null : main == null;
    final rows = main == null
        ? null
        : [
            (l.marketRowPopular, main.popular, null, 'popular'),
            (l.marketRowLatest, main.latest, null, 'new'),
            (l.marketRowBrushes, main.brushes, 'brush', 'new'),
            (l.marketRowPapers, main.papers, 'paper', 'new'),
            (l.marketRowDiaries, main.diaries, 'diary', 'new'),
            (l.marketRowIconpacks, main.iconpacks, 'iconpack', 'new'),
          ];
    // The first row with a card; -1 with none (or in the grid).
    final firstRow = rows?.indexWhere((r) => r.$2.isNotEmpty) ?? -1;
    final hasCards = firstRow >= 0 || (items?.isNotEmpty ?? false);
    Widget first(Widget child) =>
        KeyedSubtree(key: widget.cardKey, child: child);
    final fixed = <Widget>[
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
      if (loading && _busy)
        Semantics(
          label: l.marketLoading,
          liveRegion: true,
          container: true,
          child: gridRow([for (var i = 0; i < columns; i++) marketFrame(null)]),
        ),
      if (items != null && items.isEmpty && _next == null)
        live(widget.query == null ? l.marketBrowseEmpty : l.marketNoResults),
      if (rows != null)
        for (final (row, (title, cards, kind, sort)) in rows.indexed) ...[
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ),
              Semantics(
                button: true,
                container: true,
                excludeSemantics: true,
                label: '$title, ${l.marketMineMore}',
                onTap: () => widget.onMore(kind, sort),
                child: TextButton(
                  style: TextButton.styleFrom(minimumSize: _hit),
                  onPressed: () => widget.onMore(kind, sort),
                  child: Text(l.marketMineMore),
                ),
              ),
            ],
          ),
          if (cards.isEmpty)
            Text(l.marketBrowseEmpty)
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, c) in cards.indexed) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    SizedBox(
                      width: cardWidth,
                      child: row == firstRow && i == 0
                          ? first(card(c))
                          : card(c),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: KkjTokens.spacing4),
        ],
    ];
    final gridRows = ((items?.length ?? 0) + columns - 1) ~/ columns;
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
    final list = ListView.builder(
      padding: const EdgeInsets.all(KkjTokens.spacing4),
      itemCount: fixed.length + gridRows + tail.length,
      itemBuilder: (context, i) {
        if (i < fixed.length) return fixed[i];
        final r = i - fixed.length;
        if (r >= gridRows) return tail[r - gridRows];
        return gridRow([
          for (final (n, c) in items!.skip(r * columns).take(columns).indexed)
            r == 0 && n == 0 ? first(card(c)) : card(c),
        ]);
      },
    );
    return hasCards ? KeyedSubtree(key: widget.listKey, child: list) : list;
  }
}

/// market-card. Keeps its focus node so that the popup returns focus to it.
class _CardTile extends StatefulWidget {
  const _CardTile({
    super.key,
    required this.card,
    required this.cacheWidth,
    required this.onOpen,
    required this.onError,
  });

  final MarketCard card;
  final int cacheWidth;
  final VoidCallback onOpen, onError;

  @override
  State<_CardTile> createState() => _CardTileState();
}

class _CardTileState extends State<_CardTile> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _open() {
    _focus.requestFocus(); // the closing popup gives focus back to it
    widget.onOpen();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final c = widget.card;
    return Semantics(
      button: true,
      container: true,
      excludeSemantics: true,
      label: [c.title, marketKindName(l, c.kind), c.uploader].join(', '),
      onTap: _open,
      child: InkWell(
        focusNode: _focus,
        borderRadius: BorderRadius.circular(KkjTokens.roundedMd),
        onTap: _open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            marketFrame(
              MarketPhoto(
                c.photoUrl,
                label: c.title,
                cacheWidth: widget.cacheWidth,
                onError: widget.onError,
              ),
            ),
            const SizedBox(height: KkjTokens.spacing1),
            Text(
              c.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
            ),
            Text(
              c.uploader,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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

class _Detail extends StatefulWidget {
  const _Detail({
    required this.api,
    required this.card,
    required this.blocked,
    required this.onNickname,
  });

  final ValueChanged<String> onNickname;
  final MarketApi api;
  final MarketCard card;
  final bool blocked;

  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  MarketDetail? _detail;
  bool _liked = false;
  int _likes = 0;
  late bool _blocked = widget.blocked;
  bool _loading = false;
  bool _liking = false;
  bool _broken = false;
  bool _received = false;

  /// Keeps typed comments when the popup changes between its two layouts.
  final _commentsKey = GlobalKey();

  /// Products being received, shared by every popup; true once saved.
  static final _inFlight = <String, Future<bool>>{};
  bool get _receiving => _inFlight.containsKey(widget.card.productId);

  /// The last failed request's code.
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_readReceived());
    if (_inFlight[widget.card.productId] case final done?) {
      unawaited(_follow(done));
    }
  }

  /// Takes the result of a receive, whichever popup started it.
  Future<void> _follow(Future<bool> done) async {
    final ok = await done;
    if (mounted) setState(() => _received = _received || ok);
  }

  Future<void> _readReceived() async {
    final store = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(libraryStoreProvider);
    final records = (await store.read()).records;
    if (mounted &&
        records.any((r) => r['productId'] == widget.card.productId)) {
      setState(() => _received = true);
      await ProviderScope.containerOf(context, listen: false)
          .read(productUpdatesProvider.notifier)
          .check(widget.api, [widget.card.productId]);
    }
  }

  /// Goes on when the popup is closed: only the container is used after that.
  Future<void> _receive(MarketCard card) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final done = Completer<bool>();
    var ok = false;
    _inFlight[card.productId] = done.future;
    unawaited(_follow(done.future));
    setState(() => _error = null);
    try {
      await receiveInto(container, widget.api, card);
      ok = true;
      messenger.showSnackBar(
        appSnackBar(
          content: Text(switch (card.kind) {
            'brush' => l.marketReceivedBrush,
            'paper' => l.marketReceivedPaper,
            'diary' => l.marketReceivedDiary,
            'iconpack' => l.marketReceivedIconpack,
            _ => l.marketReceivedCover,
          }),
        ),
      );
    } on MarketException catch (e) {
      if (mounted && ModalRoute.of(context)?.isActive == true) {
        if (!_closes(e)) setState(() => _error = e.code);
      } else {
        // The popup is gone: its error line would never be seen.
        messenger.showSnackBar(
          appSnackBar(
            content: Text(
              e.code == 'notFound'
                  ? l.marketErrorNotFound
                  : _errorText(l, e.code),
            ),
          ),
        );
      }
    } finally {
      _inFlight.remove(card.productId);
      done.complete(ok);
    }
  }

  static String _errorText(AppLocalizations l, String code) => switch (code) {
    'offline' => l.marketOffline,
    'invalidFile' => l.marketReceiveInvalid,
    _ => l.marketFailed,
  };

  /// True: the popup closes for this error.
  bool _closes(MarketException e) {
    final closed = switch (e.code) {
      'notFound' => _Closed.gone,
      'unauthorized' => _Closed.leaveSignIn,
      'termsRequired' => _Closed.leaveTerms,
      _ => null,
    };
    if (closed == null) return false;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      // The report dialog may be on top: it goes first.
      Navigator.of(context)
        ..popUntil((r) => r == route)
        ..pop(closed);
    }
    return true;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await widget.api.detail(widget.card.productId);
      if (!mounted) return;
      setState(() {
        _detail = d;
        _liked = d.liked;
        _likes = d.card.likes;
        _loading = false;
        _broken = false;
      });
    } on MarketException catch (e) {
      if (!mounted || _closes(e)) return;
      setState(() {
        _error = e.code;
        _loading = false;
      });
    }
  }

  void _onBroken() {
    if (mounted && !_broken) setState(() => _broken = true);
  }

  /// Changes at once; a failure puts it back.
  Future<void> _like() async {
    if (_liking) return;
    final liked = _liked, likes = _likes;
    setState(() {
      _liking = true;
      _error = null;
      _liked = !liked;
      _likes = liked ? math.max(0, likes - 1) : likes + 1;
    });
    try {
      final r = await widget.api.like(widget.card.productId, !liked);
      if (!mounted) return;
      setState(() {
        _liked = r.liked;
        _likes = r.likes;
        _liking = false;
      });
    } on MarketException catch (e) {
      if (!mounted || _closes(e)) return;
      setState(() {
        _liked = liked;
        _likes = likes;
        _liking = false;
        if (e.code == 'blocked') {
          _blocked = true;
        } else {
          _error = e.code;
        }
      });
    }
  }

  Future<void> _report() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<String>(
      context: context,
      builder: (_) =>
          ReportDialog(api: widget.api, productId: widget.card.productId),
    );
    if (result == 'sent') {
      messenger.showSnackBar(appSnackBar(content: Text(l.marketReportSent)));
    } else if (result != null && mounted) {
      _closes(MarketException(result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = _detail;
    final c = d?.card ?? widget.card;
    final canLike = d != null && !_liking && !_blocked;
    const space = SizedBox(height: KkjTokens.spacing3);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(marketKindName(l, c.kind)),
        space,
        Row(
          children: [
            Icon(Icons.person_outline, color: Kk.colorInkSecondary),
            const SizedBox(width: KkjTokens.spacing2),
            Flexible(child: Text(c.uploader)),
          ],
        ),
        if (d != null) ...[
          space,
          MarketCounts(downloads: c.downloads, likes: _likes),
          if (d.description.isNotEmpty) ...[space, Text(d.description)],
        ],
        space,
        ProductUpdate(
          api: widget.api,
          productId: widget.card.productId,
          // A dead login stays, so that a typed comment does.
          onError: (e) => e.code != 'unauthorized' && _closes(e),
        ),
        Text(l.marketLicense, style: theme.textTheme.bodySmall),
        if (_blocked) ...[space, Text(l.marketLikeBlocked)],
        if (_error case final code?) ...[
          space,
          Semantics(
            liveRegion: true,
            container: true,
            child: Text(
              _errorText(l, code),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
          if (d == null)
            TextButton(
              style: TextButton.styleFrom(minimumSize: _hit),
              onPressed: _load,
              child: Text(l.retry),
            ),
        ],
        const SizedBox(height: KkjTokens.spacing4),
        Wrap(
          spacing: KkjTokens.spacing3,
          runSpacing: KkjTokens.spacing3,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: _hit),
              onPressed: d == null || _receiving || _received
                  ? null
                  : () => _receive(d.card),
              child: Text(
                _received
                    ? l.marketReceived
                    : _receiving
                    ? l.marketReceiving
                    : l.marketReceive,
              ),
            ),
            MergeSemantics(
              child: Semantics(
                toggled: _liked,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: _hit),
                  onPressed: canLike ? _like : null,
                  icon: Icon(_liked ? Icons.favorite : Icons.favorite_border),
                  label: Text(l.marketLike),
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: _hit),
              onPressed: d == null ? null : _report,
              child: Text(l.marketReport),
            ),
          ],
        ),
        if (d != null) ...[
          const SizedBox(height: KkjTokens.spacing5),
          MarketComments(
            key: _commentsKey,
            api: widget.api,
            productId: widget.card.productId,
            blocked: _blocked,
            received: _received,
            onClose: _closes,
            onNickname: widget.onNickname,
          ),
        ],
      ],
    );
    return MarketPopup(
      title: c.title,
      banner: _broken ? marketPhotoFailed(l, _loading ? null : _load) : null,
      gallery: d == null
          ? Semantics(
              label: _loading ? l.marketLoading : null,
              child: marketFrame(null),
            )
          : MarketGallery(title: c.title, photos: d.photos, onError: _onBroken),
      info: info,
    );
  }
}
