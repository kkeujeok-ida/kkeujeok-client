// The nickname dialog of the market. Errors show in place and keep the input.
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'api.dart';
import 'validation.dart';

/// [nickname] is the saved one, or null when the terms must be shown again.
typedef NicknameResult = ({String? nickname});

class NicknameDialog extends StatefulWidget {
  const NicknameDialog({super.key, required this.api, required this.initial});

  final MarketApi api;
  final String initial;

  @override
  State<NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<NicknameDialog> {
  late final _text = TextEditingController(text: widget.initial);
  String? _error; // an error code
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on MarketException catch (e) {
      if (!mounted) return;
      if (e.code == 'termsRequired') {
        Navigator.of(context).pop<NicknameResult>((nickname: null));
        return;
      }
      _error = e.code;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() => _run(() async {
    final check = marketText('nickname', _text.text);
    if (check['ok'] != true) throw const MarketException('badNickname');
    final saved = await widget.api.setNickname(check['value'] as String);
    if (mounted) {
      Navigator.of(context).pop<NicknameResult>((nickname: saved));
    }
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final error = switch (_error) {
      null => null,
      'badNickname' => l.marketNicknameBad,
      'nicknameTaken' => l.marketNicknameTaken,
      'rateLimited' => l.marketRateLimited,
      'offline' => l.marketOffline,
      'unauthorized' => l.marketLoginExpired,
      _ => l.networkError,
    };
    return PopScope(
      canPop: !_busy, // a save in flight would be lost from view
      child: AlertDialog(
        scrollable: true,
        title: Text(
          widget.initial.isEmpty ? l.marketSetNickname : l.marketChangeNickname,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _text,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: l.marketNicknameLabel,
                errorText: error,
                errorMaxLines: 3,
              ),
            ),
            if (_error == 'unauthorized')
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        if (!await widget.api.signIn()) {
                          throw const MarketException('unauthorized');
                        }
                      }),
                child: Text(l.signInWithGoogle),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(l.marketSave),
          ),
        ],
      ),
    );
  }
}
