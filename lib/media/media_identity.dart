import '../utils/external_ids.dart';
import '../utils/title_normalizer.dart';
import 'media_item.dart';
import 'media_kind.dart';

/// A title as described by something that is not a server: a watchlist entry,
/// a catalogue result, a tracker row.
///
/// Used to ask a server "do you have this", where "this" cannot be a rating
/// key because those differ per server.
class MediaIdentity {
  /// Plex catalogue guid (`plex://movie/...`) when the source has one.
  final String? guid;

  final ExternalIds externalIds;
  final String? title;
  final int? year;
  final MediaKind kind;

  const MediaIdentity({
    this.guid,
    this.externalIds = const ExternalIds(),
    this.title,
    this.year,
    this.kind = MediaKind.unknown,
  });

  /// A candidate paired with the external ids the server reported for it.
  /// Kept separate because [MediaItem] does not carry them: Plex ships them in
  /// a `Guid` array next to the item and Jellyfin in a `ProviderIds` map.
  static ({MediaItem item, ExternalIds ids}) candidate(MediaItem item, ExternalIds ids) => (item: item, ids: ids);

  /// Every candidate that is confidently this title.
  ///
  /// Three tiers, and the order is the point: a guid is proof, an external id
  /// is near-proof, and a title is a guess that only counts when nothing else
  /// answers. A server can genuinely hold more than one physical copy of the
  /// same title (two library sections, a duplicate scan), and proof holds
  /// regardless of how many candidates carry it, so every one of them counts
  /// (hoofdstuk 12.8 of docs/tvos-unified-experience.md).
  ///
  /// **An ambiguous title never resolves.** Without proof, two candidates with
  /// the same name can be two different films, and picking one would put the
  /// wrong entry behind a poster.
  ///
  /// **Nor does a name outweigh a number.** A candidate with another number of
  /// the same kind is another title, however alike the names; one without
  /// numbers still counts.
  ///
  /// [allowTitleFallback] false stops after the guid and external-id tiers. A
  /// backend whose own identity data is the only thing that can prove a match
  /// (Pleya Server) turns it off, so a same-named title is never taken for the
  /// same title.
  List<MediaItem> pickAllMatches(
    List<({MediaItem item, ExternalIds ids})> candidates, {
    bool allowTitleFallback = true,
  }) {
    final wanted = guid;
    if (wanted != null && wanted.isNotEmpty) {
      final byGuid = candidates.where((c) => c.item.guid == wanted).toList();
      if (byGuid.isNotEmpty) return [for (final c in byGuid) c.item];
    }

    if (externalIds.hasAny) {
      final byExternal = candidates.where((c) => _sharesExternalId(c.ids)).toList();
      if (byExternal.isNotEmpty) return [for (final c in byExternal) c.item];
    }
    if (!allowTitleFallback) return const [];

    final wantedTitle = title;
    if (wantedTitle == null || wantedTitle.isEmpty) return const [];
    final normalized = normalizeTitleForMatching(wantedTitle);
    if (normalized.isEmpty) return const [];

    final byTitle = candidates.where((c) {
      final item = c.item;
      if (kind != MediaKind.unknown && item.kind != kind) return false;
      if (normalizeTitleForMatching(item.title) != normalized) return false;
      // A year on both sides has to agree; a library that omits it is
      // tolerated rather than rejected.
      if (year != null && item.year != null && year != item.year) return false;
      if (_hasAnotherExternalId(c.ids)) return false;
      return true;
    }).toList();

    return byTitle.length == 1 ? [byTitle.single.item] : const [];
  }

  bool _sharesExternalId(ExternalIds other) {
    final imdb = externalIds.imdb;
    if (imdb != null && imdb.isNotEmpty && other.imdb == imdb) return true;
    final tmdb = externalIds.tmdb;
    if (tmdb != null && other.tmdb == tmdb) return true;
    final tvdb = externalIds.tvdb;
    if (tvdb != null && other.tvdb == tvdb) return true;
    return false;
  }

  /// Only asked once no id is shared, so any two of one kind differ.
  bool _hasAnotherExternalId(ExternalIds other) =>
      ((externalIds.imdb?.isNotEmpty ?? false) && (other.imdb?.isNotEmpty ?? false)) ||
      (externalIds.tmdb != null && other.tmdb != null) ||
      (externalIds.tvdb != null && other.tvdb != null);

  /// Whether there is anything at all to match on. An identity without guid,
  /// external id or title cannot be looked up and should not cost a request.
  bool get isSearchable => (guid != null && guid!.isNotEmpty) || externalIds.hasAny || (title?.isNotEmpty ?? false);

  @override
  String toString() => 'MediaIdentity(${guid ?? title ?? '?'}${year != null ? ' ($year)' : ''})';
}
