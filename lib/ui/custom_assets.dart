import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../storage/image_intake.dart';
import '../storage/user_assets.dart';
import 'kk.dart';
import 'providers.dart';
import 'snack.dart';

String _errorText(AppLocalizations l, String code) => switch (code) {
  'tooLarge' => l.customTooLarge,
  'tooSmall' => l.customTooSmall,
  'tooManyPixels' => l.customTooManyPixels,
  'limitReached' => l.customLimitReached,
  _ => l.customUnsupported,
};

/// [표지 추가] / [속지 추가]: the gallery, the `custom.accept` check, the
/// store. Returns the new asset, or null (cancelled, or refused with a
/// notice). Story 32.5.
Future<UserAsset?> addUserAsset(
  BuildContext context,
  WidgetRef ref,
  CustomKind kind,
) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(appSnackBar(content: Text(text)));
  final r = await ref.read(imageIntakeProvider).pick(IntakeSource.gallery);
  if (r.failure == IntakeFailure.cancelled) return null;
  if (r.image == null) {
    say(
      r.failure == IntakeFailure.tooLarge
          ? l.customTooLarge
          : l.customUnsupported,
    );
    return null;
  }
  final out = await ref.read(userAssetsProvider).add(kind, r.image!);
  if (out.error != null) {
    say(_errorText(l, out.error!));
    return null;
  }
  ref.read(assetSyncProvider).markLocal(out.asset!.hash);
  ref.invalidate(userAssetListProvider(kind));
  return out.asset;
}

/// Asks, then drops the image from the list. The file stays: notes that use
/// it keep drawing it (spec/custom.md).
Future<bool> deleteUserAsset(
  BuildContext context,
  WidgetRef ref,
  CustomKind kind,
  String hash,
) async {
  final l = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.customDeleteTitle),
      content: Text(l.customDeleteBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l.customDelete),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await ref.read(userAssetsProvider).remove(kind, hash);
  ref.invalidate(userAssetListProvider(kind));
  return true;
}

/// The stored image of [hash], cover fit; grey while it is not on this device
/// (a note from another device: fetched in the background).
class UserImage extends ConsumerWidget {
  const UserImage(this.hash, {super.key});
  final String hash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(assetSyncProvider);
    final store = ref.read(assetStoreProvider);
    sync.ensure({hash: ''});
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) => FutureBuilder<List<int>?>(
        key: ValueKey(sync.local.contains(hash)),
        future: store.read(hash),
        builder: (context, snap) => snap.data == null
            ? const ColoredBox(color: Color(0xFFE0E0E0))
            : Image.memory(
                Uint8List.fromList(snap.data!),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
      ),
    );
  }
}

/// A 60 x 80 choice tile of a user image; long press (or the delete
/// accessibility action) removes it.
Widget userImageTile(
  BuildContext context, {
  required String name,
  required Widget art,
  required bool selected,
  required VoidCallback? onTap,
  VoidCallback? onDelete,
}) {
  final theme = Theme.of(context);
  final l = AppLocalizations.of(context);
  return Semantics(
    selected: selected,
    button: true,
    label: name,
    excludeSemantics: true,
    onTap: onTap,
    customSemanticsActions: {
      if (onDelete != null)
        CustomSemanticsAction(label: l.customDelete): onDelete,
    },
    child: InkWell(
      onTap: onTap,
      onLongPress: onDelete,
      borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
      child: Padding(
        padding: const EdgeInsets.all(KkjTokens.spacing1),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 80,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected ? Kk.colorAccent : Kk.componentsInputBorder,
                  width: selected ? 2 : 1,
                ),
                borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
              ),
              child: art,
            ),
            const SizedBox(height: KkjTokens.spacing1),
            Text(
              name,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The add tile (a plus); [label] is its name.
Widget addImageTile(BuildContext context, String label, VoidCallback? onTap) =>
    userImageTile(
      context,
      name: label,
      art: const Center(child: Icon(Icons.add)),
      selected: false,
      onTap: onTap,
    );
