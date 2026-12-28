import 'dart:math' as math;

import '../media/external_rating.dart';
import '../media/media_backend.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/media_library.dart';
import '../media/media_part.dart';
import '../media/media_playlist.dart';
import '../media/media_role.dart';
import '../media/media_stream.dart';
import '../media/media_source_info.dart';
import '../media/media_version.dart';
import '../media/unified/carried_external_ids.dart' show pleyaExternalIdsRawKey, pleyaExternalIdsSourceKey;
import '../models/pleya_server/pleya_wire.dart';
import '../models/pleya_server/pleya_wire_library.dart';
import '../models/pleya_server/pleya_wire_lists.dart';
import '../utils/external_ids.dart';
import '../utils/resolution_label.dart';
import '../utils/track_label_builder.dart';

/// Translates Pleya Protocol wire types into the app's neutral domain model.
///
/// This is the only place the two vocabularies meet. Nothing above it sees a
/// `Pleya*` type and nothing below it sees a `Media*` type, which is what keeps
/// `data_aggregation_service` and the screens free of a backend check. The
/// protocol is itself backend-neutral, so the translation is mostly renaming;
/// where it is not, the reason is written down at the spot.
class PleyaServerMappers {
  const PleyaServerMappers._();

  /// Artwork ids travel as an opaque path the client turns into a URL later.
  /// A bare id would be indistinguishable from a Plex `/library/metadata/...`
  /// path once it sits in `MediaItem.thumbPath`, and both end up in the same
  /// image cache. The prefix keeps them apart and gives `thumbnailUrl` an
  /// unambiguous thing to recognise.
  static const String artworkPathPrefix = 'pleya-artwork:';

  static String artworkPath(String artworkId) => '$artworkPathPrefix$artworkId';

  /// The artwork id inside a path built by [artworkPath], or null when the
  /// path came from somewhere else.
  static String? artworkIdFromPath(String? path) {
    if (path == null || !path.startsWith(artworkPathPrefix)) return null;
    final id = path.substring(artworkPathPrefix.length);
    return id.isEmpty ? null : id;
  }

  /// Sidecar subtitle paths get the same treatment for the same reason.
  static const String subtitlePathPrefix = 'pleya-subtitle:';

  static String subtitlePath(String subtitleId) => '$subtitlePathPrefix$subtitleId';

  static String? subtitleIdFromPath(String? path) {
    if (path == null || !path.startsWith(subtitlePathPrefix)) return null;
    final id = path.substring(subtitlePathPrefix.length);
    return id.isEmpty ? null : id;
  }

  /// Uses canonical same-server sidecar URLs; wire URLs never receive bearer credentials.
  static MediaSourceInfo mediaSourceInfo(
    MediaVersion version, {
    String baseUrl = '',
    String? videoUrl,
    bool deliverEmbeddedText = false,
    int? selectedSubtitleId,
  }) {
    final streams = version.parts.firstOrNull?.streams ?? const <MediaStream>[];
    int subtitleId(int i) => streams[i].index == null ? -(i + 1) : streams[i].index! + 1;
    String? sidecarUrl(MediaStream stream) {
      final id =
          subtitleIdFromPath(stream.sidecarPath) ??
          (deliverEmbeddedText && {'srt', 'ass', 'ssa', 'vtt'}.contains(stream.codec) ? stream.id : null);
      return id == null ? null : '$baseUrl/pleya/v1/subtitles/${Uri.encodeComponent(id)}';
    }

    return MediaSourceInfo(
      videoUrl: videoUrl ?? '$baseUrl/pleya/v1/stream/${Uri.encodeComponent(version.id)}',
      mediaSourceId: version.id,
      defaultSubtitleStreamIndex: selectedSubtitleId == 0
          ? -1
          : (selectedSubtitleId == null
                ? null
                : streams.indexed
                      .where((s) => s.$2.kind == MediaStreamKind.subtitle && subtitleId(s.$1) == selectedSubtitleId)
                      .firstOrNull
                      ?.$2
                      .index),
      audioTracks: [
        for (final stream in streams)
          if (stream.kind == MediaStreamKind.audio && stream.index != null)
            MediaAudioTrack(
              id: stream.index!,
              index: stream.index,
              codec: stream.codec,
              language: stream.language,
              languageCode: stream.languageCode,
              title: stream.title,
              displayTitle: stream.displayTitle,
              channels: stream.channels,
              profile: stream.profile,
              selected: stream.selected,
            ),
      ],
      subtitleTracks: [
        for (var i = 0; i < streams.length; i++)
          if (streams[i].kind == MediaStreamKind.subtitle)
            MediaSubtitleTrack(
              id: subtitleId(i),
              sourceStreamId: streams[i].id,
              index: streams[i].index,
              codec: streams[i].codec,
              language: streams[i].language,
              languageCode: streams[i].languageCode,
              title: streams[i].title,
              displayTitle: streams[i].displayTitle,
              selected: selectedSubtitleId == null ? streams[i].selected : selectedSubtitleId == subtitleId(i),
              forced: streams[i].forced,
              key: sidecarUrl(streams[i]),
              external: streams[i].isExternal,
              usesExternalDelivery: sidecarUrl(streams[i]) != null,
            ),
      ],
      chapters: const [],
    );
  }

  static MediaKind kindOf(PleyaItemKind kind) => switch (kind) {
    PleyaItemKind.movie => MediaKind.movie,
    PleyaItemKind.show => MediaKind.show,
    PleyaItemKind.season => MediaKind.season,
    PleyaItemKind.episode => MediaKind.episode,
  };

  /// The kind a library holds. `MediaKind.unknown` for a kind this build does
  /// not know, which is what the contract asks a client to do with an
  /// unknown-safe value.
  static MediaKind libraryKindOf(PleyaLibraryKind? kind) => switch (kind) {
    PleyaLibraryKind.movies => MediaKind.movie,
    PleyaLibraryKind.shows => MediaKind.show,
    null => MediaKind.unknown,
  };

  static MediaLibrary library(PleyaLibrary wire, {required String serverId, String? serverName}) => MediaLibrary(
    id: wire.id,
    backend: MediaBackend.pleyaServer,
    title: wire.title,
    kind: libraryKindOf(wire.kind),
    serverId: serverId,
    serverName: serverName,
  );

  /// A page of items, with the entries this build cannot render left out.
  ///
  /// [libraryId] and [libraryTitle] are stamped from the call site: the
  /// contract puts no library reference on an `Item`, because an item can be
  /// reached through a library, a hub or a search and only the caller knows
  /// which of those happened.
  static List<MediaItem> items(
    Iterable<PleyaItem> wire, {
    required String serverId,
    String? serverName,
    String? libraryId,
    String? libraryTitle,
    Map<String, PleyaItem> parents = const {},
    bool useAppliedExternalIds = false,
    bool identityKnown = true,
  }) => [
    for (final item in wire)
      if (item.kind != null)
        mediaItem(
          item,
          serverId: serverId,
          serverName: serverName,
          libraryId: libraryId,
          libraryTitle: libraryTitle,
          parent: parents[item.parentId],
          grandparent: _grandparentOf(item, parents),
          useAppliedExternalIds: useAppliedExternalIds,
          identityKnown: identityKnown,
        ),
  ];

  static PleyaItem? _grandparentOf(PleyaItem item, Map<String, PleyaItem> parents) {
    final parent = parents[item.parentId];
    return parent == null ? null : parents[parent.parentId];
  }

  /// One item.
  ///
  /// [parent] and [grandparent] fill the show/season columns the app's episode
  /// rows read. The contract carries only `parent_id`, so a caller that has the
  /// ancestors in hand passes them; one that has not leaves them null and the
  /// row renders with the ids alone rather than with a wrong title.
  /// A collection as the app's list screens read it. `raw['is_owner']` carries
  /// the server's per-collection write permission; see `isOwnCollection`.
  static MediaItem collection(
    PleyaCollection wire, {
    required String serverId,
    String? serverName,
    String? libraryId,
    String? libraryTitle,
  }) => MediaItem(
    id: wire.id,
    backend: MediaBackend.pleyaServer,
    kind: MediaKind.collection,
    title: wire.title,
    thumbPath: wire.artwork.isEmpty ? null : artworkPath(wire.artwork.first),
    childCount: wire.itemCount,
    addedAt: wire.createdAt.millisecondsSinceEpoch ~/ 1000,
    raw: {'is_owner': wire.isOwner},
    libraryId: libraryId,
    libraryTitle: libraryTitle,
    serverId: serverId,
    serverName: serverName,
  );

  static MediaPlaylist playlist(PleyaPlaylist wire, {required String serverId, String? serverName}) => MediaPlaylist(
    id: wire.id,
    backend: MediaBackend.pleyaServer,
    title: wire.title,
    playlistType: 'video',
    durationMs: wire.durationMs,
    leafCount: wire.itemCount,
    addedAt: wire.createdAt.millisecondsSinceEpoch ~/ 1000,
    updatedAt: wire.updatedAt.millisecondsSinceEpoch ~/ 1000,
    thumbPath: wire.artwork.isEmpty ? null : artworkPath(wire.artwork.first),
    serverId: serverId,
    serverName: serverName,
  );

  static MediaItem mediaItem(
    PleyaItem wire, {
    required String serverId,
    String? serverName,
    String? libraryId,
    String? libraryTitle,
    PleyaItem? parent,
    PleyaItem? grandparent,
    bool useAppliedExternalIds = false,
    bool identityKnown = true,
    bool personPages = false,
  }) {
    final kind = wire.kind;
    if (kind == null) {
      throw ArgumentError('PleyaServerMappers.mediaItem called with an unknown item kind');
    }
    final userState = wire.userState;
    final isEpisode = kind == PleyaItemKind.episode;
    final audience = wire.audienceRating;
    // The typed variant, because only it takes the source-tagged scores.
    return MediaItem.pleyaServer(
      id: wire.id,
      kind: kindOf(kind),
      title: wire.title,
      titleSort: wire.sortTitle,
      year: wire.year,
      summary: wire.summary,
      tagline: wire.tagline,
      // One studio, the first the source names, as the Jellyfin mapper takes it.
      studio: wire.studios?.first,
      // Codes (`US`), where Plex and Jellyfin send names: nothing shows this
      // field today, and what does will have to translate the code.
      countries: wire.countries,
      contentRating: wire.contentRating,
      genres: wire.genres,
      directors: _names(wire.people, PleyaPersonRole.director),
      writers: _names(wire.people, PleyaPersonRole.writer),
      roles: _actors(wire.people, withPages: personPages),
      // An episode hangs under a season and a season under a show, so an
      // episode's `parentId` is its season and its `grandparentId` its show.
      // That is the same shape the Plex and Jellyfin mappers produce, which is
      // why the episode rows need no backend check.
      parentId: wire.parentId,
      parentTitle: parent?.title,
      parentThumbPath: _posterPath(parent),
      parentIndex: isEpisode ? parent?.index : null,
      index: wire.index,
      grandparentId: isEpisode ? grandparent?.id ?? parent?.parentId : null,
      grandparentTitle: isEpisode ? grandparent?.title : null,
      grandparentThumbPath: isEpisode ? _posterPath(grandparent) : null,
      // The show backdrop: a wide episode card falls back to it when the
      // episode has no still of its own.
      grandparentArtPath: isEpisode ? _backdropPath(grandparent) : null,
      thumbPath: _posterPath(wire),
      artPath: _backdropPath(wire),
      // Seasons and episodes have no logo of their own and show their show's,
      // as they do on Plex and Jellyfin.
      clearLogoPath: _logoPath(wire) ?? _logoPath(grandparent) ?? _logoPath(parent),
      durationMs: wire.durationMs,
      viewOffsetMs: userState?.positionMs,
      // The neutral model derives watched from viewCount; Pleya's historical
      // play count survives an explicit mark-unwatched and is not that flag.
      viewCount: userState == null ? null : (userState.watched ? math.max(userState.playCount, 1) : 0),
      // The audience's score sits where Jellyfin's community score sits, and is
      // the same number from the same catalogue. The app only names a source it
      // knows, so a score from another one is the bare number.
      rating: audience?.value,
      externalRatings: [
        if (audience != null && audience.source == PleyaAudienceRatingSource.tmdb)
          ExternalRating(source: ExternalRatingSource.tmdb, value: (audience.value * 10).roundToDouble()),
      ],
      userRating: wire.rating?.toDouble(),
      raw: {
        'favorite': wire.favorite,
        // Only when the server sent the key: an older server leaves it out, and
        // then nothing here may pass for "this title has no numbers".
        if (kind == PleyaItemKind.movie || kind == PleyaItemKind.show) ...{
          pleyaExternalIdsSourceKey: useAppliedExternalIds ? 'applied' : (identityKnown ? 'legacy' : 'unknown'),
          // The TMDB number alone. What lands here is a strong token for the
          // unified merge (DEC-192), and `imdb` and `tvdb` are not proven by
          // the server: it copies them from TMDB's record. As tokens they would
          // join a title to another server on that copy alone, and split a pair
          // the TMDB number proves when TMDB lists a wrong one.
          if (identityKnown && (useAppliedExternalIds ? wire.appliedExternalIdsReported : wire.externalIdsReported))
            pleyaExternalIdsRawKey: ExternalIds(
              tmdb: (useAppliedExternalIds ? wire.appliedExternalIds : wire.externalIds).tmdb,
            ).toJson(),
        },
        // `episode_external_ids` and `air_date` are read into the wire model and
        // stop there. Their only basis so far is the place (specificatie 9.4c,
        // rule 3; an absent or unknown `episode_facts_basis` weighs the same):
        // the number and date the provider has at this season and episode
        // number, with nothing of the file compared. The episode match reads a
        // number or a date of an episode as proof, also that two rows at one
        // number differ, and where three servers are weighed a number that
        // agrees with one of them pushes the equal number of the other away.
        // Neither is allowed for a fact from the place, so it is left unknown
        // here rather than carried where Plex and Jellyfin put theirs.
      },
      // `updated_at` is when the state last moved, which is the closest thing
      // the contract has to "last viewed". Continue Watching sorts on it.
      lastViewedAt: userState == null ? null : userState.updatedAt.millisecondsSinceEpoch ~/ 1000,
      leafCount: wire.episodeCount,
      viewedLeafCount: wire.watchedEpisodeCount,
      childCount: wire.childCount,
      addedAt: wire.addedAt.millisecondsSinceEpoch ~/ 1000,
      mediaVersions: [for (final version in wire.versions) mediaVersion(version)],
      libraryId: libraryId,
      libraryTitle: libraryTitle,
      serverId: serverId,
      serverName: serverName,
    );
  }

  static List<String>? _names(List<PleyaPerson>? people, PleyaPersonRole role) {
    final names = [
      for (final p in people ?? const <PleyaPerson>[])
        if (p.role == role) p.name,
    ];
    return names.isEmpty ? null : names;
  }

  /// An id is what opens a person's page, so only [withPages] gives one. It
  /// numbers a person: it never meets the numbers of titles.
  static List<MediaRole>? _actors(List<PleyaPerson>? people, {required bool withPages}) {
    final actors = [
      for (final p in people ?? const <PleyaPerson>[])
        if (p.role == PleyaPersonRole.actor)
          MediaRole(id: withPages && p.tmdb != null ? 'tmdb:${p.tmdb}' : null, tag: p.name, role: p.character),
    ];
    return actors.isEmpty ? null : actors;
  }

  static String? _posterPath(PleyaItem? item) {
    final id = item?.artwork.posterId;
    return id == null ? null : artworkPath(id);
  }

  static String? _backdropPath(PleyaItem? item) {
    final id = item?.artwork.backdropId;
    return id == null ? null : artworkPath(id);
  }

  static String? _logoPath(PleyaItem? item) {
    final id = item?.artwork.logoId;
    return id == null ? null : artworkPath(id);
  }

  /// One version, with its streams.
  ///
  /// The contract has no width or height on the version itself; those live on
  /// the video stream. The resolution label is derived from the first video
  /// stream, which is what the Jellyfin mapper does from the same raw pixel
  /// dimensions.
  static MediaVersion mediaVersion(PleyaVersion wire) {
    final video = wire.videoStreams.isEmpty ? null : wire.videoStreams.first;
    return MediaVersion(
      id: wire.id,
      width: video?.width,
      height: video?.height,
      videoResolution: resolutionLabelFromDimensions(video?.width, video?.height),
      videoCodec: video?.codec,
      bitrate: bitrateKbpsFromBps(wire.bitrateBps),
      container: wire.container,
      // The edition is the version's name. It is the whole reason two cuts of
      // one title stay apart in the version picker, so it maps onto the field
      // the picker already reads instead of a new one.
      name: wire.edition,
      parts: [
        MediaPart(
          // A version can span several files, and the contract gives only a
          // count, not per-file ids. The part therefore carries the version's
          // id: it is the unit a stream request names in PS-4, and inventing
          // a per-file id here would invent an identifier the server cannot
          // resolve.
          id: wire.id,
          // The size is the sum over the version's files. Only for one file
          // is that the size of a file, which is what "the same file on two
          // servers" compares to the byte; over several it stays unknown.
          sizeBytes: wire.fileCount == 1 ? wire.sizeBytes : null,
          container: wire.container,
          durationMs: wire.durationMs,
          streams: mediaStreams(wire),
        ),
      ],
    );
  }

  /// Every stream of a version, in the order video, audio, subtitle.
  static List<MediaStream> mediaStreams(PleyaVersion wire) => [
    for (final stream in wire.videoStreams) _videoStream(stream),
    for (final stream in wire.audioStreams) _audioStream(stream),
    for (final stream in wire.subtitleStreams)
      // A format this build cannot render is left out rather than offered and
      // then failed at selection time.
      if (stream.format != null) _subtitleStream(stream),
  ];

  /// The transfer functions that are HDR: PQ and HLG, the two the server's own
  /// planner counts (`IsHDRTransfer` in `pleya_server/internal/playback`).
  /// Compared whole: `bt2020-10` and `bt2020-12` are SDR with a wide gamut.
  static const _hdrTransfers = {'smpte2084', 'arib-std-b67'};

  /// HDR and Dolby Vision come from what the server read in the file
  /// (`color_transfer`, `dovi_profile`). A server that predates the fields
  /// sends neither, and then nothing is claimed: `bit_depth` and a codec
  /// profile are no HDR verdict.
  static MediaStream _videoStream(PleyaVideoStream wire) {
    final dolbyVision = (wire.doviProfile ?? 0) > 0;
    return MediaStream(
      id: wire.id,
      kind: MediaStreamKind.video,
      index: wire.index,
      codec: wire.codec,
      profile: wire.profile,
      frameRate: wire.frameRate,
      hdr: dolbyVision || _hdrTransfers.contains(wire.colorTransfer?.toLowerCase()),
      dolbyVision: dolbyVision,
      dolbyVisionProfile: dolbyVision ? wire.doviProfile : null,
    );
  }

  static MediaStream _audioStream(PleyaAudioStream wire) {
    final label = TrackLabelBuilder.audioLabel(
      title: wire.title,
      languageCode: wire.language,
      codec: wire.codec,
      channels: wire.channels,
      index: wire.index,
    );
    return MediaStream(
      id: wire.id,
      kind: MediaStreamKind.audio,
      index: wire.index,
      codec: wire.codec,
      languageCode: wire.language,
      title: wire.title,
      displayTitle: label.joined,
      selected: wire.isDefault,
      channels: wire.channels,
    );
  }

  static MediaStream _subtitleStream(PleyaSubtitleStream wire) {
    final codec = wire.format?.name;
    final label = TrackLabelBuilder.subtitleLabel(
      title: wire.title,
      languageCode: wire.language,
      codec: codec,
      forced: wire.isForced,
      index: wire.index ?? 0,
    );
    return MediaStream(
      id: wire.id,
      kind: MediaStreamKind.subtitle,
      index: wire.index,
      codec: codec,
      languageCode: wire.language,
      title: wire.title,
      displayTitle: label.joined,
      selected: wire.isDefault,
      forced: wire.isForced,
      // Only an external track gets a sidecar path. `MediaStream.isExternal`
      // reads exactly this field, so an embedded track must leave it null even
      // though the contract would happily let both carry an id.
      sidecarPath: wire.isExternal ? subtitlePath(wire.id) : null,
    );
  }
}
