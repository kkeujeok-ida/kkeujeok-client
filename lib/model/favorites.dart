// favorites.toggle / favorites.list (spec/favorites.md).

/// Adds [id] at the end, or removes it when present; duplicates dropped.
List<String> favoritesToggle(List<String> favorites, String id) {
  final out = <String>[];
  for (final f in favorites) {
    if (!out.contains(f)) out.add(f);
  }
  if (!out.remove(id)) out.add(id);
  return out;
}

/// The favorites that still exist, in favorites order, once each.
List<String> favoritesList(List<String> favorites, Iterable<String> existing) {
  final have = existing.toSet();
  final out = <String>[];
  for (final f in favorites) {
    if (have.contains(f) && !out.contains(f)) out.add(f);
  }
  return out;
}
