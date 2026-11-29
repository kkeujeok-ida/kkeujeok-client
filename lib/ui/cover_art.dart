import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../library/library_rules.dart';
import '../model/custom_rules.dart' show userCoverPrefix;
import '../model/tool_visibility.dart' show artShown;
import '../storage/user_assets.dart';
import 'choice_row.dart';
import 'custom_assets.dart';
import 'providers.dart';
import 'received.dart';

const _coverDir = 'lib/design_tokens/covers/';

typedef CoverEntry = ({String id, String ko, String en, String file});

/// The valid covers of `design_tokens/covers/index.json`, in display order.
/// An unreadable index gives an empty list (no covers offered or drawn).
final coverIndexProvider = FutureProvider<List<CoverEntry>>((ref) async {
  try {
    final text = await rootBundle.loadString('${_coverDir}index.json');
    return libraryCoverEntries(jsonDecode(text));
  } catch (_) {
    return const [];
  }
});

String coverName(BuildContext context, CoverEntry e) =>
    Localizations.localeOf(context).languageCode == 'ko' ? e.ko : e.en;

/// The cover picture; colors are its own, whatever the theme.
class CoverArt extends StatelessWidget {
  const CoverArt(this.file, {super.key});
  final String file;

  @override
  Widget build(BuildContext context) => file.endsWith('.svg')
      ? SvgPicture.asset(
          '$_coverDir$file',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        )
      : Image.asset(
          '$_coverDir$file',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        );
}

/// "표지 없음" plus the index covers as one-choice tiles. [selected] is a
/// cover id, or null for none (an id this app does not know selects nothing).
class CoverChoice extends ConsumerWidget {
  const CoverChoice({
    super.key,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final String? selected;
  final ValueChanged<String?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final covers = ref.watch(coverIndexProvider).value ?? const [];
    final off = ref.watch(toolsOffProvider);
    bool shown(String key, String id) =>
        artShown(off, 'cover', key, id == selected);
    final users =
        ref.watch(userAssetListProvider(CustomKind.cover)).value ?? const [];
    final received = receivedImages(
      ref.watch(libraryRecordsProvider).value ?? const [],
      CustomKind.cover,
      users,
    );
    ChoiceItem item(String? id, String name, Widget art) => ChoiceItem(
      id: id ?? 'none',
      name: name,
      art: art,
      selected: id == selected,
      semanticLabel: id == selected
          ? l.coverOptionSelected(name)
          : l.coverOptionUnselected(name),
      onTap: () => onChanged(id),
    );
    return ChoiceRow(
      artSize: const Size(60, 80),
      enabled: enabled,
      onReorderUser: (from, to) =>
          moveUserAsset(ref, CustomKind.cover, from, to),
      items: [
        addChoice(l.customAddCover, () async {
          final a = await addUserAsset(context, ref, CustomKind.cover);
          if (a != null) onChanged('$userCoverPrefix${a.hash}');
        }),
        item(null, l.coverNone, const Center(child: Icon(Icons.block))),
        for (final c in covers)
          if (shown(c.id, c.id))
            item(c.id, coverName(context, c), CoverArt(c.file)),
        for (final (i, a) in users.indexed)
          if (shown(a.hash, '$userCoverPrefix${a.hash}'))
            ChoiceItem(
              id: a.hash,
              name: userAssetName(l, a, i),
              art: UserImage(a.hash),
              selected: '$userCoverPrefix${a.hash}' == selected,
              semanticLabel: userAssetName(l, a, i),
              userIndex: i,
              onTap: () => onChanged('$userCoverPrefix${a.hash}'),
              onRename: () => renameUserAsset(
                context,
                ref,
                CustomKind.cover,
                a,
                userAssetName(l, a, i),
              ),
              onDelete: () async {
                final id = '$userCoverPrefix${a.hash}';
                if (await deleteUserAsset(
                      context,
                      ref,
                      CustomKind.cover,
                      a.hash,
                    ) &&
                    id == selected) {
                  onChanged(null);
                }
              },
            ),
        for (final r in received)
          if (shown(r.hash, '$userCoverPrefix${r.hash}'))
            ChoiceItem(
              id: r.hash,
              name: r.name,
              art: UserImage(r.hash),
              selected: '$userCoverPrefix${r.hash}' == selected,
              semanticLabel: r.name,
              onTap: () => onChanged('$userCoverPrefix${r.hash}'),
            ),
      ],
    );
  }
}

/// Story 7.3 [표지 변경]: resolves to `(id: <cover id or null>)`, or null
/// when dismissed.
Future<({String? id})?> showCoverSheet(
  BuildContext context, {
  required String? selected,
}) => showModalBottomSheet<({String? id})>(
  context: context,
  showDragHandle: true,
  builder: (ctx) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(KkjTokens.spacing4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              AppLocalizations.of(ctx).noteCover,
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: KkjTokens.spacing3),
          CoverChoice(
            selected: selected,
            onChanged: (id) => Navigator.of(ctx).pop((id: id)),
          ),
        ],
      ),
    ),
  ),
);
