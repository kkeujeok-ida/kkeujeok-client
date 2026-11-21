import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/ui/export_save.dart';

Future<void> _run(
  WidgetTester t, {
  required Future<bool> Function(File, String) save,
  required List<String> shared,
}) async {
  await t.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => saveThenOfferShare(
              messenger: ScaffoldMessenger.of(context),
              l10n: AppLocalizations.of(context),
              file: File('/tmp/note.pdf'),
              mime: 'application/pdf',
              save: save,
              share: (f) async => shared.add(f.path),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('go'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('saved: the notice names the file; sharing only on the button', (
    t,
  ) async {
    final shared = <String>[];
    await _run(t, save: (_, _) async => true, shared: shared);
    expect(find.text('Saved: note.pdf'), findsOneWidget);
    expect(shared, isEmpty); // no share sheet by itself
    await t.tap(find.text('Share'));
    await t.pump();
    expect(shared, ['/tmp/note.pdf']);
  });

  testWidgets('a failed save says so and offers no share', (t) async {
    final shared = <String>[];
    await _run(t, save: (_, _) async => throw Exception('disk'), shared: shared);
    expect(find.text('Could not save.'), findsOneWidget);
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('a cancelled save says nothing', (t) async {
    final shared = <String>[];
    await _run(t, save: (_, _) async => false, shared: shared);
    expect(find.byType(SnackBar), findsNothing);
    expect(shared, isEmpty);
  });
}
