/// Pure connected-components grouping over already-collected identity
/// evidence (hoofdstuk 11.4/11.5/11.6/11.9 and hoofdstuk 4.7 of
/// docs/tvos-unified-experience.md). No I/O: every strong token and bucket
/// key a candidate carries must already be computed before it reaches this
/// file — `identity_resolver.dart` is the service that fetches external ids
/// and calls here with the result.
library;

import '../../media/episode_collection.dart';
import '../../media/media_backend.dart';
import '../../media/media_item.dart';
import '../../media/media_item_types.dart';
import '../../media/unified/identity_evidence.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_source.dart';
import '../../media/unified/unified_watch_state.dart';

/// One source plus the identity evidence already collected for it. Built by
/// `identity_resolver.dart`; consumed here.
class GroupingCandidate {
  final UnifiedMediaSource source;
  final IdentityEvidence evidence;

  const GroupingCandidate({required this.source, required this.evidence});
}

/// Backends that never merge, not with other backends and not with each other.
/// A local folder and a Pleya Share carry no guid and no external ids, so a
/// source on one of them is always its own single-source group; hoofdstuk 4.2
/// still allows that group to *exist*, it just never grows a second source.
///
/// Pleya Server used to be on this list (DEC-063, while its external-id support
/// was unbuilt). It merges since DEC-192, on the same strong-token rule as
/// Plex and Jellyfin: its items carry a proven TMDB number (`external_ids`).
const _neverMergedBackends = {MediaBackend.local};

/// Groups [candidates] into [UnifiedMediaGroup]s. Every *distinct concrete
/// source* ends up in exactly one group — grouping never drops a membership
/// (hoofdstuk 4.2/11.5).
///
/// A repeated [UnifiedMediaSource.sourceKey] is not a second membership, it
/// is the same one handed in twice, so the first occurrence wins and every
/// later one is dropped before any identity work happens — see
/// [_deduplicateBySourceKey].
///
/// Two candidates merge when either:
/// - they share an identical strong [IdentityToken] (hoofdstuk 11.3/11.5), or
/// - hoofdstuk 11.6's strict weak fallback applies: same granularity, same
///   normalized title, both years known and equal, no conflicting strong
///   token between them, and neither one's server contributes a second
///   candidate to the same bucket (hoofdstuk 11.6, edge case C19).
///
/// A component formed via transitive strong-token chaining is rejected as
/// ambiguous (hoofdstuk 11.5) — and every one of its members falls back to
/// its own single-source group rather than a smaller guessed split — when it
/// contains two disagreeing values for the same scoped namespace (hoofdstuk
/// 11.4's "sterke IDs botsen", reachable through a bridging item even when no
/// single pair in the component looks conflicting on its own).
///
/// [allowWeakFallback] gates hoofdstuk 11.6's title+year fallback. It
/// defaults to on — the shape hoofdstuk 4.3 wants every caller to share.
/// `identity_resolver.dart`'s Continue Watching compatibility path is the one
/// caller that turns it off: Continue Watching has only ever merged on shared
/// external ids/guid, never on title alone, and that specific
/// compatibility shim needs to keep it that way (see the section comment
/// there for why).
///
/// [preferredSourceKeys] carries the profile's remembered source choices
/// (hoofdstuk 14.8) as a flat set of `UnifiedMediaSource.sourceKey`s. A source
/// key is `serverId:itemId` and therefore globally unique, so one flat set
/// serves every group without a per-identity lookup and cannot misfire onto
/// another title. It reaches hoofdstuk 13.2's **tier 4** and nothing else: the
/// last deterministic tie-break between sources every earlier tier judged
/// equal. It deliberately does not touch [selectRepresentativeSource] —
/// hoofdstuk 4.7's ranking is a different question, and a write never follows
/// either of them (WP2).
///
/// Order is preserved: a group appears at the position of the first
/// candidate (in [rawCandidates] order) that belongs to it.
List<UnifiedMediaGroup> groupUnifiedMediaSources(
  List<GroupingCandidate> rawCandidates, {
  bool allowWeakFallback = true,
  Set<String> preferredSourceKeys = const {},
}) {
  if (rawCandidates.isEmpty) return const [];
  final candidates = _deduplicateBySourceKey(rawCandidates);

  final poolable = <int>[];
  final groupAtIndex = <int, UnifiedMediaGroup>{};

  for (var i = 0; i < candidates.length; i++) {
    if (_neverMergedBackends.contains(candidates[i].source.backend)) {
      groupAtIndex[i] = _buildSingleSourceGroup(candidates[i]);
    } else {
      poolable.add(i);
    }
  }

  if (poolable.isNotEmpty) {
    final components = _unionFind(candidates, poolable, allowWeakFallback: allowWeakFallback);
    for (final members in components) {
      groupAtIndex.addAll(_finalizeComponent(members, candidates, preferredSourceKeys));
    }
  }

  final ordered = <UnifiedMediaGroup>[];
  for (var i = 0; i < candidates.length; i++) {
    final group = groupAtIndex[i];
    if (group != null) ordered.add(group);
  }
  return ordered;
}

/// Concrete-source dedup, run before any identity work (B14/B15/E15).
///
/// One concrete membership may take part in one aggregation or paging result
/// exactly once. A backend that repeats an item across two pages, returns the
/// same row twice inside one page, replays a page after a retry, or reports an
/// item that moved between libraries all hand the same
/// [UnifiedMediaSource.sourceKey] in more than once — and none of those is a
/// second copy of the title. Letting them through would inflate the source
/// count on a card ("2 bronnen" for one file), draw two cards where the weak
/// fallback declines to merge them, and — worst — trip hoofdstuk 11.6's C19
/// guard, which reads a server contributing two candidates to one bucket as
/// genuine ambiguity and then refuses to merge that server with anyone.
///
/// This is deliberately *not* media-identity dedup: two genuinely different
/// sourceKeys stay two memberships even when they are obviously the same film,
/// because deciding that is [groupUnifiedMediaSources]' job and it has the
/// evidence to do it properly. The rule here is narrower and purely
/// mechanical — same concrete membership, keep the first.
///
/// The first occurrence wins, so the order contract above is unaffected: a
/// group still appears at the position of the first candidate that belongs to
/// it, and a later repeat can never move it.
List<GroupingCandidate> _deduplicateBySourceKey(List<GroupingCandidate> candidates) {
  final seen = <String>{};
  final kept = <GroupingCandidate>[];
  for (final candidate in candidates) {
    if (!seen.add(candidate.source.sourceKey)) continue;
    kept.add(candidate);
  }
  return kept.length == candidates.length ? candidates : kept;
}

/// Union-find restricted to [indices] into [candidates] (already filtered to
/// poolable backends). Returns each resulting component as an index list, in
/// first-member-encountered order.
List<List<int>> _unionFind(List<GroupingCandidate> candidates, List<int> indices, {required bool allowWeakFallback}) {
  final parent = {for (final i in indices) i: i};
  int find(int x) {
    while (parent[x] != x) {
      parent[x] = parent[parent[x]!]!;
      x = parent[x]!;
    }
    return x;
  }

  void union(int a, int b) {
    final ra = find(a), rb = find(b);
    if (ra != rb) parent[ra] = rb;
  }

  // Strong-token adjacency: any two candidates sharing an identical token key
  // are connected, regardless of bucket.
  final byToken = <String, List<int>>{};
  for (final i in indices) {
    for (final token in candidates[i].evidence.strongTokens) {
      byToken.putIfAbsent(token.key, () => []).add(i);
    }
  }
  for (final group in byToken.values) {
    for (var k = 1; k < group.length; k++) {
      union(group[0], group[k]);
    }
  }

  // Weak title+year fallback (hoofdstuk 11.6), only within a shared bucket
  // and only between candidates not already joined by strong evidence.
  if (allowWeakFallback) {
    final byBucket = <String, List<int>>{};
    for (final i in indices) {
      final key = candidates[i].evidence.identity.bucketKey;
      if (key != null) byBucket.putIfAbsent(key, () => []).add(i);
    }
    for (final bucketMembers in byBucket.values) {
      if (bucketMembers.length < 2) continue;
      final perServer = <String, int>{};
      for (final i in bucketMembers) {
        final serverId = candidates[i].source.serverId.value;
        perServer[serverId] = (perServer[serverId] ?? 0) + 1;
      }
      // C19: a server contributing more than one candidate to this bucket is
      // ambiguous — none of that server's candidates weak-fallback-merge here.
      final eligible = bucketMembers.where((i) => perServer[candidates[i].source.serverId.value] == 1).toList();
      for (var a = 0; a < eligible.length; a++) {
        for (var b = a + 1; b < eligible.length; b++) {
          final i = eligible[a], j = eligible[b];
          if (find(i) == find(j)) continue;
          if (_weakFallbackAllowed(candidates[i], candidates[j])) union(i, j);
        }
      }
    }
  }

  final byRoot = <int, List<int>>{};
  for (final i in indices) {
    byRoot.putIfAbsent(find(i), () => []).add(i);
  }
  return byRoot.values.toList();
}

bool _weakFallbackAllowed(GroupingCandidate a, GroupingCandidate b) {
  // A Pleya Server is only ever recognised by a proven provider number
  // (DEC-192). "Same title and year" is a guess, and a guess must not fold two
  // cards into one: without an identical strong token the sources stay apart
  // and each stays recognisable by its server.
  if (_involvesPleyaServer(a, b)) return false;
  final ia = a.evidence.identity;
  final ib = b.evidence.identity;
  if (ia.granularity != ib.granularity) return false;
  if (ia.normalizedTitle == null || ia.normalizedTitle != ib.normalizedTitle) return false;
  if (!ia.yearAgreesWith(ib)) return false;
  if (_hasConflictingToken(a.evidence.strongTokens, b.evidence.strongTokens)) return false;
  return true;
}

bool _involvesPleyaServer(GroupingCandidate a, GroupingCandidate b) =>
    a.source.backend == MediaBackend.pleyaServer || b.source.backend == MediaBackend.pleyaServer;

bool _hasConflictingToken(Set<IdentityToken> a, Set<IdentityToken> b) {
  for (final ta in a) {
    for (final tb in b) {
      if (ta.scope == tb.scope && ta.namespace == tb.namespace && ta.value != tb.value) return true;
    }
  }
  return false;
}

/// Maps each finalized group of [members] to the candidate index it belongs
/// at. A clean merge collapses to one group at [members]' earliest index —
/// this file's own "a group appears at the position of the first candidate
/// that belongs to it" contract, applied to the whole merged group. A
/// namespace-conflict fallback instead keeps every member its own singleton
/// group, and each one belongs at its OWN index, not at [members]' first —
/// bunching every fallback singleton at the first member's position silently
/// pushes any unrelated candidate that happens to sit between two
/// conflicting members past the whole split group.
Map<int, UnifiedMediaGroup> _finalizeComponent(
  List<int> members,
  List<GroupingCandidate> candidates,
  Set<String> preferredSourceKeys,
) {
  if (members.length == 1) {
    return {members.single: _buildSingleSourceGroup(candidates[members.single])};
  }
  if (_componentHasNamespaceConflict(members, candidates)) {
    return {for (final i in members) i: _buildSingleSourceGroup(candidates[i], splitFromConflict: true)};
  }
  final parts = _partsByEpisode(members, candidates);
  final split = parts.length > 1;
  return {
    for (final part in parts)
      part.first: part.length == 1
          ? _buildSingleSourceGroup(candidates[part.single], splitFromConflict: split)
          : _buildMergedGroup(part, candidates, preferredSourceKeys, splitFromConflict: split),
  };
}

/// [members] apart where one number names different episodes (hoofdstuk 11.8,
/// [matchEpisodes]), so one wrong date only costs that source its place. Once
/// they split, a source goes where it is proven to belong, and an undated one
/// without proof stands alone: nothing says which it is.
List<List<int>> _partsByEpisode(List<int> members, List<GroupingCandidate> candidates) {
  MediaItem item(int i) => candidates[i].source.item;
  EpisodeMatch match(int a, int b) => matchEpisodes(item(a), item(b));
  bool apart(int a, int b) => match(a, b) == EpisodeMatch.different;

  if (!members.every((i) => item(i).isEpisode)) return [members];
  if (!members.any((a) => members.any((b) => apart(a, b)))) return [members];
  final parts = <List<int>>[];
  for (final i in members) {
    final open = parts.where((p) => !p.any((m) => apart(i, m)));
    final home =
        open.where((p) => p.any((m) => match(i, m) == EpisodeMatch.same)).firstOrNull ??
        (airDateOf(item(i)) == null ? null : open.where((p) => airDateOf(item(p.first)) != null).firstOrNull);
    home == null ? parts.add([i]) : home.add(i);
  }
  return parts;
}

/// Hoofdstuk 11.5: a component reached only through transitive strong-token
/// chaining (item A shares tmdb with B, B shares imdb with C) must still be
/// internally consistent — no scoped namespace may disagree across members,
/// even when no single pair in the chain looks conflicting on its own.
///
/// For a film or series only provider numbers conflict. A guid is how one
/// library names a title (`plex://movie/…` on one Plex server,
/// `com.plexapp.agents.imdb://tt…` on another), so two guids that differ say
/// nothing against a shared number. An episode keeps its guid as a conflict:
/// its number is the series number plus `s1e2`, and two libraries on another
/// episode order give one `s1e2` to two different episodes.
bool _componentHasNamespaceConflict(List<int> members, List<GroupingCandidate> candidates) {
  final valueByNamespace = <String, String>{};
  for (final i in members) {
    for (final token in candidates[i].evidence.strongTokens) {
      if (token.namespace == identityTokenNamespaceGuid && token.scope != 'episode') continue;
      final namespaceKey = '${token.scope}:${token.namespace}';
      final existing = valueByNamespace[namespaceKey];
      if (existing != null && existing != token.value) return true;
      valueByNamespace[namespaceKey] = token.value;
    }
  }
  return false;
}

/// [splitFromConflict] marks a card cut out of a conflicting component, here
/// and in [_buildMergedGroup]. Its
/// siblings share its tokens, so the smallest token key would give them all
/// one id (and a rail one focus node); its own source key is unique and does
/// not depend on input order.
UnifiedMediaGroup _buildSingleSourceGroup(GroupingCandidate candidate, {bool splitFromConflict = false}) {
  final source = candidate.source;
  return UnifiedMediaGroup(
    groupId: splitFromConflict
        ? 'group:source:${source.sourceKey}'
        : _deterministicGroupId([candidate.evidence], fallbackKey: source.sourceKey),
    identity: candidate.evidence.identity,
    sources: [source],
    representativeSourceKey: source.sourceKey,
    watchState: selectRepresentativeWatchState({source.sourceKey: source.item}),
  );
}

UnifiedMediaGroup _buildMergedGroup(
  List<int> members,
  List<GroupingCandidate> candidates,
  Set<String> preferredSourceKeys, {
  bool splitFromConflict = false,
}) {
  final ordered = [for (final i in members) candidates[i]];
  final sources = [for (final c in ordered) c.source];
  final representativeKey = selectRepresentativeSource(sources);
  final representativeIdentity = ordered.firstWhere((c) => c.source.sourceKey == representativeKey).evidence.identity;
  final fallbackKey = (sources.map((s) => s.sourceKey).toList()..sort()).join('|');
  // At most one of a group's own sources can be the remembered one; a set
  // spanning the whole profile is scanned against this group's members, never
  // the other way round.
  String? preferredHere;
  for (final source in sources) {
    if (preferredSourceKeys.contains(source.sourceKey)) {
      preferredHere = source.sourceKey;
      break;
    }
  }
  return UnifiedMediaGroup(
    groupId: splitFromConflict
        ? 'group:source:$fallbackKey'
        : _deterministicGroupId([for (final c in ordered) c.evidence], fallbackKey: fallbackKey),
    identity: representativeIdentity,
    sources: sources,
    representativeSourceKey: representativeKey,
    watchState: selectRepresentativeWatchState({
      for (final s in sources) s.sourceKey: s.item,
    }, preferredSourceKey: preferredHere),
  );
}

/// [group] without the copy [sourceKey], which its server just deleted; null
/// when that was its only copy. The representative and the watch state are
/// chosen again over what is left, by the same rules a merge uses, with the
/// viewer's remembered source as the preference.
UnifiedMediaGroup? groupWithoutSource(
  UnifiedMediaGroup group,
  String sourceKey, {
  Set<String> preferredSourceKeys = const {},
}) {
  final kept = [
    for (final source in group.sources)
      if (source.sourceKey != sourceKey) source,
  ];
  if (kept.length == group.sources.length) return group;
  if (kept.isEmpty) return null;
  final preferredHere = kept.map((s) => s.sourceKey).where(preferredSourceKeys.contains).firstOrNull;
  return UnifiedMediaGroup(
    groupId: group.groupId,
    identity: group.identity,
    sources: kept,
    representativeSourceKey: selectRepresentativeSource(kept),
    watchState: selectRepresentativeWatchState({
      for (final s in kept) s.sourceKey: s.item,
    }, preferredSourceKey: preferredHere),
  );
}

/// Hoofdstuk 11.9: content-derived and improvable, not assigned by a
/// long-lived store — fase 1 has no provider/session yet (that arrives in
/// fase 3's `UnifiedCatalogProvider`), so this is the deterministic default a
/// later fase's persistence layer builds on rather than replaces.
///
/// Prefers the lexicographically-smallest strong token key across every
/// member (independent of which source ends up representative, so the id
/// doesn't change just because a new source shifted the tie-break); falls
/// back to the smallest bucket key; falls back to [fallbackKey] when a group
/// has neither (hoofdstuk 11.1's weakest case, e.g. C24).
String _deterministicGroupId(Iterable<IdentityEvidence> evidences, {required String fallbackKey}) {
  final tokenKeys = <String>{for (final e in evidences) ...e.strongTokens.map((t) => t.key)};
  if (tokenKeys.isNotEmpty) {
    final sorted = tokenKeys.toList()..sort();
    return 'group:${sorted.first}';
  }
  final bucketKeys = <String>{
    for (final e in evidences)
      if (e.identity.bucketKey != null) e.identity.bucketKey!,
  };
  if (bucketKeys.isNotEmpty) {
    final sorted = bucketKeys.toList()..sort();
    return 'group:${sorted.first}';
  }
  return 'group:source:$fallbackKey';
}

/// Deterministic representative-source tie-break (hoofdstuk 4.7), restricted
/// to what a source knows about itself. The full contract also ranks by
/// preferred source and live online state — inputs fase 1 does not have (no
/// per-profile preference store yet, no server health signal reaches this
/// pure file); [preferredSourceKey] and [onlineSourceKeys] are accepted so
/// fase 2/4 can layer those tiers on top without this function changing
/// shape, and default to "no preference" / "every source counts as equally
/// online" so fase 1's own callers get pure, deterministic behavior today.
String selectRepresentativeSource(
  List<UnifiedMediaSource> sources, {
  String? preferredSourceKey,
  Set<String>? onlineSourceKeys,
}) {
  assert(sources.isNotEmpty, 'selectRepresentativeSource requires at least one source');
  final ranked = [...sources]
    ..sort(
      (a, b) => _compareSourceRank(a, b, preferredSourceKey: preferredSourceKey, onlineSourceKeys: onlineSourceKeys),
    );
  return ranked.first.sourceKey;
}

int _compareSourceRank(
  UnifiedMediaSource a,
  UnifiedMediaSource b, {
  required String? preferredSourceKey,
  required Set<String>? onlineSourceKeys,
}) {
  if (preferredSourceKey != null) {
    final ap = a.sourceKey == preferredSourceKey;
    final bp = b.sourceKey == preferredSourceKey;
    if (ap != bp) return ap ? -1 : 1;
  }
  if (onlineSourceKeys != null) {
    final ao = onlineSourceKeys.contains(a.sourceKey);
    final bo = onlineSourceKeys.contains(b.sourceKey);
    if (ao != bo) return ao ? -1 : 1;
  }
  final metaCmp = _metadataCompleteness(b.item).compareTo(_metadataCompleteness(a.item));
  if (metaCmp != 0) return metaCmp;
  final artCmp = _artworkCompleteness(b.item).compareTo(_artworkCompleteness(a.item));
  if (artCmp != 0) return artCmp;
  final qualityCmp = _qualityScore(b.item).compareTo(_qualityScore(a.item));
  if (qualityCmp != 0) return qualityCmp;
  final nameCmp = a.serverName.compareTo(b.serverName);
  if (nameCmp != 0) return nameCmp;
  final idCmp = a.serverId.value.compareTo(b.serverId.value);
  if (idCmp != 0) return idCmp;
  return a.item.id.compareTo(b.item.id);
}

/// Whether [item]'s audience score and title logo stay out of the ranking.
///
/// Pleya Server started sending both long after this order was settled (C-08).
/// Counting them would move the representative, and with it the copy the Top
/// Shelf and Big P open, from another server to Pleya Server for nearly every
/// shared film. Which server plays is a choice of its own, not a side effect of
/// a server describing its titles better.
bool _rankIgnoresScoreAndLogo(MediaItem item) => item.backend == MediaBackend.pleyaServer;

int _metadataCompleteness(MediaItem item) {
  var score = 0;
  if ((item.summary ?? '').isNotEmpty) score++;
  if ((item.genres ?? const []).isNotEmpty) score++;
  if (item.rating != null && !_rankIgnoresScoreAndLogo(item)) score++;
  if ((item.originallyAvailableAt ?? '').isNotEmpty) score++;
  return score;
}

int _artworkCompleteness(MediaItem item) {
  var score = 0;
  if ((item.artPath ?? '').isNotEmpty) score++;
  if ((item.thumbPath ?? '').isNotEmpty) score++;
  if ((item.backgroundSquarePath ?? '').isNotEmpty) score++;
  if ((item.clearLogoPath ?? '').isNotEmpty && !_rankIgnoresScoreAndLogo(item)) score++;
  return score;
}

int _qualityScore(MediaItem item) {
  var best = 0;
  for (final version in item.mediaVersions ?? const []) {
    final height = version.height ?? 0;
    if (height > best) best = height;
  }
  return best;
}
