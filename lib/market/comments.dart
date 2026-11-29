// Story 68.6: the comments of the product detail (spec/market.md Comments).
// One level of replies. Typed text stays through every failure.
import 'dart:async';

import 'package:flutter/material.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../ui/kk.dart';
import '../ui/snack.dart';
import 'api.dart';
import 'nickname_dialog.dart';
import 'report_dialog.dart';
import 'validation.dart';

const _hit = Size(
  KkjTokens.spacingHitMinAndroid,
  KkjTokens.spacingHitMinAndroid,
);

class MarketComments extends StatefulWidget {
  const MarketComments({
    super.key,
    required this.api,
    required this.productId,
    required this.blocked,
    required this.received,
    required this.onClose,
    required this.onNickname,
  });

  final MarketApi api;
  final String productId;
  final bool blocked;

  /// Turns true after a receive: the role is then read again.
  final bool received;

  /// Closes the popup for `notFound` or `termsRequired`.
  final bool Function(MarketException) onClose;
  final ValueChanged<String> onNickname;

  @override
  State<MarketComments> createState() => _MarketCommentsState();
}

class _MarketCommentsState extends State<MarketComments> {
  List<MarketComment>? _items;
  String? _next;
  String _role = 'none';
  bool _loading = false;
  late bool _blocked = widget.blocked;
  int _seq = 0; // only the newest list answer counts

  /// The input per parent comment; '' is the new comment.
  final _inputs = <String, TextEditingController>{};

  /// The parent whose reply input is open.
  String? _replying;
  bool _sending = false;

  /// The last failed load, and the last failed action with its place.
  String? _loadError;
  ({String code, String key})? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(MarketComments old) {
    super.didUpdateWidget(old);
    if (widget.blocked) _blocked = true;
    if (widget.received && !old.received) unawaited(_load());
  }

  @override
  void dispose() {
    for (final c in _inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _input(String key) =>
      _inputs[key] ??= TextEditingController();

  /// True: the popup closes. A dead login stays, so that the input does.
  bool _leaves(MarketException e) =>
      (e.code == 'notFound' || e.code == 'termsRequired') && widget.onClose(e);

  Future<void> _load([String? cursor]) async {
    final mine = ++_seq;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final page = await widget.api.comments(widget.productId, cursor);
      if (!mounted || mine != _seq) return;
      setState(() {
        _items = {
          for (final c in [if (cursor != null) ...?_items, ...page.items])
            c.id: c,
        }.values.toList();
        _next = page.nextCursor;
        _role = page.role;
        _loading = false;
      });
    } on MarketException catch (e) {
      if (!mounted || mine != _seq || _leaves(e)) return;
      setState(() {
        _loadError = e.code;
        _loading = false;
      });
    }
  }

  /// A failed action at [key]. A `notFound` may be the comment only: reading
  /// the list again closes the popup when it is the product.
  Future<void> _failed(MarketException e, String key) async {
    if (e.code == 'termsRequired' && _leaves(e)) return;
    if (const {'notFound', 'notReceived', 'notOwner'}.contains(e.code)) {
      await _load();
      if (!mounted) return;
    }
    setState(() {
      if (e.code == 'blocked') {
        _blocked = true;
      } else {
        _error = (code: e.code, key: key);
      }
    });
  }

  Future<void> _send(String key) async {
    if (_sending || _input(key).text.trim().isEmpty) return;
    final check = marketText('comment', _input(key).text);
    if (check['ok'] != true) {
      setState(() => _error = (code: 'badComment', key: key));
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final body = check['value'] as String;
      final parent = key.isEmpty ? null : key;
      MarketComment sent;
      try {
        sent = await widget.api.comment(widget.productId, body, parent);
      } on MarketException catch (e) {
        if (e.code != 'nicknameRequired' || !mounted) rethrow;
        if (!await _askNickname() || !mounted) return;
        sent = await widget.api.comment(widget.productId, body, parent);
      }
      if (!mounted) return;
      setState(() {
        _input(key).clear();
        final items = _items ?? const <MarketComment>[];
        if (parent == null) {
          _items = [sent, ...items];
        } else {
          _replying = null;
          _items = [
            for (final c in items)
              c.id == parent ? c.withReplies([...c.replies, sent]) : c,
          ];
        }
      });
    } on MarketException catch (e) {
      if (mounted) await _failed(e, key);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// True: a nickname was saved.
  Future<bool> _askNickname() async {
    final result = await showDialog<NicknameResult>(
      context: context,
      builder: (_) => NicknameDialog(api: widget.api, initial: ''),
    );
    if (!mounted || result == null) return false;
    final name = result.nickname;
    if (name == null) {
      widget.onClose(const MarketException('termsRequired'));
      return false;
    }
    widget.onNickname(name);
    return true;
  }

  Future<void> _signIn() async {
    var ok = false;
    try {
      ok = await widget.api.signIn();
    } on MarketException catch (_) {}
    if (!mounted || !ok) return;
    setState(() => _error = null);
    if (_loadError != null) await _load();
  }

  /// A deleted comment stays, without its text, only while it has replies.
  void _removed(String id) {
    final items = <MarketComment>[];
    for (final c in _items ?? const <MarketComment>[]) {
      final replies = [
        for (final r in c.replies)
          if (r.id != id) r,
      ];
      final gone = c.id == id || c.body == null;
      if (gone && replies.isEmpty) continue;
      items.add(
        c.id == id
            ? MarketComment(
                id: id,
                author: null,
                body: null,
                mine: false,
                byUploader: false,
                replies: replies,
              )
            : c.withReplies(replies),
      );
    }
    setState(() {
      _items = items;
      if (_replying == id) _replying = null;
    });
  }

  Future<void> _delete(String id) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        content: Text(l.marketCommentDeleteBody),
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
            child: Text(l.marketMineDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _error = null);
    try {
      await widget.api.deleteComment(id);
      if (mounted) _removed(id);
    } on MarketException catch (e) {
      if (mounted) await _failed(e, id);
    }
  }

  Future<void> _report(String id) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _error = null);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => ReportDialog(
        api: widget.api,
        productId: widget.productId,
        commentId: id,
      ),
    );
    if (result == 'sent') {
      messenger.showSnackBar(appSnackBar(content: Text(l.marketReportSent)));
    } else if (result != null && mounted) {
      await _failed(MarketException(result), id);
    }
  }

  Widget _alert(AppLocalizations l, String code, [String? text]) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        liveRegion: true,
        container: true,
        child: Text(
          text ??
              switch (code) {
                'offline' => l.marketOffline,
                'unauthorized' => l.marketSignInAgain,
                'badComment' => l.marketCommentBad,
                'rateLimited' => l.marketCommentRateLimited,
                'notReceived' => l.marketCommentNotReceived,
                'notOwner' => l.marketCommentNotOwner,
                'nicknameRequired' => l.marketErrorNicknameRequired,
                'notFound' => l.marketCommentDeleted,
                _ => l.marketFailed,
              },
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
      if (code == 'unauthorized')
        TextButton(
          style: TextButton.styleFrom(minimumSize: _hit),
          onPressed: _signIn,
          child: Text(l.signInWithGoogle),
        ),
    ],
  );

  Widget _field(AppLocalizations l, String key, String label) => TextField(
    key: ValueKey('comment-input-$key'),
    controller: _input(key),
    enabled: !_blocked,
    readOnly: _sending,
    minLines: 1,
    maxLines: 4,
    scrollPadding: const EdgeInsets.all(KkjTokens.spacing7),
    decoration: InputDecoration(
      labelText: label,
      // Inside the field: what keeps the text in sight keeps the button too.
      suffixIcon: IconButton(
        tooltip: l.marketReportSend,
        icon: const Icon(Icons.send),
        onPressed: _blocked || _sending ? null : () => _send(key),
      ),
    ),
  );

  Widget _comment(AppLocalizations l, MarketComment c, {bool reply = false}) {
    final theme = Theme.of(context);
    final deleted = c.body == null;
    final error = _error;
    Widget action(String label, VoidCallback? onPressed) => TextButton(
      style: TextButton.styleFrom(minimumSize: _hit),
      onPressed: onPressed,
      child: Text(label),
    );
    return Column(
      key: ValueKey(c.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: KkjTokens.spacing3),
        if (deleted)
          Text(
            l.marketCommentDeleted,
            style: TextStyle(color: Kk.colorInkSecondary),
          )
        else ...[
          Text(
            c.byUploader
                ? '${c.author} · ${l.marketCommentUploader}'
                : '${c.author}',
            style: theme.textTheme.labelMedium,
          ),
          Text(c.body!),
          Wrap(
            children: [
              if (!reply && _role == 'uploader')
                action(
                  l.marketCommentReply,
                  _blocked ? null : () => setState(() => _replying = c.id),
                ),
              c.mine
                  ? action(l.marketMineDelete, () => _delete(c.id))
                  : action(l.marketReport, () => _report(c.id)),
            ],
          ),
        ],
        if (error != null && error.key == c.id) _alert(l, error.code),
        if (c.replies.isNotEmpty || _replying == c.id)
          Padding(
            padding: const EdgeInsets.only(left: KkjTokens.spacing5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in c.replies) _comment(l, r, reply: true),
                if (_replying == c.id && _role == 'uploader')
                  _field(l, c.id, l.marketCommentReplyHint),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final items = _items;
    final error = _error;
    // An error whose comment is gone (or of the new comment) shows at the top.
    final atComment =
        error != null &&
        (items ?? const <MarketComment>[]).any(
          (c) => c.id == error.key || c.replies.any((r) => r.id == error.key),
        );
    // A reload may not bring back the place of a typed text (a later page, a
    // changed role): its input then stays at the top.
    final replying = _replying;
    final orphan =
        replying != null &&
        !(_role == 'uploader' &&
            (items ?? const <MarketComment>[]).any((c) => c.id == replying));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l.marketComments,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: KkjTokens.spacing3),
        if (_blocked && _role != 'none') Text(l.marketCommentBlocked),
        if (_role == 'receiver' || _input('').text.isNotEmpty)
          _field(l, '', l.marketCommentHint),
        if (orphan) _field(l, replying, l.marketCommentReplyHint),
        if (error != null && !atComment) _alert(l, error.code),
        if (items != null && items.isEmpty && _next == null)
          Text(l.marketCommentEmpty),
        for (final c in items ?? const <MarketComment>[]) _comment(l, c),
        if (_loading) LinearProgressIndicator(semanticsLabel: l.marketLoading),
        if (_loadError case final code?) ...[
          _alert(
            l,
            code,
            code == 'offline' ? l.marketOffline : l.marketCommentLoadFailed,
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: _hit),
            onPressed: () => _load(items == null ? null : _next),
            child: Text(l.retry),
          ),
        ] else if (_next case final next?)
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: _hit),
            onPressed: _loading ? null : () => _load(next),
            child: Text(l.marketMineMore),
          ),
      ],
    );
  }
}
