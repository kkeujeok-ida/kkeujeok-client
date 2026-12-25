// Story 64.7: market entry (terms gate, top bar, profile menu); 64.9: [+] upload;
// 64.11: my products; 65.4: browsing (browse.dart); 65.7: received items.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../storage/hint_store.dart';
import '../ui/kk.dart';
import '../ui/providers.dart';
import '../ui/snack.dart';
import '../ui/tutorial.dart';
import 'api.dart';
import 'browse.dart';
import 'my_products.dart';
import 'nickname_dialog.dart';
import 'received_items.dart';
import 'upload_dialog.dart';

const _hit = Size(0, KkjTokens.spacingHitMinAndroid);

/// How long a request runs before it is called a sleeping server.
const marketWakeNotice = Duration(seconds: 3);

enum _View { loading, terms, ready, offline, error, signIn }

/// The web `/terms` beside the configured `/privacy` page; null without one.
Uri? marketTermsUri(Uri? privacy) {
  if (privacy == null || !privacy.pathSegments.contains('privacy')) return null;
  return privacy.replace(
    pathSegments: [
      for (final s in privacy.pathSegments) s == 'privacy' ? 'terms' : s,
    ],
  );
}

class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key});

  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  late final _api = MarketApi(
    baseUrl: ref.read(marketApiUrlProvider),
    client: ref.read(marketHttpProvider),
    idToken: ref.read(authGatewayProvider).idToken,
  );
  _View _view = _View.loading;
  bool _waking = false;
  bool _busy = false; // single flight over agree and sign-in
  Timer? _timer;
  String _termsVersion = '';
  String? _nickname;
  bool _blocked = false;
  String? _query; // null: the search input is closed
  int _published = 0; // an upload reads the browse lists again
  bool _browsed = false; // the first product read ended
  final _listKey = GlobalKey();
  final _cardKey = GlobalKey();
  final _uploadKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _api.closed = true;
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    _timer?.cancel();
    _timer = Timer(marketWakeNotice, () => setState(() => _waking = true));
    setState(() {
      _view = _View.loading;
      _waking = false;
    });
    try {
      // First and without a token: wakes the server and tells offline apart.
      await _api.health();
      if (!mounted) return;
      final terms = await _api.terms();
      if (!mounted) return;
      if (terms.accepted) {
        final me = await _api.me();
        if (!mounted) return;
        _nickname = me.nickname;
        _blocked = me.blocked;
      }
      _termsVersion = terms.version;
      _show(terms.accepted ? _View.ready : _View.terms);
    } on MarketException catch (e) {
      if (mounted) _fail(e);
    }
  }

  void _show(_View view) {
    _timer?.cancel();
    setState(() {
      _view = view;
      if (view != _View.ready) _browsed = false;
    });
  }

  void _fail(MarketException e) => _show(switch (e.code) {
    'offline' => _View.offline,
    'unauthorized' => _View.signIn,
    _ => _View.error,
  });

  Future<void> _once(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on MarketException catch (e) {
      if (mounted) _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _agree() => _once(() async {
    try {
      await _api.consent(_termsVersion);
    } on MarketException catch (e) {
      if (e.code != 'termsVersionMismatch') rethrow;
    }
    if (mounted) await _load(); // a newer version shows the terms again
  });

  Future<void> _signIn() => _once(() async {
    if (await _api.signIn() && mounted) await _load();
  });

  Future<void> _open(Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).marketLinkFailed;
    var ok = false;
    try {
      ok = await ref.read(urlOpenerProvider)(uri);
    } catch (_) {}
    if (!ok) messenger.showSnackBar(appSnackBar(content: Text(failed)));
  }

  /// False: cancelled, or the screen had to load again.
  Future<bool> _changeNickname() async {
    final result = await showDialog<NicknameResult>(
      context: context,
      builder: (_) => NicknameDialog(api: _api, initial: _nickname ?? ''),
    );
    if (!mounted || result == null) return false;
    if (result.nickname == null) {
      await _load(); // the terms changed under us
      return false;
    }
    setState(() => _nickname = result.nickname);
    return true;
  }

  Future<void> _openMine() async {
    final reload = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => MyProductsScreen(api: _api, blocked: _blocked),
      ),
    );
    // The sign-in or the terms changed under it.
    if (reload == true && mounted) await _load();
  }

  Future<void> _upload() async {
    if (_nickname == null && !await _changeNickname()) return;
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);
    final result = await showDialog<UploadResult>(
      context: context,
      builder: (_) => UploadDialog(api: _api),
    );
    final notice = switch (result) {
      UploadResult.done => l.marketUploadDone,
      UploadResult.unapplied => l.marketUploadUnapplied,
      _ => null,
    };
    if (notice != null) {
      if (mounted) setState(() => _published++);
      messenger.showSnackBar(appSnackBar(content: Text(notice)));
    } else if (result == UploadResult.stale && mounted) {
      await _load();
    }
  }

  void _maybeTutorial() {
    if (!mounted ||
        _view != _View.ready ||
        !ref.read(hintsProvider).contains(Hint.market) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final l = AppLocalizations.of(context);
    final hints = ref.read(hintsProvider.notifier);
    showTutorial(context, [
      (targets: [_listKey], text: l.tutorialProducts),
      (targets: [_cardKey], text: l.tutorialProductCard),
      (targets: [_uploadKey], text: l.tutorialUpload),
    ], () => hints.done(Hint.market));
  }

  @override
  Widget build(BuildContext context) {
    // Checked on every build, so it waits out a dialog over the market.
    if (ref.watch(hintsProvider).contains(Hint.market) && _browsed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeTutorial());
    }
    final l = AppLocalizations.of(context);
    final termsUri = marketTermsUri(privacyUri(ref.watch(privacyUrlProvider)));
    final searching = _view == _View.ready && _query != null;
    // Back, in the bar or of the system, closes the search before the market.
    return PopScope(
      canPop: !searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _query = null);
      },
      child: _scaffold(l, termsUri),
    );
  }

  Widget _scaffold(AppLocalizations l, Uri? termsUri) {
    return Scaffold(
      appBar: AppBar(
        title: _view == _View.ready && _query != null
            // A reload rebuilds the field; it keeps showing the query.
            ? TextFormField(
                initialValue: _query,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(hintText: l.marketSearchHint),
                onFieldSubmitted: (v) => setState(() => _query = v),
              )
            : Text(l.market),
        actions: [
          if (_view == _View.ready) ...[
            IconButton(
              tooltip: _query == null ? l.searchOpen : l.marketSearchClose,
              icon: Icon(_query == null ? Icons.search : Icons.close),
              onPressed: () =>
                  setState(() => _query = _query == null ? '' : null),
            ),
            IconButton(
              key: _uploadKey,
              tooltip: _blocked ? l.marketErrorBlocked : l.marketUpload,
              icon: const Icon(Icons.add),
              onPressed: _blocked ? null : _upload,
            ),
          ],
          // Also without the server: the received items are on the device.
          if (_view != _View.terms) _profile(l, termsUri),
        ],
      ),
      body: SafeArea(
        child: _view == _View.ready
            ? MarketBrowse(
                key: ValueKey(_published),
                api: _api,
                blocked: _blocked,
                query: _query,
                listKey: _listKey,
                cardKey: _cardKey,
                onLoaded: () {
                  if (!_browsed) setState(() => _browsed = true);
                },
                onNickname: (n) => setState(() => _nickname = n),
                // A 401 here goes straight to sign-in, so it cannot loop.
                onLeave: (e) => e.code == 'unauthorized' ? _fail(e) : _load(),
              )
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(KkjTokens.spacing4),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: KkjTokens.spacing7 * 10,
                    ),
                    child: _body(l, termsUri),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _profile(AppLocalizations l, Uri? termsUri) {
    final theme = Theme.of(context);
    return PopupMenuButton<VoidCallback>(
      tooltip: l.marketProfile,
      onSelected: (run) => run(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () => unawaited(
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ReceivedItemsScreen(api: _api),
              ),
            ),
          ),
          child: Text(l.marketReceivedItems),
        ),
        if (_view == _View.ready) ...[
          PopupMenuItem(
            value: () => unawaited(_openMine()),
            child: Text(l.marketMine),
          ),
          PopupMenuItem(
            value: () => unawaited(_changeNickname()),
            child: Text(l.marketChangeNickname),
          ),
          PopupMenuItem(
            enabled: termsUri != null,
            value: () => unawaited(_open(termsUri!)),
            child: Text(l.marketTermsLink),
          ),
        ],
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: KkjTokens.spacingHitMinAndroid,
          minHeight: KkjTokens.spacingHitMinAndroid,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: KkjTokens.spacing6,
                height: KkjTokens.spacing6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Kk.colorSurfaceSunken,
                  border: Border.all(color: Kk.colorBorderHairline),
                ),
                child: Icon(
                  Icons.person_outline,
                  size: KkjTokens.spacing5,
                  color: Kk.colorInkSecondary,
                ),
              ),
              if (_view == _View.ready) ...[
                const SizedBox(width: KkjTokens.spacing2),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: KkjTokens.spacing7 * 3,
                  ),
                  child: Text(
                    _nickname ?? l.marketNoNickname,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l, Uri? termsUri) {
    final theme = Theme.of(context);
    Widget notice(String text, String action, VoidCallback? onPressed) =>
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              liveRegion: true,
              container: true,
              child: Text(text, textAlign: TextAlign.center),
            ),
            const SizedBox(height: KkjTokens.spacing4),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: _hit),
              onPressed: onPressed,
              child: Text(action),
            ),
          ],
        );
    Widget link(String label, Uri? uri) => TextButton(
      style: TextButton.styleFrom(minimumSize: _hit),
      onPressed: uri == null ? null : () => _open(uri),
      child: Text(label),
    );

    return switch (_view) {
      _View.loading => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(semanticsLabel: l.market),
          if (_waking) ...[
            const SizedBox(height: KkjTokens.spacing4),
            Semantics(
              liveRegion: true,
              container: true,
              child: Text(l.marketWaking, textAlign: TextAlign.center),
            ),
          ],
        ],
      ),
      _View.offline => notice(l.marketOffline, l.retry, _load),
      _View.error => notice(l.marketError, l.retry, _load),
      _View.signIn => notice(
        l.marketLoginExpired,
        l.signInWithGoogle,
        _busy ? null : _signIn,
      ),
      _View.terms => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l.marketTermsTitle, style: theme.textTheme.titleLarge),
          ),
          for (final line in [
            l.marketTermsLicense,
            l.marketTermsUpload,
            l.marketTermsData,
            l.marketTermsDelete,
          ]) ...[const SizedBox(height: KkjTokens.spacing3), Text(line)],
          const SizedBox(height: KkjTokens.spacing3),
          Wrap(
            children: [
              link(l.marketTermsFull, termsUri),
              link(l.privacyPolicy, privacyUri(ref.watch(privacyUrlProvider))),
            ],
          ),
          const SizedBox(height: KkjTokens.spacing4),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: _hit),
            onPressed: _busy ? null : _agree,
            child: Text(l.marketAgree),
          ),
        ],
      ),
      _View.ready => const SizedBox.shrink(), // MarketBrowse
    };
  }
}
