import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'snack.dart';

/// Story 55.2: an export is saved on the device first; sharing is the notice's
/// own button. A cancelled save says nothing; a failed one says so. A share
/// that is cancelled or fails changes nothing (the file is saved).
Future<void> saveThenOfferShare({
  required ScaffoldMessengerState? messenger,
  required AppLocalizations l10n,
  required File file,
  required String mime,
  required Future<bool> Function(File file, String mime) save,
  required Future<void> Function(File file) share,
}) async {
  void say(SnackBar bar) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(bar);
  try {
    if (!await save(file, mime)) return; // the person closed the dialog
  } catch (_) {
    say(appSnackBar(content: Text(l10n.exportSaveFailed)));
    return;
  }
  final name = file.uri.pathSegments.last;
  say(
    appSnackBar(
      content: Text(l10n.exportSaved(name)),
      action: SnackBarAction(
        label: l10n.exportShare,
        onPressed: () async {
          try {
            await share(file);
          } catch (_) {
            // Sharing is optional: the file is already saved.
          }
        },
      ),
    ),
  );
}
