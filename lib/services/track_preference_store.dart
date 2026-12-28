import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/media_backend.dart';
import '../media/track_language_choice.dart';
import '../media/unified/identity_evidence.dart';
import '../utils/app_logger.dart';
import '../utils/external_ids.dart';
import 'opened_file.dart';
import 'pleya_share/pleya_share_device_name.dart';
import 'preferences/preference_merge_strategies.dart';
import 'preferences/preference_sync_policy.dart';
import 'preferences/preference_sync_scope.dart';
import 'pleya_profile_language_preference_store.dart';
import 'settings_service.dart';
import 'storage_service.dart';

/// Remembers the audio/subtitle language a user picked by hand, per series or
/// movie, so the next episode does not fall back to the server default.
///
/// Sits on [SettingsService.trackLanguagePreferences], a global map registered
/// with the `trackLanguageMap` merge family ([mergeFamily], DEC-134): the
/// `profileKeyedMap` merge with this store's cap after it. The Plex Home
/// profile's entries reach the user's other Apple devices, a local profile's
/// stay here.
///
/// Serialises every write through a Completer chain. The stored value is one
/// map holding every title, and the audio and the subtitle write for the same
/// episode are fired in one breath without awaiting (`TrackSelectionService`),
/// so two updates are routinely in flight at once. They survive that today
/// only because `SharedPreferencesWithCache.setString` fills its in-memory
/// cache synchronously, which leaves no suspension point between the read and
/// the write. That is an implementation detail of a package, not a contract:
/// the moment it awaits before caching, or an encode step turns async, the
/// second writer reads a stale snapshot and drops the first one's entry. The
/// lock makes the invariant belong to the store that owns the map.
class TrackPreferenceStore {
  TrackPreferenceStore._();

  /// One global lock: the shared state is the whole map, not a single entry,
  /// and [_capped] has to reason about an up-to-date map as well.
  static Future<void> _writeLock = Future<void>.value();

  /// `whenComplete`, not `then`: a failing action must still release the queue,
  /// otherwise one bad write stalls every later one forever.
  static Future<T> _locked<T>(Future<T> Function() action) {
    final previous = _writeLock;
    final completer = Completer<void>();
    _writeLock = completer.future;
    return previous.then((_) => action()).whenComplete(completer.complete);
  }

  /// Drop the queue and the cached device name.
  ///
  /// The lock is a static chain, and a future created inside a widget test's
  /// zone never completes once that test is torn down — every later write then
  /// waits on a link that will never arrive. One test's leftovers are not the
  /// next test's problem, so the chain is resettable.
  @visibleForTesting
  static void resetForTesting() {
    _writeLock = Future<void>.value();
    _deviceName = null;
  }

  /// Beyond this many titles the oldest entries are dropped, and at most this
  /// many tombstones are kept. The whole map is one iCloud KVS value with a
  /// 100 KB ceiling, which the sync layer enforces by refusing the whole value.
  ///
  /// Was 500 while an entry held languages alone, then 250 once the provenance
  /// the management page shows arrived. Measured on the wire with long titles
  /// (kvs_footprint_test), a live entry costs up to about 490 bytes and a
  /// tombstone about 120, so 250 live entries alone already passed the
  /// ceiling, and tombstones had no bound but their lifetime. 100 of each is
  /// about 59 KB, which leaves room for titles in scripts that take three
  /// bytes a character.
  static const int maxEntries = 100;

  /// The *logical* series key, when this item carries evidence strong enough to
  /// name its show across sources — today the show's stable catalogue GUID
  /// (DEC-109 lid 7).
  ///
  /// Null is the normal answer for most items, and the caller then uses
  /// [serverSeriesKeyFor]. Deliberately no title-and-year merge: a wrong merge
  /// is worse than a missed one, and two series sharing a name would otherwise
  /// share a language. Deliberately not the episode's own `guid` either — per
  /// `identity_evidence.dart` an episode GUID is evidence about the episode and
  /// never about its show.
  ///
  /// Per backend, today: Plex reports `grandparentGuid` on an episode row and
  /// gets a logical key. Jellyfin answers an episode with `SeriesId`, which is
  /// server-local, so it does not. Pleya Server's `/v1` `Item` schema carries
  /// no identity token at all, so it does not either — that is a protocol gap
  /// to close deliberately in a phase that may change the contract, not
  /// something to paper over here.
  static String? logicalSeriesKeyFor(MediaItem metadata) {
    if (metadata.kind != MediaKind.episode && metadata.kind != MediaKind.season) return null;
    final guid = normalizeStableGuid(metadata.grandparentGuid);
    if (guid == null) return null;
    return 'show:$identityTokenNamespaceGuid:$guid';
  }

  /// The per-source key: the show's id on this server, or a movie's own id.
  /// Matches [SettingsService.mediaVersionPreferences], and stays the fallback
  /// and migration path for everything without a logical identity.
  static String serverSeriesKeyFor(MediaItem metadata) => metadata.grandparentId ?? metadata.id;

  /// The key an entry is *written* under: logical where there is one, per
  /// source otherwise.
  static String seriesKeyFor(MediaItem metadata) => logicalSeriesKeyFor(metadata) ?? serverSeriesKeyFor(metadata);

  /// Every key this item may be found under, best first. Read walks the list so
  /// an entry written before LANG1 — under the server key — keeps applying
  /// until a write promotes it.
  static String _accountKey(MediaItem metadata, String? account) {
    if (metadata.backend != MediaBackend.pleyaServer || account == null) return seriesKeyFor(metadata);
    return 'pleya:${Uri.encodeComponent(metadata.serverId ?? '')}:${Uri.encodeComponent(account)}:${Uri.encodeComponent(serverSeriesKeyFor(metadata))}';
  }

  static List<String> _candidateKeys(MediaItem metadata, {String? serverAccountId}) {
    final logical = logicalSeriesKeyFor(metadata);
    final server = serverSeriesKeyFor(metadata);
    return {
      if (serverAccountId != null) _accountKey(metadata, serverAccountId),
      if (logical != null) logical,
      server,
    }.toList();
  }

  /// The keys one series shares across servers and backends: the show's TMDB
  /// or TVDB number, as the server that plays reports it (DEC-XXX, DEC-096
  /// lid 7). Same token form as [logicalSeriesKeyFor], so no second identity
  /// rule: `show:tmdb:95396`.
  ///
  /// Numbers only. A title and a year never make a key here, and neither does
  /// an IMDb id: the decision names the two numbers. Episodes and seasons
  /// only, because the numbers are the show's; a movie keeps its own key.
  ///
  /// [seriesIds] comes from the caller, which asked the server that plays for
  /// the show's numbers. Without an answer the list is empty and the entry
  /// stays on its server, as before.
  static List<String> sharedSeriesKeysFor(MediaItem metadata, ExternalIds? seriesIds) {
    if (seriesIds == null) return const [];
    if (metadata.kind != MediaKind.episode && metadata.kind != MediaKind.season) return const [];
    return [
      for (final token in externalIdTokens(
        scope: 'show',
        ids: ExternalIds(tmdb: seriesIds.tmdb, tvdb: seriesIds.tvdb),
      ))
        token.key,
    ];
  }

  static bool _isSharedKey(String seriesKey) =>
      seriesKey.startsWith('show:$identityTokenNamespaceTmdb:') ||
      seriesKey.startsWith('show:$identityTokenNamespaceTvdb:');

  /// Two entries that hold one choice: a server's own entry, the shared ones
  /// under the show's numbers, and the copy another server took over. The
  /// stamp of the write and what was chosen, not where: a copy carries the
  /// provenance of the server that reads it.
  static bool _sameWrite(TrackLanguageChoice a, TrackLanguageChoice b) =>
      // An entry without a stamp says nothing about when it was written.
      a.updatedAt > 0 &&
      a.updatedAt == b.updatedAt &&
      a.fromServer == b.fromServer &&
      a.audioLanguage == b.audioLanguage &&
      a.subtitleLanguage == b.subtitleLanguage &&
      a.subtitlesOff == b.subtitlesOff &&
      a.subtitleForced == b.subtitleForced;

  /// True when [part] holds nothing [whole] does not: a server that keeps the
  /// choice itself stores only the fields the viewer chose there.
  static bool _partOf(TrackLanguageChoice part, TrackLanguageChoice whole) =>
      (!part.hasAudio || part.audioLanguage == whole.audioLanguage) &&
      (!part.hasSubtitle ||
          (part.subtitleLanguage == whole.subtitleLanguage &&
              part.subtitlesOff == whole.subtitlesOff &&
              part.subtitleForced == whole.subtitleForced));

  /// Two entries of one series' choice: the same write, or one that holds
  /// part of it under the same stamp.
  static bool _sameChoice(TrackLanguageChoice a, TrackLanguageChoice b) =>
      a.updatedAt > 0 && a.updatedAt == b.updatedAt && a.fromServer == b.fromServer && (_partOf(a, b) || _partOf(b, a));

  /// The keys of every live entry of [scope] that belongs to the choice of
  /// [seed]: its copies, the entries under the show's numbers and the parts
  /// of it. What the management page shows as one row and clears as one.
  static Set<String> _choiceKeys(Map<String, TrackLanguageChoice> stored, String scope, TrackLanguageChoice seed) {
    final keys = <String>{};
    final open = [seed];
    while (open.isNotEmpty) {
      final at = open.removeLast();
      for (final entry in stored.entries) {
        if (!entry.key.startsWith('$scope|') || entry.value.isEmpty || entry.value.fromServer) continue;
        if (_sameChoice(entry.value, at) && keys.add(entry.key)) open.add(entry.value);
      }
    }
    return keys;
  }

  /// Moves every entry of the choice [replaced] along with [by], the write that
  /// replaces it under the show's numbers: each keeps the fields [by] still agrees
  /// with, under the new stamp, so it stays part of that choice and its
  /// server still reads it before the numbers are known. A copy [by] leaves
  /// nothing of goes.
  static void _carryOver(
    Map<String, TrackLanguageChoice> next,
    Map<String, TrackLanguageChoice> stored,
    String scope,
    TrackLanguageChoice replaced,
    TrackLanguageChoice by,
    int now,
  ) {
    for (final key in _choiceKeys(stored, scope, replaced)) {
      final entry = MapEntry(key, stored[key]!);
      final copy = entry.value;
      final audio = copy.hasAudio && copy.audioLanguage == by.audioLanguage;
      final subtitle =
          copy.hasSubtitle &&
          copy.subtitleLanguage == by.subtitleLanguage &&
          copy.subtitlesOff == by.subtitlesOff &&
          copy.subtitleForced == by.subtitleForced;
      if (!audio && !subtitle) {
        _remove(next, entry.key, now);
        continue;
      }
      next[entry.key] = TrackLanguageChoice(
        audioLanguage: audio ? copy.audioLanguage : null,
        audioTitle: audio ? copy.audioTitle : null,
        subtitleLanguage: subtitle ? copy.subtitleLanguage : null,
        subtitleTitle: subtitle ? copy.subtitleTitle : null,
        subtitleForced: subtitle && copy.subtitleForced,
        subtitlesOff: subtitle && copy.subtitlesOff,
        provenance: copy.provenance,
        updatedAt: by.updatedAt,
      );
    }
  }

  /// Removes every live entry of [scope] that holds the choice [write], so a
  /// series is one choice however many keys carry it.
  static void _removeWrite(
    Map<String, TrackLanguageChoice> next,
    Map<String, TrackLanguageChoice> stored,
    String scope,
    TrackLanguageChoice write,
    int now,
  ) {
    for (final entry in stored.entries) {
      if (!entry.key.startsWith('$scope|') || entry.value.isEmpty || entry.value.fromServer) continue;
      if (_sameWrite(entry.value, write)) _remove(next, entry.key, now);
    }
  }

  /// What applies to this item out of [stored]: the entry under the server's
  /// own keys first, the newest shared one after it. The shared entry wins unless
  /// it is older: a newer one is a choice made on another copy of the series since.
  ///
  /// An entry of another account on the same Pleya Server is skipped, shared
  /// or not. Account ids belong to one server, so a shared entry written on
  /// another server is not held against this server's account.
  static ({
    TrackLanguageChoice? explicit,
    TrackLanguageChoice? cached,
    TrackLanguageChoice? own,
    TrackLanguageChoice? shared,
  })
  _stored(
    Map<String, TrackLanguageChoice> stored,
    String scope,
    MediaItem metadata, {
    String? serverAccountId,
    ExternalIds? seriesIds,
  }) {
    TrackLanguageChoice? explicit;
    TrackLanguageChoice? cached;
    TrackLanguageChoice? live(String key, {bool shared = false}) {
      final choice = stored['$scope|$key'];
      final account = choice?.provenance?.serverAccountId;
      final sameServer = !shared || choice?.provenance?.serverId == metadata.serverId;
      if (sameServer && serverAccountId != null && account != null && account != serverAccountId) return null;
      return choice == null || choice.isEmpty ? null : choice;
    }

    for (final key in _candidateKeys(metadata, serverAccountId: serverAccountId)) {
      final choice = live(key);
      if (choice == null) continue;
      if (choice.fromServer) {
        cached ??= choice;
      } else {
        explicit ??= choice;
      }
    }
    final own = explicit;
    final shared = _newestShared(stored, scope, metadata, live, seriesIds);
    // Equal stamps are one write, or two within a millisecond: the shared
    // entry then holds everything the own one does.
    if (shared != null && (explicit == null || shared.updatedAt >= explicit.updatedAt)) explicit = shared;
    return (explicit: explicit, cached: cached, own: own, shared: shared);
  }

  /// True when [choice], found under [key], belongs to another show: the same
  /// write also stands under a number this show contradicts, such as an equal
  /// TVDB number next to another TMDB number. The catalogue calls that a
  /// conflict and does not group the two; neither does a choice.
  static bool _contradicts(
    Map<String, TrackLanguageChoice> stored,
    String scope,
    String key,
    TrackLanguageChoice choice,
    List<String> numbers,
  ) {
    String namespace(String k) => k.substring(0, k.lastIndexOf(':') + 1);
    for (final mine in numbers) {
      final space = namespace(mine);
      if (space == namespace(key)) continue;
      final prefix = '$scope|$space';
      for (final entry in stored.entries) {
        if (!entry.key.startsWith(prefix) || entry.key == '$scope|$mine') continue;
        if (!entry.value.isEmpty && _sameWrite(entry.value, choice)) return true;
      }
    }
    return false;
  }

  /// [newer] with what only [older] holds: audio and subtitles share an entry
  /// and a stamp, so the newest entry alone would drop a choice it never was
  /// about. One past the stamp when something was added, so it is a write of
  /// its own and wins from both.
  static TrackLanguageChoice _filled(TrackLanguageChoice newer, TrackLanguageChoice? older) {
    if (older == null) return newer;
    final audio = !newer.hasAudio && older.hasAudio;
    final subtitle = !newer.hasSubtitle && older.hasSubtitle;
    if (!audio && !subtitle) return newer;
    return TrackLanguageChoice(
      audioLanguage: audio ? older.audioLanguage : newer.audioLanguage,
      audioTitle: audio ? older.audioTitle : newer.audioTitle,
      subtitleLanguage: subtitle ? older.subtitleLanguage : newer.subtitleLanguage,
      subtitleTitle: subtitle ? older.subtitleTitle : newer.subtitleTitle,
      subtitleForced: subtitle ? older.subtitleForced : newer.subtitleForced,
      subtitlesOff: subtitle ? older.subtitlesOff : newer.subtitlesOff,
      provenance: newer.provenance,
      updatedAt: newer.updatedAt + 1,
    );
  }

  static TrackLanguageChoice _restamped(TrackLanguageChoice choice, int updatedAt) => TrackLanguageChoice(
    audioLanguage: choice.audioLanguage,
    audioTitle: choice.audioTitle,
    subtitleLanguage: choice.subtitleLanguage,
    subtitleTitle: choice.subtitleTitle,
    subtitleForced: choice.subtitleForced,
    subtitlesOff: choice.subtitlesOff,
    provenance: choice.provenance,
    updatedAt: updatedAt,
  );

  /// The entry as it stands under a number: the choice, its stamp and which
  /// server and account wrote it. The row in the management page comes from a
  /// server's own entry, so the rest of the provenance would only cost room.
  static TrackLanguageChoice _forNumber(TrackLanguageChoice choice) {
    final made = choice.provenance;
    return TrackLanguageChoice(
      audioLanguage: choice.audioLanguage,
      audioTitle: choice.audioTitle,
      subtitleLanguage: choice.subtitleLanguage,
      subtitleTitle: choice.subtitleTitle,
      subtitleForced: choice.subtitleForced,
      subtitlesOff: choice.subtitlesOff,
      provenance: made == null
          ? null
          : TrackChoiceProvenance(
              serverId: made.serverId,
              backend: made.backend,
              serverAccountId: made.serverAccountId,
            ),
      updatedAt: choice.updatedAt,
    );
  }

  /// The newest live choice under any of the show's numbers. Two servers may
  /// know different numbers of one show, so the first key is not the answer.
  static TrackLanguageChoice? _newestShared(
    Map<String, TrackLanguageChoice> stored,
    String scope,
    MediaItem metadata,
    TrackLanguageChoice? Function(String key, {bool shared}) live,
    ExternalIds? seriesIds,
  ) {
    TrackLanguageChoice? newest;
    final numbers = sharedSeriesKeysFor(metadata, seriesIds);
    for (final key in numbers) {
      final choice = live(key, shared: true);
      if (choice == null || choice.fromServer) continue;
      if (_contradicts(stored, scope, key, choice, numbers)) continue;
      if (newest == null || choice.updatedAt > newest.updatedAt) newest = choice;
    }
    return newest;
  }

  /// How a write learns the name of the device it is running on.
  ///
  /// A seam, not a setting: the real implementation asks the platform once and
  /// a test replaces it, so a stored provenance line is deterministic instead
  /// of being whatever the build machine is called.
  @visibleForTesting
  static Future<String> Function() deviceNameProvider = pleyaShareDeviceName;

  /// Resolved once per process. The name does not change while the app runs,
  /// and a platform channel round trip per track change would sit in the path
  /// of every episode start.
  static Future<String>? _deviceName;

  /// What the management page of mockup 31 A needs to describe this entry.
  ///
  /// Reads the *show's* fields where there are any: the entry is the series'
  /// preference, so its poster and title are the show's, while the season and
  /// episode number describe the moment. A movie has no grandparent and falls
  /// back to its own title and poster, which is exactly what its row shows.
  static Future<TrackChoiceProvenance> _provenanceFor(MediaItem metadata, {String? serverAccountId}) async {
    String? deviceName;
    try {
      deviceName = await (_deviceName ??= deviceNameProvider());
    } catch (e) {
      // A device without a name is a missing line on one row, never a reason
      // to lose the choice the viewer just made.
      _deviceName = null;
      appLogger.d('Failed to resolve the device name for a track preference', error: e);
    }
    final isEpisode = metadata.kind == MediaKind.episode;
    return TrackChoiceProvenance(
      title: metadata.grandparentTitle ?? metadata.title,
      posterPath: metadata.grandparentThumbPath ?? metadata.thumbPath,
      serverId: metadata.serverId,
      backend: metadata.backend,
      serverItemId: serverSeriesKeyFor(metadata),
      serverAccountId: serverAccountId,
      seasonNumber: isEpisode ? metadata.parentIndex : null,
      episodeNumber: isEpisode ? metadata.index : null,
      deviceName: deviceName,
    );
  }

  /// The profile half of every storage key: `{profileScope}|{seriesKey}`. An
  /// empty scope (no active profile) is a valid namespace of its own, so
  /// signed-out playback never reads or writes a signed-in profile's entry.
  static Future<String> _scope() async {
    final storage = await StorageService.getInstance();
    return storage.activeUserScope() ?? '';
  }

  static Future<TrackLanguageChoice?> read(
    MediaItem metadata, {
    String? serverAccountId,
    ExternalIds? seriesIds,
  }) async {
    try {
      final settings = await SettingsService.getInstance();
      final stored = settings.read(SettingsService.trackLanguagePreferences);
      final found = _stored(stored, await _scope(), metadata, serverAccountId: serverAccountId, seriesIds: seriesIds);
      return found.explicit ?? found.cached;
    } catch (e) {
      appLogger.w('Failed to read remembered track languages', error: e);
      return null;
    }
  }

  static Future<void> saveAudio(
    MediaItem metadata, {
    String? language,
    String? title,
    String? serverAccountId,
    ExternalIds? seriesIds,
    bool ownOnly = false,
    bool Function()? isCurrent,
  }) => _update(
    metadata,
    (current, now, provenance) =>
        current.copyWithAudio(language: language, title: title, provenance: provenance, updatedAt: now),
    isCurrent: isCurrent,
    serverAccountId: serverAccountId,
    seriesIds: seriesIds,
    ownOnly: ownOnly,
  );

  static Future<void> saveSubtitle(
    MediaItem metadata, {
    String? language,
    String? title,
    bool forced = false,
    bool off = false,
    bool Function()? isCurrent,
    String? serverAccountId,
    ExternalIds? seriesIds,
    bool ownOnly = false,
  }) => _update(
    metadata,
    (current, now, provenance) => current.copyWithSubtitle(
      language: language,
      title: title,
      forced: forced,
      off: off,
      provenance: provenance,
      updatedAt: now,
    ),
    isCurrent: isCurrent,
    serverAccountId: serverAccountId,
    seriesIds: seriesIds,
    ownOnly: ownOnly,
  );

  /// Keeps the effective remote choice manageable without promoting a
  /// fetched answer into explicit local intent or mirroring it back.
  static Future<void> cacheServerChoice(
    MediaItem metadata,
    TrackLanguageChoice? choice, {
    String? serverAccountId,
    bool Function()? isCurrent,
  }) => _locked(() async {
    final settings = await SettingsService.getInstance();
    final scope = await _scope();
    if (!(isCurrent?.call() ?? true)) return;
    final key = '$scope|${_accountKey(metadata, serverAccountId)}';
    final stored = settings.read(SettingsService.trackLanguagePreferences);
    final current = stored[key];
    for (final candidate in _candidateKeys(metadata, serverAccountId: serverAccountId)) {
      final explicit = stored['$scope|$candidate'];
      if (explicit != null &&
          !explicit.isEmpty &&
          !explicit.fromServer &&
          (serverAccountId == null ||
              explicit.provenance?.serverAccountId == null ||
              explicit.provenance?.serverAccountId == serverAccountId))
        return;
    }
    final next = Map<String, TrackLanguageChoice>.from(stored);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (choice == null || choice.isEmpty) {
      if (current?.fromServer != true) return;
      _remove(next, key, now, fromServer: true);
    } else {
      final remote = choice.provenance;
      next[key] = TrackLanguageChoice(
        audioLanguage: choice.audioLanguage,
        subtitleLanguage: choice.subtitleLanguage,
        subtitlesOff: choice.subtitlesOff,
        subtitleForced: choice.subtitleForced,
        updatedAt: now,
        fromServer: true,
        provenance: TrackChoiceProvenance(
          title: metadata.grandparentTitle ?? metadata.title,
          posterPath: metadata.grandparentThumbPath ?? metadata.thumbPath,
          serverId: metadata.serverId,
          backend: metadata.backend,
          serverItemId: remote?.serverItemId ?? serverSeriesKeyFor(metadata),
          serverAccountId: serverAccountId ?? remote?.serverAccountId,
        ),
      );
    }
    if (!(isCurrent?.call() ?? true) || await _scope() != scope) return;
    await settings.write(SettingsService.trackLanguagePreferences, _capped(next));
  });

  /// Brings this server's own entry and the shared one in line once the
  /// show's numbers are known, so neither a read nor a write has to wait for
  /// them. The newer of the two wins:
  ///
  /// - the own entry is newer or stands alone: it is written under the numbers,
  ///   which is how a choice made before the numbers were known gets shared;
  /// - the shared entry is newer: this server takes it over under its own key,
  ///   so the next start finds it without asking for the numbers.
  ///
  /// Per field, not per entry: audio and subtitles share one entry, so what
  /// only the older one holds is kept.
  ///
  /// [takeOver] false shares only. [serverChoice] is what a server that keeps
  /// the choice itself answered: those fields stay the server's.
  ///
  /// True when this server's own entry changed, which is when a selection
  /// already applied may be out of date. Never creates a choice: with nothing
  /// stored, or with "Onthoud keuzes per serie" off, nothing happens.
  ///
  /// ponytail: a series cleared on this device while another device still
  /// holds an unsynced own entry gets that entry shared again when it syncs
  /// in. The map's own merge decides by stamp; a removal is not kept apart.
  static Future<bool> alignShared(
    MediaItem metadata,
    ExternalIds? seriesIds, {
    String? serverAccountId,
    bool Function()? isCurrent,
    bool takeOver = true,
    TrackLanguageChoice? serverChoice,
  }) async {
    final numbers = sharedSeriesKeysFor(metadata, seriesIds);
    if (numbers.isEmpty || isOpenedFile(metadata)) return false;
    var changed = false;
    await _locked(() async {
      try {
        final settings = await SettingsService.getInstance();
        if (!(await PleyaProfileLanguagePreferenceStore.read()).rememberPerSeries) return;
        final scope = await _scope();
        if (!(isCurrent?.call() ?? true)) return;
        final stored = settings.read(SettingsService.trackLanguagePreferences);
        final found = _stored(stored, scope, metadata, serverAccountId: serverAccountId, seriesIds: seriesIds);
        final own = found.own;
        final shared = found.shared;
        if (own == null && shared == null) return;
        final sharedLeads = shared != null && (own == null || shared.updatedAt >= own.updatedAt);
        // Per field: the newer entry wins, and what only the other one holds
        // stays.
        final merged = sharedLeads ? _filled(shared, own) : _filled(own!, shared);
        final now = DateTime.now().millisecondsSinceEpoch;
        final next = Map<String, TrackLanguageChoice>.from(stored);
        final ownKey = '$scope|${_accountKey(metadata, serverAccountId)}';

        TrackLanguageChoice? taken;
        if (takeOver && (own == null || !_sameWrite(merged, own))) {
          // A server that keeps the choice itself has the last word on what
          // it holds: it gives no stamp, so nothing here is provably newer.
          // Only what it does not hold, or what this device already chose
          // over it, is taken from the other copy.
          final audio = !(serverChoice?.hasAudio ?? false) || (own?.hasAudio ?? false);
          final subtitle = !(serverChoice?.hasSubtitle ?? false) || (own?.hasSubtitle ?? false);
          final made = merged.provenance;
          final mine = TrackLanguageChoice(
            audioLanguage: audio ? merged.audioLanguage : null,
            audioTitle: audio ? merged.audioTitle : null,
            subtitleLanguage: subtitle ? merged.subtitleLanguage : null,
            subtitleTitle: subtitle ? merged.subtitleTitle : null,
            subtitleForced: subtitle && merged.subtitleForced,
            subtitlesOff: subtitle && merged.subtitlesOff,
            updatedAt: merged.updatedAt,
            // Under this server's name, so its account filter reads it. The
            // stamp and the choice stay, which is what makes it the same write.
            provenance: TrackChoiceProvenance(
              title: metadata.grandparentTitle ?? metadata.title,
              posterPath: metadata.grandparentThumbPath ?? metadata.thumbPath,
              serverId: metadata.serverId,
              backend: metadata.backend,
              serverItemId: serverSeriesKeyFor(metadata),
              serverAccountId: serverAccountId,
              seasonNumber: sharedLeads ? made?.seasonNumber : own?.provenance?.seasonNumber,
              episodeNumber: sharedLeads ? made?.episodeNumber : own?.provenance?.episodeNumber,
              deviceName: sharedLeads ? made?.deviceName : own?.provenance?.deviceName,
            ),
          );
          if (!mine.isEmpty && (own == null || !_sameWrite(mine, own))) taken = mine;
        }
        final behind = [
          for (final number in numbers)
            if (stored['$scope|$number'] case final entry? when !entry.isEmpty && _sameWrite(entry, merged))
              null
            else
              '$scope|$number',
        ].nonNulls.toList();
        if (taken == null && behind.isEmpty) return;
        // What stood under a number is replaced, so the copies of it move
        // along with what still holds, unless it was another show's.
        for (final key in behind) {
          final replaced = stored[key];
          if (replaced == null || replaced.isEmpty || replaced.fromServer) continue;
          if (_contradicts(stored, scope, key.substring(scope.length + 1), replaced, numbers)) continue;
          _carryOver(next, stored, scope, replaced, merged, now);
        }
        if (taken != null) {
          if (own != null) _removeWrite(next, stored, scope, own, now);
          for (final candidate in _candidateKeys(metadata, serverAccountId: serverAccountId)) {
            final priorAccount = stored['$scope|$candidate']?.provenance?.serverAccountId;
            if (serverAccountId == null || priorAccount == null || priorAccount == serverAccountId) {
              _remove(next, '$scope|$candidate', now);
            }
          }
          next[ownKey] = taken;
        }
        // Nothing taken, and the numbers get more than this server chose:
        // its entry moves to the same stamp, so it stays part of that choice.
        if (taken == null && own != null && !sharedLeads && behind.isNotEmpty && merged.updatedAt != own.updatedAt) {
          _carryOver(next, stored, scope, own, merged, now);
        }
        for (final key in behind) {
          next[key] = _forNumber(merged);
        }
        if (!(isCurrent?.call() ?? true) || await _scope() != scope) return;
        await settings.write(SettingsService.trackLanguagePreferences, _capped(next));
        changed = taken != null;
      } catch (e) {
        appLogger.w('Failed to align the shared track languages', error: e);
      }
    });
    return changed;
  }

  /// Drop this title's series preference entirely — the "Gebruik globale
  /// voorkeur" action of mockup 31 B.
  ///
  /// Removes the entry under *every* key this item resolves to, the legacy
  /// server key included: leaving one behind would let it be read back the
  /// moment the logical key is gone, and an emptied-but-present entry would
  /// block the global layer just as effectively as a full one.
  ///
  /// Not gated on [SettingsService.rememberTrackSelections]. Turning the
  /// switch off stops new overrides from appearing; it must never stop the
  /// viewer from removing one that already exists.
  static Future<void> clear(MediaItem metadata, {ExternalIds? seriesIds}) {
    return _locked(() async {
      try {
        final settings = await SettingsService.getInstance();
        final scope = await _scope();
        final stored = settings.read(SettingsService.trackLanguagePreferences);
        final next = Map<String, TrackLanguageChoice>.from(stored);
        final now = DateTime.now().millisecondsSinceEpoch;
        var removed = false;
        for (final key in [..._candidateKeys(metadata), ...sharedSeriesKeysFor(metadata, seriesIds)]) {
          final entry = stored['$scope|$key'];
          if (entry == null || entry.isEmpty) continue;
          removed = true;
          _remove(next, '$scope|$key', now);
          // The copy on another server is the same choice. Left behind, it
          // would be shared again the next time that server plays.
          if (entry.fromServer) continue;
          for (final member in _choiceKeys(stored, scope, entry)) {
            _remove(next, member, now);
          }
        }
        if (!removed) return;
        await settings.write(SettingsService.trackLanguagePreferences, _capped(next));
      } catch (e) {
        appLogger.w('Failed to clear the remembered track languages', error: e);
      }
    });
  }

  /// Drop the entry stored under one exact key — what the management page of
  /// mockup 31 A acts on.
  ///
  /// The page lists keys, not items: an entry may belong to a series on a
  /// server this device no longer has, and rebuilding a [MediaItem] just to
  /// reach [clear] would make exactly those rows unremovable. Same rule as
  /// [clear] otherwise: not gated on the remember switch, because turning it
  /// off must never stop a viewer from removing an override that exists.
  static Future<void> clearKey(String seriesKey, {Future<void> Function()? clearRemote}) {
    return _locked(() async {
      final originalScope = await _scope();
      await clearRemote?.call();
      if (await _scope() != originalScope) return;
      try {
        final settings = await SettingsService.getInstance();
        final scope = await _scope();
        final stored = settings.read(SettingsService.trackLanguagePreferences);
        final target = stored['$scope|$seriesKey'];
        if (target == null || target.isEmpty) return;
        final next = Map<String, TrackLanguageChoice>.from(stored);
        final now = DateTime.now().millisecondsSinceEpoch;
        _remove(next, '$scope|$seriesKey', now);
        // The row stands for every entry of this choice: the shared ones and
        // the copy on another server. Left behind, one would be read back on
        // the next episode and the removal would have done nothing.
        if (!target.fromServer) {
          for (final member in _choiceKeys(stored, scope, target)) {
            _remove(next, member, now);
          }
        }
        await settings.write(SettingsService.trackLanguagePreferences, _capped(next));
      } catch (e) {
        appLogger.w('Failed to clear a remembered track language', error: e);
      }
    });
  }

  /// Every series preference belonging to the active profile, newest first —
  /// what the Serievoorkeuren column of mockup 31 A lists.
  static Future<List<({String key, TrackLanguageChoice choice})>> readAllForActiveScope() async {
    try {
      final settings = await SettingsService.getInstance();
      final scope = await _scope();
      final prefix = '$scope|';
      final all = <({String key, TrackLanguageChoice choice})>[
        for (final entry in settings.read(SettingsService.trackLanguagePreferences).entries)
          if (entry.key.startsWith(prefix) && !entry.value.isEmpty)
            (key: entry.key.substring(prefix.length), choice: entry.value),
      ];
      // One row a series: the shared entries, the copy on another server and
      // the part a server keeps of it hold one choice. A server's own entry
      // names the row; the row shows the whole choice.
      bool leads(({String key, TrackLanguageChoice choice}) a, ({String key, TrackLanguageChoice choice}) b) {
        final aShared = _isSharedKey(a.key);
        if (aShared != _isSharedKey(b.key)) return !aShared;
        final aMade = a.choice.provenance?.deviceName != null;
        if (aMade != (b.choice.provenance?.deviceName != null)) return aMade;
        return a.key.compareTo(b.key) < 0;
      }

      int fields(TrackLanguageChoice choice) => (choice.hasAudio ? 1 : 0) + (choice.hasSubtitle ? 1 : 0);
      final stored = settings.read(SettingsService.trackLanguagePreferences);
      final listed = <String>{};
      final entries = <({String key, TrackLanguageChoice choice})>[];
      for (final entry in all) {
        if (entry.choice.fromServer) {
          entries.add(entry);
          continue;
        }
        if (listed.contains(entry.key)) continue;
        final keys = _choiceKeys(stored, scope, entry.choice);
        listed.addAll(keys.map((key) => key.substring(prefix.length)));
        final members = [
          for (final other in all)
            if (keys.contains('$prefix${other.key}')) other,
        ];
        var lead = entry;
        var whole = entry.choice;
        for (final member in members) {
          if (leads(member, lead)) lead = member;
          if (fields(member.choice) > fields(whole)) whole = member.choice;
        }
        entries.add((
          key: lead.key,
          choice: identical(whole, lead.choice)
              ? whole
              : TrackLanguageChoice(
                  audioLanguage: whole.audioLanguage,
                  audioTitle: whole.audioTitle,
                  subtitleLanguage: whole.subtitleLanguage,
                  subtitleTitle: whole.subtitleTitle,
                  subtitleForced: whole.subtitleForced,
                  subtitlesOff: whole.subtitlesOff,
                  provenance: lead.choice.provenance,
                  updatedAt: whole.updatedAt,
                ),
        ));
      }
      entries.sort((a, b) => b.choice.updatedAt.compareTo(a.choice.updatedAt));
      return entries;
    } catch (e) {
      appLogger.w('Failed to read the remembered track languages', error: e);
      return const [];
    }
  }

  /// The servers' own entries behind the row of [seriesKey], that row's own
  /// included: clearing a row also clears what each of those servers keeps.
  static Future<List<({String key, TrackLanguageChoice choice})>> readGroup(String seriesKey) async {
    try {
      final settings = await SettingsService.getInstance();
      final scope = await _scope();
      final stored = settings.read(SettingsService.trackLanguagePreferences);
      final target = stored['$scope|$seriesKey'];
      if (target == null || target.isEmpty) return const [];
      final keys = target.fromServer ? {'$scope|$seriesKey'} : _choiceKeys(stored, scope, target);
      return [
        for (final key in keys)
          if (!_isSharedKey(key.substring(scope.length + 1)))
            (key: key.substring(scope.length + 1), choice: stored[key]!),
      ];
    } catch (e) {
      appLogger.w('Failed to read the entries of a remembered track language', error: e);
      return const [];
    }
  }

  /// The lock spans the whole transaction, the two leading awaits included:
  /// held any later, both writers would still park on [SettingsService] and
  /// [_storageKey] and then take turns writing a snapshot each had read before
  /// it ever queued.
  static Future<void> _update(
    MediaItem metadata,
    TrackLanguageChoice Function(TrackLanguageChoice current, int now, TrackChoiceProvenance provenance) apply, {
    bool Function()? isCurrent,
    String? serverAccountId,
    ExternalIds? seriesIds,
    bool ownOnly = false,
  }) {
    // An opened file belongs to no series or library, and its key would be
    // the file's path in a value that syncs over iCloud.
    if (isOpenedFile(metadata)) return Future<void>.value();
    return _locked(() async {
      try {
        final settings = await SettingsService.getInstance();
        // The switch belongs to the store, not to its callers. It used to be
        // checked at each write site, which meant every new one had to
        // remember — and a path that forgot (the transcoding source switch did,
        // for months) wrote an override the viewer had asked not to have
        // (DEC-109 lid 3). Its owner is the profile, not a device-wide pref.
        if (!(await PleyaProfileLanguagePreferenceStore.read()).rememberPerSeries) return;

        final scope = await _scope();
        if (!(isCurrent?.call() ?? true)) return;
        final key = '$scope|${_accountKey(metadata, serverAccountId)}';
        final stored = settings.read(SettingsService.trackLanguagePreferences);
        final now = DateTime.now().millisecondsSinceEpoch;

        // Lazy migration: a write is the moment an entry stored under the old
        // per-server key moves to the logical one. Reading it first means the
        // promotion carries the whole choice over, not just the field this
        // write touches, and the old key only goes once the new value is in
        // the same map that is about to be persisted — never a delete that
        // could outlive a failed write.
        final candidates = _candidateKeys(metadata, serverAccountId: serverAccountId);
        // The shared entry counts as the current one when it is newer: a
        // subtitle chosen on the other copy must survive an audio write here.
        //
        // [ownOnly] is for a server that keeps the choice itself: there the
        // write starts from this server's entry alone, so a field the viewer
        // did not choose here stays the server's. The other copy keeps its
        // own entry, and [alignShared] joins the two per field.
        final found = _stored(stored, scope, metadata, serverAccountId: serverAccountId, seriesIds: seriesIds);
        final current = ownOnly ? found.own : found.explicit;

        // An account id belongs to its server: one inherited from an entry
        // another server wrote would name nobody here.
        final inherited = current?.provenance?.serverId == metadata.serverId
            ? current?.provenance?.serverAccountId
            : null;
        final provenance = await _provenanceFor(metadata, serverAccountId: serverAccountId ?? inherited);
        if (!(isCurrent?.call() ?? true)) return;
        final updated = apply(current ?? TrackLanguageChoice(updatedAt: now), now, provenance);

        final next = Map<String, TrackLanguageChoice>.from(stored);
        for (final candidate in candidates) {
          final priorAccount = stored['$scope|$candidate']?.provenance?.serverAccountId;
          if ('$scope|$candidate' != key &&
              (serverAccountId == null || priorAccount == null || priorAccount == serverAccountId)) {
            _remove(next, '$scope|$candidate', now);
          }
        }
        // The choice this one replaces goes everywhere it stood, the copy on
        // another server included: that server takes the new one over from
        // the shared entry the next time it plays.
        final shared = sharedSeriesKeysFor(metadata, seriesIds);
        if (shared.isNotEmpty && current != null) _removeWrite(next, stored, scope, current, now);
        // Written under the server's own key, as always, and under each of the
        // show's numbers, where the other copy of the series finds it. Each,
        // because the other server may know only one of them.
        // Under the numbers the write keeps what only the shared entry held:
        // with [ownOnly] it started from this server's entry alone, and the
        // field the viewer did not choose here is still the other copy's.
        final forNumbers = updated.isEmpty ? updated : _filled(updated, found.shared);
        // The entry it replaces there may be another copy's: that copy keeps
        // what still holds, as part of the new choice. A choice made on a
        // server that keeps it itself always carries the other copy along,
        // also when its own entry already held the whole choice.
        final replaced = found.shared;
        if (shared.isNotEmpty &&
            !forNumbers.isEmpty &&
            replaced != null &&
            (ownOnly || !(current != null && _sameWrite(replaced, current)))) {
          _carryOver(next, stored, scope, replaced, forNumbers, now);
        }
        // One stamp for the own entry and the numbers, so the two read as one
        // choice when the numbers hold more.
        final mine = forNumbers.updatedAt == updated.updatedAt ? updated : _restamped(updated, forNumbers.updatedAt);
        for (final target in [key, for (final number in shared) '$scope|$number']) {
          final value = target == key ? mine : forNumbers;
          if (value.isEmpty) {
            _remove(next, target, now);
          } else {
            next[target] = target == key ? value : _forNumber(value);
          }
        }
        if (!(isCurrent?.call() ?? true)) return;
        await settings.write(SettingsService.trackLanguagePreferences, _capped(next));
      } catch (e) {
        appLogger.w('Failed to remember track languages', error: e);
      }
    });
  }

  /// Remove the entry under [key]. For a scope that syncs, the removal has to
  /// reach the other devices, so it becomes a tombstone: an empty choice
  /// stamped [now], which every reader here already skips and the
  /// `profileKeyedMap` merge settles by timestamp like any other entry
  /// (DEC-134). A scope that never leaves this device just loses the key.
  ///
  /// Only a live entry is removed: a key that never held one, or already holds
  /// a tombstone, is left alone, so a removal is stamped once and ages out.
  static void _remove(Map<String, TrackLanguageChoice> entries, String key, int now, {bool fromServer = false}) {
    if (entries[key]?.isEmpty != false) return;
    if (PreferenceSyncScope.isPortableProfileScope(profileScopeOfMapKey(key))) {
      entries[key] = TrackLanguageChoice(updatedAt: now, fromServer: fromServer);
    } else {
      entries.remove(key);
    }
  }

  /// Keeps the [maxEntries] most recently written live entries and as many of
  /// the newest tombstones, and drops tombstones older than
  /// `profileKeyedMapTombstoneLifetime`.
  ///
  /// Tombstones have a budget of their own, so a burst of removals cannot push
  /// out the choices still in use. An evicted entry of a scope that syncs
  /// becomes a tombstone rather than vanishing: the merge is a union, so a key
  /// that simply disappeared here would come back from the store, and the map
  /// would grow to every device's history past the 100 KB ceiling. The
  /// tombstone is stamped one past the evicted entry, not now, so an edit
  /// another device made since still wins.
  static Map<String, TrackLanguageChoice> _capped(Map<String, TrackLanguageChoice> entries) {
    final expiredBefore = DateTime.now().millisecondsSinceEpoch - profileKeyedMapTombstoneLifetime.inMilliseconds;
    final live = entries.entries.where((e) => !e.value.isEmpty).toList()..sort(_newestFirst);
    // The cap counts choices, not entries: one choice stands under a server's
    // own key, under the show's numbers and as the copy on another server, and
    // counting those apart would push out choices the viewer still has. Room
    // is what the cap protects, so the bytes have a budget of their own.
    final choices = <String>{};
    var bytes = 0;
    final kept = <MapEntry<String, TrackLanguageChoice>>[];
    final evicted = <MapEntry<String, TrackLanguageChoice>>[];
    for (final e in live) {
      final choice = _choiceId(e);
      final known = choices.contains(choice);
      final weight = _wireWeight(e);
      if ((!known && choices.length >= maxEntries) || bytes + weight > maxLiveBytes) {
        evicted.add(e);
        continue;
      }
      choices.add(choice);
      bytes += weight;
      kept.add(e);
    }
    // ponytail: a tombstone past the budget goes before its lifetime is up, so a
    // device offline since that removal can bring the entry back, exactly as
    // after expiry.
    final tombstones = <String, TrackLanguageChoice>{
      for (final e in evicted)
        if (PreferenceSyncScope.isPortableProfileScope(profileScopeOfMapKey(e.key)))
          e.key: TrackLanguageChoice(updatedAt: e.value.updatedAt + 1, fromServer: e.value.fromServer),
      for (final e in entries.entries)
        if (e.value.isEmpty && e.value.updatedAt >= expiredBefore) e.key: e.value,
    }.entries.toList()..sort(_newestFirst);
    return {for (final e in kept) e.key: e.value, for (final e in tombstones.take(maxEntries)) e.key: e.value};
  }

  /// What [_capped] counts as one choice: the same write under a server's own
  /// key, under the show's numbers and as the copy on another server is one.
  static String _choiceId(MapEntry<String, TrackLanguageChoice> e) {
    final v = e.value;
    return '${profileScopeOfMapKey(e.key)}|${v.updatedAt}|${v.fromServer}|${v.audioLanguage}|${v.subtitleLanguage}|'
        '${v.subtitlesOff}|${v.subtitleForced}';
  }

  /// Room [isFull] keeps free for one more entry: a live entry costs up to
  /// about 490 bytes on the wire (kvs_footprint_test).
  static const int _oneEntryBytes = 512;

  /// True when [_capped] has no room left, so the next new choice pushes the
  /// oldest one out. What the page under Taal en ondertitels says below its
  /// list (V44). The cap is one for the whole map, every profile together.
  static Future<bool> isFull() async {
    try {
      final settings = await SettingsService.getInstance();
      return fullForTesting(settings.read(SettingsService.trackLanguagePreferences));
    } catch (e) {
      appLogger.w('Failed to measure the remembered track languages', error: e);
      return false;
    }
  }

  /// [isFull] over a given map.
  @visibleForTesting
  static bool fullForTesting(Map<String, TrackLanguageChoice> entries) {
    final choices = <String>{};
    var bytes = 0;
    for (final e in entries.entries) {
      if (e.value.isEmpty) continue;
      choices.add(_choiceId(e));
      bytes += _wireWeight(e);
    }
    return choices.length >= maxEntries || bytes + _oneEntryBytes > maxLiveBytes;
  }

  /// What the live entries may take of the 100 KB an iCloud value holds, as
  /// [_wireWeight] counts it. The worst case before choices were shared, the
  /// cap of entries with long titles and full provenance, fits; the tombstones
  /// and the envelope come on top.
  @visibleForTesting
  static const int maxLiveBytes = 52 * 1024;

  /// The entry as it travels: JSON inside JSON, so every quote is escaped once
  /// more.
  static int _wireWeight(MapEntry<String, TrackLanguageChoice> e) =>
      utf8.encode(jsonEncode(jsonEncode({e.key: e.value.toJson()}))).length;

  /// [_capped] for a test that measures what the map costs at its limits.
  @visibleForTesting
  static Map<String, TrackLanguageChoice> cappedForTesting(Map<String, TrackLanguageChoice> entries) =>
      _capped(entries);

  /// Newest first, ties by key, so every device keeps the same entries.
  static int _newestFirst(MapEntry<String, TrackLanguageChoice> a, MapEntry<String, TrackLanguageChoice> b) {
    final byTime = b.value.updatedAt.compareTo(a.value.updatedAt);
    return byTime != 0 ? byTime : a.key.compareTo(b.key);
  }

  /// The sync family for this map: `profileKeyedMap`, with [_capped] run over
  /// every union, inbound and outbound.
  ///
  /// Each device caps its own writes, but the union of two capped maps holds
  /// up to twice the cap. A device that only receives would keep that union
  /// and push it back, over the store's ceiling, until its own next write; a
  /// push that races the remote event would send it. The cap stays out of the
  /// shared merge, which also serves the profile language map.
  static PreferenceMergeFamily mergeFamily() {
    final shared = buildProfileKeyedMapFamily();
    return PreferenceMergeFamily(
      name: PreferenceMergeFamilies.trackLanguageMap,
      inbound: (local, remote) => _mergeIntentBeforeCache(local, remote, shared.inbound),
      outbound: (local, remote) => _mergeIntentBeforeCache(local, remote, shared.outbound!),
      removed: shared.removed,
      adoptStore: (local, remote) => _cappedRaw(shared.adoptStore!(local, remote)),
    );
  }

  // A later read is not a later user action, including cached deletions.
  static Object? _mergeIntentBeforeCache(Object? local, Object? remote, PreferenceValueMerge merge) {
    final mine = decodeStringMap(local);
    final theirs = decodeStringMap(remote);
    if (mine == null || theirs == null) return _cappedRaw(merge(local, remote));
    for (final key in mine.keys.toList()) {
      if (!PreferenceSyncScope.isPortableProfileScope(profileScopeOfMapKey(key))) continue;
      final a = mine[key];
      final b = theirs[key];
      if (a is! Map || b is! Map || (a['sr'] == true) == (b['sr'] == true)) continue;
      if (a['sr'] == true) {
        mine[key] = b;
      } else {
        theirs[key] = a;
      }
    }
    return _cappedRaw(merge(json.encode(mine), json.encode(theirs)));
  }

  /// [_capped] over a stored JSON value. A value this store cannot decode is
  /// passed through untouched: capping is housekeeping, not a reason to fail
  /// the apply.
  static Object? _cappedRaw(Object? raw) {
    if (raw is! String) return raw;
    final pref = SettingsService.trackLanguagePreferences;
    try {
      return pref.encode(_capped(pref.decode(json.decode(raw))));
    } catch (_) {
      return raw;
    }
  }
}
