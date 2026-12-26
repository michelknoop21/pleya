/// Library-side wire types for Pleya Protocol v1: libraries, items, versions,
/// streams and pages. Split from `pleya_wire.dart` so neither file grows past
/// what fits in one reading.
library;

import 'pleya_wire.dart';
import 'pleya_wire_parse.dart';

/// `Library`.
class PleyaLibrary {
  const PleyaLibrary({required this.id, required this.title, required this.kind, required this.itemCount});

  final String id;
  final String title;

  /// Null when the server named a kind this build does not know. Unknown-safe:
  /// the caller hides the library and carries on.
  final PleyaLibraryKind? kind;

  final int itemCount;

  factory PleyaLibrary.fromJson(Map<String, dynamic> json) => PleyaLibrary(
    id: str(json, 'id'),
    title: str(json, 'title'),
    kind: PleyaLibraryKind.tryParse(strOrNull(json, 'kind')),
    itemCount: integer(json, 'item_count'),
  );

  /// `LibraryList`. Libraries with an unknown kind stay in the list; deciding
  /// to hide them is a caller's job, not the parser's.
  static List<PleyaLibrary> listFromJson(Map<String, dynamic> json) => [
    for (final item in objectList(json['items'], 'items')) PleyaLibrary.fromJson(item),
  ];
}

/// `Artwork`. Ids of images that exist; null where there is none.
class PleyaArtwork {
  const PleyaArtwork({this.posterId, this.backdropId, this.logoId});

  static const PleyaArtwork none = PleyaArtwork();

  final String? posterId;
  final String? backdropId;

  /// The title as a transparent mark. Only on a movie or show; null on a server
  /// that predates the field, and then the title stays text.
  final String? logoId;

  factory PleyaArtwork.fromJson(Map<String, dynamic> json) => PleyaArtwork(
    posterId: strOrNull(json, 'poster_id'),
    backdropId: strOrNull(json, 'backdrop_id'),
    logoId: _textOrNull(json, 'logo_id'),
  );
}

/// `VideoStream`.
class PleyaVideoStream {
  const PleyaVideoStream({
    required this.id,
    required this.index,
    required this.codec,
    this.profile,
    this.width,
    this.height,
    this.bitDepth,
    this.frameRate,
    this.colorTransfer,
    this.doviProfile,
  });

  final String id;
  final int index;
  final String codec;
  final String? profile;
  final int? width;
  final int? height;
  final int? bitDepth;
  final double? frameRate;

  /// The transfer function as ffprobe read it (`smpte2084`, `arib-std-b67`,
  /// `bt709`). Free text; null on a server that predates the field.
  final String? colorTransfer;

  /// The Dolby Vision profile out of the configuration record, null without one.
  final int? doviProfile;

  factory PleyaVideoStream.fromJson(Map<String, dynamic> json) => PleyaVideoStream(
    id: str(json, 'id'),
    index: integer(json, 'index'),
    codec: str(json, 'codec'),
    profile: strOrNull(json, 'profile'),
    width: integerOrNull(json, 'width'),
    height: integerOrNull(json, 'height'),
    bitDepth: integerOrNull(json, 'bit_depth'),
    frameRate: doubleOrNull(json, 'frame_rate'),
    colorTransfer: strOrNull(json, 'color_transfer'),
    doviProfile: _atLeast(integerOrNull(json, 'dovi_profile'), 0),
  );
}

/// `AudioStream`.
class PleyaAudioStream {
  const PleyaAudioStream({
    required this.id,
    required this.index,
    required this.codec,
    this.channels,
    this.language,
    this.title,
    this.isDefault = false,
  });

  final String id;
  final int index;
  final String codec;
  final int? channels;

  /// ISO 639-2/B in three letters, or null.
  final String? language;

  final String? title;
  final bool isDefault;

  factory PleyaAudioStream.fromJson(Map<String, dynamic> json) => PleyaAudioStream(
    id: str(json, 'id'),
    index: integer(json, 'index'),
    codec: str(json, 'codec'),
    channels: integerOrNull(json, 'channels'),
    language: strOrNull(json, 'language'),
    title: strOrNull(json, 'title'),
    isDefault: booleanOr(json, 'is_default', orElse: false),
  );
}

/// `SubtitleStream`. Two shapes with one field set: external has a url and no
/// index, embedded has an index and no url.
class PleyaSubtitleStream {
  const PleyaSubtitleStream({
    required this.id,
    required this.format,
    required this.isExternal,
    required this.isForced,
    required this.isHearingImpaired,
    this.index,
    this.language,
    this.title,
    this.isDefault = false,
    this.url,
  });

  final String id;

  /// Null when the server named a format this build cannot render.
  /// Unknown-safe: the caller leaves the track out of the picker.
  final PleyaSubtitleFormat? format;

  final bool isExternal;

  /// Explicit on the wire, never derived from the title.
  final bool isForced;

  /// Explicit on the wire, never derived from the title.
  final bool isHearingImpaired;

  final int? index;
  final String? language;
  final String? title;
  final bool isDefault;

  /// Server-relative path for an external track, e.g.
  /// `/pleya/v1/subtitles/{id}`. Null for embedded tracks.
  final String? url;

  factory PleyaSubtitleStream.fromJson(Map<String, dynamic> json) => PleyaSubtitleStream(
    id: str(json, 'id'),
    format: PleyaSubtitleFormat.tryParse(strOrNull(json, 'format')),
    isExternal: boolean(json, 'is_external'),
    isForced: boolean(json, 'is_forced'),
    isHearingImpaired: boolean(json, 'is_hearing_impaired'),
    index: integerOrNull(json, 'index'),
    language: strOrNull(json, 'language'),
    title: strOrNull(json, 'title'),
    isDefault: booleanOr(json, 'is_default', orElse: false),
    url: strOrNull(json, 'url'),
  );
}

/// `Version`. One cut of a title, possibly spread over several files.
class PleyaVersion {
  const PleyaVersion({
    required this.id,
    required this.container,
    required this.durationMs,
    required this.fileCount,
    this.edition,
    this.sizeBytes,
    this.bitrateBps,
    this.videoStreams = const [],
    this.audioStreams = const [],
    this.subtitleStreams = const [],
  });

  final String id;
  final String container;
  final int durationMs;

  /// A version may span several files. Direct play accepts only 1 in v1, but
  /// the domain model allows more and the client must not pretend otherwise.
  final int fileCount;

  /// For example "Director's Cut". Distinguishes two cuts of one title.
  final String? edition;

  /// The sum of the media files [fileCount] counts. Null is unknown: a server
  /// that predates the field, or a sum of nothing.
  final int? sizeBytes;

  /// Bitrate of the container, in bits per second. Null is unknown.
  final int? bitrateBps;

  final List<PleyaVideoStream> videoStreams;
  final List<PleyaAudioStream> audioStreams;
  final List<PleyaSubtitleStream> subtitleStreams;

  factory PleyaVersion.fromJson(Map<String, dynamic> json) => PleyaVersion(
    id: str(json, 'id'),
    container: str(json, 'container'),
    durationMs: integer(json, 'duration_ms'),
    fileCount: integer(json, 'file_count'),
    edition: strOrNull(json, 'edition'),
    sizeBytes: _atLeast(integerOrNull(json, 'size_bytes'), 1),
    bitrateBps: _atLeast(integerOrNull(json, 'bitrate_bps'), 1),
    videoStreams: [for (final s in objectList(json['video_streams'], 'video_streams')) PleyaVideoStream.fromJson(s)],
    audioStreams: [for (final s in objectList(json['audio_streams'], 'audio_streams')) PleyaAudioStream.fromJson(s)],
    subtitleStreams: [
      for (final s in objectList(json['subtitle_streams'], 'subtitle_streams')) PleyaSubtitleStream.fromJson(s),
    ],
  );
}

/// `UserState`. Rides along in every item answer so a detail screen needs no
/// second request.
class PleyaUserState {
  const PleyaUserState({
    required this.positionMs,
    required this.watched,
    required this.playCount,
    required this.updatedAt,
    this.revision,
    this.ownedByThisSession,
  });

  final int positionMs;
  final bool watched;
  final int playCount;
  final DateTime updatedAt;

  /// Server-issued and monotonic. The client stores the last one it saw and
  /// sends it back as `base_revision`, which is how the server tells an event
  /// that acted on the current state apart from one that acted on a stale
  /// view. Null on a server without `watch_state_ownership`.
  final int? revision;

  /// Whether the session that sent the event may still write the canonical
  /// position. Only present in the answer to `POST /watch-state`: an item
  /// answer has no session to answer the question about.
  final bool? ownedByThisSession;

  factory PleyaUserState.fromJson(Map<String, dynamic> json) => PleyaUserState(
    positionMs: integer(json, 'position_ms'),
    watched: boolean(json, 'watched'),
    playCount: integer(json, 'play_count'),
    updatedAt: timestamp(json, 'updated_at'),
    revision: integerOrNull(json, 'revision'),
    ownedByThisSession: booleanOrNull(json, 'owned_by_this_session'),
  );
}

List<String>? _stringListOrNull(Object? raw) => raw is List
    ? [
        for (final v in raw)
          if (v is String && v.isNotEmpty) v,
      ]
    : null;

/// An optional text that is worth showing: an empty or blank one is null, so a
/// screen leaves the line out instead of drawing an empty one.
String? _textOrNull(Map<String, dynamic> json, String key) {
  final value = strOrNull(json, key)?.trim();
  return value == null || value.isEmpty ? null : value;
}

/// [_stringListOrNull] without blank entries, and null when nothing is left.
List<String>? _namesOrNull(Object? raw) {
  final names = [for (final v in _stringListOrNull(raw) ?? const <String>[]) v.trim()]..removeWhere((v) => v.isEmpty);
  return names.isEmpty ? null : names;
}

final _countryCode = RegExp(r'^[A-Z]{2}$');

List<String>? _countryCodesOrNull(Object? raw) {
  final codes = [...?_namesOrNull(raw)?.where(_countryCode.hasMatch)];
  return codes.isEmpty ? null : codes;
}

/// `AudienceRating`: what the audience of an outside catalogue gives a title.
/// Never a critics' score; the contract has no field for one.
class PleyaAudienceRating {
  const PleyaAudienceRating({required this.value, required this.votes, required this.source});

  /// Above 0, at most 10.
  final double value;
  final int votes;

  /// Null for a catalogue this build does not know.
  final PleyaAudienceRatingSource? source;

  /// Null for anything the contract does not allow. A broken score is unknown,
  /// and no reason to lose the title.
  static PleyaAudienceRating? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final value = doubleOrNull(raw, 'value');
    final votes = integerOrNull(raw, 'votes');
    final source = strOrNull(raw, 'source');
    if (value == null || !(value > 0 && value <= 10) || votes == null || votes < 1 || source == null) return null;
    return PleyaAudienceRating(value: value, votes: votes, source: PleyaAudienceRatingSource.tryParse(source));
  }
}

/// `PersonRole`, unknown-safe.
enum PleyaPersonRole {
  actor,
  director,
  writer;

  static PleyaPersonRole? tryParse(String? value) {
    for (final role in values) {
      if (role.name == value) return role;
    }
    return null;
  }
}

/// `Person`: a name with a role.
class PleyaPerson {
  const PleyaPerson({required this.name, required this.role, this.character, this.tmdb});

  final String name;
  final PleyaPersonRole role;

  /// The character, for an actor.
  final String? character;

  /// TMDB's number for this person, a different series from its numbers for
  /// titles. Null when the server has none it is sure of.
  final int? tmdb;
}

List<PleyaPerson>? _peopleOrNull(Object? raw) {
  if (raw is! List) return null;
  final out = <PleyaPerson>[];
  for (final entry in raw) {
    if (entry is! Map<String, dynamic>) continue;
    final name = strOrNull(entry, 'name');
    final role = PleyaPersonRole.tryParse(strOrNull(entry, 'role'));
    if (name == null || name.isEmpty || role == null) continue;
    final ids = entry['external_ids'];
    final tmdb = ids is Map<String, dynamic> ? PleyaExternalIds.fromJson(ids).tmdb : null;
    out.add(
      PleyaPerson(
        name: name,
        role: role,
        character: strOrNull(entry, 'character'),
        // Nine digits is what the route takes.
        tmdb: tmdb != null && tmdb <= 999999999 ? tmdb : null,
      ),
    );
  }
  return out;
}

/// `ExternalIds`: the provider numbers a server has proven for a title.
///
/// Every key is optional and a server that does not know the field sends none
/// of it, so an absent number means "no evidence" and never "no match". Only
/// movies and shows carry them; a season or episode takes its identity from
/// its show plus its numbers.
class PleyaExternalIds {
  const PleyaExternalIds({this.tmdb, this.imdb, this.tvdb});

  static const PleyaExternalIds none = PleyaExternalIds();

  final int? tmdb;

  /// The IMDb and TheTVDB numbers TMDB lists for this title. The server copied
  /// them and did not check them, so they are read here and stop here: see
  /// `PleyaServerMappers.mediaItem` for why they are no evidence of identity.
  /// Null without a [tmdb] number next to them.
  final String? imdb;
  final int? tvdb;

  bool get isEmpty => tmdb == null;

  /// Whether [value] is what the contract allows: null, or an object whose
  /// `tmdb` is absent, null or an integer of at least 1. A broken answer is not
  /// reported, so it reads as unknown instead of as a final "no numbers".
  /// `imdb` and `tvdb` have no say in this: they are no evidence.
  static bool isWellFormed(Object? value) {
    if (value == null) return true;
    if (value is! Map<String, dynamic>) return false;
    final tmdb = value['tmdb'];
    return tmdb == null || (tmdb is int && tmdb > 0);
  }

  factory PleyaExternalIds.fromJson(Map<String, dynamic> json) {
    // A number that is not a positive integer is not evidence. Dropping it is
    // safer than parsing it into a token that could collide with another one.
    final tmdb = _atLeast(integerOrNull(json, 'tmdb'), 1);
    if (tmdb == null) return none;
    final imdb = strOrNull(json, 'imdb');
    return PleyaExternalIds(
      tmdb: tmdb,
      imdb: imdb != null && _imdbNumber.hasMatch(imdb) ? imdb : null,
      tvdb: _atLeast(integerOrNull(json, 'tvdb'), 1),
    );
  }

  static final _imdbNumber = RegExp(r'^tt[0-9]{5,10}$');
}

/// `Item`.
class PleyaItem {
  const PleyaItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.addedAt,
    this.sortTitle,
    this.year,
    this.summary,
    this.genres,
    this.contentRating,
    this.people,
    this.durationMs,
    this.parentId,
    this.index,
    this.childCount,
    this.episodeCount,
    this.watchedEpisodeCount,
    this.externalIds = PleyaExternalIds.none,
    this.externalIdsReported = false,
    this.appliedExternalIds = PleyaExternalIds.none,
    this.appliedExternalIdsReported = false,
    this.episodeExternalIds = PleyaExternalIds.none,
    this.airDate,
    this.episodeFactsBasis,
    this.audienceRating,
    this.tagline,
    this.studios,
    this.countries,
    this.artwork = PleyaArtwork.none,
    this.versions = const [],
    this.userState,
    this.favorite = false,
    this.rating,
  });

  final String id;

  /// Null when the server named a kind this build does not know. Unknown-safe:
  /// [pageFromJson] drops those items instead of failing the whole page.
  final PleyaItemKind? kind;

  final String title;
  final DateTime addedAt;
  final String? sortTitle;
  final int? year;

  /// Null until a source supplied them. A screen leaves the block out rather
  /// than showing an empty one.
  final String? summary;
  final List<String>? genres;

  /// Free text as the source gave it (`12`, `PG-13`); shown unchanged.
  final String? contentRating;

  /// Cast and crew in the order of the source. A person with a role this build
  /// does not know is dropped.
  final List<PleyaPerson>? people;
  final int? durationMs;
  final String? parentId;

  /// Season or episode number.
  final int? index;

  final int? childCount;
  final int? episodeCount;
  final int? watchedEpisodeCount;

  /// Empty for a server that predates the field, for a title without a proven
  /// match, and for seasons and episodes.
  final PleyaExternalIds externalIds;

  /// Whether the answer carried the `external_ids` key at all, null or not. A
  /// server that knows the field always sends it, so its absence is how a
  /// client tells a server that predates it from a title that has no proven
  /// number. The two must not read the same: only the second is a "no".
  final bool externalIdsReported;

  /// Only a well formed non-null applied object is evidence, never intent.
  final PleyaExternalIds appliedExternalIds;
  final bool appliedExternalIdsReported;

  /// The provider number of the episode the provider has at this item's place.
  /// Only on an episode; empty everywhere else and on an older server. What it
  /// is worth is in [episodeFactsBasis].
  final PleyaExternalIds episodeExternalIds;

  /// First air date of that same episode as `YYYY-MM-DD`, null when unknown.
  final String? airDate;

  /// What [episodeExternalIds] and [airDate] rest on. Null weighs as
  /// [PleyaEpisodeFactsBasis.position].
  final PleyaEpisodeFactsBasis? episodeFactsBasis;

  /// The facts below come from the title's applied match. Only a movie or show
  /// has them; null everywhere else, when the server has none, and on a server
  /// that predates them. [rating] is something else: the viewer's own.
  final PleyaAudienceRating? audienceRating;
  final String? tagline;

  /// Production companies in the order of the source, never empty.
  final List<String>? studios;

  /// ISO 3166-1 alpha-2 codes (`US`), not names. Never empty.
  final List<String>? countries;
  final PleyaArtwork artwork;
  final List<PleyaVersion> versions;
  final PleyaUserState? userState;
  final bool favorite;
  final int? rating;

  factory PleyaItem.fromJson(Map<String, dynamic> json) {
    final artwork = json['artwork'];
    final userState = json['user_state'];
    final externalIds = json['external_ids'];
    final appliedIds = json['applied_external_ids'];
    final kind = PleyaItemKind.tryParse(strOrNull(json, 'kind'));
    final isTitle = kind == PleyaItemKind.movie || kind == PleyaItemKind.show;
    final episodeIds = kind == PleyaItemKind.episode ? json['episode_external_ids'] : null;
    return PleyaItem(
      id: str(json, 'id'),
      kind: kind,
      title: str(json, 'title'),
      addedAt: timestamp(json, 'added_at'),
      favorite: json['favorite'] == null ? false : boolean(json, 'favorite'),
      rating: integerOrNull(json, 'rating'),
      sortTitle: strOrNull(json, 'sort_title'),
      year: integerOrNull(json, 'year'),
      summary: strOrNull(json, 'summary'),
      genres: _stringListOrNull(json['genres']),
      contentRating: strOrNull(json, 'content_rating'),
      people: _peopleOrNull(json['people']),
      durationMs: integerOrNull(json, 'duration_ms'),
      parentId: strOrNull(json, 'parent_id'),
      index: integerOrNull(json, 'index'),
      childCount: integerOrNull(json, 'child_count'),
      episodeCount: integerOrNull(json, 'episode_count'),
      watchedEpisodeCount: integerOrNull(json, 'watched_episode_count'),
      externalIds: externalIds is Map<String, dynamic> ? PleyaExternalIds.fromJson(externalIds) : PleyaExternalIds.none,
      externalIdsReported: json.containsKey('external_ids') && PleyaExternalIds.isWellFormed(externalIds),
      appliedExternalIds: appliedIds is Map<String, dynamic> && PleyaExternalIds.isWellFormed(appliedIds)
          ? PleyaExternalIds.fromJson(appliedIds)
          : PleyaExternalIds.none,
      appliedExternalIdsReported: appliedIds is Map<String, dynamic> && PleyaExternalIds.isWellFormed(appliedIds),
      // A broken value is no evidence, and no reason to lose the episode.
      episodeExternalIds: episodeIds is Map<String, dynamic> && PleyaExternalIds.isWellFormed(episodeIds)
          ? PleyaExternalIds.fromJson(episodeIds)
          : PleyaExternalIds.none,
      airDate: kind == PleyaItemKind.episode ? _calendarDateOrNull(json['air_date']) : null,
      episodeFactsBasis: PleyaEpisodeFactsBasis.tryParse(strOrNull(json, 'episode_facts_basis')),
      audienceRating: isTitle ? PleyaAudienceRating.tryParse(json['audience_rating']) : null,
      tagline: isTitle ? _textOrNull(json, 'tagline') : null,
      studios: isTitle ? _namesOrNull(json['studios']) : null,
      countries: isTitle ? _countryCodesOrNull(json['countries']) : null,
      artwork: artwork is Map<String, dynamic> ? PleyaArtwork.fromJson(artwork) : PleyaArtwork.none,
      versions: [for (final v in objectList(json['versions'], 'versions')) PleyaVersion.fromJson(v)],
      userState: userState is Map<String, dynamic> ? PleyaUserState.fromJson(userState) : null,
    );
  }
}

/// [value] when it is at least [min]. An optional number below what the contract
/// allows is unknown, not a fact.
int? _atLeast(int? value, int min) => value != null && value >= min ? value : null;

final _calendarDate = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// A `date` of the contract: a calendar day that exists, without time or zone.
String? _calendarDateOrNull(Object? raw) {
  if (raw is! String || !_calendarDate.hasMatch(raw)) return null;
  final parsed = DateTime.tryParse('${raw}T00:00:00Z');
  // DateTime rolls 2006-02-30 over into March instead of refusing it.
  return parsed != null && parsed.toIso8601String().startsWith(raw) ? raw : null;
}

/// `ItemPage`: a page of items plus the cursor for the next one.
class PleyaItemPage {
  const PleyaItemPage({required this.items, this.nextCursor, this.totalEstimate});

  static const PleyaItemPage empty = PleyaItemPage(items: []);

  final List<PleyaItem> items;

  /// Null on the last page. Opaque, and tied to the sort it was issued for.
  final String? nextCursor;

  /// Explicitly an estimate, so a scrollbar can be drawn without the server
  /// counting per page. Never shown as an exact number.
  final int? totalEstimate;

  bool get hasMore => nextCursor != null;

  /// Items of a kind this build knows. The contract says a client that does
  /// not know a kind hides the item and does not fail, so the drop happens
  /// here rather than at every call site.
  List<PleyaItem> get knownItems => [
    for (final item in items)
      if (item.kind != null) item,
  ];

  factory PleyaItemPage.fromJson(Map<String, dynamic> json) => PleyaItemPage(
    items: [for (final item in objectList(json['items'], 'items')) PleyaItem.fromJson(item)],
    nextCursor: strOrNull(json, 'next_cursor'),
    totalEstimate: integerOrNull(json, 'total_estimate'),
  );
}

/// `WatchStateEvent`, the write side of watch state.
///
/// A typed body rather than a map at the call site, because the schema is
/// closed (`additionalProperties: false`): a stray key does not get ignored,
/// it gets the whole request refused. Building it in one place means the three
/// ownership fields from DEC-049 are decided once, and the contract test can
/// hold this type against the same fixtures the server validates against.
class PleyaWatchStateEvent {
  const PleyaWatchStateEvent({
    required this.itemId,
    required this.sessionId,
    required this.positionMs,
    required this.occurredAt,
    this.durationMs,
    this.completed = false,
    this.action = 'none',
    this.cause,
    this.baseRevision,
    this.backlog = false,
    this.copy = false,
  });

  final String itemId;
  final String sessionId;
  final int positionMs;
  final DateTime occurredAt;
  final int? durationMs;
  final bool completed;
  final String action;

  /// Only meaningful with `playback_started`, and only sendable when the server
  /// advertises `watch_state_ownership`.
  final String? cause;

  /// The revision this client based its view on. Null means no causal claim,
  /// which is not the same as zero: zero claims there is no state yet.
  final int? baseRevision;

  /// This event comes out of an offline queue. A backlog never acquires
  /// ownership and never moves a newer canonical state.
  final bool backlog;

  /// The state of another source of this title: nobody watched here. Only
  /// sendable when the server advertises `watch_state_copy`.
  final bool copy;

  /// The body as the contract wants it.
  ///
  /// [ownership] is the server's `watch_state_ownership` flag. When it is false
  /// the three newer fields are left out entirely and `playback_started` falls
  /// back to `none`: an older server does not know the enum value and refuses
  /// the request rather than ignoring it.
  Map<String, dynamic> toJson({required bool ownership}) => {
    'item_id': itemId,
    'session_id': sessionId,
    'position_ms': positionMs < 0 ? 0 : positionMs,
    if (durationMs != null) 'duration_ms': durationMs,
    'occurred_at': _rfc3339(occurredAt),
    'completed': completed,
    'explicit_action': ownership || action != 'playback_started' ? action : 'none',
    if (ownership && cause != null && action == 'playback_started') 'cause': cause,
    if (ownership && backlog) 'backlog': true,
    if (ownership && baseRevision != null) 'base_revision': baseRevision,
    if (copy) 'copy': true,
  };

  factory PleyaWatchStateEvent.fromJson(Map<String, dynamic> json) => PleyaWatchStateEvent(
    itemId: str(json, 'item_id'),
    sessionId: str(json, 'session_id'),
    positionMs: integer(json, 'position_ms'),
    occurredAt: timestamp(json, 'occurred_at'),
    durationMs: integerOrNull(json, 'duration_ms'),
    completed: booleanOr(json, 'completed', orElse: false),
    action: str(json, 'explicit_action'),
    cause: strOrNull(json, 'cause'),
    baseRevision: integerOrNull(json, 'base_revision'),
    backlog: booleanOr(json, 'backlog', orElse: false),
    copy: booleanOr(json, 'copy', orElse: false),
  );

  /// RFC 3339 in UTC with a `Z` suffix, per chapter 2 of the specification.
  static String _rfc3339(DateTime value) => '${value.toUtc().toIso8601String().split('.').first.replaceAll('Z', '')}Z';
}

/// `StreamSession`, the answer to `POST /auth/stream-session`.
///
/// Carries only the non-secret half; the secret rides in a cookie. The native
/// player opens one per version so mpv never holds the short-lived access token.
class PleyaStreamSession {
  const PleyaStreamSession({required this.streamSessionId, required this.expiresAt});

  final String streamSessionId;
  final DateTime expiresAt;

  factory PleyaStreamSession.fromJson(Map<String, dynamic> json) =>
      PleyaStreamSession(streamSessionId: str(json, 'stream_session_id'), expiresAt: timestamp(json, 'expires_at'));
}

/// `WatchStateEntry`, read side. PS-3 does not call the watch-state endpoints;
/// the type is here because the contract test walks every fixture in the
/// manifest, and a fixture without a type would silently go unchecked.
class PleyaWatchStateEntry {
  const PleyaWatchStateEntry({required this.itemId, required this.state});

  final String itemId;
  final PleyaUserState state;

  factory PleyaWatchStateEntry.fromJson(Map<String, dynamic> json) =>
      PleyaWatchStateEntry(itemId: str(json, 'item_id'), state: PleyaUserState.fromJson(obj(json['state'], 'state')));

  /// `WatchStatePage`.
  static List<PleyaWatchStateEntry> pageFromJson(Map<String, dynamic> json) => [
    for (final entry in objectList(json['items'], 'items')) PleyaWatchStateEntry.fromJson(entry),
  ];
}

/// `FacetValue`. The value is always text: a year arrives as `"2021"`.
class PleyaFacetValue {
  const PleyaFacetValue({required this.value, required this.count});

  final String value;
  final int count;

  factory PleyaFacetValue.fromJson(Map<String, dynamic> json) =>
      PleyaFacetValue(value: str(json, 'value'), count: integer(json, 'count'));
}

/// `Facets`: what a library can be filtered on, with counts. The lists cover the
/// whole library and ignore the active filters; `watch` is for this identity.
/// The genre list is empty while the library's coverage gate is closed.
class PleyaFacets {
  const PleyaFacets({
    required this.genres,
    required this.years,
    required this.contentRatings,
    required this.audioLanguages,
    required this.resolutions,
    required this.unwatched,
    required this.inProgress,
    required this.watched,
  });

  final List<PleyaFacetValue> genres;
  final List<PleyaFacetValue> years;
  final List<PleyaFacetValue> contentRatings;
  final List<PleyaFacetValue> audioLanguages;

  /// Resolution classes (`sd`, `hd`, `fhd`, `uhd`), highest first. The list can
  /// grow; an unknown class is kept as a raw string.
  final List<PleyaFacetValue> resolutions;

  final int unwatched;
  final int inProgress;
  final int watched;

  factory PleyaFacets.fromJson(Map<String, dynamic> json) {
    List<PleyaFacetValue> values(String key) => [
      for (final item in objectList(json[key], key)) PleyaFacetValue.fromJson(item),
    ];
    final watch = obj(json['watch'], 'watch');
    return PleyaFacets(
      genres: values('genres'),
      years: values('years'),
      contentRatings: values('content_ratings'),
      audioLanguages: values('audio_languages'),
      resolutions: values('resolutions'),
      unwatched: integer(watch, 'unwatched'),
      inProgress: integer(watch, 'in_progress'),
      watched: integer(watch, 'watched'),
    );
  }
}
