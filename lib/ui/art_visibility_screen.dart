import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../model/tool_visibility.dart';
import '../storage/user_assets.dart';
import 'choice_row.dart';
import 'cover_art.dart';
import 'custom_assets.dart';
import 'providers.dart';
import 'received.dart';

/// Settings: turn each page background or cover on or off
/// (spec/tool-visibility.md).
class ArtVisibilityScreen extends ConsumerWidget {
  const ArtVisibilityScreen(this.kind, {super.key});

  final CustomKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final off = ref.watch(toolsOffProvider);
    final mine =
        ref.watch(userAssetListProvider(kind)).value ?? const <UserAsset>[];
    final received = receivedImages(
      ref.watch(libraryRecordsProvider).value ?? const [],
      kind,
      mine,
    );
    final paper = kind == CustomKind.paper;
    final items = <(String, String, Widget)>[
      if (paper)
        for (final (id, name) in [
          ('lined', l.backgroundLined),
          ('grid', l.backgroundGrid),
          ('dot', l.backgroundDot),
          ('grid-s', l.backgroundGridSmall),
          ('dot-s', l.backgroundDotSmall),
          ('cornell', l.backgroundCornell),
          ('cornell-lined', l.backgroundCornellLined),
          ('lined-wide', l.backgroundLinedWide),
        ])
          (id, name, PaperPreview(kind: id, paper: 'white', landscape: false))
      else
        for (final c in ref.watch(coverIndexProvider).value ?? const [])
          (c.id, coverName(context, c), CoverArt(c.file)),
      for (final (i, a) in mine.indexed)
        (a.hash, userAssetName(l, a, i), UserImage(a.hash)),
      for (final r in received) (r.hash, r.name, UserImage(r.hash)),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(paper ? l.paperVisibilityTitle : l.coverVisibilityTitle),
      ),
      // Built in full so each row stays reachable by a screen reader.
      body: SingleChildScrollView(
        child: Column(
          children: [
            for (final (id, name, art) in items)
              SwitchListTile(
                key: ValueKey('${kind.name}:$id'),
                secondary: ExcludeSemantics(
                  child: SizedBox(width: 30, height: 40, child: art),
                ),
                title: Text(name),
                value: artShown(off, kind.name, id),
                onChanged: (v) => ref
                    .read(toolsOffProvider.notifier)
                    .set('${kind.name}:$id', !v),
              ),
          ],
        ),
      ),
    );
  }
}
