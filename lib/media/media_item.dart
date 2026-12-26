// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';
import 'ids.dart';

import '../services/settings_service.dart' show EpisodePosterMode;
import '../utils/global_key_utils.dart';
import '../utils/json_utils.dart';
import '../utils/title_normalizer.dart';
import 'external_rating.dart';
import 'media_backend.dart';
import 'media_kind.dart';
import 'media_review.dart';
import 'media_role.dart';
import 'media_version.dart';

part 'media_item.freezed.dart';
part 'media_item.g.dart';

/// Backend-neutral media item shape used by UI, providers, persistence, and
/// playback. Concrete variants retain backend-only fields without forcing the
/// rest of the app to traffic in Plex/Jellyfin DTOs.
@Freezed(unionKey: 'backend', unionValueCase: FreezedUnionCase.none, equal: false, makeCollectionsUnmodifiable: false)
sealed class MediaItem with _$MediaItem {
  const MediaItem._();

  /// Backend-dispatching compatibility factory used by existing call sites.
  factory MediaItem({
    required String id,
    required MediaBackend backend,
    required MediaKind kind,
    String? guid,
    String? title,
    String? titleSort,
    String? summary,
    String? tagline,
    String? originalTitle,
    String? studio,
    int? year,
    String? originallyAvailableAt,
    String? contentRating,
    String? parentId,
    String? parentTitle,
    String? parentThumbPath,
    int? parentIndex,
    int? index,
    String? grandparentId,

    /// The stable catalogue GUID of the *show* this episode belongs to
    /// (`plex://show/...`), when the backend reports one.
    ///
    /// The only cross-source identity an episode can carry about its series:
    /// [guid] is the episode's own and, per `identity_evidence.dart`, is never
    /// evidence about the show. Used by `TrackPreferenceStore` to key a
    /// language preference on the logical series instead of one server's
    /// ratingKey (DEC-109 lid 7). Null is normal and simply means the
    /// preference falls back to the per-server key.
    String? grandparentGuid,
    String? grandparentTitle,
    String? grandparentThumbPath,
    String? grandparentArtPath,
    String? thumbPath,
    String? artPath,
    String? clearLogoPath,
    String? backgroundSquarePath,
    int? durationMs,
    int? viewOffsetMs,
    int? viewCount,
    int? lastViewedAt,
    ContinueWatchingKind? continueWatchingKind,
    int? leafCount,
    int? viewedLeafCount,
    int? childCount,
    int? addedAt,

    /// When content was last added to a series (a new season or episode),
    /// in the same epoch seconds as [addedAt]. Only set where a backend reports
    /// it (Jellyfin `DateLastMediaAdded`) or a client derives it from the
    /// server's recently-added list; [addedAt] stays the date the item itself
    /// first arrived.
    int? lastContentAddedAt,

    /// The Nieuwste aflevering merge key where it differs from
    /// [lastContentAddedAt]: an upper bound the client or the merge derived
    /// (a Plex series past the episode scan's cap, a date that would run
    /// against its server's own order). Never stored: it belongs to one
    /// catalog run. For ordering only, never shown: what a
    /// card shows stays [lastContentAddedAt], the date the server reported.
    int? lastContentSortKey,
    int? updatedAt,
    double? rating,
    double? userRating,
    List<String>? genres,
    List<String>? directors,
    List<String>? writers,
    List<String>? producers,
    List<String>? countries,
    List<String>? collections,
    List<String>? labels,
    List<String>? styles,
    List<String>? moods,
    List<MediaRole>? roles,
    List<MediaVersion>? mediaVersions,
    String? libraryId,
    String? libraryTitle,
    String? audioLanguage,
    String? subtitleLanguage,
    int? subtitleMode,
    String? serverId,
    String? serverName,
    String? backendFolderKey,
    Map<String, Object?>? raw,
  }) {
    return switch (backend) {
      MediaBackend.plex => PlexMediaItem(
        id: id,
        kind: kind,
        guid: guid,
        title: title,
        titleSort: titleSort,
        summary: summary,
        tagline: tagline,
        originalTitle: originalTitle,
        studio: studio,
        year: year,
        originallyAvailableAt: originallyAvailableAt,
        contentRating: contentRating,
        parentId: parentId,
        parentTitle: parentTitle,
        parentThumbPath: parentThumbPath,
        parentIndex: parentIndex,
        index: index,
        grandparentId: grandparentId,
        grandparentGuid: grandparentGuid,
        grandparentTitle: grandparentTitle,
        grandparentThumbPath: grandparentThumbPath,
        grandparentArtPath: grandparentArtPath,
        thumbPath: thumbPath,
        artPath: artPath,
        clearLogoPath: clearLogoPath,
        backgroundSquarePath: backgroundSquarePath,
        durationMs: durationMs,
        viewOffsetMs: viewOffsetMs,
        viewCount: viewCount,
        lastViewedAt: lastViewedAt,
        continueWatchingKind: continueWatchingKind,
        leafCount: leafCount,
        viewedLeafCount: viewedLeafCount,
        childCount: childCount,
        addedAt: addedAt,
        lastContentAddedAt: lastContentAddedAt,
        lastContentSortKey: lastContentSortKey,
        updatedAt: updatedAt,
        rating: rating,
        userRating: userRating,
        genres: genres,
        directors: directors,
        writers: writers,
        producers: producers,
        countries: countries,
        collections: collections,
        labels: labels,
        styles: styles,
        moods: moods,
        roles: roles,
        mediaVersions: mediaVersions,
        libraryId: libraryId,
        libraryTitle: libraryTitle,
        audioLanguage: audioLanguage,
        subtitleLanguage: subtitleLanguage,
        subtitleMode: subtitleMode,
        serverId: serverId,
        serverName: serverName,
        backendFolderKey: backendFolderKey,
        raw: raw,
      ),
      MediaBackend.jellyfin => JellyfinMediaItem(
        id: id,
        kind: kind,
        guid: guid,
        title: title,
        titleSort: titleSort,
        summary: summary,
        tagline: tagline,
        originalTitle: originalTitle,
        studio: studio,
        year: year,
        originallyAvailableAt: originallyAvailableAt,
        contentRating: contentRating,
        parentId: parentId,
        parentTitle: parentTitle,
        parentThumbPath: parentThumbPath,
        parentIndex: parentIndex,
        index: index,
        grandparentId: grandparentId,
        grandparentGuid: grandparentGuid,
        grandparentTitle: grandparentTitle,
        grandparentThumbPath: grandparentThumbPath,
        grandparentArtPath: grandparentArtPath,
        thumbPath: thumbPath,
        artPath: artPath,
        clearLogoPath: clearLogoPath,
        backgroundSquarePath: backgroundSquarePath,
        durationMs: durationMs,
        viewOffsetMs: viewOffsetMs,
        viewCount: viewCount,
        lastViewedAt: lastViewedAt,
        continueWatchingKind: continueWatchingKind,
        leafCount: leafCount,
        viewedLeafCount: viewedLeafCount,
        childCount: childCount,
        addedAt: addedAt,
        lastContentAddedAt: lastContentAddedAt,
        lastContentSortKey: lastContentSortKey,
        updatedAt: updatedAt,
        rating: rating,
        userRating: userRating,
        genres: genres,
        directors: directors,
        writers: writers,
        producers: producers,
        countries: countries,
        collections: collections,
        labels: labels,
        styles: styles,
        moods: moods,
        roles: roles,
        mediaVersions: mediaVersions,
        libraryId: libraryId,
        libraryTitle: libraryTitle,
        audioLanguage: audioLanguage,
        serverId: serverId,
        serverName: serverName,
        backendFolderKey: backendFolderKey,
        raw: raw,
      ),
      MediaBackend.local => LocalMediaItem(
        id: id,
        kind: kind,
        guid: guid,
        title: title,
        titleSort: titleSort,
        summary: summary,
        tagline: tagline,
        originalTitle: originalTitle,
        studio: studio,
        year: year,
        originallyAvailableAt: originallyAvailableAt,
        contentRating: contentRating,
        parentId: parentId,
        parentTitle: parentTitle,
        parentThumbPath: parentThumbPath,
        parentIndex: parentIndex,
        index: index,
        grandparentId: grandparentId,
        grandparentGuid: grandparentGuid,
        grandparentTitle: grandparentTitle,
        grandparentThumbPath: grandparentThumbPath,
        grandparentArtPath: grandparentArtPath,
        thumbPath: thumbPath,
        artPath: artPath,
        clearLogoPath: clearLogoPath,
        backgroundSquarePath: backgroundSquarePath,
        durationMs: durationMs,
        viewOffsetMs: viewOffsetMs,
        viewCount: viewCount,
        lastViewedAt: lastViewedAt,
        continueWatchingKind: continueWatchingKind,
        leafCount: leafCount,
        viewedLeafCount: viewedLeafCount,
        childCount: childCount,
        addedAt: addedAt,
        lastContentAddedAt: lastContentAddedAt,
        lastContentSortKey: lastContentSortKey,
        updatedAt: updatedAt,
        rating: rating,
        userRating: userRating,
        genres: genres,
        directors: directors,
        writers: writers,
        producers: producers,
        countries: countries,
        collections: collections,
        labels: labels,
        styles: styles,
        moods: moods,
        roles: roles,
        mediaVersions: mediaVersions,
        libraryId: libraryId,
        libraryTitle: libraryTitle,
        audioLanguage: audioLanguage,
        serverId: serverId,
        serverName: serverName,
        backendFolderKey: backendFolderKey,
        raw: raw,
      ),
      MediaBackend.pleyaServer => PleyaServerMediaItem(
        id: id,
        kind: kind,
        guid: guid,
        title: title,
        titleSort: titleSort,
        summary: summary,
        tagline: tagline,
        originalTitle: originalTitle,
        studio: studio,
        year: year,
        originallyAvailableAt: originallyAvailableAt,
        contentRating: contentRating,
        parentId: parentId,
        parentTitle: parentTitle,
        parentThumbPath: parentThumbPath,
        parentIndex: parentIndex,
        index: index,
        grandparentId: grandparentId,
        grandparentGuid: grandparentGuid,
        grandparentTitle: grandparentTitle,
        grandparentThumbPath: grandparentThumbPath,
        grandparentArtPath: grandparentArtPath,
        thumbPath: thumbPath,
        artPath: artPath,
        clearLogoPath: clearLogoPath,
        backgroundSquarePath: backgroundSquarePath,
        durationMs: durationMs,
        viewOffsetMs: viewOffsetMs,
        viewCount: viewCount,
        lastViewedAt: lastViewedAt,
        continueWatchingKind: continueWatchingKind,
        leafCount: leafCount,
        viewedLeafCount: viewedLeafCount,
        childCount: childCount,
        addedAt: addedAt,
        lastContentAddedAt: lastContentAddedAt,
        lastContentSortKey: lastContentSortKey,
        updatedAt: updatedAt,
        rating: rating,
        userRating: userRating,
        genres: genres,
        directors: directors,
        writers: writers,
        producers: producers,
        countries: countries,
        collections: collections,
        labels: labels,
        styles: styles,
        moods: moods,
        roles: roles,
        mediaVersions: mediaVersions,
        libraryId: libraryId,
        libraryTitle: libraryTitle,
        audioLanguage: audioLanguage,
        serverId: serverId,
        serverName: serverName,
        backendFolderKey: backendFolderKey,
        raw: raw,
      ),
    };
  }

  /// Backend-tagged concrete subclass for items sourced from a Plex server.
  @FreezedUnionValue('plex')
  @JsonSerializable(includeIfNull: false, explicitToJson: true)
  const factory MediaItem.plex({
    @JsonKey(readValue: readStringField, defaultValue: '') required String id,
    @JsonKey(fromJson: _mediaKindFromJson, toJson: _mediaKindToJson) required MediaKind kind,
    String? guid,
    String? title,
    String? titleSort,
    String? summary,
    String? tagline,
    String? originalTitle,

    /// Plex `editionTitle` distinguishes versions of the same movie.
    String? editionTitle,
    String? studio,
    @JsonKey(fromJson: flexibleInt) int? year,
    String? originallyAvailableAt,
    String? contentRating,
    String? parentId,
    String? parentTitle,
    String? parentThumbPath,
    @JsonKey(fromJson: flexibleInt) int? parentIndex,
    @JsonKey(fromJson: flexibleInt) int? index,
    String? grandparentId,
    String? grandparentGuid,
    String? grandparentTitle,
    String? grandparentThumbPath,
    String? grandparentArtPath,
    String? thumbPath,
    String? artPath,
    String? clearLogoPath,
    String? backgroundSquarePath,
    @JsonKey(fromJson: flexibleInt) int? durationMs,
    @JsonKey(fromJson: flexibleInt) int? viewOffsetMs,
    @JsonKey(fromJson: flexibleInt) int? viewCount,
    @JsonKey(fromJson: flexibleInt) int? lastViewedAt,
    ContinueWatchingKind? continueWatchingKind,
    @JsonKey(fromJson: flexibleInt) int? leafCount,
    @JsonKey(fromJson: flexibleInt) int? viewedLeafCount,
    @JsonKey(fromJson: flexibleInt) int? childCount,
    @JsonKey(fromJson: flexibleInt) int? addedAt,
    @JsonKey(fromJson: flexibleInt) int? lastContentAddedAt,
    @JsonKey(includeFromJson: false, includeToJson: false) int? lastContentSortKey,
    @JsonKey(fromJson: flexibleInt) int? updatedAt,
    @JsonKey(fromJson: flexibleDouble) double? rating,
    @JsonKey(fromJson: flexibleDouble) double? audienceRating,
    @JsonKey(fromJson: flexibleDouble) double? userRating,
    String? ratingImage,
    String? audienceRatingImage,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? genres,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? directors,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? writers,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? producers,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? countries,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? collections,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? labels,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? styles,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? moods,
    @JsonKey(fromJson: _mediaItemRolesFromJson) List<MediaRole>? roles,
    @Default(<ExternalRating>[]) List<ExternalRating> externalRatings,
    @Default(<MediaReview>[]) List<MediaReview> reviews,
    @JsonKey(fromJson: _mediaItemVersionsFromJson) List<MediaVersion>? mediaVersions,
    String? libraryId,
    String? libraryTitle,
    String? audioLanguage,
    String? subtitleLanguage,
    @JsonKey(fromJson: flexibleInt) int? subtitleMode,
    String? trailerKey,
    @JsonKey(fromJson: flexibleInt) int? playlistItemId,
    @JsonKey(fromJson: flexibleInt) int? playQueueItemId,
    String? subtype,
    @JsonKey(fromJson: flexibleInt) int? extraType,
    String? serverId,
    String? serverName,

    /// Relative folder key (`/library/sections/{id}/folder?parent=…`) for
    /// [MediaKind.folder] rows — what [MediaServerClient.fetchFolderChildren]
    /// tunes into. Stamped by the folder fetchers, null elsewhere.
    String? backendFolderKey,
    @JsonKey(fromJson: _mediaItemRawFromJson) Map<String, Object?>? raw,
  }) = PlexMediaItem;

  /// Backend-tagged concrete subclass for items sourced from a Jellyfin server.
  @FreezedUnionValue('jellyfin')
  @JsonSerializable(includeIfNull: false, explicitToJson: true)
  const factory MediaItem.jellyfin({
    @JsonKey(readValue: readStringField, defaultValue: '') required String id,
    @JsonKey(fromJson: _mediaKindFromJson, toJson: _mediaKindToJson) required MediaKind kind,
    String? guid,
    String? title,
    String? titleSort,
    String? summary,
    String? tagline,
    String? originalTitle,
    String? studio,
    @JsonKey(fromJson: flexibleInt) int? year,
    String? originallyAvailableAt,
    String? contentRating,
    String? parentId,
    String? parentTitle,
    String? parentThumbPath,
    @JsonKey(fromJson: flexibleInt) int? parentIndex,
    @JsonKey(fromJson: flexibleInt) int? index,
    String? grandparentId,
    String? grandparentGuid,
    String? grandparentTitle,
    String? grandparentThumbPath,
    String? grandparentArtPath,
    String? thumbPath,
    String? artPath,
    String? clearLogoPath,
    String? backgroundSquarePath,
    @JsonKey(fromJson: flexibleInt) int? durationMs,
    @JsonKey(fromJson: flexibleInt) int? viewOffsetMs,
    @JsonKey(fromJson: flexibleInt) int? viewCount,
    @JsonKey(fromJson: flexibleInt) int? lastViewedAt,
    ContinueWatchingKind? continueWatchingKind,
    @JsonKey(fromJson: flexibleInt) int? leafCount,
    @JsonKey(fromJson: flexibleInt) int? viewedLeafCount,
    @JsonKey(fromJson: flexibleInt) int? childCount,
    @JsonKey(fromJson: flexibleInt) int? addedAt,
    @JsonKey(fromJson: flexibleInt) int? lastContentAddedAt,
    @JsonKey(includeFromJson: false, includeToJson: false) int? lastContentSortKey,
    @JsonKey(fromJson: flexibleInt) int? updatedAt,
    @JsonKey(fromJson: flexibleDouble) double? rating,
    @JsonKey(fromJson: flexibleDouble) double? userRating,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? genres,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? directors,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? writers,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? producers,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? countries,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? collections,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? labels,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? styles,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? moods,
    @JsonKey(fromJson: _mediaItemRolesFromJson) List<MediaRole>? roles,
    @Default(<ExternalRating>[]) List<ExternalRating> externalRatings,
    @Default(<MediaReview>[]) List<MediaReview> reviews,
    @JsonKey(fromJson: _mediaItemVersionsFromJson) List<MediaVersion>? mediaVersions,
    String? libraryId,
    String? libraryTitle,
    String? audioLanguage,

    /// Jellyfin playlist entry id used by playlist write endpoints.
    String? playlistItemId,
    String? serverId,
    String? serverName,

    /// Always null on Jellyfin — folder children are fetched by [id]. Exists
    /// on both variants so the union exposes one neutral getter.
    String? backendFolderKey,
    @JsonKey(fromJson: _mediaItemRawFromJson) Map<String, Object?>? raw,
  }) = JellyfinMediaItem;

  /// Backend-tagged concrete subclass for items sourced from a local folder.
  @FreezedUnionValue('local')
  @JsonSerializable(includeIfNull: false, explicitToJson: true)
  const factory MediaItem.local({
    @JsonKey(readValue: readStringField, defaultValue: '') required String id,
    @JsonKey(fromJson: _mediaKindFromJson, toJson: _mediaKindToJson) required MediaKind kind,
    String? guid,
    String? title,
    String? titleSort,
    String? summary,
    String? tagline,
    String? originalTitle,
    String? studio,
    @JsonKey(fromJson: flexibleInt) int? year,
    String? originallyAvailableAt,
    String? contentRating,
    String? parentId,
    String? parentTitle,
    String? parentThumbPath,
    @JsonKey(fromJson: flexibleInt) int? parentIndex,
    @JsonKey(fromJson: flexibleInt) int? index,
    String? grandparentId,
    String? grandparentGuid,
    String? grandparentTitle,
    String? grandparentThumbPath,
    String? grandparentArtPath,
    String? thumbPath,
    String? artPath,
    String? clearLogoPath,
    String? backgroundSquarePath,
    @JsonKey(fromJson: flexibleInt) int? durationMs,
    @JsonKey(fromJson: flexibleInt) int? viewOffsetMs,
    @JsonKey(fromJson: flexibleInt) int? viewCount,
    @JsonKey(fromJson: flexibleInt) int? lastViewedAt,
    ContinueWatchingKind? continueWatchingKind,
    @JsonKey(fromJson: flexibleInt) int? leafCount,
    @JsonKey(fromJson: flexibleInt) int? viewedLeafCount,
    @JsonKey(fromJson: flexibleInt) int? childCount,
    @JsonKey(fromJson: flexibleInt) int? addedAt,
    @JsonKey(fromJson: flexibleInt) int? lastContentAddedAt,
    @JsonKey(includeFromJson: false, includeToJson: false) int? lastContentSortKey,
    @JsonKey(fromJson: flexibleInt) int? updatedAt,
    @JsonKey(fromJson: flexibleDouble) double? rating,
    @JsonKey(fromJson: flexibleDouble) double? userRating,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? genres,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? directors,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? writers,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? producers,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? countries,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? collections,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? labels,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? styles,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? moods,
    @JsonKey(fromJson: _mediaItemRolesFromJson) List<MediaRole>? roles,
    @Default(<ExternalRating>[]) List<ExternalRating> externalRatings,
    @Default(<MediaReview>[]) List<MediaReview> reviews,
    @JsonKey(fromJson: _mediaItemVersionsFromJson) List<MediaVersion>? mediaVersions,
    String? libraryId,
    String? libraryTitle,
    String? audioLanguage,
    String? serverId,
    String? serverName,
    String? backendFolderKey,
    @JsonKey(fromJson: _mediaItemRawFromJson) Map<String, Object?>? raw,
  }) = LocalMediaItem;

  /// Backend-tagged concrete subclass for items sourced from a Pleya Server.
  ///
  /// Carries the same neutral field set as the other three. Pleya Protocol is
  /// itself backend-neutral, so nothing Plex- or Jellyfin-shaped needs a home
  /// here; what the mapper cannot fill stays null until the phase that adds it.
  @FreezedUnionValue('pleyaServer')
  @JsonSerializable(includeIfNull: false, explicitToJson: true)
  const factory MediaItem.pleyaServer({
    @JsonKey(readValue: readStringField, defaultValue: '') required String id,
    @JsonKey(fromJson: _mediaKindFromJson, toJson: _mediaKindToJson) required MediaKind kind,
    String? guid,
    String? title,
    String? titleSort,
    String? summary,
    String? tagline,
    String? originalTitle,
    String? studio,
    @JsonKey(fromJson: flexibleInt) int? year,
    String? originallyAvailableAt,
    String? contentRating,
    String? parentId,
    String? parentTitle,
    String? parentThumbPath,
    @JsonKey(fromJson: flexibleInt) int? parentIndex,
    @JsonKey(fromJson: flexibleInt) int? index,
    String? grandparentId,
    String? grandparentGuid,
    String? grandparentTitle,
    String? grandparentThumbPath,
    String? grandparentArtPath,
    String? thumbPath,
    String? artPath,
    String? clearLogoPath,
    String? backgroundSquarePath,
    @JsonKey(fromJson: flexibleInt) int? durationMs,
    @JsonKey(fromJson: flexibleInt) int? viewOffsetMs,
    @JsonKey(fromJson: flexibleInt) int? viewCount,
    @JsonKey(fromJson: flexibleInt) int? lastViewedAt,
    ContinueWatchingKind? continueWatchingKind,
    @JsonKey(fromJson: flexibleInt) int? leafCount,
    @JsonKey(fromJson: flexibleInt) int? viewedLeafCount,
    @JsonKey(fromJson: flexibleInt) int? childCount,
    @JsonKey(fromJson: flexibleInt) int? addedAt,
    @JsonKey(fromJson: flexibleInt) int? lastContentAddedAt,
    @JsonKey(includeFromJson: false, includeToJson: false) int? lastContentSortKey,
    @JsonKey(fromJson: flexibleInt) int? updatedAt,
    @JsonKey(fromJson: flexibleDouble) double? rating,
    @JsonKey(fromJson: flexibleDouble) double? userRating,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? genres,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? directors,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? writers,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? producers,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? countries,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? collections,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? labels,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? styles,
    @JsonKey(fromJson: _mediaItemStringList) List<String>? moods,
    @JsonKey(fromJson: _mediaItemRolesFromJson) List<MediaRole>? roles,
    @Default(<ExternalRating>[]) List<ExternalRating> externalRatings,
    @Default(<MediaReview>[]) List<MediaReview> reviews,
    @JsonKey(fromJson: _mediaItemVersionsFromJson) List<MediaVersion>? mediaVersions,
    String? libraryId,
    String? libraryTitle,
    String? audioLanguage,
    String? serverId,
    String? serverName,
    String? backendFolderKey,
    @JsonKey(fromJson: _mediaItemRawFromJson) Map<String, Object?>? raw,
  }) = PleyaServerMediaItem;

  MediaBackend get backend => switch (this) {
    PlexMediaItem() => MediaBackend.plex,
    JellyfinMediaItem() => MediaBackend.jellyfin,
    LocalMediaItem() => MediaBackend.local,
    PleyaServerMediaItem() => MediaBackend.pleyaServer,
  };

  /// Restore a [MediaItem] from a [toJson] payload. Missing/unknown backend
  /// values use [MediaBackend.fromString] so old offline cache rows remain
  /// readable instead of throwing before union dispatch.
  factory MediaItem.fromJson(Map<String, dynamic> json) {
    return switch (MediaBackend.fromString(json['backend'] as String?)) {
      MediaBackend.plex => _$PlexMediaItemFromJson(json),
      MediaBackend.jellyfin => _$JellyfinMediaItemFromJson(json),
      MediaBackend.local => _$LocalMediaItemFromJson(json),
      MediaBackend.pleyaServer => _$PleyaServerMediaItemFromJson(json),
    };
  }

  Map<String, dynamic> toJson() {
    return switch (this) {
      final PlexMediaItem item => {'backend': MediaBackend.plex.id, ..._$PlexMediaItemToJson(item)},
      final JellyfinMediaItem item => {'backend': MediaBackend.jellyfin.id, ..._$JellyfinMediaItemToJson(item)},
      final LocalMediaItem item => {'backend': MediaBackend.local.id, ..._$LocalMediaItemToJson(item)},
      final PleyaServerMediaItem item => {
        'backend': MediaBackend.pleyaServer.id,
        ..._$PleyaServerMediaItemToJson(item),
      },
    };
  }

  /// Global unique identifier across all servers (`serverId:id`). Falls back
  /// to bare [id] if [serverId] is missing.
  String get globalKey => serverId != null ? buildGlobalKey(ServerId(serverId!), id) : id;

  /// Global unique identifier of this item's library section.
  String? get libraryGlobalKey =>
      serverId != null && libraryId != null ? buildGlobalKey(ServerId(serverId!), libraryId!) : null;

  /// Parent rating keys for hierarchical invalidation. For an episode:
  /// `[seasonId, showId]`. For a season: `[showId]`. For a movie: `[]`.
  List<String> get parentChain => [?parentId, ?grandparentId];

  /// Recency used to order the Continue Watching / On Deck shelf: when the item
  /// was last watched, falling back to when it was added for never-watched rows.
  /// Shared by the per-client merge and the cross-server sort so they agree.
  int get recencySortKey => lastViewedAt ?? addedAt ?? 0;

  /// Whether this item has started but not finished playback.
  bool get hasActiveProgress {
    if (durationMs == null || viewOffsetMs == null) return false;
    return viewOffsetMs! > 0 && viewOffsetMs! < durationMs!;
  }

  /// Whether this item still counts toward an "unwatched only" selection:
  /// not fully watched, or watched-but-resumable (has active progress). The
  /// shared predicate behind every `unwatchedOnly` filter (downloads, sync
  /// rules, the unwatched-episode lookups in episode_collection.dart).
  bool get isUnwatchedOrInProgress => !isWatched || hasActiveProgress;

  /// Whether this container (show/season) has some but not all leaves watched.
  bool get isPartiallyWatched =>
      viewedLeafCount != null && leafCount != null && viewedLeafCount! > 0 && viewedLeafCount! < leafCount!;

  /// A series, season or other container the server reports no leaves for.
  bool get isEmptyContainer => leafCount != null && leafCount! <= 0 && !kind.isPlayable;

  /// Whether the item is fully watched. Series/seasons consult leaf counts;
  /// individual movies/episodes use [viewCount].
  ///
  /// A container without leaves is never watched, whatever [viewCount] says:
  /// a Jellyfin folder with nothing unplayed can still arrive as `Played`.
  bool get isWatched {
    if (isEmptyContainer) return false;
    final leaves = leafCount;
    if (leaves != null && leaves > 0 && viewedLeafCount != null) return viewedLeafCount! >= leaves;
    return viewCount != null && viewCount! > 0;
  }

  /// Unwatched leaf count for container badges. Falls back to Jellyfin's
  /// `UserData.UnplayedItemCount` when leaf totals weren't requested
  /// (e.g. the folder tree's slim field set).
  int? get unwatchedCount {
    if (leafCount != null && viewedLeafCount != null) return leafCount! - viewedLeafCount!;
    final userData = raw?['UserData'];
    return userData is Map<String, dynamic> ? userData['UnplayedItemCount'] as int? : null;
  }

  /// Primary-image BlurHash for a poster placeholder, when the backend ships
  /// one. Jellyfin includes `ImageBlurHashes` in its item API; Plex has none.
  /// Returns null for Plex and for items fetched without blurhash metadata.
  String? get posterBlurHash {
    final hashes = raw?['ImageBlurHashes'];
    if (hashes is! Map) return null;
    final primary = hashes['Primary'];
    if (primary is! Map || primary.isEmpty) return null;
    final tags = raw?['ImageTags'];
    if (tags is Map) {
      final tag = tags['Primary'];
      if (tag is String && primary[tag] is String) return primary[tag] as String;
    }
    final first = primary.values.first;
    return first is String ? first : null;
  }

  /// Copy with the watched flag applied so [isWatched] reflects it for every
  /// kind: containers need their leaf counts patched, not just [viewCount].
  /// An empty container stays unwatched either way.
  MediaItem withWatchedFlag(bool isWatched) {
    var updated = copyWith(viewCount: isWatched ? 1 : 0);
    if (leafCount != null || viewedLeafCount != null) {
      updated = updated.copyWith(viewedLeafCount: isWatched ? (leafCount ?? viewedLeafCount ?? 1) : 0);
    }
    return updated;
  }

  /// Display-friendly title that prefers the show name for episodes/seasons.
  String get displayTitle {
    if ((kind == MediaKind.episode || kind == MediaKind.season) && grandparentTitle != null) {
      return titleWithoutYearSuffix(grandparentTitle!);
    }
    if (kind == MediaKind.season && parentTitle != null) {
      return titleWithoutYearSuffix(parentTitle!);
    }
    return titleWithoutYearSuffix(title ?? '');
  }

  /// Subtitle line shown below [displayTitle] for episodes/seasons.
  String? get displaySubtitle {
    if (kind == MediaKind.episode || kind == MediaKind.season) {
      if (grandparentTitle != null || (kind == MediaKind.season && parentTitle != null)) {
        return title;
      }
    }
    return null;
  }

  /// Plex-only edition label. Jellyfin returns null.
  String? get editionTitle => null;

  /// The 16:9 picture for an episode in a row or card: its own still, else the
  /// episode backdrop, else the series backdrop, else the series poster. A
  /// Pleya Server episode without a still would otherwise draw an empty tile.
  /// Anything that is not an episode keeps its own [thumbPath].
  String? get rowThumbPath =>
      kind == MediaKind.episode ? thumbPath ?? artPath ?? grandparentArtPath ?? grandparentThumbPath : thumbPath;

  /// Returns the appropriate poster path based on episode poster mode.
  String? posterThumb({EpisodePosterMode mode = EpisodePosterMode.seriesPoster, bool mixedHubContext = false}) {
    if (kind == MediaKind.episode) {
      switch (mode) {
        case EpisodePosterMode.episodeThumbnail:
          return rowThumbPath;
        case EpisodePosterMode.seasonPoster:
          return parentThumbPath ?? grandparentThumbPath ?? thumbPath;
        case EpisodePosterMode.seriesPoster:
          return grandparentThumbPath ?? thumbPath;
      }
    } else if (kind == MediaKind.season) {
      if (mixedHubContext && mode == EpisodePosterMode.episodeThumbnail) {
        return artPath ?? thumbPath;
      }
      if (grandparentThumbPath != null) {
        return grandparentThumbPath;
      }
    }

    if (mixedHubContext &&
        mode == EpisodePosterMode.episodeThumbnail &&
        (kind == MediaKind.movie || kind == MediaKind.show)) {
      return artPath ?? thumbPath;
    }

    if (kind == MediaKind.clip) return thumbPath ?? artPath;

    return thumbPath;
  }

  /// Secondary poster path to try when [posterThumb] returns an image URL that
  /// exists syntactically but the server cannot serve it.
  String? posterThumbFallback({EpisodePosterMode mode = EpisodePosterMode.seriesPoster, bool mixedHubContext = false}) {
    if (kind != MediaKind.episode || mode != EpisodePosterMode.seasonPoster) return null;
    final fallback = grandparentThumbPath ?? thumbPath;
    return fallback != null && fallback != posterThumb(mode: mode, mixedHubContext: mixedHubContext) ? fallback : null;
  }

  /// True when the item should render in 16:9.
  bool usesWideAspectRatio(EpisodePosterMode mode, {bool mixedHubContext = false}) {
    if (kind == MediaKind.clip) return true;
    if (kind == MediaKind.episode && mode == EpisodePosterMode.episodeThumbnail) {
      return true;
    }
    if (mixedHubContext &&
        mode == EpisodePosterMode.episodeThumbnail &&
        (kind == MediaKind.movie || kind == MediaKind.show || kind == MediaKind.season)) {
      return true;
    }
    return false;
  }

  /// Returns the best hero art path based on the container's aspect ratio.
  String? heroArt({required double containerAspectRatio}) {
    final candidates = heroArtCandidates(containerAspectRatio: containerAspectRatio);
    if (candidates.isEmpty) return null;
    return candidates.first;
  }

  /// Returns hero art candidates in display-preference order.
  ///
  /// This is the *fill* preference: the artwork covers a box and nothing of
  /// ours is drawn on top of it, so the shape that needs the least cropping
  /// wins. Use [billboardArtCandidates] when the app draws its own title over
  /// the artwork.
  List<String> heroArtCandidates({required double containerAspectRatio}) {
    final preferred = switch (kind) {
      MediaKind.episode when containerAspectRatio < 1.39 => [backgroundSquarePath, grandparentArtPath, artPath],
      MediaKind.episode => [grandparentArtPath, artPath, backgroundSquarePath],
      _ when containerAspectRatio < 1.39 => [backgroundSquarePath, artPath],
      _ => [artPath, backgroundSquarePath],
    };
    return _dedupedPaths(preferred);
  }

  /// Best billboard art, or null when the item has no artwork at all.
  ///
  /// [containerAspectRatio] is the width/height of the box the art fills. On a
  /// wide box, and when no ratio is given at all (`_hasBillboardArt` calls it
  /// that way), a 16:9 backdrop always wins when one exists.
  ///
  /// On a narrow box the answer depends on how the layout renders the sharp
  /// layer there, which is what [narrowBoxIsFullWidth] says:
  ///
  /// - **A centred island** (iPad portrait, the default). Square art wins when
  ///   it exists: the layer is only 82% of the box wide, so a square subject
  ///   reads calmer than a 16:9 backdrop shrunk to fit that island.
  /// - **Edge to edge** (iPhone portrait). The backdrop wins. A square source
  ///   run at full width becomes a block as tall as the screen is wide, over
  ///   half the hero, with the app's own clear-logo drawn across the subject.
  ///   That is the defect "prefer 16:9 backdrop over square art on narrow
  ///   iPhone hero" removed, and it is worse at full width than it ever was
  ///   before that fix.
  ///
  /// Square is still the crop-free fallback in both cases when no backdrop
  /// exists at all: it carries no baked-in title, so it can render sharp
  /// rather than dropping to the blurred poster/thumb last resort.
  BillboardArt? billboardArt({double? containerAspectRatio, bool narrowBoxIsFullWidth = false}) {
    final isNarrowBox = containerAspectRatio != null && containerAspectRatio < billboardNarrowAspectRatioThreshold;
    final square = backgroundSquarePath;
    final hasSquare = square != null && square.isNotEmpty;

    // Island on a narrow box: square first (see the doc comment above).
    if (isNarrowBox && !narrowBoxIsFullWidth && hasSquare) {
      return BillboardArt(path: square, kind: BillboardArtKind.square);
    }

    final backdrops = _dedupedPaths(switch (kind) {
      MediaKind.episode => [grandparentArtPath, artPath],
      _ => [artPath],
    });
    if (backdrops.isNotEmpty) {
      return BillboardArt(path: backdrops.first, kind: BillboardArtKind.widescreen);
    }

    // No 16:9 frame. On a narrow box a square source still renders sharp and
    // crop-free at its own ratio, which beats a blurred poster.
    if (isNarrowBox && hasSquare) {
      return BillboardArt(path: square, kind: BillboardArtKind.square);
    }

    // Nothing shaped for a billboard exists. Square and poster art carry their
    // own baked-in title treatment, so showing one sharp on a wide box would
    // double the title and crop through it. Fall back to one anyway — an empty
    // billboard is worse — but the caller renders it blurred, as atmosphere,
    // and lets the app's own typography carry the title alone.
    final fills = billboardArtCandidates();
    return fills.isEmpty ? null : BillboardArt(path: fills.first, kind: BillboardArtKind.fallback);
  }

  /// Returns billboard art candidates in display-preference order, ignoring
  /// container shape entirely.
  ///
  /// This is *not* what [billboardArt] uses to decide between a 16:9
  /// backdrop and square art on a narrow box — that choice is
  /// [containerAspectRatio]-dependent and lives in [billboardArt] itself.
  /// This list is the ratio-independent order two other things need: the
  /// blurred last-resort fallback [billboardArt] falls through to when
  /// neither a backdrop nor (on a narrow box) square art exists, and
  /// `_hasBillboardArt` (`discover_screen.dart`), which calls [billboardArt]
  /// with no ratio at all to decide whether an item still needs an
  /// art-enrichment fetch — a decision that must not depend on how wide the
  /// hero happens to be laid out this frame. Square and poster art are
  /// fallbacks here, never the sharp choice; see [billboardArt] for the one
  /// case (narrow box, square source) where square *does* render sharp.
  List<String> billboardArtCandidates() {
    final preferred = switch (kind) {
      MediaKind.episode => [grandparentArtPath, artPath, backgroundSquarePath, grandparentThumbPath, thumbPath],
      _ => [artPath, backgroundSquarePath, thumbPath],
    };
    return _dedupedPaths(preferred);
  }

  List<String> _dedupedPaths(List<String?> preferred) {
    final candidates = <String>[];
    for (final path in preferred) {
      if (path == null || path.isEmpty || candidates.contains(path)) continue;
      candidates.add(path);
    }
    return candidates;
  }
}

/// Below this width/height ratio a 16:9 backdrop crops away too much of its
/// sides to read as the intended composition. Shared by [MediaItem.billboardArt]
/// and `homeHeroArtGeometry` so both agree on when a box counts as narrow.
const double billboardNarrowAspectRatioThreshold = 1.39;

/// Which source [BillboardArt.path] came from, and thus how it must be rendered.
/// Why a backend put this item in Continue Watching (DEC-144, fase 2).
///
/// [resume] is something begun, [nextUp] the next episode of a series whose
/// previous one is finished. Null means the source did not say (local folders,
/// Pleya Share, older snapshots) and the card falls back to progress alone.
enum ContinueWatchingKind { resume, nextUp }

enum BillboardArtKind {
  /// A 16:9 backdrop, chosen because the container was wide enough for it.
  widescreen,

  /// Square background art, chosen on a narrow (portrait) container to avoid
  /// the centre-crop a 16:9 backdrop would take there.
  square,

  /// No 16:9 frame existed; the choice fell back to square or poster art that
  /// carries its own baked-in title treatment, so the caller blurs it into a
  /// background wash instead of showing it sharp under the app's title.
  fallback,
}

/// Artwork chosen for a billboard, plus how it must be rendered.
class BillboardArt {
  const BillboardArt({required this.path, required this.kind});

  final String path;
  final BillboardArtKind kind;

  /// A widescreen or square source carries no baked-in title, so it can be
  /// drawn sharp under the app's own typography.
  bool get canRenderSharp => kind != BillboardArtKind.fallback;

  /// A fallback source (square/poster without a 16:9 frame) already carries a
  /// title, so it is shown blurred as atmosphere instead.
  bool get shouldBlur => kind == BillboardArtKind.fallback;

  @override
  bool operator ==(Object other) => other is BillboardArt && other.path == path && other.kind == kind;

  @override
  int get hashCode => Object.hash(path, kind);

  @override
  String toString() => 'BillboardArt($path, kind: $kind)';
}

MediaKind _mediaKindFromJson(Object? raw) => MediaKind.fromString(raw as String?);

String _mediaKindToJson(MediaKind kind) => kind.id;

List<String>? _mediaItemStringList(Object? raw) => stringListFromRaw(raw, stringify: true);

List<MediaRole>? _mediaItemRolesFromJson(Object? raw) {
  return raw is List
      ? [
          for (final role in raw)
            if (role is Map<String, dynamic>) MediaRole.fromJson(role),
        ]
      : null;
}

List<MediaVersion>? _mediaItemVersionsFromJson(Object? raw) {
  return raw is List
      ? [
          for (final version in raw)
            if (version is Map<String, dynamic>) MediaVersion.fromJson(version),
        ]
      : null;
}

Map<String, Object?>? _mediaItemRawFromJson(Object? raw) => raw is Map ? Map<String, Object?>.from(raw) : null;
