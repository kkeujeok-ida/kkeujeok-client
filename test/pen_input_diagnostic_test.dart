import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/l10n/app_localizations.dart';
import 'package:kkeujeok/ui/pen_input_diagnostic.dart';

void main() {
  testWidgets('shows raw native events', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PenInputDiagnosticScreen(),
      ),
    );
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      penDiagChannel.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('event', 'touch buttonState=0x2'),
      ),
      (_) {},
    );
    await t.pump();
    expect(find.text('raw touch buttonState=0x2'), findsOneWidget);
  });
}
