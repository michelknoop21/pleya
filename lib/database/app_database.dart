import 'dart:convert';
import 'dart:io';
import '../media/ids.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'tables.dart';
import '../models/download_models.dart';
import '../utils/app_logger.dart';
import '../utils/global_key_utils.dart';

export 'assistant_memory_wipe.dart';

part 'app_database.g.dart';

/// Action queued in the offline watch-progress sync table. The serialized
/// form ([id]) is what gets persisted in [OfflineWatchProgress.actionType];
/// keep these strings stable across renames so existing rows resolve.
enum OfflineActionType {
  progress,
  watched,
  unwatched,

  /// Hoofdstuk 13.4 point 3/4: a Continue Watching removal that could not
  /// reach one of the title's memberships, held until that server is back.
  ///
  /// No migration: `OfflineWatchProgressQueue.actionType` is a plain text
  /// column with no constraint, check or index tied to its values, so a new
  /// value is new *data*, not a new schema. What it does need is a replay
  /// branch in `replayOfflineWatchAction` — a queued row whose
  /// type nothing handles would sit there being retried and deleted without
  /// ever performing the write.
  removedFromContinueWatching,

  /// A progress or watched state that happened on another source of the same
  /// title (besluit 3 of DEC-205 "Eén titel over servers heen"). Replays through
  /// `CopyStateClient`, not like [progress]: nobody watched on this copy, and
  /// the source that played already reported the viewing.
  mirroredProgress,

  /// A watched or unwatched mark on another copy of the same title. Replays
  /// like [watched] and [unwatched], without the trackers: one mark is one
  /// viewing, however many servers hold the title.
  mirroredWatched,
  mirroredUnwatched;

  /// Stable string id used for persistence. Survives an enum-name rename
  /// (e.g. `progress` → `inProgress`) — `.name` would corrupt every row.
  String get id => switch (this) {
    OfflineActionType.progress => 'progress',
    OfflineActionType.watched => 'watched',
    OfflineActionType.unwatched => 'unwatched',
    OfflineActionType.removedFromContinueWatching => 'removeFromContinueWatching',
    OfflineActionType.mirroredProgress => 'mirroredProgress',
    OfflineActionType.mirroredWatched => 'mirroredWatched',
    OfflineActionType.mirroredUnwatched => 'mirroredUnwatched',
  };

  /// Inverse of [id]. Throws on unknown so a typo in production doesn't
  /// silently fall back to the wrong action.
  static OfflineActionType fromId(String id) => switch (id) {
    'progress' => OfflineActionType.progress,
    'watched' => OfflineActionType.watched,
    'unwatched' => OfflineActionType.unwatched,
    'removeFromContinueWatching' => OfflineActionType.removedFromContinueWatching,
    'mirroredProgress' => OfflineActionType.mirroredProgress,
    'mirroredWatched' => OfflineActionType.mirroredWatched,
    'mirroredUnwatched' => OfflineActionType.mirroredUnwatched,
    _ => throw ArgumentError('Unknown OfflineActionType id: $id'),
  };
}

/// Retention for the on-device taste log: the newest [kProfileInteractionCap]
/// rows per profile, none older than [kInteractionRetentionDays]. The day count
/// is a ceiling on age, not a promise that a busy year fits.
const int kProfileInteractionCap = 5000;
const int kInteractionRetentionDays = 365;

/// Most rows [AppDatabase.recentPositiveInteractions] reads before it dedupes
/// to one per title.
const int kRecentPositiveRowCap = 500;

/// A title whose identity is still to be looked up ([AppDatabase.identityGaps]).
typedef IdentityGap = ({String key, int? year, bool hasTitle});

/// A watched title as [AppDatabase.everWatchedIdentities] returns it.
typedef WatchedIdentity = ({String key, String? title, int? year, bool show, Set<String> tokens});

/// Most rows [AppDatabase.everWatchedKeys] reads. A profile with more positive
/// rows than this loses its oldest titles from "seen before".
const int kEverSeenRowCap = 20000;

/// [MediaInteractions.source] values.
const String kInteractionSourceLocal = 'local';
const String kInteractionSourceTautulli = 'tautulli';
const String kInteractionSourceJellyfin = 'jellyfin';

/// Partial unique index; drift's `createAll()` has no way to express one.
const String _sqlImportedInteractionUniqueIndex =
    'CREATE UNIQUE INDEX IF NOT EXISTS idx_interactions_source_event '
    'ON media_interactions (profile_id, source_event_id) '
    'WHERE source_event_id IS NOT NULL';

@DriftDatabase(
  tables: [
    DownloadedMedia,
    DownloadOwners,
    DownloadQueue,
    ApiCache,
    OfflineWatchProgress,
    SyncRules,
    Connections,
    Profiles,
    ProfileConnections,
    MediaInteractions,
    AffinitySnapshots,
    HistorySyncCursors,
    AssistantMemories,
    AssistantMemoryOverviews,
    AssistantMemorySyncStates,
    PlexPinProofs,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// [interceptor] wraps every statement (tvOS: the sign-in copy's write
  /// gate); [onCreated] runs only when this open created the database file,
  /// before any other query sees it (tvOS: restoring that copy).
  AppDatabase({QueryInterceptor? interceptor, Future<void> Function()? onCreated})
    : _onCreated = onCreated,
      super(interceptor == null ? _openConnection() : _openConnection().interceptWith(interceptor));

  /// Test-only constructor — inject an in-memory [QueryExecutor]
  /// (e.g. `NativeDatabase.memory()`) so tests don't touch real disk.
  @visibleForTesting
  AppDatabase.forTesting(super.e, {Future<void> Function()? onCreated}) : _onCreated = onCreated;

  final Future<void> Function()? _onCreated;

  @override
  int get schemaVersion => 24;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      // Enforce ProfileConnections → Profiles/Connections cascades.
      // Drift turns FKs *off* during migrations, so the per-connection
      // pragma we set in `_openConnection` is wiped on first open. This
      // hook runs after migrations and re-enables it for subsequent
      // queries — also applies to in-memory test databases that don't go
      // through `_openConnection`.
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
        final onCreated = _onCreated;
        if (details.wasCreated && onCreated != null) {
          // Drift sets user_version only after beforeOpen, to this same value.
          // The hook can wait seconds on the keychain; a kill then must not
          // leave created tables at version 0, which no later open survives.
          await customStatement('PRAGMA user_version = $schemaVersion');
          await onCreated();
        }
      },
      onCreate: (Migrator m) async {
        await m.createAll();
        // createAll() cannot express a partial index, so it is issued by hand
        // here and in the v19 upgrade block.
        await customStatement(_sqlImportedInteractionUniqueIndex);
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 7) {
          appLogger.i('Adding OfflineWatchProgress table (v7 migration)');
          await m.createTable(offlineWatchProgress);
        }
        if (from < 8) {
          appLogger.i('Adding bgTaskId column to DownloadedMedia (v8 migration)');
          await _ignoreAlreadyExists(
            'DownloadedMedia.bgTaskId column',
            () => m.addColumn(downloadedMedia, downloadedMedia.bgTaskId),
          );
        }
        if (from < 9) {
          appLogger.i('Adding mediaIndex column to DownloadedMedia (v9 migration)');
          await _ignoreAlreadyExists(
            'DownloadedMedia.mediaIndex column',
            () => m.addColumn(downloadedMedia, downloadedMedia.mediaIndex),
          );
        }
        if (from < 10) {
          appLogger.i('Adding SyncRules table (v10 migration)');
          await m.createTable(syncRules);
        }
        if (from < 11) {
          appLogger.i('Adding enabled column to SyncRules (v11 migration)');
          await _ignoreAlreadyExists('SyncRules.enabled column', () => m.addColumn(syncRules, syncRules.enabled));
        }
        if (from < 12) {
          appLogger.i('Adding downloadFilter column to SyncRules (v12 migration)');
          await _ignoreAlreadyExists(
            'SyncRules.downloadFilter column',
            () => m.addColumn(syncRules, syncRules.downloadFilter),
          );
        }
        if (from < 13) {
          appLogger.i('Adding indexes on DownloadedMedia hot-queried columns (v13 migration)');
          final indexes = {
            'idx_downloaded_media_status': idxDownloadedMediaStatus,
            'idx_downloaded_media_server': idxDownloadedMediaServer,
            'idx_downloaded_media_parent': idxDownloadedMediaParent,
            'idx_downloaded_media_grandparent': idxDownloadedMediaGrandparent,
          };
          for (final entry in indexes.entries) {
            await _ignoreAlreadyExists('Index ${entry.key}', () => m.create(entry.value));
          }
        }
        if (from < 14) {
          appLogger.i(
            'Adding Connections, Profiles, ProfileConnections, DownloadOwners + scope/profile columns (v14 migration)',
          );

          await m.createTable(connections);
          await _ignoreAlreadyExists('Index idx_connections_kind', () => m.create(idxConnectionsKind));

          await m.createTable(profiles);
          await _ignoreAlreadyExists('Index idx_profiles_kind', () => m.create(idxProfilesKind));

          await m.createTable(profileConnections);
          await _ignoreAlreadyExists(
            'Index idx_profile_connections_connection_id',
            () => m.create(idxProfileConnectionsConnectionId),
          );
          await _ignoreAlreadyExists(
            'Index idx_profile_connections_profile_id',
            () => m.create(idxProfileConnectionsProfileId),
          );

          await _ignoreAlreadyExists('DownloadOwners table', () => m.createTable(downloadOwners));
          await _ignoreAlreadyExists('Index idx_download_owners_profile', () => m.create(idxDownloadOwnersProfile));
          await _ignoreAlreadyExists(
            'Index idx_download_owners_global_key',
            () => m.create(idxDownloadOwnersGlobalKey),
          );

          await _ignoreAlreadyExists(
            'DownloadedMedia.clientScopeId column',
            () => m.addColumn(downloadedMedia, downloadedMedia.clientScopeId),
          );
          await _ignoreAlreadyExists(
            'OfflineWatchProgress.clientScopeId column',
            () => m.addColumn(offlineWatchProgress, offlineWatchProgress.clientScopeId),
          );
          await _ignoreAlreadyExists('SyncRules.profileId column', () => m.addColumn(syncRules, syncRules.profileId));
          await _ignoreAlreadyExists(
            'OfflineWatchProgress.profileId column',
            () => m.addColumn(offlineWatchProgress, offlineWatchProgress.profileId),
          );

          await customStatement('''
            UPDATE downloaded_media
            SET client_scope_id = (
              SELECT id FROM connections
              WHERE kind = 'jellyfin'
                AND substr(id, 1, length(downloaded_media.server_id) + 1) = downloaded_media.server_id || '/'
              LIMIT 1
            )
            WHERE client_scope_id IS NULL
              AND EXISTS (
                SELECT 1 FROM connections
                WHERE kind = 'jellyfin'
                  AND substr(id, 1, length(downloaded_media.server_id) + 1) = downloaded_media.server_id || '/'
              )
          ''');
          await customStatement('''
            UPDATE offline_watch_progress
            SET client_scope_id = (
              SELECT id FROM connections
              WHERE kind = 'jellyfin'
                AND substr(id, 1, length(offline_watch_progress.server_id) + 1) = offline_watch_progress.server_id || '/'
              LIMIT 1
            )
            WHERE client_scope_id IS NULL
              AND EXISTS (
                SELECT 1 FROM connections
                WHERE kind = 'jellyfin'
                  AND substr(id, 1, length(offline_watch_progress.server_id) + 1) = offline_watch_progress.server_id || '/'
              )
          ''');

          await _ignoreAlreadyExists(
            'Index idx_offline_watch_progress_server',
            () => m.create(idxOfflineWatchProgressServer),
          );
          await _ignoreAlreadyExists('Index idx_sync_rules_profile', () => m.create(idxSyncRulesProfile));
          await _ignoreAlreadyExists(
            'Index idx_offline_watch_progress_profile',
            () => m.create(idxOfflineWatchProgressProfile),
          );
        }
        if (from < 15) {
          appLogger.i('Adding mediaSourceId column to DownloadedMedia (v15 migration)');
          await _ignoreAlreadyExists(
            'DownloadedMedia.mediaSourceId column',
            () => m.addColumn(downloadedMedia, downloadedMedia.mediaSourceId),
          );
        }
        if (from < 16) {
          appLogger.i('Adding includeSpecials column to SyncRules (v16 migration)');
          await _ignoreAlreadyExists(
            'SyncRules.includeSpecials column',
            () => m.addColumn(syncRules, syncRules.includeSpecials),
          );
        }
        if (from < 17) {
          appLogger.i('Creating recommendation tables (v17 migration)');
          await _ignoreAlreadyExists('MediaInteractions table', () => m.createTable(mediaInteractions));
          await _ignoreAlreadyExists('AffinitySnapshots table', () => m.createTable(affinitySnapshots));
          await _ignoreAlreadyExists('MediaInteractions index', () => m.createIndex(idxInteractionsProfileTime));
        }
        if (from < 18) {
          appLogger.i('Adding autoPaused column to DownloadedMedia (v18 migration)');
          await _ignoreAlreadyExists(
            'DownloadedMedia.autoPaused column',
            () => m.addColumn(downloadedMedia, downloadedMedia.autoPaused),
          );
        }
        if (from < 19) {
          appLogger.i('Adding imported-history columns and cursors (v19 migration)');
          for (final column in [
            mediaInteractions.source,
            mediaInteractions.sourceEventId,
            mediaInteractions.sourceServerId,
            mediaInteractions.completionPercent,
            mediaInteractions.playSeconds,
          ]) {
            await _ignoreAlreadyExists(
              'MediaInteractions.${column.$name} column',
              () => m.addColumn(mediaInteractions, column),
            );
          }
          await _ignoreAlreadyExists(
            'AffinitySnapshots.enabledKey column',
            () => m.addColumn(affinitySnapshots, affinitySnapshots.enabledKey),
          );
          await _ignoreAlreadyExists('HistorySyncCursors table', () => m.createTable(historySyncCursors));
          await _ignoreAlreadyExists('MediaInteractions item index', () => m.createIndex(idxInteractionsProfileItem));
          await _ignoreAlreadyExists(
            'MediaInteractions imported-event unique index',
            () => customStatement(_sqlImportedInteractionUniqueIndex),
          );
        }
        if (from < 20) {
          appLogger.i('Adding borrowed column to ProfileConnections (v20 migration)');
          await _ignoreAlreadyExists(
            'ProfileConnections.borrowed column',
            () => m.addColumn(profileConnections, profileConnections.borrowed),
          );
        }
        if (from < 21) {
          appLogger.i('Adding title identity columns to MediaInteractions (v21 migration)');
          for (final column in [
            mediaInteractions.title,
            mediaInteractions.identityJson,
            mediaInteractions.identityTriedAt,
          ]) {
            await _ignoreAlreadyExists(
              'MediaInteractions.${column.$name} column',
              () => m.addColumn(mediaInteractions, column),
            );
          }
        }
        if (from < 22) {
          appLogger.i('Creating assistant memory tables (v22 migration)');
          await _ignoreAlreadyExists('AssistantMemories table', () => m.createTable(assistantMemories));
          await _ignoreAlreadyExists(
            'AssistantMemories unique index',
            () => m.createIndex(idxAssistantMemoriesProfileValueKey),
          );
          await _ignoreAlreadyExists('AssistantMemoryOverviews table', () => m.createTable(assistantMemoryOverviews));
        }
        if (from < 23) {
          // One server fact can belong to two explicitly linked local profiles.
          await customStatement('ALTER TABLE assistant_memories RENAME TO assistant_memories_v22');
          await m.createTable(assistantMemories);
          await customStatement('INSERT INTO assistant_memories SELECT * FROM assistant_memories_v22');
          await customStatement('DROP TABLE assistant_memories_v22');
          await m.createIndex(idxAssistantMemoriesProfileValueKey);
          await _ignoreAlreadyExists('AssistantMemorySyncStates table', () => m.createTable(assistantMemorySyncStates));
        }
        if (from < 24) {
          appLogger.i('Creating PlexPinProofs table (v24 migration)');
          await _ignoreAlreadyExists('PlexPinProofs table', () => m.createTable(plexPinProofs));
        }
      },
    );
  }

  // --- Recommendation engine (MediaInteractions / AffinitySnapshots) --------

  /// Bumped on every [deleteRecommendationDataForProfile]. A long-running
  /// import captures the value at the start and re-reads it right before each
  /// write, so a profile deletion that lands mid-import cannot be followed by
  /// rows reappearing under the deleted profile. Static because the database
  /// object itself can be rebuilt with the provider tree.
  static final Map<String, int> _recommendationEpochs = {};

  static int recommendationEpoch(String profileId) => _recommendationEpochs[profileId] ?? 0;

  /// Records one interaction row and prunes history beyond the retention
  /// window in the same call.
  Future<void> insertMediaInteraction(MediaInteractionsCompanion entry, {required String profileId}) async {
    await into(mediaInteractions).insert(entry);
    await _pruneInteractions(profileId);
  }

  /// Inserts imported rows in one batch and prunes once at the end.
  ///
  /// [InsertMode.insertOrIgnore] plus the partial unique index on
  /// (profile_id, source_event_id) makes a re-import a no-op, so an overlapping
  /// window costs nothing. Pruning per row the way [insertMediaInteraction]
  /// does would add two queries per imported record.
  Future<void> insertImportedInteractions(List<MediaInteractionsCompanion> entries, {required String profileId}) async {
    if (entries.isEmpty) return;
    await batch((b) => b.insertAll(mediaInteractions, entries, mode: InsertMode.insertOrIgnore));
    await _pruneInteractions(profileId);
  }

  /// Retention: at most [kProfileInteractionCap] rows per profile, none older
  /// than [kInteractionRetentionDays]. The cap keeps the *newest* rows, which
  /// is why an import that walks backwards has to stop once it is reached.
  Future<void> _pruneInteractions(String profileId) async {
    final cutoff = DateTime.now().subtract(const Duration(days: kInteractionRetentionDays)).millisecondsSinceEpoch;
    await (delete(
      mediaInteractions,
    )..where((t) => t.profileId.equals(profileId) & t.occurredAt.isSmallerThanValue(cutoff))).go();
    final excess = await customSelect(
      'SELECT id FROM media_interactions WHERE profile_id = ? ORDER BY occurred_at DESC LIMIT -1 OFFSET ?',
      variables: [Variable.withString(profileId), Variable.withInt(kProfileInteractionCap)],
      readsFrom: {mediaInteractions},
    ).get();
    if (excess.isNotEmpty) {
      final ids = excess.map((row) => row.read<int>('id')).toList();
      await (delete(mediaInteractions)..where((t) => t.id.isIn(ids))).go();
    }
  }

  /// Which rows may feed the taste vector, as a whitelist.
  ///
  /// Local rows always count. An imported row counts only when its server is
  /// explicitly enabled, so an unknown server, a null server id, a disconnected
  /// integration and a policy set to off all fail closed the same way. An empty
  /// [enabledImportServerIds] therefore excludes every imported row, and it
  /// never produces an empty `IN ()`.
  Expression<bool> _scoringScope(Set<String> enabledImportServerIds) {
    final imported = mediaInteractions.source.equals(kInteractionSourceTautulli);
    if (enabledImportServerIds.isEmpty) return imported.not();
    return imported.not() |
        (mediaInteractions.sourceServerId.isNotNull() &
            mediaInteractions.sourceServerId.isIn(enabledImportServerIds.toList()));
  }

  /// All interactions that may feed the taste vector, oldest first.
  Future<List<MediaInteractionRow>> getMediaInteractions(
    String profileId, {
    Set<String> enabledImportServerIds = const {},
  }) =>
      (select(mediaInteractions)
            ..where((t) => t.profileId.equals(profileId) & _scoringScope(enabledImportServerIds))
            ..orderBy([(t) => OrderingTerm.asc(t.occurredAt)]))
          .get();

  /// Newest positive interactions of one profile, one row per evidence key
  /// (the series for an episode, the item for a movie), newest first. Same
  /// scoring scope as the vector, so a disabled import server never seeds.
  ///
  /// A key whose newest row is negative (taken out of Continue Watching after
  /// the play) yields nothing: the dismissal is the newer word. [serverIds],
  /// when given, drops keys on other servers before they count toward
  /// [limit], so a source that cannot seed takes no slot.
  Future<List<MediaInteractionRow>> recentPositiveInteractions(
    String profileId, {
    required int sinceMs,
    required double minWeight,
    required int limit,
    Set<String> enabledImportServerIds = const {},
    Set<String>? serverIds,
  }) async {
    final rows =
        await (select(mediaInteractions)
              ..where(
                (t) =>
                    t.profileId.equals(profileId) &
                    t.eventWeight.isBiggerOrEqualValue(minWeight) &
                    t.occurredAt.isBiggerOrEqualValue(sinceMs) &
                    _scoringScope(enabledImportServerIds),
              )
              // The id breaks ties: imported timestamps are whole seconds.
              ..orderBy([(t) => OrderingTerm.desc(t.occurredAt), (t) => OrderingTerm.desc(t.id)])
              // ponytail: fixed row cap instead of a GROUP BY on the evidence
              // key. Only a profile with 500 positive rows in the window from
              // fewer than [limit] titles loses a seed; group in SQL if that
              // ever shows up.
              ..limit(kRecentPositiveRowCap))
            .get();
    // Dismissals are read apart, so they never use up the cap on positives.
    // Local rows only, so no scoring scope is needed.
    final dismissals =
        await (select(mediaInteractions)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.eventWeight.isSmallerThanValue(0) &
                  t.occurredAt.isBiggerOrEqualValue(sinceMs),
            ))
            .get();
    final newestDismissal = <String, MediaInteractionRow>{};
    for (final row in dismissals) {
      final key = row.seriesKey ?? row.globalKey;
      final current = newestDismissal[key];
      if (current == null || _isNewer(row, current)) newestDismissal[key] = row;
    }
    final seen = <String>{};
    final out = <MediaInteractionRow>[];
    for (final row in rows) {
      final key = row.seriesKey ?? row.globalKey;
      if (!seen.add(key)) continue;
      final dismissal = newestDismissal[key];
      if (dismissal != null && _isNewer(dismissal, row)) continue;
      if (serverIds != null && !serverIds.contains(parseGlobalKey(key)?.serverId.toString())) continue;
      out.add(row);
      if (out.length >= limit) break;
    }
    return out;
  }

  /// Every title this profile has positive evidence for: the series key for an
  /// episode, the item key otherwise. No seed window and no dismissal logic, so
  /// "seen before" does not depend on how far back the seed rows look. It still
  /// ends where the log does ([kInteractionRetentionDays]); older watches are
  /// only known from a server's own watched state. Newest [kEverSeenRowCap]
  /// rows; same scoring scope as the vector.
  Future<Set<String>> everWatchedKeys(
    String profileId, {
    required double minWeight,
    Set<String> enabledImportServerIds = const {},
  }) async {
    final rows =
        await (select(mediaInteractions)
              ..where(
                (t) =>
                    t.profileId.equals(profileId) &
                    t.eventWeight.isBiggerOrEqualValue(minWeight) &
                    _scoringScope(enabledImportServerIds),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
              ..limit(kEverSeenRowCap))
            .get();
    return {for (final row in rows) row.seriesKey ?? row.globalKey};
  }

  /// One watched title per evidence key (the series for an episode, the item
  /// otherwise), newest first, with the identity written next to it. Same
  /// scope and row cap as [everWatchedKeys]. Only the identity columns are
  /// read, not the feature arrays.
  ///
  /// [year] is the title's own year or null: an episode row written by the
  /// recorder carries the episode's air year, which says nothing about the
  /// series, so it is dropped (a row whose `seriesKey` is its own key is an
  /// import and holds the series' year).
  Future<List<WatchedIdentity>> everWatchedIdentities(
    String profileId, {
    required double minWeight,
    Set<String> enabledImportServerIds = const {},
  }) async {
    final t = mediaInteractions;
    final rows =
        await (selectOnly(t)
              ..addColumns([t.globalKey, t.seriesKey, t.mediaKind, t.title, t.identityJson, t.year])
              ..where(
                t.profileId.equals(profileId) &
                    t.eventWeight.isBiggerOrEqualValue(minWeight) &
                    _scoringScope(enabledImportServerIds),
              )
              ..orderBy([OrderingTerm.desc(t.occurredAt)])
              ..limit(kEverSeenRowCap))
            .get();
    // Newest row first; later rows of one key only add what it lacks, so an
    // import's ids survive a newer row that holds the title alone.
    final byKey = <String, ({String? title, int? year, bool show, Set<String> tokens})>{};
    for (final row in rows) {
      final globalKey = row.read(t.globalKey)!;
      final seriesKey = row.read(t.seriesKey);
      final key = seriesKey ?? globalKey;
      final title = row.read(t.title);
      final tokens = _identityTokens(row.read(t.identityJson));
      if (title == null && tokens.isEmpty) continue;
      final kind = row.read(t.mediaKind);
      final ownYear = kind != 'episode' || seriesKey == null || seriesKey == globalKey;
      final year = ownYear ? row.read(t.year) : null;
      final previous = byKey[key];
      byKey[key] = (
        title: previous?.title ?? title,
        year: previous?.year ?? year,
        show: previous?.show ?? (kind == 'episode' || kind == 'show'),
        tokens: {...?previous?.tokens, ...tokens},
      );
    }
    return [
      for (final e in byKey.entries)
        (key: e.key, title: e.value.title, year: e.value.year, show: e.value.show, tokens: e.value.tokens),
    ];
  }

  static Set<String> _identityTokens(String? json) {
    if (json == null || json.isEmpty) return const {};
    try {
      final decoded = jsonDecode(json);
      return decoded is List
          ? {
              for (final t in decoded)
                if (t is String && t.isNotEmpty) t,
            }
          : const {};
    } on FormatException {
      return const {};
    }
  }

  /// Titles of this profile whose title or external ids are still unknown,
  /// unattempted first and then newest first, one per evidence key. Decided per
  /// key over all its rows, as the log reads them: a title is complete once some
  /// row holds a title and some row an external id (`tmdb`, `imdb`, `tvdb`). A
  /// key is offered again only once its newest attempt, on any row, is older
  /// than [retryBeforeMs], so a new play does not reopen a title just asked.
  /// [year] is the title's own year when a row holds one (see
  /// [everWatchedIdentities]), so a re-used server key that now names another
  /// title can be told apart.
  Future<List<IdentityGap>> identityGaps(
    String profileId, {
    required double minWeight,
    required int retryBeforeMs,
    required int limit,
    Set<String> enabledImportServerIds = const {},
  }) async {
    final t = mediaInteractions;
    final rows =
        await (selectOnly(t)
              ..addColumns([
                t.globalKey,
                t.seriesKey,
                t.mediaKind,
                t.year,
                t.title,
                t.identityJson,
                t.identityTriedAt,
                t.occurredAt,
              ])
              ..where(
                t.profileId.equals(profileId) &
                    t.eventWeight.isBiggerOrEqualValue(minWeight) &
                    _scoringScope(enabledImportServerIds),
              )
              ..orderBy([OrderingTerm.asc(t.occurredAt)])
              ..limit(kEverSeenRowCap))
            .get();
    final byKey = <String, ({int? year, int tried, int at, bool hasTitle, bool hasIds})>{};
    for (final row in rows) {
      final globalKey = row.read(t.globalKey)!;
      final seriesKey = row.read(t.seriesKey);
      final kind = row.read(t.mediaKind);
      final ownYear = kind != 'episode' || seriesKey == null || seriesKey == globalKey;
      final key = seriesKey ?? globalKey;
      final previous = byKey[key];
      final tried = row.read(t.identityTriedAt) ?? 0;
      byKey[key] = (
        year: previous?.year ?? (ownYear ? row.read(t.year) : null),
        tried: previous == null || tried > previous.tried ? tried : previous.tried,
        at: row.read(t.occurredAt)!,
        hasTitle: (previous?.hasTitle ?? false) || row.read(t.title) != null,
        hasIds: (previous?.hasIds ?? false) || _identityTokens(row.read(t.identityJson)).any(_isExternalIdToken),
      );
    }
    final due =
        [
          for (final e in byKey.entries)
            if ((!e.value.hasTitle || !e.value.hasIds) && (e.value.tried == 0 || e.value.tried < retryBeforeMs)) e.key,
        ]..sort((a, b) {
          final x = byKey[a]!, y = byKey[b]!;
          final tried = x.tried.compareTo(y.tried);
          // Newest first: the oldest titles are the first to leave the log.
          return tried != 0 ? tried : y.at.compareTo(x.at);
        });
    return [for (final key in due.take(limit)) (key: key, year: byKey[key]!.year, hasTitle: byKey[key]!.hasTitle)];
  }

  /// A `scope:scheme:value` token whose scheme is an external id.
  static bool _isExternalIdToken(String token) {
    final parts = token.split(':');
    return parts.length >= 3 && (parts[1] == 'tmdb' || parts[1] == 'imdb' || parts[1] == 'tvdb');
  }

  /// Records an attempt on every row of the given titles of this profile,
  /// without learning anything: [triedAt] only. One statement per chunk.
  Future<void> markIdentityTried(String profileId, Iterable<String> keys, {required int triedAt}) async {
    final all = keys.toList();
    for (var i = 0; i < all.length; i += 200) {
      final chunk = all.sublist(i, i + 200 > all.length ? all.length : i + 200);
      await customUpdate(
        'UPDATE media_interactions SET identity_tried_at = ? WHERE profile_id = ? '
        'AND COALESCE(series_key, global_key) IN (${List.filled(chunk.length, '?').join(',')})',
        variables: [
          Variable.withInt(triedAt),
          Variable.withString(profileId),
          for (final k in chunk) Variable.withString(k),
        ],
        updates: {mediaInteractions},
      );
    }
  }

  /// Writes what was learned about the title behind [key] on every row of this
  /// profile that holds it: a missing title is filled in, never replaced, and
  /// [tokens] are added to the ones a row already has. Never adds a row.
  /// [triedAt] is always recorded.
  Future<void> writeIdentity(
    String profileId,
    String key, {
    String? title,
    Set<String> tokens = const {},
    required int triedAt,
  }) => transaction(() async {
    final t = mediaInteractions;
    final rows =
        await (selectOnly(t)
              ..addColumns([t.id, t.title, t.identityJson])
              ..where(t.profileId.equals(profileId) & coalesce([t.seriesKey, t.globalKey]).equals(key)))
            .get();
    for (final row in rows) {
      final merged = {..._identityTokens(row.read(t.identityJson)), ...tokens};
      await (update(t)..where((r) => r.id.equals(row.read(t.id)!))).write(
        MediaInteractionsCompanion(
          title: Value(row.read(t.title) ?? title),
          identityJson: Value(merged.isEmpty ? null : jsonEncode((merged.toList()..sort()))),
          identityTriedAt: Value(triedAt),
        ),
      );
    }
  });

  /// Newest first, the id breaking ties, as in [recentPositiveInteractions].
  static bool _isNewer(MediaInteractionRow a, MediaInteractionRow b) =>
      a.occurredAt > b.occurredAt || (a.occurredAt == b.occurredAt && a.id > b.id);

  /// Counts interactions. Pass [enabledImportServerIds] to count exactly the
  /// rows the vector is built from; omit it for the storage-side count the
  /// retention cap is about.
  Future<int> countMediaInteractions(String profileId, {Set<String>? enabledImportServerIds}) async {
    final count = countAll();
    final query = selectOnly(mediaInteractions)
      ..addColumns([count])
      ..where(
        mediaInteractions.profileId.equals(profileId) &
            (enabledImportServerIds == null ? const Constant(true) : _scoringScope(enabledImportServerIds)),
      );
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  /// Timestamp of the most recent scoring-eligible interaction, or 0 when there
  /// are none. Used alongside the row count to detect a stale affinity snapshot
  /// even when the count is pinned at the retention cap (rows rotate but count
  /// stays equal).
  Future<int> latestInteractionAt(String profileId, {Set<String> enabledImportServerIds = const {}}) async {
    final maxAt = mediaInteractions.occurredAt.max();
    final query = selectOnly(mediaInteractions)
      ..addColumns([maxAt])
      ..where(mediaInteractions.profileId.equals(profileId) & _scoringScope(enabledImportServerIds));
    final row = await query.getSingle();
    return row.read(maxAt) ?? 0;
  }

  /// Which of [sourceEventIds] this profile already has.
  ///
  /// `insertOrIgnore` plus the partial unique index would silently drop the
  /// duplicates anyway, but silently is the problem: without this the importer
  /// reports rows it sent rather than rows it added, and every overlapping
  /// forward pass would look like new data and trigger a needless rebuild.
  Future<Set<String>> existingImportedEventIds(String profileId, Set<String> sourceEventIds) async {
    if (sourceEventIds.isEmpty) return const {};
    final rows =
        await (selectOnly(mediaInteractions)
              ..addColumns([mediaInteractions.sourceEventId])
              ..where(
                mediaInteractions.profileId.equals(profileId) &
                    mediaInteractions.sourceEventId.isIn(sourceEventIds.toList()),
              ))
            .get();
    return {for (final row in rows) ?row.read(mediaInteractions.sourceEventId)};
  }

  /// Timestamps and weights of positive *local* playback interactions for the
  /// given items inside a time window, grouped by global key.
  ///
  /// One bundled query per import page instead of one per row. The
  /// `event_weight > 0` clause is the point: a dismissal must never be treated
  /// as "we already saw this play" and swallow a completed Tautulli view. The
  /// weight lets the caller tell a local partial from a local completed view.
  Future<Map<String, List<({int at, double weight})>>> localPositiveInteractionsIn(
    String profileId,
    Set<String> globalKeys,
    int fromMs,
    int toMs,
  ) async {
    if (globalKeys.isEmpty) return const {};
    final rows =
        await (select(mediaInteractions)..where(
              (t) =>
                  t.profileId.equals(profileId) &
                  t.source.equals(kInteractionSourceLocal) &
                  t.eventWeight.isBiggerThanValue(0) &
                  t.globalKey.isIn(globalKeys.toList()) &
                  t.occurredAt.isBetweenValues(fromMs, toMs),
            ))
            .get();
    final out = <String, List<({int at, double weight})>>{};
    for (final row in rows) {
      out.putIfAbsent(row.globalKey, () => []).add((at: row.occurredAt, weight: row.eventWeight));
    }
    return out;
  }

  /// Whether a positive row for [globalKey] exists at or after [sinceMs].
  /// Same scoring scope as the vector: a Tautulli row imported an hour ago is
  /// as much proof of the view as a local one, but only while its server is in
  /// [enabledImportServerIds]. A row the scorer ignores must not suppress one
  /// it would count.
  Future<bool> hasPositiveInteractionSince(
    String profileId,
    String globalKey,
    int sinceMs, {
    Set<String> enabledImportServerIds = const {},
  }) async {
    final row =
        await (select(mediaInteractions)
              ..where(
                (t) =>
                    t.profileId.equals(profileId) &
                    t.globalKey.equals(globalKey) &
                    t.eventWeight.isBiggerThanValue(0) &
                    t.occurredAt.isBiggerOrEqualValue(sinceMs) &
                    _scoringScope(enabledImportServerIds),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  Future<void> upsertAffinitySnapshot(AffinitySnapshotsCompanion entry) =>
      into(affinitySnapshots).insertOnConflictUpdate(entry);

  Future<AffinitySnapshotRow?> getAffinitySnapshot(String profileId) =>
      (select(affinitySnapshots)..where((t) => t.profileId.equals(profileId))).getSingleOrNull();

  Future<HistorySyncCursorRow?> getHistorySyncCursor(String profileId, String serverId, String source) =>
      (select(historySyncCursors)
            ..where((t) => t.profileId.equals(profileId) & t.serverId.equals(serverId) & t.source.equals(source)))
          .getSingleOrNull();

  Future<void> upsertHistorySyncCursor(HistorySyncCursorsCompanion entry) =>
      into(historySyncCursors).insertOnConflictUpdate(entry);

  /// Wipes all taste data for a profile (profile deletion or user request).
  Future<void> deleteRecommendationDataForProfile(String profileId) async {
    _recommendationEpochs[profileId] = recommendationEpoch(profileId) + 1;
    await (delete(mediaInteractions)..where((t) => t.profileId.equals(profileId))).go();
    await (delete(affinitySnapshots)..where((t) => t.profileId.equals(profileId))).go();
    await (delete(historySyncCursors)..where((t) => t.profileId.equals(profileId))).go();
  }

  Future<void> _ignoreAlreadyExists(String label, Future<void> Function() operation) async {
    try {
      await operation();
    } catch (e) {
      final message = e.toString().toLowerCase();
      if (message.contains('already exists') || message.contains('duplicate column name')) {
        appLogger.w('$label already exists during migration: $e');
        return;
      }
      rethrow;
    }
  }

  Expression<bool> _clientScopePredicate(GeneratedColumn<String> column, String? clientScopeId) {
    return clientScopeId == null ? column.isNull() : column.equals(clientScopeId);
  }

  Expression<bool> _nullableTextPredicate(GeneratedColumn<String> column, String? value) {
    return value == null ? column.isNull() : column.equals(value);
  }

  /// Get all pending offline watch actions for sync.
  ///
  /// NULL-profile rows (pre-profile-era) are always included: on multi-profile
  /// installs they are never adopted, and filtering them out would strand that
  /// watch progress forever.
  Future<List<OfflineWatchProgressItem>> getPendingWatchActions({String? profileId}) {
    final query = select(offlineWatchProgress)..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    if (profileId != null) {
      query.where((t) => t.profileId.equals(profileId) | t.profileId.isNull());
    }
    return query.get();
  }

  /// Claim pre-v18 offline watch actions for [profileId]. Those rows predate
  /// profile ownership and have `NULL profile_id`; the first active profile
  /// inherits them so already-watched offline progress is not stranded.
  Future<void> adoptLegacyOfflineWatchActionsForProfile(String profileId) async {
    if (profileId.isEmpty) return;
    await (update(
      offlineWatchProgress,
    )..where((t) => t.profileId.isNull())).write(OfflineWatchProgressCompanion(profileId: Value(profileId)));
  }

  /// Get pending watch actions for a specific server
  Future<List<OfflineWatchProgressItem>> getPendingWatchActionsForServer(ServerId serverId, {String? profileId}) {
    return (select(offlineWatchProgress)
          ..where(
            (t) =>
                t.serverId.equals(serverId) &
                (profileId == null ? const Constant(true) : t.profileId.equals(profileId)),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  /// Get the latest action for a specific item
  Future<OfflineWatchProgressItem?> getLatestWatchAction(
    String globalKey, {
    String? profileId,
    bool filterProfile = false,
    String? clientScopeId,
    bool filterClientScope = false,
  }) {
    return (select(offlineWatchProgress)
          ..where(
            (t) =>
                t.globalKey.equals(globalKey) &
                (filterProfile ? _nullableTextPredicate(t.profileId, profileId) : const Constant(true)) &
                (filterClientScope ? _clientScopePredicate(t.clientScopeId, clientScopeId) : const Constant(true)),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt), (t) => OrderingTerm.desc(t.id)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<List<OfflineWatchProgressItem>> getWatchActionsForKey(
    String globalKey, {
    String? profileId,
    bool filterProfile = false,
    String? clientScopeId,
    bool filterClientScope = false,
  }) {
    return (select(offlineWatchProgress)
          ..where(
            (t) =>
                t.globalKey.equals(globalKey) &
                (filterProfile ? _nullableTextPredicate(t.profileId, profileId) : const Constant(true)) &
                (filterClientScope ? _clientScopePredicate(t.clientScopeId, clientScopeId) : const Constant(true)),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt), (t) => OrderingTerm.desc(t.id)]))
        .get();
  }

  Future<Map<String, List<OfflineWatchProgressItem>>> getWatchActionsForKeys(
    Set<String> globalKeys, {
    String? profileId,
    bool filterProfile = false,
    Map<String, String?>? clientScopeIdsByGlobalKey,
  }) async {
    if (globalKeys.isEmpty) return const {};
    final rows =
        await (select(offlineWatchProgress)
              ..where(
                (t) =>
                    t.globalKey.isIn(globalKeys) &
                    (filterProfile ? _nullableTextPredicate(t.profileId, profileId) : const Constant(true)),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt), (t) => OrderingTerm.desc(t.id)]))
            .get();

    final result = <String, List<OfflineWatchProgressItem>>{};
    for (final action in rows) {
      if (clientScopeIdsByGlobalKey != null) {
        // Keys absent from the map get the same treatment as an explicit null
        // scope — bypassing the filter would leak another user-scope's
        // actions into this resolution (mirrors the single-key path).
        final expectedScope = clientScopeIdsByGlobalKey[action.globalKey];
        if (!_clientScopeValuesMatch(action.clientScopeId, expectedScope)) continue;
      }
      result.putIfAbsent(action.globalKey, () => <OfflineWatchProgressItem>[]).add(action);
    }
    return result;
  }

  /// Get the latest actions for multiple items in a single query
  ///
  /// Returns a map of globalKey -> latest action for each key.
  /// Keys with no actions will not be present in the returned map.
  Future<Map<String, OfflineWatchProgressItem>> getLatestWatchActionsForKeys(
    Set<String> globalKeys, {
    String? profileId,
    bool filterProfile = false,
    Map<String, String?>? clientScopeIdsByGlobalKey,
  }) async {
    if (globalKeys.isEmpty) return {};

    // Query all actions for the given keys
    final allActions =
        await (select(offlineWatchProgress)
              ..where(
                (t) =>
                    t.globalKey.isIn(globalKeys) &
                    (filterProfile ? _nullableTextPredicate(t.profileId, profileId) : const Constant(true)),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt), (t) => OrderingTerm.desc(t.id)]))
            .get();

    // Group by globalKey and take the latest (first due to ordering)
    final result = <String, OfflineWatchProgressItem>{};
    for (final action in allActions) {
      if (clientScopeIdsByGlobalKey != null) {
        // Absent keys are filtered as null-scope, same as getWatchActionsForKeys.
        final expectedScope = clientScopeIdsByGlobalKey[action.globalKey];
        if (!_clientScopeValuesMatch(action.clientScopeId, expectedScope)) continue;
      }
      // Only keep the first (latest) action for each key
      result.putIfAbsent(action.globalKey, () => action);
    }

    return result;
  }

  bool _clientScopeValuesMatch(String? actual, String? expected) {
    final normalizedActual = actual == null || actual.isEmpty ? null : actual;
    final normalizedExpected = expected == null || expected.isEmpty ? null : expected;
    return normalizedActual == normalizedExpected;
  }

  /// Insert or update a progress action (merges with existing).
  Future<void> upsertProgressAction({
    String? profileId,
    required ServerId serverId,
    String? clientScopeId,
    required String ratingKey,
    required int viewOffset,
    required int? duration,
    required bool shouldMarkWatched,
    OfflineActionType actionType = OfflineActionType.progress,
  }) async {
    final globalKey = buildGlobalKey(ServerId(serverId), ratingKey);
    final now = DateTime.now().millisecondsSinceEpoch;

    await transaction(() async {
      final existing =
          await (select(offlineWatchProgress)
                ..where(
                  (t) =>
                      t.globalKey.equals(globalKey) &
                      _nullableTextPredicate(t.profileId, profileId) &
                      _clientScopePredicate(t.clientScopeId, clientScopeId) &
                      t.actionType.equals(actionType.id),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.id)]))
              .get();

      final keep = existing.isEmpty ? null : existing.first;
      if (keep != null) {
        // A mirrored row only moves forward: a short play after a long one, or
        // after a finished one, says nothing about the copy that is waiting. A
        // real unwatched mark clears the row (see [insertWatchAction]).
        final mirrored = actionType == OfflineActionType.mirroredProgress;
        final held = keep.viewOffset ?? 0;
        await (update(offlineWatchProgress)..where((t) => t.id.equals(keep.id))).write(
          OfflineWatchProgressCompanion(
            viewOffset: Value(mirrored && held > viewOffset ? held : viewOffset),
            duration: Value(duration),
            shouldMarkWatched: Value(shouldMarkWatched || (mirrored && keep.shouldMarkWatched)),
            profileId: Value(profileId),
            clientScopeId: Value(clientScopeId),
            updatedAt: Value(now),
          ),
        );
        final duplicateIds = existing.skip(1).map((row) => row.id).toList(growable: false);
        if (duplicateIds.isNotEmpty) {
          await (delete(offlineWatchProgress)..where((t) => t.id.isIn(duplicateIds))).go();
        }
      } else {
        await into(offlineWatchProgress).insert(
          OfflineWatchProgressCompanion.insert(
            serverId: serverId,
            profileId: Value(profileId),
            clientScopeId: Value(clientScopeId),
            ratingKey: ratingKey,
            globalKey: globalKey,
            actionType: actionType.id,
            viewOffset: Value(viewOffset),
            duration: Value(duration),
            shouldMarkWatched: Value(shouldMarkWatched),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    });
  }

  /// Insert a manual watch action (watched or unwatched).
  /// Removes conflicting actions for the same item.
  Future<void> insertWatchAction({
    String? profileId,
    required ServerId serverId,
    String? clientScopeId,
    required String ratingKey,
    required String actionType, // 'watched' or 'unwatched'
  }) async {
    final globalKey = buildGlobalKey(ServerId(serverId), ratingKey);
    final now = DateTime.now().millisecondsSinceEpoch;

    // Remove conflicting actions (opposite action type and progress)
    await (delete(offlineWatchProgress)..where(
          (t) =>
              t.globalKey.equals(globalKey) &
              _nullableTextPredicate(t.profileId, profileId) &
              _clientScopePredicate(t.clientScopeId, clientScopeId),
        ))
        .go();

    // Insert the new action
    await into(offlineWatchProgress).insert(
      OfflineWatchProgressCompanion.insert(
        serverId: serverId,
        profileId: Value(profileId),
        clientScopeId: Value(clientScopeId),
        ratingKey: ratingKey,
        globalKey: globalKey,
        actionType: actionType,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  /// Delete a specific watch action after successful sync
  Future<void> deleteWatchAction(int id) {
    return (delete(offlineWatchProgress)..where((t) => t.id.equals(id))).go();
  }

  /// Delete what waits for [globalKey] as a copy of a viewing or a mark.
  Future<void> deleteCopyActions(String globalKey, {required String? profileId}) {
    return (delete(offlineWatchProgress)..where(
          (t) =>
              t.globalKey.equals(globalKey) &
              _nullableTextPredicate(t.profileId, profileId) &
              t.actionType.isIn([
                OfflineActionType.mirroredProgress.id,
                OfflineActionType.mirroredWatched.id,
                OfflineActionType.mirroredUnwatched.id,
              ]),
        ))
        .go();
  }

  /// Delete [action] unless it moved while it was being replayed: an upsert
  /// keeps the row's id, so a newer position would go with the old one.
  Future<void> deleteReplayedWatchAction(OfflineWatchProgressItem action) {
    return (delete(
      offlineWatchProgress,
    )..where((t) => t.id.equals(action.id) & t.updatedAt.equals(action.updatedAt))).go();
  }

  /// Update sync attempt count and error message
  Future<void> updateSyncAttempt(int id, String? errorMessage) async {
    final existing = await (select(offlineWatchProgress)..where((t) => t.id.equals(id))).getSingleOrNull();

    if (existing != null) {
      await (update(offlineWatchProgress)..where((t) => t.id.equals(id))).write(
        OfflineWatchProgressCompanion(syncAttempts: Value(existing.syncAttempts + 1), lastError: Value(errorMessage)),
      );
    }
  }

  /// Get count of pending sync items
  Future<int> getPendingSyncCount({String? profileId, int? maxSyncAttempts}) async {
    final query = selectOnly(offlineWatchProgress)..addColumns([offlineWatchProgress.id.count()]);
    if (profileId != null) {
      query.where(offlineWatchProgress.profileId.equals(profileId));
    }
    if (maxSyncAttempts != null) {
      query.where(offlineWatchProgress.syncAttempts.isSmallerThanValue(maxSyncAttempts));
    }
    final count = await query.map((row) => row.read(offlineWatchProgress.id.count())).getSingle();
    return count ?? 0;
  }

  /// Give actions that exhausted their retry budget a fresh one — called when
  /// connectivity is restored (a genuinely new sync environment).
  Future<void> resetExhaustedSyncAttempts(int maxSyncAttempts) async {
    await (update(offlineWatchProgress)..where((t) => t.syncAttempts.isBiggerOrEqualValue(maxSyncAttempts))).write(
      const OfflineWatchProgressCompanion(syncAttempts: Value(0)),
    );
  }

  /// Clear all pending watch actions (e.g., after logout)
  Future<void> clearAllWatchActions() {
    return delete(offlineWatchProgress).go();
  }

  Future<List<SyncRuleItem>> getSyncRules({String? profileId}) {
    final query = select(syncRules);
    if (profileId != null) {
      query.where((t) => t.profileId.equals(profileId));
    }
    return query.get();
  }

  Future<SyncRuleItem?> getSyncRule(String globalKey) {
    return (select(syncRules)..where((t) => t.globalKey.equals(globalKey))).getSingleOrNull();
  }

  Future<void> insertSyncRule({
    String profileId = '',
    required ServerId serverId,
    required String ratingKey,
    required String globalKey,
    required String targetType,
    required int episodeCount,
    int mediaIndex = 0,
    String downloadFilter = 'unwatched',
    bool includeSpecials = true,
  }) async {
    // [insertOnConflictUpdate] defaults the conflict target to the primary
    // key (`id`), which is auto-incremented — the conflict never triggers
    // and the row's UNIQUE [globalKey] constraint blows up instead. Drive
    // the upsert off the public [globalKey] so re-creating a rule for the same
    // shared target updates the existing row.
    await into(syncRules).insert(
      SyncRulesCompanion.insert(
        serverId: serverId,
        profileId: Value(profileId),
        ratingKey: ratingKey,
        globalKey: globalKey,
        targetType: targetType,
        episodeCount: episodeCount,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        mediaIndex: Value(mediaIndex),
        downloadFilter: Value(downloadFilter),
        includeSpecials: Value(includeSpecials),
      ),
      onConflict: DoUpdate(
        (_) => SyncRulesCompanion(
          serverId: Value(serverId),
          profileId: Value(profileId),
          ratingKey: Value(ratingKey),
          targetType: Value(targetType),
          episodeCount: Value(episodeCount),
          mediaIndex: Value(mediaIndex),
          downloadFilter: Value(downloadFilter),
          includeSpecials: Value(includeSpecials),
        ),
        target: [syncRules.globalKey],
      ),
    );
  }

  /// Claim pre-v16 public sync rules for [profileId]. Rules created before
  /// profile ownership have an empty profile id and a public global key.
  Future<void> adoptLegacySyncRulesForProfile(String profileId) async {
    if (profileId.isEmpty) return;
    final legacyRules = await (select(syncRules)..where((t) => t.profileId.equals(''))).get();
    for (final rule in legacyRules) {
      final scopedKey = buildProfileScopedGlobalKey(profileId, ServerId(rule.serverId), rule.ratingKey);
      final duplicate = await getSyncRule(scopedKey);
      if (duplicate != null) {
        await (delete(syncRules)..where((t) => t.id.equals(rule.id))).go();
        continue;
      }
      await (update(syncRules)..where((t) => t.id.equals(rule.id))).write(
        SyncRulesCompanion(profileId: Value(profileId), globalKey: Value(scopedKey)),
      );
    }
  }

  Future<void> updateSyncRuleCount(String globalKey, int episodeCount) async {
    await (update(
      syncRules,
    )..where((t) => t.globalKey.equals(globalKey))).write(SyncRulesCompanion(episodeCount: Value(episodeCount)));
  }

  Future<void> updateSyncRuleFilter(String globalKey, String downloadFilter) async {
    await (update(
      syncRules,
    )..where((t) => t.globalKey.equals(globalKey))).write(SyncRulesCompanion(downloadFilter: Value(downloadFilter)));
  }

  Future<void> updateSyncRuleEnabled(String globalKey, bool enabled) async {
    await (update(
      syncRules,
    )..where((t) => t.globalKey.equals(globalKey))).write(SyncRulesCompanion(enabled: Value(enabled)));
  }

  Future<void> updateSyncRuleLastExecuted(String globalKey) async {
    await (update(syncRules)..where((t) => t.globalKey.equals(globalKey))).write(
      SyncRulesCompanion(lastExecutedAt: Value(DateTime.now().millisecondsSinceEpoch)),
    );
  }

  Future<void> deleteSyncRule(String globalKey) async {
    await (delete(syncRules)..where((t) => t.globalKey.equals(globalKey))).go();
  }

  /// Get all downloaded media items (for syncing watch states)
  Future<List<DownloadedMediaItem>> getAllDownloadedMetadata() {
    return (select(downloadedMedia)..where((t) => t.status.equals(DownloadStatus.completed.index))).get();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = (Platform.isAndroid || Platform.isIOS)
        ? await getApplicationDocumentsDirectory()
        : await getApplicationSupportDirectory();

    final file = File(p.join(dbFolder.path, 'pleya_downloads.db'));

    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    // Rebrand rename: pick up the pre-Pleya database in the same folder so
    // existing installs keep their downloads/profiles after the update.
    if (!await file.exists()) {
      await migrateRenamedDatabaseFile(targetPath: file.path);
    }

    // Migrate from old location on desktop (was in Documents subfolder)
    if (!Platform.isAndroid && !Platform.isIOS && !await file.exists()) {
      await migrateLegacyDesktopDatabase(target: file);
    }

    return NativeDatabase.createInBackground(
      file,
      setup: (db) {
        db.execute('PRAGMA journal_mode=WAL');
        db.execute('PRAGMA synchronous=NORMAL');
        // Enforce ProfileConnections → Profiles/Connections cascades.
        // SQLite requires this on every connection — it's not persisted.
        db.execute('PRAGMA foreign_keys = ON');
      },
    );
  });
}

/// Rename the pre-rebrand `plezy_downloads.db` (plus its WAL/SHM siblings)
/// sitting next to [targetPath] so existing users keep their data after the
/// Plezy → Pleya rename. Best-effort: any failure is logged and swallowed —
/// worst case drift creates a fresh DB, same as before this migration existed.
Future<void> migrateRenamedDatabaseFile({required String targetPath}) async {
  final dir = p.dirname(targetPath);
  final oldBase = p.join(dir, 'plezy_downloads.db');
  try {
    if (!await File(oldBase).exists()) return;
    // Siblings first so a crash mid-way never leaves a renamed main file
    // paired with stale foreign WAL contents.
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final sibling = File('$oldBase$suffix');
      if (await sibling.exists()) {
        await sibling.rename('$targetPath$suffix');
      }
    }
    await File(oldBase).rename(targetPath);
    appLogger.i('Renamed legacy DB $oldBase → $targetPath');
  } catch (e, st) {
    appLogger.e('Rebrand DB rename failed; a fresh DB will be created', error: e, stackTrace: st);
  }
}

/// Move the legacy desktop DB from `Documents/` to `ApplicationSupport/`.
/// `File.rename` only works within a single volume — Windows users with
/// OneDrive-redirected Documents (or any cross-drive setup) hit
/// `ERROR_NOT_SAME_DEVICE` (errno 17), and the uncaught throw used to
/// strand the splash on "Loading servers..." forever (#1022). Falls back
/// to copy + delete on any [FileSystemException] and swallows all errors
/// so a failed migration never propagates fatally.
///
/// [sourceOverride] and [renameOverride] are test seams — production
/// callers leave them null.
Future<void> migrateLegacyDesktopDatabase({
  required File target,
  File? sourceOverride,
  Future<void> Function(File source, String targetPath)? renameOverride,
}) async {
  final File oldFile;
  try {
    if (sourceOverride != null) {
      oldFile = sourceOverride;
    } else {
      final oldFolder = await getApplicationDocumentsDirectory();
      // The legacy Documents location predates the Pleya rebrand, so the
      // file there only ever carries the old name.
      oldFile = File(p.join(oldFolder.path, 'plezy_downloads.db'));
    }
    if (!await oldFile.exists()) return;
  } catch (e, st) {
    appLogger.w('Legacy DB migration skipped before source lookup completed', error: e, stackTrace: st);
    return;
  }

  try {
    if (renameOverride != null) {
      await renameOverride(oldFile, target.path);
    } else {
      await oldFile.rename(target.path);
    }
    appLogger.i('Moved legacy DB from ${oldFile.path} → ${target.path}');
    return;
  } on FileSystemException catch (e) {
    appLogger.w('Legacy DB rename failed (osError=${e.osError?.errorCode}); falling back to copy', error: e);
  }

  try {
    await oldFile.copy(target.path);
    try {
      await oldFile.delete();
    } catch (e) {
      // Leaving the source behind is non-fatal — the new file is canonical.
      appLogger.w('Legacy DB copied but old file delete failed: $e');
    }
    appLogger.i('Copied legacy DB from ${oldFile.path} → ${target.path}');
  } catch (e, st) {
    // Copy itself failed (disk full, source locked by OneDrive sync,
    // permissions). Leave both files alone — drift will create a fresh
    // empty DB at the new location, and a future relaunch can retry.
    appLogger.e('Legacy DB migration failed entirely', error: e, stackTrace: st);
  }
}
