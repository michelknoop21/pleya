import '../media/media_identity.dart';
import '../providers/discover_refresh_policy.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/strings.g.dart';

import '../connection/connection.dart';
import '../media/download_resolution.dart';
import '../media/episode_collection.dart';
import '../media/ids.dart';
import '../media/library_filter_result.dart';
import '../media/library_first_character.dart';
import '../media/library_query.dart';
import '../media/live_tv_dvr_support.dart';
import '../media/live_tv_support.dart';
import '../media/media_backend.dart';
import '../media/media_file_info.dart';
import '../media/media_hub.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/media_library.dart';
import '../media/media_part.dart';
import '../media/media_playlist.dart';
import '../media/media_server_client.dart';
import '../media/media_sort.dart';
import '../media/media_source_info.dart';
import '../media/media_version.dart';
import '../media/noop_live_tv_support.dart';
import '../media/playback_report_metadata.dart';
import '../media/server_capabilities.dart';
import '../services/api_cache.dart';
import '../services/playback_initialization_types.dart';
import '../services/saf_storage_service.dart';
import '../services/secure_folder_service.dart';
import '../utils/app_logger.dart';
import '../utils/external_ids.dart';
import '../utils/global_key_utils.dart';
import 'local_server_match_service.dart';
import 'server_matchable_client.dart';
import '../utils/media_server_http_client.dart' show AbortController;
import '../utils/watch_state_notifier.dart';
import '../services/scrub_preview_source.dart';
import 'package:saf_util/saf_util_platform_interface.dart';

/// Video file extensions recognised by the local scanner.
const _videoExtensions = {
  '.mkv',
  '.mp4',
  '.avi',
  '.mov',
  '.webm',
  '.m4v',
  '.ts',
  '.m2ts',
  '.wmv',
  '.flv',
  '.mpg',
  '.mpeg',
  '.vob',
  '.3gp',
  '.ogv',
  // Disc image. Handed to libbluray as a device at playback time rather than
  // demuxed as a stream — see lib/mpv/disc_source.dart.
  '.iso',
};

/// Folder names that mark an unpacked disc. A folder holding one of these is a
/// single playable item, not a folder to descend into: `.m2ts` is a recognised
/// video extension, so an unpacked Blu-ray would otherwise scan as a few
/// hundred stream files. This is exactly how they sit on a NAS.
const _discStructureFolders = {'BDMV', 'VIDEO_TS'};

bool _isDiscFolderListing(List<SafDocumentFile> children) =>
    children.any((c) => c.isDir && _discStructureFolders.contains(c.name.toUpperCase()));

/// Regex to extract title + year from movie filenames like "Movie Name (2024).mkv"
/// or "Movie.Name.2024.mkv". Greedy match up to the last 4-digit year in parens.
final _moviePattern = RegExp(r'^(.+?)[\s._]*\((\d{4})\)|^(.+?)[\s._]+(\d{4})\b');

/// Regex to extract SxxExx from episode filenames.
final _episodePattern = RegExp(r'[Ss](\d{1,2})[Ee](\d{1,3})');

/// Season+episode markers for loose (flat) episode files, most-specific first.
/// Handles `S01E06`, `s1e6`, `se1.ep6`, `season 1 episode 6` and `1x06`. The
/// capture groups are (season, episode); the show title is the text before the
/// match. Anchored to a separator/start so a show name like "Roos" (has an 's')
/// can't be mistaken for a season marker.
final _looseEpisodePatterns = <RegExp>[
  RegExp(r's(?:eason)?e?[\s._-]?(\d{1,2})[\s._-]*(?:ep?|episode)[\s._-]?(\d{1,3})', caseSensitive: false),
  RegExp(r'(?:^|[\s._-])(\d{1,2})x(\d{1,3})(?:[\s._-]|$)', caseSensitive: false),
];

/// A loose episode file parsed from its filename.
typedef LooseEpisode = ({String showTitle, int season, int episode});

/// A [MediaServerClient] that scans a local directory tree as a media library.
///
/// Implements the full [MediaServerClient] surface so the local folder source
/// appears alongside Plex/Jellyfin servers in all browsing, search, and
/// playback flows. Metadata is parsed from folder structure and filenames —
/// no posters, cast, or server-side metadata.
class LocalFolderClient implements ServerMatchableClient, MediaServerClient {
  final LocalFolderConnection connection;

  /// In-memory scan cache: file URI → MediaItem.
  final Map<String, MediaItem> _itemCache = {};

  /// Set by [invalidateScanCache]; the scan in flight, so concurrent readers
  /// share one pass; and the ids that pass has seen, to drop removed files.
  bool _scanStale = false;

  /// After a rescan that could not read everything, the next automatic try
  /// waits until this moment; until then every reader gets the last good
  /// catalog. [invalidateScanCache] skips the wait.
  DateTime? _retryIncompleteAt;

  bool get _needsRescan {
    if (_scanStale) return true;
    final retryAt = _retryIncompleteAt;
    return retryAt != null && !_now().isBefore(retryAt);
  }

  /// A rescan that failed or missed a folder keeps the old items and asks
  /// for one more try after the return threshold, never on every read.
  void _retryIncompleteLater() => _retryIncompleteAt = _now().add(kHomeRefreshOnReturn);

  final DateTime Function() _now;

  /// Folder scans run so far, for tests that bound how often a read rescans.
  @visibleForTesting
  int debugScanCount = 0;
  Future<List<MediaItem>>? _scanInFlight;
  Set<String>? _scanSeen;

  /// A subfolder could not be listed during this scan. Its items are then
  /// unknown, not gone, so a rescan keeps them and stays stale for a retry.
  bool _scanIncomplete = false;

  /// An incomplete listing must never certify removals in a durable snapshot.
  bool get hasIncompleteScan => _scanIncomplete || (lastScanError != null && !lastScanError!.startsWith('empty:'));

  /// Lists a folder below the root, recording an unreadable one.
  Future<List<SafDocumentFile>?> _listSubfolder(String uri) async {
    final children = await SafStorageService.instance.list(uri);
    if (children == null) _scanIncomplete = true;
    return children;
  }

  /// In-memory library list (one library per configured root).
  late final List<MediaLibrary> _libraries;

  /// Why the last scan produced nothing (native list error or unreadable
  /// root) — shown in the library empty-state so failures aren't silent.
  String? lastScanError;

  /// Watch state persisted to SharedPreferences as JSON map.
  final Map<String, bool> _watchedState = {};
  final Map<String, int> _progressState = {};
  bool _watchStateLoaded = false;

  @override
  final ApiCache cache;

  LocalFolderClient({required this.connection, required this.cache, DateTime Function()? now})
    : _now = now ?? DateTime.now {
    _libraries = [
      MediaLibrary(
        id: connection.id,
        backend: MediaBackend.local,
        title: connection.displayName,
        kind: connection.libraryType == 'movies'
            ? MediaKind.movie
            : connection.libraryType == 'tvshows'
            ? MediaKind.show
            : MediaKind.unknown,
        serverId: connection.id,
        serverName: connection.displayName,
      ),
    ];
  }

  static const _watchedKeyPrefix = 'local_watched_';
  static const _progressKeyPrefix = 'local_progress_';

  String get _watchedPrefsKey => '$_watchedKeyPrefix${connection.id}';
  String get _progressPrefsKey => '$_progressKeyPrefix${connection.id}';

  Future<void> _loadWatchState() async {
    if (_watchStateLoaded) return;
    _watchStateLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final watchedJson = prefs.getString(_watchedPrefsKey);
      if (watchedJson != null) {
        final decoded = jsonDecode(watchedJson) as Map<String, dynamic>;
        _watchedState.addAll(decoded.map((k, v) => MapEntry(k, v as bool)));
      }
      final progressJson = prefs.getString(_progressPrefsKey);
      if (progressJson != null) {
        final decoded = jsonDecode(progressJson) as Map<String, dynamic>;
        _progressState.addAll(decoded.map((k, v) => MapEntry(k, v as int)));
      }
    } catch (e) {
      appLogger.w('LocalFolderClient: failed to load watch state', error: e);
    }
  }

  Future<void> _persistWatchState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_watchedPrefsKey, jsonEncode(_watchedState));
      await prefs.setString(_progressPrefsKey, jsonEncode(_progressState));
    } catch (e) {
      appLogger.w('LocalFolderClient: failed to persist watch state', error: e);
    }
  }

  @override
  ServerId get serverId => ServerId(connection.id);

  @override
  String? get serverName => connection.displayName;

  @override
  MediaBackend get backend => MediaBackend.local;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.local;

  @override
  bool get isOfflineMode => false;

  @override
  setOfflineMode(bool offline) {}

  @override
  void close() {
    _itemCache.clear();
    _watchedState.clear();
    _progressState.clear();
  }

  @override
  Future<HealthStatus> checkHealth() async => HealthStatus.online;

  @override
  Future<bool> isHealthy() async => true;

  @override
  Future<String?> getMachineIdentifier() async => connection.id;

  @override
  double get watchedThreshold => 0.9;

  @override
  bool get marksWatchedOnPlaybackStopped => false;

  @override
  Map<String, String> get streamHeaders => const {};

  @override
  LiveTvSupport get liveTv => const NoopLiveTvSupport();

  @override
  LiveTvDvrSupport? get liveTvDvr => null;

  // ---------------------------------------------------------------------------
  // Library browsing
  // ---------------------------------------------------------------------------

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => List.unmodifiable(_libraries);

  @override
  Future<LibraryPage<MediaItem>> fetchLibraryContent(String libraryId, LibraryQuery query) async {
    return fetchLibraryPagedContent(libraryId, query: query);
  }

  @override
  Future<LibraryPage<MediaItem>> fetchLibraryPagedContent(
    String libraryId, {
    required LibraryQuery query,
    MediaKind? libraryKind,
    AbortController? abort,
  }) async {
    final items = await _scanLibrary(libraryId);
    final filtered = _applyFilters(items, query);
    final sorted = _applySort(filtered, query);
    final total = sorted.length;
    final offset = query.offset.clamp(0, total > 0 ? total : 1);
    final limit = query.limit;
    final paged = sorted.skip(offset).take(limit).toList();
    return LibraryPage(items: paged, totalCount: total, offset: offset);
  }

  @override
  Future<LibraryFilterResult> fetchLibraryFiltersWithValues(String libraryId) async {
    return LibraryFilterResult.empty;
  }

  @override
  Future<List<MediaSort>> fetchSortOptions(String libraryId, {String? libraryType}) async => [];

  @override
  Future<List<LibraryFirstCharacter>> fetchFirstCharacters(String libraryId, {Map<String, String>? filters}) async {
    return [];
  }

  /// Marks the scan as out of date: the next read that needs the catalog
  /// rescans the folder. The old items stay readable meanwhile, so a title
  /// that is playing or open never disappears mid-rescan.
  void invalidateScanCache() => _scanStale = true;

  /// [invalidateScanCache] for every local-folder client among [clients].
  static void invalidateAllScans(Iterable<MediaServerClient> clients) {
    for (final client in clients.whereType<LocalFolderClient>()) {
      client.invalidateScanCache();
    }
  }

  @override
  Future<void> refreshLibraryMetadata(String libraryId) async {
    _itemCache.clear();
  }

  // ---------------------------------------------------------------------------
  // Item fetching
  // ---------------------------------------------------------------------------

  @override
  Future<MediaItem?> fetchItem(String id) async {
    return _itemCache[id];
  }

  @override
  Future<({MediaItem? item, MediaItem? onDeckEpisode})> fetchItemWithOnDeck(String id) async {
    final item = _itemCache[id];
    return (item: item, onDeckEpisode: null);
  }

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async {
    final children = _itemCache.values.where((item) => item.parentId == parentId).toList();
    // The scan caches files in directory-listing order; sort so seasons and
    // episodes read in watch order (Plex/Jellyfin get this from the server).
    sortEpisodesByWatchOrder(children);
    return children;
  }

  @override
  Future<List<MediaItem>> fetchLibraryFolders(
    String libraryId, {
    void Function(List<MediaItem> itemsSoFar)? onPage,
  }) async {
    final items = await _scanLibrary(libraryId);
    final folders = items.where((item) => item.kind == MediaKind.folder || item.kind == MediaKind.show).toList();
    onPage?.call(folders);
    return folders;
  }

  @override
  Future<List<MediaItem>> fetchFolderChildren(
    MediaItem folder, {
    String? libraryId,
    String? libraryTitle,
    void Function(List<MediaItem> itemsSoFar)? onPage,
  }) async {
    return fetchChildren(folder.id);
  }

  @override
  Future<LibraryPage<MediaItem>> fetchChildrenPage(
    String parentId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    final children = await fetchChildren(parentId);
    final offset = start ?? 0;
    final limit = size ?? 50;
    final paged = children.skip(offset).take(limit).toList();
    return LibraryPage(items: paged, totalCount: children.length, offset: offset);
  }

  @override
  Future<LibraryPage<MediaItem>> fetchPlayableDescendantsPage(
    String parentId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    return fetchChildrenPage(parentId, start: start, size: size, abort: abort);
  }

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async {
    final children = await fetchChildren(parentId);
    return children.where((item) => item.kind.isPlayable).toList();
  }

  @override
  Future<List<MediaItem>?> fetchClientSideEpisodeQueue(String seriesId) async {
    final episodes = _itemCache.values
        .where((item) => item.kind == MediaKind.episode && item.grandparentId == seriesId)
        .toList();
    // Numeric season→episode order; a string sort put "1:10" before "1:5".
    sortEpisodesByWatchOrder(episodes);
    return episodes;
  }

  // ---------------------------------------------------------------------------
  // Search & hubs
  // ---------------------------------------------------------------------------

  @override
  Future<List<MediaItem>> searchItems(String query, {int limit = 100}) async {
    final q = query.toLowerCase();
    final results = _itemCache.values
        .where((item) => (item.title ?? '').toLowerCase().contains(q))
        .take(limit)
        .toList();
    return results;
  }

  // ponytail: no series-level index here; the shows row just skips this backend.
  @override
  Future<List<MediaItem>> fetchRecentlyAddedShows({int limit = 50, Set<String>? hiddenLibraryKeys}) async => const [];

  @override
  Future<List<MediaItem>> fetchRecentlyAdded({int limit = 50}) async {
    if (_needsRescan || _scanInFlight != null) await _scanLibrary(connection.id);
    final all = _itemCache.values
        .where((item) => item.kind == MediaKind.movie || item.kind == MediaKind.episode)
        .toList();
    all.sort((a, b) => (b.addedAt ?? 0).compareTo(a.addedAt ?? 0));
    return all.take(limit).toList();
  }

  @override
  Future<List<MediaItem>> fetchContinueWatching({int? count = 20}) async {
    await _loadWatchState();
    final result = <MediaItem>[];
    for (final item in _itemCache.values) {
      if (item.kind != MediaKind.movie && item.kind != MediaKind.episode) continue;
      final progress = _progressState[item.globalKey];
      if (progress != null && progress > 0) {
        final watched = _watchedState[item.globalKey] ?? false;
        if (!watched) {
          result.add(item.copyWith(viewOffsetMs: progress));
        }
      }
      if (result.length >= (count ?? 20)) break;
    }
    return result;
  }

  @override
  Future<List<MediaItem>> fetchRecentlyWatched({int limit = 5}) async {
    return _itemCache.values.where((item) => item.isWatched).take(limit).toList();
  }

  @override
  Future<List<MediaHub>> fetchGlobalHubs({int limit = 20, bool includePlaybackHubs = true}) async {
    final recent = await fetchRecentlyAdded(limit: limit);
    if (recent.isEmpty) return [];
    return [
      MediaHub(
        id: 'local-recent',
        title: 'Recently Added',
        type: 'mixed',
        items: recent,
        more: false,
        serverId: connection.id,
        serverName: connection.displayName,
      ),
    ];
  }

  @override
  Future<List<MediaHub>> fetchLibraryHubs(
    String libraryId, {
    required String libraryName,
    int limit = 20,
    bool includePlaybackHubs = true,
    MediaKind? libraryKind,
  }) async {
    final recent = await fetchRecentlyAdded(limit: limit);
    if (recent.isEmpty) return [];
    return [
      MediaHub(
        id: 'local-lib-recent-$libraryId',
        title: 'Recently Added in $libraryName',
        type: 'mixed',
        items: recent,
        more: false,
        serverId: connection.id,
        serverName: connection.displayName,
        libraryId: libraryId,
      ),
    ];
  }

  @override
  Future<List<MediaHub>> fetchRelatedHubs(String id, {int count = 10}) async => [];

  @override
  Future<List<MediaItem>> fetchExtras(String id) async => [];

  @override
  Future<List<MediaItem>> fetchPersonMedia(String personId) async => [];

  @override
  Future<LibraryPage<MediaItem>> fetchPersonMediaPage(
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => LibraryPage(items: [], totalCount: 0);

  @override
  Future<List<MediaItem>> fetchMoreHubItems(String hubId, {int? limit}) async => [];

  @override
  Future<LibraryPage<MediaItem>> fetchMoreHubItemsPage(
    String hubId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => LibraryPage(items: [], totalCount: 0);

  // ---------------------------------------------------------------------------
  // Watch state & ratings
  // ---------------------------------------------------------------------------

  @override
  Future<void> markWatched(MediaItem item) async {
    await _loadWatchState();
    _watchedState[item.globalKey] = true;
    _updateItemWatchState(item, watched: true);
    await _persistWatchState();
    WatchStateNotifier().notifyWatched(item: item, isNowWatched: true, cacheServerId: connection.id);
  }

  @override
  Future<void> markUnwatched(MediaItem item) async {
    await _loadWatchState();
    _watchedState[item.globalKey] = false;
    _progressState.remove(item.globalKey);
    _updateItemWatchState(item, watched: false);
    await _persistWatchState();
    WatchStateNotifier().notifyWatched(item: item, isNowWatched: false, cacheServerId: connection.id);
  }

  void _updateItemWatchState(MediaItem item, {required bool watched}) {
    final cached = _itemCache[item.id];
    if (cached == null) return;
    final updated = cached.copyWith(viewCount: watched ? 1 : 0);
    _itemCache[item.id] = updated;
  }

  /// Cached catalog items (post-scan). Used by the local↔server sync bridge.
  List<MediaItem> get cachedItems => _itemCache.values.toList();

  /// Overlay artwork/summary from the matched Plex/Jellyfin item so a local
  /// file shows a real poster and description instead of a placeholder. URLs
  /// are already absolute (resolved by the owning server client), so they load
  /// directly. In-memory only — re-applied by the sync bridge after each scan.
  @override
  void applyServerMetadata(
    String itemId, {
    String? thumbUrl,
    String? artUrl,
    String? logoUrl,
    String? summary,
    int? year,
  }) {
    final cached = _itemCache[itemId];
    if (cached == null) return;
    _itemCache[itemId] = cached.copyWith(
      thumbPath: thumbUrl ?? cached.thumbPath,
      artPath: artUrl ?? cached.artPath,
      clearLogoPath: logoUrl ?? cached.clearLogoPath,
      summary: summary ?? cached.summary,
      year: year ?? cached.year,
    );
  }

  /// Apply watch state pulled from the matched Plex/Jellyfin item so continuing
  /// a title on the server updates the local view too. Merges to never lose
  /// newer local progress: progress = max(local, server), watched = OR.
  @override
  Future<void> applyServerWatchState(String itemId, {int? viewOffsetMs, bool? watched}) async {
    await _loadWatchState();
    final key = buildGlobalKey(ServerId(connection.id), itemId);
    var changed = false;
    if (viewOffsetMs != null && viewOffsetMs > (_progressState[key] ?? 0)) {
      _progressState[key] = viewOffsetMs;
      changed = true;
    }
    if (watched == true && _watchedState[key] != true) {
      _watchedState[key] = true;
      changed = true;
    }
    if (!changed) return;

    final cached = _itemCache[itemId];
    if (cached != null) {
      final nowWatched = _watchedState[key] == true;
      _itemCache[itemId] = cached.copyWith(
        viewOffsetMs: _progressState[key],
        viewCount: nowWatched ? 1 : cached.viewCount,
      );
      WatchStateNotifier().notifyWatched(
        item: _itemCache[itemId]!,
        isNowWatched: nowWatched,
        cacheServerId: connection.id,
      );
    }
    await _persistWatchState();
  }

  @override
  Future<void> removeFromContinueWatching(MediaItem item) async {}

  @override
  Future<void> rate(MediaItem item, double rating) async {}

  /// A local folder has no user account to hang a favorite on.
  @override
  Future<void> setFavorite(MediaItem item, bool isFavorite) async {}

  /// No catalogue identity to match against, so this source never counts as
  /// a checked server for watchlist availability.
  @override
  Future<MediaItem?> findByIdentity(MediaIdentity identity) async => null;

  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async => const [];

  @override
  Future<LibraryPage<MediaItem>> fetchFavorites({MediaKind? kind, int offset = 0, int limit = 100}) async {
    return LibraryPage<MediaItem>(items: const [], totalCount: 0, offset: offset);
  }

  // ---------------------------------------------------------------------------
  // Playlists & collections
  // ---------------------------------------------------------------------------

  @override
  Future<List<MediaPlaylist>> fetchPlaylists({String playlistType = 'video', bool? smart}) async => [];

  @override
  Future<LibraryPage<MediaPlaylist>> fetchPlaylistsPage({
    String playlistType = 'video',
    bool? smart,
    int? start,
    int? size,
    AbortController? abort,
  }) async => LibraryPage(items: [], totalCount: 0);

  @override
  Future<MediaPlaylist?> fetchPlaylistMetadata(String id) async => null;

  @override
  Future<List<MediaItem>> fetchPlaylistItems(String id, {int offset = 0, int limit = 100}) async => [];

  @override
  Future<LibraryPage<MediaItem>> fetchPlaylistPage(String id, {int? start, int? size, AbortController? abort}) async =>
      LibraryPage(items: [], totalCount: 0);

  @override
  Future<MediaPlaylist?> createPlaylist({required String title, required List<MediaItem> items}) async => null;

  @override
  Future<bool> addToPlaylist({required String playlistId, required List<MediaItem> items}) async => false;

  @override
  Future<bool> deletePlaylist(MediaPlaylist playlist) async => false;

  @override
  Future<bool> movePlaylistItem({
    required String playlistId,
    required MediaItem item,
    required int newIndex,
    required MediaItem? afterItem,
  }) async => false;

  @override
  Future<bool> removeFromPlaylist({required String playlistId, required MediaItem item}) async => false;

  @override
  Future<List<MediaItem>> fetchCollections(String libraryId) async => [];

  @override
  Future<LibraryPage<MediaItem>> fetchCollectionsPage(
    String libraryId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => LibraryPage(items: [], totalCount: 0);

  @override
  Future<LibraryPage<MediaItem>> fetchCollectionPage(
    String collectionId, {
    int? start,
    int? size,
    AbortController? abort,
    String? libraryId,
    String? libraryTitle,
  }) async => LibraryPage(items: [], totalCount: 0);

  @override
  Future<String?> createCollection({
    required String libraryId,
    required String title,
    required List<MediaItem> items,
    MediaKind? itemKind,
  }) async => null;

  @override
  Future<bool> addToCollection({required String collectionId, required List<MediaItem> items}) async => false;

  @override
  Future<bool> removeFromCollection({required String collectionId, required MediaItem item}) async => false;

  @override
  Future<bool> deleteCollection(MediaItem collection) async => false;

  @override
  Future<bool> deleteMediaItem(MediaItem item) async => false;

  // ---------------------------------------------------------------------------
  // File info & thumbnails
  // ---------------------------------------------------------------------------

  @override
  Future<MediaFileInfo?> getFileInfo(MediaItem item) async {
    return MediaFileInfo(container: _extension(item.id), filePath: item.id);
  }

  @override
  String thumbnailUrl(String? path, {int? width, int? height}) => '';

  @override
  String externalImageUrl(String url, {int? width, int? height}) => url;

  // ---------------------------------------------------------------------------
  // External IDs & playback extras
  // ---------------------------------------------------------------------------

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => const ExternalIds();

  @override
  Future<PlaybackExtras> fetchPlaybackExtras(
    String itemId, {
    String? introPattern,
    String? creditsPattern,
    bool forceChapterFallback = false,
    bool forceRefresh = false,
  }) async => PlaybackExtras(chapters: [], markers: []);

  @override
  Future<PlaybackExtras?> fetchPlaybackExtrasFromCacheOnly(
    String itemId, {
    String? introPattern,
    String? creditsPattern,
    bool forceChapterFallback = false,
  }) async => null;

  @override
  Future<MediaSourceInfo?> fetchCachedMediaSourceInfo(String itemId) async => null;

  @override
  Future<ScrubPreviewSource?> createScrubPreviewSource({
    required MediaItem item,
    required MediaSourceInfo mediaSource,
  }) async => null;

  // ---------------------------------------------------------------------------
  // Playback reporting
  // ---------------------------------------------------------------------------

  @override
  Future<void> reportPlaybackStarted({
    required String itemId,
    required Duration position,
    Duration? duration,
    String? playSessionId,
    String? playMethod,
    String? mediaSourceId,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
  }) async {}

  @override
  Future<void> reportPlaybackProgress({
    required String itemId,
    required Duration position,
    required Duration duration,
    bool isPaused = false,
    String? playSessionId,
    String? playMethod,
    String? mediaSourceId,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
  }) async {
    await _loadWatchState();
    final globalKey = buildGlobalKey(ServerId(connection.id), itemId);
    _progressState[globalKey] = position.inMilliseconds;
    _watchedState[globalKey] = false;
    await _persistWatchState();
    _mirrorProgressToServer(itemId, position, duration);
  }

  @override
  Future<void> reportPlaybackStopped({
    required String itemId,
    required Duration position,
    Duration? duration,
    String? playSessionId,
    String? mediaSourceId,
    PlaybackReportMetadata report = const PlaybackReportMetadata.live(),
  }) async {
    await _loadWatchState();
    final globalKey = buildGlobalKey(ServerId(connection.id), itemId);
    _progressState[globalKey] = position.inMilliseconds;
    if (duration != null && position.inMilliseconds > duration.inMilliseconds * watchedThreshold) {
      _watchedState[globalKey] = true;
    }
    await _persistWatchState();
    _mirrorProgressToServer(itemId, position, duration);
  }

  /// Push this local file's progress onto the matching Plex/Jellyfin item (if
  /// the title is on a connected server), so watching locally keeps the
  /// account's resume point correct. Fire-and-forget; safe no-op when disabled,
  /// offline, or unmatched.
  void _mirrorProgressToServer(String itemId, Duration position, Duration? duration) {
    final bridge = LocalServerSyncBridge.instance;
    final item = _itemCache[itemId];
    if (bridge == null || item == null) return;
    unawaited(
      bridge.pushLocalProgress(item, viewOffsetMs: position.inMilliseconds, durationMs: duration?.inMilliseconds),
    );
  }

  // ---------------------------------------------------------------------------
  // Playback initialization
  // ---------------------------------------------------------------------------

  @override
  Future<PlaybackInitializationResult> getPlaybackInitialization(PlaybackInitializationOptions options) async {
    final item = options.metadata;
    final fileUri = item.id;

    final version = MediaVersion(
      id: fileUri,
      container: _extension(fileUri),
      parts: [
        MediaPart(id: fileUri, streamPath: fileUri, sizeBytes: null, container: _extension(fileUri), streams: const []),
      ],
    );

    final mediaInfo = MediaSourceInfo(
      videoUrl: fileUri,
      mediaSourceId: fileUri,
      audioTracks: const [],
      subtitleTracks: const [],
      chapters: const [],
      trickplayByWidth: null,
    );

    return PlaybackInitializationResult(
      availableVersions: [version],
      videoUrl: fileUri,
      mediaInfo: mediaInfo,
      externalSubtitles: const [],
      isOffline: true,
      isTranscoding: false,
      selectedMediaIndex: 0,
    );
  }

  // ---------------------------------------------------------------------------
  // Download resolution
  // ---------------------------------------------------------------------------

  @override
  Future<DownloadResolution> resolveDownload(MediaItem item, {int mediaIndex = 0}) async {
    return DownloadResolution(videoUrl: item.id, mediaSourceId: item.id);
  }

  @override
  List<DownloadArtworkSpec> resolveDownloadArtwork(MediaItem item) => [];

  @override
  Future<String?> resolveExternalPlaybackUrl(MediaItem item, {int mediaIndex = 0, String? mediaSourceId}) async {
    return item.id;
  }

  // ---------------------------------------------------------------------------
  // Scanning & parsing
  // ---------------------------------------------------------------------------

  /// All scanned items, scanning on first call. Used by Pleya Share hosting
  /// to serialize this source's full catalog for a guest device.
  @override
  Future<List<MediaItem>> scanAllItems() => _scanLibrary(connection.id);

  /// Scan the configured directory and populate [_itemCache].
  Future<List<MediaItem>> _scanLibrary(String libraryId) {
    final inFlight = _scanInFlight;
    if (inFlight != null) return inFlight;
    if (_itemCache.isNotEmpty && !_needsRescan) return Future.value(_itemCache.values.toList());
    final rescan = _needsRescan && _itemCache.isNotEmpty;
    _scanStale = false;
    _retryIncompleteAt = null;
    return _scanInFlight = _runScan(libraryId, rescan: rescan).whenComplete(() => _scanInFlight = null);
  }

  Future<List<MediaItem>> _runScan(String libraryId, {required bool rescan}) async {
    debugScanCount++;
    await _loadWatchState();
    if (rescan) _scanSeen = {};
    _scanIncomplete = false;

    try {
      appLogger.i('LocalFolderClient: scan start for ${connection.displayName} (${connection.libraryType})');
      // iOS/macOS: open the security scope from the stored bookmark first —
      // without it the sandbox denies every read and the library stays empty.
      final rootUri = await SecureFolderService.instance.ensureAccess(connection);
      appLogger.i('LocalFolderClient: root access ok, listing $rootUri');
      final children = await SafStorageService.instance.list(rootUri);
      appLogger.i('LocalFolderClient: listed ${children?.length ?? -1} entries for ${connection.displayName}');
      if (children == null) {
        // Unreadable root: likely a stale/expired security scope. Drop the
        // cached resolve so the next scan re-resolves the bookmark instead of
        // permanently serving an empty library from a dead path.
        lastScanError = SecureFolderService.instance.lastListError ?? 'unreadable: $rootUri';
        SecureFolderService.instance.forget(connection.id);
        // A failed rescan keeps what the last good scan found and tries again.
        if (rescan) return _keepAfterFailedRescan();
        return [];
      }
      lastScanError = children.isEmpty ? 'empty: $rootUri' : null;

      final isMovies = connection.libraryType == 'movies';
      final isTv = connection.libraryType == 'tvshows';

      final looseVideos = <SafDocumentFile>[];
      for (final child in children) {
        if (child.isDir) {
          if (isMovies) {
            await _scanMovieFolder(child);
          } else if (isTv) {
            await _scanShowFolder(child);
          } else {
            await _scanGenericFolder(child, libraryId);
          }
        } else if (_isVideoFile(child.name)) {
          looseVideos.add(child);
        }
      }

      if (isMovies) {
        for (final file in looseVideos) {
          _cacheItem(_parseMovieFile(file, libraryId));
        }
      } else {
        // TV / mixed: group flat episode files (Show.se1.ep6.mkv) into synthetic
        // shows so a season folder without Show/Season/ nesting still loads.
        final leftovers = _buildSyntheticShows(looseVideos, libraryId);
        // Keep every remaining loose video as a playable item regardless of
        // library type — a folder the user just points at must never silently
        // drop files that don't match a naming convention.
        for (final file in leftovers) {
          _cacheItem(_parseMovieFile(file, libraryId));
        }
      }

      final seen = _scanSeen;
      if (_scanIncomplete) {
        // Only a rescan retries; a first scan keeps its old behaviour.
        if (rescan) _retryIncompleteLater();
      } else if (seen != null) {
        _itemCache.removeWhere((id, _) => !seen.contains(id));
      }
      _applyWatchStateToCache();
      appLogger.i('LocalFolderClient: scan done for ${connection.displayName} → ${_itemCache.length} items');
    } catch (e, st) {
      appLogger.w('LocalFolderClient: scan failed for $libraryId', error: e, stackTrace: st);
      lastScanError = '$e';
      if (rescan) return _keepAfterFailedRescan();
      // A mid-scan failure would otherwise freeze a partial catalog for the
      // whole session (the isNotEmpty guard above). Drop the partial cache and
      // the resolved scope so the next call retries a full scan.
      _itemCache.clear();
      SecureFolderService.instance.forget(connection.id);
      return const [];
    } finally {
      _scanSeen = null;
    }

    return _itemCache.values.toList();
  }

  List<MediaItem> _keepAfterFailedRescan() {
    _retryIncompleteLater();
    return _itemCache.values.toList();
  }

  /// Apply persisted watched state to all cached items.
  void _applyWatchStateToCache() {
    for (final item in _itemCache.values) {
      final globalKey = item.globalKey;
      final watched = _watchedState[globalKey] ?? false;
      if (watched && item.viewCount == null) {
        _itemCache[item.id] = item.copyWith(viewCount: 1);
      }
      final progress = _progressState[globalKey];
      if (progress != null && progress > 0) {
        _itemCache[item.id] = _itemCache[item.id]!.copyWith(viewOffsetMs: progress);
      }
    }
  }

  Future<void> _scanMovieFolder(SafDocumentFile folder) async {
    final children = await _listSubfolder(folder.uri);
    if (children == null) return;

    // An unpacked disc is one movie, not a folder of streams.
    if (_isDiscFolderListing(children)) {
      _cacheItem(_parseMovieFile(folder, connection.id));
      return;
    }

    for (final child in children) {
      if (!child.isDir && _isVideoFile(child.name)) {
        final item = _parseMovieFile(child, connection.id, folderName: folder.name);
        _cacheItem(item);
      }
    }
  }

  Future<void> _scanShowFolder(SafDocumentFile showFolder) async {
    final showItem = MediaItem(
      id: showFolder.uri,
      backend: MediaBackend.local,
      kind: MediaKind.show,
      title: _cleanName(showFolder.name),
      libraryId: connection.id,
      libraryTitle: connection.displayName,
      serverId: connection.id,
      serverName: connection.displayName,
      addedAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    );
    _cacheItem(showItem);

    final seasonDirs = await _listSubfolder(showFolder.uri);
    if (seasonDirs == null) return;

    int seasonNum = 0;
    for (final seasonDir in seasonDirs) {
      if (!seasonDir.isDir) continue;
      seasonNum++;
      final seasonIndex = _parseSeasonNumber(seasonDir.name) ?? seasonNum;

      final seasonItem = MediaItem(
        id: seasonDir.uri,
        backend: MediaBackend.local,
        kind: MediaKind.season,
        title: seasonDir.name,
        parentId: showFolder.uri,
        parentTitle: showFolder.name,
        index: seasonIndex,
        libraryId: connection.id,
        libraryTitle: connection.displayName,
        serverId: connection.id,
        serverName: connection.displayName,
      );
      _cacheItem(seasonItem);

      final episodeFiles = await _listSubfolder(seasonDir.uri);
      if (episodeFiles == null) continue;

      int epNum = 0;
      for (final epFile in episodeFiles) {
        if (epFile.isDir || !_isVideoFile(epFile.name)) continue;
        epNum++;
        final parsed = _parseEpisodeInfo(epFile.name);
        final episodeItem = MediaItem(
          id: epFile.uri,
          backend: MediaBackend.local,
          kind: MediaKind.episode,
          title: _cleanName(epFile.name),
          parentId: seasonDir.uri,
          parentTitle: seasonDir.name,
          parentIndex: seasonIndex,
          grandparentId: showFolder.uri,
          grandparentTitle: showFolder.name,
          index: parsed?.episode ?? epNum,
          libraryId: connection.id,
          libraryTitle: connection.displayName,
          serverId: connection.id,
          serverName: connection.displayName,
          addedAt: _addedAt(epFile),
          mediaVersions: [
            MediaVersion(
              id: epFile.uri,
              container: _extension(epFile.name),
              parts: [
                MediaPart(
                  id: epFile.uri,
                  streamPath: epFile.uri,
                  sizeBytes: epFile.length,
                  container: _extension(epFile.name),
                  streams: const [],
                ),
              ],
            ),
          ],
        );
        _cacheItem(episodeItem);
      }

      // Update season/show leaf counts
      final updatedSeason = seasonItem.copyWith(leafCount: epNum, viewedLeafCount: 0);
      _cacheItem(updatedSeason);
    }

    final updatedShow = showItem.copyWith(childCount: seasonNum, leafCount: epNumTotal(showFolder.uri));
    _cacheItem(updatedShow);
  }

  int epNumTotal(String showUri) {
    return _itemCache.values.where((item) => item.kind == MediaKind.episode && item.grandparentId == showUri).length;
  }

  /// Parse a flat episode filename into (show title, season, episode), or null
  /// when no season/episode marker is present. Pure — unit-tested.
  @visibleForTesting
  static LooseEpisode? parseLooseEpisode(String fileName) {
    var base = fileName;
    final dot = base.lastIndexOf('.');
    if (dot >= 0) base = base.substring(0, dot);
    for (final pattern in _looseEpisodePatterns) {
      final match = pattern.firstMatch(base);
      if (match == null) continue;
      final season = int.tryParse(match.group(1)!);
      final episode = int.tryParse(match.group(2)!);
      if (season == null || episode == null) continue;
      final title = _cleanTitle(base.substring(0, match.start));
      if (title.isEmpty) continue;
      return (showTitle: title, season: season, episode: episode);
    }
    return null;
  }

  /// [_cleanName] without the file-extension strip (the caller already sliced
  /// off the SxxEyy marker, so a trailing token isn't an extension).
  static String _cleanTitle(String name) {
    return name.replaceAll('.', ' ').replaceAll('_', ' ').replaceAll('-', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Group loose episode files into synthetic show → season → episode items.
  /// Returns the files that did NOT parse as episodes (candidate movies).
  List<SafDocumentFile> _buildSyntheticShows(List<SafDocumentFile> files, String libraryId) {
    final leftovers = <SafDocumentFile>[];
    final byShow = <String, List<({SafDocumentFile file, int season, int episode})>>{};
    for (final file in files) {
      final parsed = parseLooseEpisode(file.name);
      if (parsed == null) {
        leftovers.add(file);
        continue;
      }
      byShow.putIfAbsent(parsed.showTitle, () => []).add((file: file, season: parsed.season, episode: parsed.episode));
    }
    byShow.forEach((title, eps) => _cacheSyntheticShow(title, eps, libraryId));
    return leftovers;
  }

  void _cacheSyntheticShow(
    String title,
    List<({SafDocumentFile file, int season, int episode})> eps,
    String libraryId,
  ) {
    final showId = 'local-show:${connection.id}:$title';
    final bySeason = <int, List<({SafDocumentFile file, int season, int episode})>>{};
    for (final ep in eps) {
      bySeason.putIfAbsent(ep.season, () => []).add(ep);
    }

    _cacheItem(
      MediaItem(
        id: showId,
        backend: MediaBackend.local,
        kind: MediaKind.show,
        title: title,
        libraryId: libraryId,
        libraryTitle: connection.displayName,
        serverId: connection.id,
        serverName: connection.displayName,
        addedAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        childCount: bySeason.length,
        leafCount: eps.length,
      ),
    );

    bySeason.forEach((seasonNum, seasonEps) {
      final seasonId = 'local-season:${connection.id}:$title:$seasonNum';
      final seasonLabel = t.common.seasonNumber(number: seasonNum);
      _cacheItem(
        MediaItem(
          id: seasonId,
          backend: MediaBackend.local,
          kind: MediaKind.season,
          title: seasonLabel,
          parentId: showId,
          parentTitle: title,
          index: seasonNum,
          libraryId: libraryId,
          libraryTitle: connection.displayName,
          serverId: connection.id,
          serverName: connection.displayName,
          leafCount: seasonEps.length,
          viewedLeafCount: 0,
        ),
      );

      for (final ep in seasonEps) {
        _cacheItem(
          MediaItem(
            id: ep.file.uri,
            backend: MediaBackend.local,
            kind: MediaKind.episode,
            title: _cleanName(ep.file.name),
            parentId: seasonId,
            parentTitle: seasonLabel,
            parentIndex: seasonNum,
            grandparentId: showId,
            grandparentTitle: title,
            index: ep.episode,
            libraryId: libraryId,
            libraryTitle: connection.displayName,
            serverId: connection.id,
            serverName: connection.displayName,
            addedAt: _addedAt(ep.file),
            mediaVersions: [
              MediaVersion(
                id: ep.file.uri,
                container: _extension(ep.file.name),
                parts: [
                  MediaPart(
                    id: ep.file.uri,
                    streamPath: ep.file.uri,
                    sizeBytes: ep.file.length,
                    container: _extension(ep.file.name),
                    streams: const [],
                  ),
                ],
              ),
            ],
          ),
        );
      }
    });
  }

  Future<void> _scanGenericFolder(SafDocumentFile folder, String libraryId) async {
    final children = await _listSubfolder(folder.uri);
    if (children == null) return;

    if (_isDiscFolderListing(children)) {
      _cacheItem(_parseMovieFile(folder, libraryId));
      return;
    }

    for (final child in children) {
      if (!child.isDir && _isVideoFile(child.name)) {
        final item = _parseMovieFile(child, libraryId, folderName: folder.name);
        _cacheItem(item);
      } else if (child.isDir) {
        await _scanGenericFolder(child, libraryId);
      }
    }
  }

  MediaItem _parseMovieFile(SafDocumentFile file, String libraryId, {String? folderName}) {
    final fileName = file.name;
    final match = _moviePattern.firstMatch(fileName);
    String title;
    int? year;
    if (match != null) {
      if (match.group(1) != null) {
        title = _cleanName(match.group(1)!);
        year = int.tryParse(match.group(2)!);
      } else {
        title = _cleanName(match.group(3)!);
        year = int.tryParse(match.group(4)!);
      }
    } else {
      title = _cleanName(fileName);
    }

    return MediaItem(
      id: file.uri,
      backend: MediaBackend.local,
      kind: MediaKind.movie,
      title: title,
      year: year,
      libraryId: libraryId,
      libraryTitle: connection.displayName,
      serverId: connection.id,
      serverName: connection.displayName,
      addedAt: _addedAt(file),
      mediaVersions: [
        MediaVersion(
          id: file.uri,
          container: _extension(fileName),
          parts: [
            MediaPart(
              id: file.uri,
              streamPath: file.uri,
              sizeBytes: file.length,
              container: _extension(fileName),
              streams: const [],
            ),
          ],
        ),
      ],
    );
  }

  void _cacheItem(MediaItem item) {
    _itemCache[item.id] = item;
    _scanSeen?.add(item.id);
  }

  /// Seed an item into the in-memory catalog without a folder scan — used by
  /// watch-state round-trip tests.
  @visibleForTesting
  void cacheItemForTest(MediaItem item) => _cacheItem(item);

  /// File modification time (seconds) so "Recently Added" reflects the actual
  /// library instead of the scan moment; falls back to now for SAF entries
  /// without a timestamp.
  int _addedAt(SafDocumentFile file) =>
      file.lastModified > 0 ? file.lastModified ~/ 1000 : DateTime.now().millisecondsSinceEpoch ~/ 1000;

  // ---------------------------------------------------------------------------
  // Filtering & sorting
  // ---------------------------------------------------------------------------

  List<MediaItem> _applyFilters(List<MediaItem> items, LibraryQuery query) {
    var filtered = items.where((item) => item.kind == MediaKind.movie || item.kind == MediaKind.show).toList();

    // [LibraryQuery.kind] is "restrict to a single kind", and it was being
    // ignored here. That only shows on a library this build cannot classify —
    // any `libraryType` other than `movies`/`tvshows` maps to
    // [MediaKind.unknown], and B6 lets an unknown-kind library take part in
    // *every* catalog on the promise that the item-level filtering happens on
    // the wire. There is no wire here: the filtering is this line. Without it
    // Series listed that folder's films and Films listed its series, and
    // nothing downstream filters by kind again.
    final kind = query.kind;
    if (kind != null && kind != MediaKind.unknown) {
      filtered = filtered.where((item) => item.kind == kind).toList();
    }

    if (!query.includeWatched) {
      filtered = filtered.where((item) => !item.isWatched).toList();
    }

    if (query.search != null && query.search!.isNotEmpty) {
      final q = query.search!.toLowerCase();
      filtered = filtered.where((item) => (item.title ?? '').toLowerCase().contains(q)).toList();
    }

    if (query.nameStartsWith != null && query.nameStartsWith!.isNotEmpty) {
      final prefix = query.nameStartsWith!.toLowerCase();
      filtered = filtered.where((item) => (item.title ?? '').toLowerCase().startsWith(prefix)).toList();
    }

    return filtered;
  }

  List<MediaItem> _applySort(List<MediaItem> items, LibraryQuery query) {
    final sorted = List<MediaItem>.from(items);
    final sort = query.sort;

    if (sort == null) return sorted;

    final field = sort.field;
    final descending = sort.direction == LibrarySortDirection.descending;

    int compare(MediaItem a, MediaItem b) {
      int result;
      switch (field) {
        case 'title':
          result = (a.title ?? '').compareTo(b.title ?? '');
          break;
        case 'addedAt':
          result = (a.addedAt ?? 0).compareTo(b.addedAt ?? 0);
          break;
        case 'year':
          result = (a.year ?? 0).compareTo(b.year ?? 0);
          break;
        case 'lastViewedAt':
          result = (a.lastViewedAt ?? 0).compareTo(b.lastViewedAt ?? 0);
          break;
        case 'rating':
          result = (a.rating ?? 0).compareTo(b.rating ?? 0);
          break;
        case 'viewCount':
          result = (a.viewCount ?? 0).compareTo(b.viewCount ?? 0);
          break;
        default:
          result = (a.title ?? '').compareTo(b.title ?? '');
      }
      return descending ? -result : result;
    }

    sorted.sort(compare);
    return sorted;
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Static + @visibleForTesting: this predicate silently gated every scan —
  /// a dot-mismatch here made ALL 26 files in the reported folder invisible.
  @visibleForTesting
  static bool isVideoFile(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return false;
    // _videoExtensions entries carry the leading dot; keep it when comparing.
    return _videoExtensions.contains(name.substring(dot).toLowerCase());
  }

  bool _isVideoFile(String name) => isVideoFile(name);

  String _extension(String name) {
    final dot = name.lastIndexOf('.');
    return dot >= 0 ? name.substring(dot + 1).toLowerCase() : '';
  }

  String _cleanName(String name) {
    var cleaned = name;
    final dot = cleaned.lastIndexOf('.');
    if (dot >= 0) cleaned = cleaned.substring(0, dot);
    cleaned = cleaned.replaceAll('.', ' ').replaceAll('_', ' ').replaceAll('-', ' ');
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned;
  }

  int? _parseSeasonNumber(String name) {
    final match = RegExp(r'[Ss]eason\s*(\d{1,2})').firstMatch(name);
    if (match != null) return int.tryParse(match.group(1)!);
    final numMatch = RegExp(r'^(\d{1,2})$').firstMatch(name.trim());
    if (numMatch != null) return int.tryParse(numMatch.group(1)!);
    return null;
  }

  ({int season, int episode})? _parseEpisodeInfo(String name) {
    final match = _episodePattern.firstMatch(name);
    if (match == null) return null;
    final season = int.tryParse(match.group(1)!) ?? 1;
    final episode = int.tryParse(match.group(2)!) ?? 1;
    return (season: season, episode: episode);
  }
}
