// Story 66.3: the report dialog (spec/market.md Reports). Errors show in place
// and keep the input.
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'api.dart';
import 'upload_dialog.dart' show descriptionFormatter;

/// Pops `sent`, or the error code that closes the product popup too; null when
/// cancelled.
class ReportDialog extends StatefulWidget {
  const ReportDialog({
    super.key,
    required this.api,
    required this.productId,
    this.commentId,
  });

  final MarketApi api;
  final String productId;

  /// Set: the report is about this comment, not the product.
  final String? commentId;

  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  final _text = TextEditingController();
  String? _reason;
  String? _error; // an error code
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.commentId case final id?) {
        await widget.api.reportComment(id, _reason!, _text.text);
      } else {
        await widget.api.report(widget.productId, _reason!, _text.text);
      }
      // Closed from outside it still animates: a pop would take another route.
      if (!mounted || ModalRoute.of(context)?.isActive != true) return;
      Navigator.of(context).pop('sent');
    } on MarketException catch (e) {
      if (!mounted || ModalRoute.of(context)?.isActive != true) return;
      if (const {
        'notFound',
        'unauthorized',
        'termsRequired',
      }.contains(e.code)) {
        Navigator.of(context).pop(e.code);
        return;
      }
      setState(() {
        _error = e.code;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final error = switch (_error) {
      null => null,
      'rateLimited' => l.marketRateLimited,
      'badDescription' => l.marketErrorBadDescription,
      'offline' => l.marketOffline,
      _ => l.marketFailed,
    };
    return PopScope(
      canPop: !_busy, // the answer would be lost from view
      child: AlertDialog(
        scrollable: true,
        title: Text(l.marketReportTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v),
              child: Column(
                children: [
                  for (final (value, label) in [
                    ('copyright', l.marketReportCopyright),
                    ('inappropriate', l.marketReportInappropriate),
                    ('spam', l.marketReportSpam),
                    ('other', l.marketReportOther),
                  ])
                    RadioListTile<String>(value: value, title: Text(label)),
                ],
              ),
            ),
            TextField(
              controller: _text,
              minLines: 1,
              maxLines: 4,
              inputFormatters: [descriptionFormatter],
              decoration: InputDecoration(labelText: l.marketReportDescription),
            ),
            if (error != null)
              Semantics(
                liveRegion: true,
                container: true,
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: _busy || _reason == null ? null : _send,
            child: Text(l.marketReportSend),
          ),
        ],
      ),
    );
  }
}
