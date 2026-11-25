import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'providers.dart';

/// The star of a note or folder card (spec/favorites.md): empty, filled when
/// the id is a favorite. 48 dp touch area.
class FavoriteStar extends ConsumerWidget {
  const FavoriteStar(this.id, {this.small = false, super.key});

  final String id;

  /// 28 dp box with a 16 dp star, same as the small ⋯ button of a card.
  final bool small;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(favoritesProvider.select((f) => f.contains(id)));
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: on ? l10n.favoriteRemove : l10n.favoriteAdd,
      isSelected: on,
      onPressed: () => ref.read(favoritesProvider.notifier).toggle(id),
      style: IconButton.styleFrom(
        minimumSize: small ? const Size(28, 28) : const Size(48, 48),
        padding: small ? EdgeInsets.zero : null,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      iconSize: small ? 16 : null,
      icon: const Icon(Icons.star_border),
      selectedIcon: Icon(Icons.star, color: scheme.primary),
    );
  }
}
