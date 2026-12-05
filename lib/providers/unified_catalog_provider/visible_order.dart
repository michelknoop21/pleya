part of '../unified_catalog_provider.dart';

/// How a refresh that keeps the visible cards in place folds the merge's
/// fresh answer into what is on screen.
extension _VisibleOrder on UnifiedCatalogProvider {
  /// Content can arrive ahead of the viewport, or change a title's sort
  /// data. Both update cards in their existing positions; only an explicit
  /// refresh/query change applies the new global order. Match memberships as
  /// well as group ids so changed identity facts retain the session's keys.
  UnifiedCatalogSnapshot _inVisibleOrder(UnifiedCatalogSnapshot fresh) {
    // groupId is a session/bucket key, not a unique concrete membership:
    // weak ambiguous editions may legitimately have the same groupId.
    final bySource = {
      for (var index = 0; index < fresh.groups.length; index++)
        for (final source in fresh.groups[index].sources) source.sourceKey: index,
    };
    final keepUnobserved = !fresh.isComplete || fresh.failedLibraryIds.isNotEmpty;
    final groups = <UnifiedMediaGroup>[];
    final published = <int, int>{};
    for (final old in _snapshot.groups) {
      final matches = old.sources.map((source) => bySource[source.sourceKey]).nonNulls.toSet();
      final match =
          matches.where((index) => fresh.groups[index].groupId == old.groupId).firstOrNull ?? matches.firstOrNull;
      if (match == null) {
        if (keepUnobserved) groups.add(old);
        continue;
      }
      final updated = fresh.groups[match];
      final unobserved = keepUnobserved
          ? old.sources.where((source) => !bySource.containsKey(source.sourceKey)).toList()
          : const <UnifiedMediaSource>[];
      if (unobserved.isNotEmpty && updated.groupId != old.groupId) {
        // Only a rematched sibling was observed. Its new group does not
        // establish a new identity for the siblings still outside the prefix.
        groups.add(_withSources(old, unobserved));
        continue;
      }
      final previousIndex = published[match];
      if (previousIndex != null) {
        // Two old groups may now merge. Carry their still-unobserved members
        // into the one published candidate, without publishing it twice.
        final existing = groups[previousIndex];
        groups[previousIndex] = _withSources(existing, [
          ...existing.sources,
          if (keepUnobserved) ...old.sources.where((source) => !bySource.containsKey(source.sourceKey)),
        ]);
        continue;
      }
      final sources = {
        for (final source in old.sources)
          if (keepUnobserved && !bySource.containsKey(source.sourceKey)) source.sourceKey: source,
        // A fresh observation replaces its old item; a member observed in a
        // different candidate is never retained here after a split/rematch.
        for (final source in updated.sources) source.sourceKey: source,
      };
      // Keep the old membership order as the card's continuity anchor.
      final ordered = [
        for (final source in old.sources)
          if (sources.containsKey(source.sourceKey)) sources.remove(source.sourceKey)!,
        ...sources.values,
      ];
      published[match] = groups.length;
      groups.add(_withSources(updated, ordered, groupId: old.groupId));
    }
    final lastPlaced = published.keys.fold(-1, (a, b) => a > b ? a : b);
    for (var index = 0; index < fresh.groups.length; index++) {
      if (published.containsKey(index)) continue;
      if (index < lastPlaced) _outOfPlace = true;
      groups.add(fresh.groups[index]);
    }
    return UnifiedCatalogSnapshot(
      groups: List.unmodifiable(groups),
      failedLibraryIds: fresh.failedLibraryIds,
      initialLoadFailed: groups.isEmpty && fresh.initialLoadFailed,
      isComplete: fresh.isComplete && fresh.failedLibraryIds.isEmpty,
    );
  }

  UnifiedMediaGroup _withSources(UnifiedMediaGroup group, List<UnifiedMediaSource> sources, {String? groupId}) {
    final members = {for (final source in sources) source.sourceKey: source};
    final preferred = members.keys.where(_rememberedSourceKeys.contains).firstOrNull;
    return UnifiedMediaGroup(
      groupId: groupId ?? group.groupId,
      identity: group.identity,
      sources: members.values.toList(),
      representativeSourceKey: selectRepresentativeSource(members.values.toList()),
      watchState: selectRepresentativeWatchState({
        for (final source in members.values) source.sourceKey: source.item,
      }, preferredSourceKey: preferred),
    );
  }
}
