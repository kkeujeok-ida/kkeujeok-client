// Story 64.7: market entry (terms gate, top bar, profile menu).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../ui/kk.dart';
import '../ui/providers.dart';
import '../ui/snack.dart';
import 'api.dart';
import 'nickname_dialog.dart';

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
        final nickname = await _api.nickname();
        if (!mounted) return;
        _nickname = nickname;
      }
      _termsVersion = terms.version;
      _show(terms.accepted ? _View.ready : _View.terms);
    } on MarketException catch (e) {
      if (mounted) _fail(e);
    }
  }

  void _show(_View view) {
    _timer?.cancel();
    setState(() => _view = view);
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

  Future<void> _changeNickname() async {
    final result = await showDialog<NicknameResult>(
      context: context,
      builder: (_) => NicknameDialog(api: _api, initial: _nickname ?? ''),
    );
    if (!mounted || result == null) return;
    if (result.nickname == null) {
      await _load(); // the terms changed under us
    } else {
      setState(() => _nickname = result.nickname);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final termsUri = marketTermsUri(privacyUri(ref.watch(privacyUrlProvider)));
    return Scaffold(
      appBar: AppBar(
        title: Text(l.market),
        actions: [if (_view == _View.ready) _profile(l, termsUri)],
      ),
      body: SafeArea(
        child: Center(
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
          value: () => unawaited(_changeNickname()),
          child: Text(l.marketChangeNickname),
        ),
        PopupMenuItem(
          enabled: termsUri != null,
          value: () => unawaited(_open(termsUri!)),
          child: Text(l.marketTermsLink),
        ),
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
      _View.ready => Text(l.marketEmpty, textAlign: TextAlign.center),
    };
  }
}
