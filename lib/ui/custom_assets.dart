import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../storage/image_intake.dart';
import '../storage/user_assets.dart';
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
  final have = await ref.read(userAssetsProvider).list(kind);
  var n = have.length + 1;
  while (have.any((a) => a.name == l.customImageName(n))) {
    n++;
  }
  final out = await ref
      .read(userAssetsProvider)
      .add(kind, r.image!, name: l.customImageName(n));
  if (out.error != null) {
    say(_errorText(l, out.error!));
    return null;
  }
  ref.read(assetSyncProvider).markLocal(out.asset!.hash);
  ref.invalidate(userAssetListProvider(kind));
  return out.asset;
}

/// The label of the [i]-th user image: its own name, else "내 이미지 N".
String userAssetName(AppLocalizations l, UserAsset a, int i) =>
    a.name ?? l.customImageName(i + 1);

/// Asks for a new name and stores it (blank = the default name).
Future<void> renameUserAsset(
  BuildContext context,
  WidgetRef ref,
  CustomKind kind,
  UserAsset a,
  String current,
) async {
  final l = AppLocalizations.of(context);
  final c = TextEditingController(text: current);
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.customRename),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLength: userAssetNameMax,
        decoration: InputDecoration(labelText: l.customNameLabel),
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(c.text),
          child: Text(l.customSave),
        ),
      ],
    ),
  );
  c.dispose();
  if (name == null) return;
  await ref.read(userAssetsProvider).rename(kind, a.hash, name);
  ref.invalidate(userAssetListProvider(kind));
}

/// Stores the new order after a drag.
Future<void> moveUserAsset(
  WidgetRef ref,
  CustomKind kind,
  int from,
  int to,
) async {
  await ref.read(userAssetsProvider).move(kind, from, to);
  ref.invalidate(userAssetListProvider(kind));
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
