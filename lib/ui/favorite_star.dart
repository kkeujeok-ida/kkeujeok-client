import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'providers.dart';

/// The star of a note or folder card (spec/favorites.md): empty, filled when
/// the id is a favorite. 48 dp touch area.
class FavoriteStar extends ConsumerWidget {
  const FavoriteStar(this.id, {super.key});

  final String id;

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
        backgroundColor: scheme.surface.withValues(alpha: 0.7),
        minimumSize: const Size(48, 48),
      ),
      icon: const Icon(Icons.star_border),
      selectedIcon: Icon(Icons.star, color: scheme.primary),
    );
  }
}
