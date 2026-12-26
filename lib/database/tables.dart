import 'package:drift/drift.dart';

/// Key-value cache table for media-server API responses (Plex, Jellyfin).
/// Used for offline support - stores raw JSON responses.
class ApiCache extends Table {
  /// Composite key: serverId:endpoint (e.g., "abc123:/library/metadata/12345"
  /// for Plex, "abc123:/Users/.../Items/..." for Jellyfin)
  TextColumn get cacheKey => text()();

  TextColumn get data => text()();

  /// Whether this item is pinned for offline access
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();

  /// Timestamp for cache invalidation (optional future use)
  DateTimeColumn get cachedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {cacheKey};
}

@DataClassName('DownloadQueueItem')
class DownloadQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get mediaGlobalKey => text().unique()();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  IntColumn get addedAt => integer()();
  BoolColumn get downloadSubtitles => boolean().withDefault(const Constant(true))();
  BoolColumn get downloadArtwork => boolean().withDefault(const Constant(true))();
}

@DataClassName('DownloadedMediaItem')
@TableIndex(name: 'idx_downloaded_media_status', columns: {#status})
@TableIndex(name: 'idx_downloaded_media_server', columns: {#serverId})
@TableIndex(name: 'idx_downloaded_media_parent', columns: {#parentRatingKey})
@TableIndex(name: 'idx_downloaded_media_grandparent', columns: {#grandparentRatingKey})
class DownloadedMedia extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text()();
  // Downloads are intentionally app-wide/shared, keyed by the public
  // serverId:ratingKey globalKey below. For Jellyfin, clientScopeId records
  // which scoped client produced the cached metadata/download request; it is
  // not part of download ownership and must not be used to hide or duplicate
  // the physical downloaded item per user/profile.
  TextColumn get clientScopeId => text().nullable()();
  TextColumn get ratingKey => text()();
  TextColumn get globalKey => text().unique()();
  TextColumn get type => text()();
  TextColumn get parentRatingKey => text().nullable()();
  TextColumn get grandparentRatingKey => text().nullable()();
  IntColumn get status => integer()();
  IntColumn get progress => integer().withDefault(const Constant(0))();
  IntColumn get totalBytes => integer().nullable()();
  IntColumn get downloadedBytes => integer().withDefault(const Constant(0))();
  TextColumn get videoFilePath => text().nullable()();
  TextColumn get thumbPath => text().nullable()();
  IntColumn get downloadedAt => integer().nullable()();
  TextColumn get errorMessage => text().nullable()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get bgTaskId => text().nullable()();

  /// Paused by the system (connection lost / OS pause) rather than by the
  /// user — such rows resume automatically once connectivity returns.
  BoolColumn get autoPaused => boolean().withDefault(const Constant(false))();
  IntColumn get mediaIndex => integer().withDefault(const Constant(0))();
  TextColumn get mediaSourceId => text().nullable()();
}

/// Profile ownership for shared physical downloads.
///
/// [DownloadedMedia] stores one physical row per public serverId:ratingKey so
/// files are deduped across profiles. This table controls which active profile
/// can see/use that shared row.
@DataClassName('DownloadOwnerItem')
@TableIndex(name: 'idx_download_owners_profile', columns: {#profileId})
@TableIndex(name: 'idx_download_owners_global_key', columns: {#globalKey})
class DownloadOwners extends Table {
  TextColumn get profileId => text()();
  TextColumn get globalKey => text()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {profileId, globalKey};
}

/// Persistent sync rules for auto-downloading unwatched episodes.
///
/// Each rule keeps a rolling window of N unwatched episodes for a show/season,
/// or mirrors the current contents of a collection/playlist.
/// Rules are owned by the active top-level profile. Downloads remain app-wide
/// and shared by public serverId:ratingKey identity, but rule ownership must not
/// cross users because Jellyfin permissions and watch state are user-scoped.
@DataClassName('SyncRuleItem')
@TableIndex(name: 'idx_sync_rules_profile', columns: {#profileId})
class SyncRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get profileId => text().withDefault(const Constant(''))();
  TextColumn get serverId => text()();
  TextColumn get ratingKey => text()();
  TextColumn get globalKey => text().unique()();
  TextColumn get targetType => text()(); // 'show', 'season', 'collection', 'playlist'
  IntColumn get episodeCount => integer()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get createdAt => integer()();
  IntColumn get lastExecutedAt => integer().nullable()();
  IntColumn get mediaIndex => integer().withDefault(const Constant(0))();
  TextColumn get downloadFilter => text().withDefault(const Constant('unwatched'))();
  BoolColumn get includeSpecials => boolean().withDefault(const Constant(true))();
}

/// Persisted media-server connections.
///
/// One row per "connection" the user has added — a Plex account (with its
/// discovered servers and active Home profile) or a single Jellyfin server.
/// The [configJson] payload is backend-specific and parsed by the
/// [Connection] sealed class.
@DataClassName('ConnectionRow')
@TableIndex(name: 'idx_connections_kind', columns: {#kind})
class Connections extends Table {
  /// Stable identifier for the connection. For Plex it's a generated UUID
  /// (one per account); for Jellyfin it's the server's machineId.
  TextColumn get id => text()();

  /// Backend kind: `'plex'` or `'jellyfin'`.
  TextColumn get kind => text()();

  /// User-visible label (account email, server name).
  TextColumn get displayName => text()();

  /// Backend-specific config payload (token, baseUrl, profile id, …).
  TextColumn get configJson => text()();

  /// Whether this is the default connection used at app launch when only
  /// one connection is present.
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();

  /// Timestamp this connection was added (milliseconds since epoch).
  IntColumn get createdAt => integer()();

  /// Timestamp of the most-recent successful auth refresh (milliseconds
  /// since epoch). Null until the first successful auth.
  IntColumn get lastAuthenticatedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Top-level profiles — see [Profile].
///
/// A profile is the user-facing identity. Plex Home users auto-surface as
/// `kind='plex_home'` rows when their parent Plex account is added; users
/// can also create `kind='local'` rows manually. Each profile owns one or
/// more connections via [ProfileConnections].
@DataClassName('ProfileRow')
@TableIndex(name: 'idx_profiles_kind', columns: {#kind})
class Profiles extends Table {
  /// Stable identifier. For Plex Home profiles: `plex-home-{accountId}-{homeUserUuid}`
  /// (deterministic so re-discovery is idempotent). For locals: `local-{uuid}`.
  TextColumn get id => text()();

  /// `'local'` | `'plex_home'`.
  TextColumn get kind => text()();

  TextColumn get displayName => text()();

  /// Plex Home users have a thumb URL; locals fall back to initials/colour.
  TextColumn get avatarThumbUrl => text().nullable()();

  /// Per-kind config:
  /// - `local`: `{ "pinHash": "..." }`
  /// - `plex_home`: `{ "restricted": bool, "admin": bool, "hasPassword": bool, "parentConnectionId": "..." }`
  TextColumn get configJson => text()();

  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  IntColumn get lastUsedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Many-to-many join between [Profiles] and [Connections], carrying the
/// per-profile user-level token used when the profile is active.
///
/// For Plex: `userToken` is a Home-user token from `/home/users/{uuid}/switch`,
/// `userIdentifier` is the Plex Home user UUID. An empty `userToken` is a
/// lazy-fetch sentinel — the binder calls `/switch` on first activation.
/// The Dart-side [ProfileConnection] model surfaces empty as `null`; the
/// column stays non-nullable here to avoid a schema migration.
///
/// For Jellyfin: `userToken` mirrors the Connection's accessToken (one user
/// per Jellyfin connection) and `userIdentifier` is the Jellyfin user id.
@DataClassName('ProfileConnectionRow')
@TableIndex(name: 'idx_profile_connections_connection_id', columns: {#connectionId})
@TableIndex(name: 'idx_profile_connections_profile_id', columns: {#profileId})
class ProfileConnections extends Table {
  // No FK on profile_id: Plex Home profiles are virtual (built by
  // Profile.virtualPlexHome from PlexHomeService's live cache, never
  // persisted in `profiles`), so an FK here would reject every join row
  // they need. The two profile-delete sites clean up join rows manually
  // via ProfileConnectionRegistry.removeAllForProfile before calling
  // ProfileRegistry.remove.
  TextColumn get profileId => text()();
  TextColumn get connectionId => text().references(Connections, #id, onDelete: KeyAction.cascade)();
  TextColumn get userToken => text().withDefault(const Constant(''))();
  TextColumn get userIdentifier => text()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();

  /// Attached through the borrow flow rather than signed in on this profile.
  /// A borrowed connection never carries owner rights on the server, even
  /// when the lender is its owner or admin (see
  /// `MultiServerManager.canManageServerMetadata`).
  BoolColumn get borrowed => boolean().withDefault(const Constant(false))();
  IntColumn get tokenAcquiredAt => integer().nullable()();
  IntColumn get lastUsedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {profileId, connectionId};
}

/// One row per Plex Home user whose PIN plex.tv accepted on this device, so
/// that PIN can also be checked without plex.tv (see `PlexPinProofStore`).
///
/// Keyed by the user and not by a profile: Plex Home profiles are virtual.
/// The row goes with its Plex account.
@DataClassName('PlexPinProofRow')
class PlexPinProofs extends Table {
  TextColumn get connectionId => text().references(Connections, #id, onDelete: KeyAction.cascade)();
  TextColumn get homeUserUuid => text()();

  /// The salted derivation, encrypted by [CredentialVault]. Empty once Plex
  /// refused the PIN it belongs to: the user is known to have a PIN, and which
  /// one it is now has to be entered online first.
  TextColumn get proof => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {connectionId, homeUserUuid};
}

/// Queue for offline watch progress and manual watch actions.
///
/// Stores watch progress updates and manual watch/unwatch actions
/// that need to be synced to the originating media server when back online.
@DataClassName('OfflineWatchProgressItem')
@TableIndex(name: 'idx_offline_watch_progress_server', columns: {#serverId})
@TableIndex(name: 'idx_offline_watch_progress_profile', columns: {#profileId})
class OfflineWatchProgress extends Table {
  /// Auto-incrementing primary key
  IntColumn get id => integer().autoIncrement()();

  /// Active Plezy profile that owns this queued action.
  TextColumn get profileId => text().nullable()();

  /// Server ID this media belongs to
  TextColumn get serverId => text()();

  /// Optional user-scoped client/cache id for backends where [serverId] is
  /// shared by multiple users on the same server.
  TextColumn get clientScopeId => text().nullable()();

  /// Rating key of the media item
  TextColumn get ratingKey => text()();

  /// Global key (serverId:ratingKey) for easy lookup
  TextColumn get globalKey => text()();

  /// Type of action: see [OfflineActionType.id] for the stable value set
  TextColumn get actionType => text()();

  /// Current playback position in milliseconds (for 'progress' actions)
  IntColumn get viewOffset => integer().nullable()();

  /// Duration of the media in milliseconds (for calculating percentage)
  IntColumn get duration => integer().nullable()();

  /// Whether this item should be marked as watched (for progress sync)
  /// Auto-set to true when viewOffset >= 90% of duration
  BoolColumn get shouldMarkWatched => boolean().withDefault(const Constant(false))();

  /// Timestamp when this action was recorded (milliseconds since epoch)
  IntColumn get createdAt => integer()();

  /// Timestamp when this action was last updated (for merging progress updates)
  IntColumn get updatedAt => integer()();

  /// Number of sync attempts (for retry logic)
  IntColumn get syncAttempts => integer().withDefault(const Constant(0))();

  /// Last sync error message
  TextColumn get lastError => text().nullable()();
}

/// Append-only local log of watch interactions used by the on-device
/// recommendation engine. Taste features are denormalized at write time so
/// scoring never re-fetches metadata. All data stays on-device, per profile.
@DataClassName('MediaInteractionRow')
@TableIndex(name: 'idx_interactions_profile_time', columns: {#profileId, #occurredAt})
@TableIndex(name: 'idx_interactions_profile_item', columns: {#profileId, #globalKey})
class MediaInteractions extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Profile this interaction belongs to
  TextColumn get profileId => text()();

  /// Global key (serverId:ratingKey) of the interacted item
  TextColumn get globalKey => text()();

  /// Media kind id: 'movie', 'episode', 'show'
  TextColumn get mediaKind => text()();

  /// Event type: 'completed', 'partial', 'abandoned', 'skipped'
  TextColumn get eventType => text()();

  /// Signed taste weight resolved at write time (e.g. completed 1.0,
  /// abandoned -0.4, removed-from-continue-watching -0.3)
  RealColumn get eventWeight => real()();

  /// Timestamp of the interaction (milliseconds since epoch)
  IntColumn get occurredAt => integer()();

  /// Denormalized taste features captured at event time (JSON arrays)
  TextColumn get genresJson => text().withDefault(const Constant('[]'))();
  TextColumn get actorsJson => text().withDefault(const Constant('[]'))();
  TextColumn get directorsJson => text().withDefault(const Constant('[]'))();
  TextColumn get moodsJson => text().withDefault(const Constant('[]'))();
  TextColumn get studio => text().nullable()();
  IntColumn get year => integer().nullable()();
  RealColumn get communityRating => real().nullable()();

  /// Grandparent (series) global key for episode events
  TextColumn get seriesKey => text().nullable()();

  /// Where the row came from: `'local'` for something played in Pleya,
  /// `'tautulli'` for an imported history record.
  TextColumn get source => text().withDefault(const Constant('local'))();

  /// Stable external event id (`tautulli:{machineIdentifier}:{rowId}`), so a
  /// re-import is a no-op. Null for local rows; a partial unique index on
  /// (profile_id, source_event_id) enforces it only where it is set.
  TextColumn get sourceEventId => text().nullable()();

  /// The server the import was bound to. Needed to drop a whole server's
  /// imported history from scoring without deleting it.
  TextColumn get sourceServerId => text().nullable()();

  /// Tautulli `percent_complete` (0-100), for diagnostics and future tuning.
  IntColumn get completionPercent => integer().nullable()();

  /// Seconds actually played, from Tautulli `play_duration`. Not the media
  /// duration: `get_activity` uses the same key for something else entirely.
  IntColumn get playSeconds => integer().nullable()();

  /// The title this row is about, at title level: the movie, or the series
  /// for an episode. Null until it is known (rows from before v21 are filled
  /// in bit by bit), so a title of a server that is gone is still recognised.
  TextColumn get title => text().nullable()();

  /// Strong identity tokens of that title, a JSON array of
  /// `scope:namespace:value` (`movie:tmdb:603`, `show:guid:plex://show/...`).
  /// Title level only: an episode row never holds an episode id here. Null
  /// means unknown, not "has none".
  TextColumn get identityJson => text().nullable()();

  /// When a lookup for [title] / [identityJson] last found nothing, so a
  /// server that cannot answer is not asked again on every pass.
  IntColumn get identityTriedAt => integer().nullable()();
}

/// Where an external history import got to, per profile, server and source.
///
/// Two watermarks, because the two directions are not symmetric. Forward always
/// advances into new records; backfill walks down a window whose upper bound is
/// frozen once, with [backfillOffset] as the only cursor, so a calendar day
/// bigger than one pass can never re-anchor and stall.
@DataClassName('HistorySyncCursorRow')
class HistorySyncCursors extends Table {
  TextColumn get profileId => text()();
  TextColumn get serverId => text()();

  /// `'tautulli'` today; the shape is deliberately source-agnostic.
  TextColumn get source => text()();

  /// Epoch millis of the newest fully processed record.
  IntColumn get forwardCursorAt => integer().withDefault(const Constant(0))();

  /// Tie-breaker for records sharing [forwardCursorAt].
  IntColumn get forwardLastRowId => integer().nullable()();

  /// Frozen upper bound of the backfill window, `YYYY-MM-DD`.
  TextColumn get backfillBeforeDay => text().nullable()();

  /// Pagination offset inside that frozen window.
  IntColumn get backfillOffset => integer().withDefault(const Constant(0))();

  /// Epoch millis of the oldest processed record, for logging and the
  /// 365-day floor check.
  IntColumn get backfillCursorAt => integer().nullable()();

  /// `pending`, `exhausted` (window really is empty) or `retentionCap`
  /// (stopped because there is no storage left). Only `exhausted` is final.
  TextColumn get backfillState => text().withDefault(const Constant('pending'))();

  /// Consecutive truncated forward passes, for the escalation ladder.
  IntColumn get forwardTruncationCount => integer().withDefault(const Constant(0))();

  IntColumn get lastSyncAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {profileId, serverId, source};
}

/// One cached taste/affinity vector per profile — a recomputed derivative of
/// [MediaInteractions], never a source of truth.
@DataClassName('AffinitySnapshotRow')
class AffinitySnapshots extends Table {
  TextColumn get profileId => text()();

  /// JSON map of dimension -> {feature: weight}, per-dimension normalized
  TextColumn get vectorJson => text()();

  /// Number of interaction rows the vector was computed from
  IntColumn get eventCount => integer()();

  /// Timestamp of computation (milliseconds since epoch)
  IntColumn get computedAt => integer()();

  /// Sorted, joined set of import server ids that were counted in. Freshness
  /// compares it, so flipping the admin policy or disconnecting invalidates the
  /// snapshot immediately. The row count alone would not change at all.
  TextColumn get enabledKey => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {profileId};
}

/// Facts a profile asked the assistant to remember. Plain text on this device,
/// per profile, never synced and never exported. [id] is a UUID that does not
/// derive from the text, so a later sync can refer to a row.
@DataClassName('AssistantMemoryRow')
@TableIndex(name: 'idx_assistant_memories_profile_value_key', columns: {#profileId, #valueKey}, unique: true)
class AssistantMemories extends Table {
  TextColumn get id => text()();

  /// Full profile id, as in [MediaInteractions]. No foreign key: Plex Home
  /// profiles are virtual.
  TextColumn get profileId => text()();

  /// `preference`, `dislike`, `household`, `habit` or `other`.
  TextColumn get category => text()();

  /// The sentence as shown: one line, no control characters, at most 200.
  TextColumn get value => text()();

  /// [value] lowercased, without punctuation and with single spaces. Unique
  /// per profile, so the same sentence is one row whatever its category.
  TextColumn get valueKey => text()();

  /// `user_explicit`, `assistant_confirmed` or `settings_manual`.
  TextColumn get source => text()();

  /// Epoch milliseconds (UTC).
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {profileId, id};
}

/// The written overview of a profile's [AssistantMemories]: derived, one row
/// per profile, never edited and never a source for an answer.
@DataClassName('AssistantMemoryOverviewRow')
class AssistantMemoryOverviews extends Table {
  TextColumn get profileId => text()();

  /// Hash of the facts, the locale and the format version it was written for.
  TextColumn get factsHash => text()();
  TextColumn get locale => text()();

  /// `ok` or `failed`.
  TextColumn get status => text()();

  /// JSON with the sections and follow-up questions; empty for `failed`.
  TextColumn get body => text()();

  /// Epoch milliseconds (UTC).
  IntColumn get generatedAt => integer()();

  @override
  Set<Column> get primaryKey => {profileId};
}

/// Durable account binding and pending generations, committed with memory edits.
@DataClassName('AssistantMemorySyncRow')
class AssistantMemorySyncStates extends Table {
  TextColumn get profileId => text()();
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {profileId};
}
