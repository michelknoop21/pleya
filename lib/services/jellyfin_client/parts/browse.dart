part of '../../jellyfin_client.dart';

String _segment(String value) => Uri.encodeComponent(value);

/// Transport policy for a hub surface: bounded transient retries, no
/// endpoint failover. See `_getItemsResponse`.
typedef _HubRetryPolicy = ({String operation, List<Duration> attemptTimeouts});

const _HubRetryPolicy _homeHubRetry = (
  operation: 'Jellyfin home hubs',
  attemptTimeouts: MediaServerTimeouts.homeHubAttemptTimeouts,
);

const _HubRetryPolicy _libraryHubRetry = (
  operation: 'Jellyfin library hubs',
  attemptTimeouts: MediaServerTimeouts.libraryHubAttemptTimeouts,
);

const _HubRetryPolicy _continueWatchingRetry = (
  operation: 'Jellyfin continue watching',
  attemptTimeouts: MediaServerTimeouts.homeHubAttemptTimeouts,
);

List<Map<String, dynamic>> _itemsArray(Object? data) {
  if (data is Map<String, dynamic>) {
    final items = data['Items'];
    if (items is List) return items.whereType<Map<String, dynamic>>().toList();
  }
  if (data is List) return data.whereType<Map<String, dynamic>>().toList();
  return const [];
}

/// What came back is not a list: a page or JSON of something in between, a
/// proxy that wants a sign-in say. The stored list is shown then, and without
/// one the caller's error message instead of an empty list.
class _NoListAnswer implements Exception {
  const _NoListAnswer();

  @override
  String toString() => 'The answer is not a list of the server';
}

/// Whether [data] holds a list, an empty one included. [_itemsArray] also makes
/// an empty list of an answer that is not from the server.
bool _isItemsAnswer(Object? data) => data is List || (data is Map<String, dynamic> && data['Items'] is List);

/// Folder-tree field set for FILESYSTEM FOLDER children, which render only
/// their name. Queried with `EnableUserData=false`: user data on a folder dto
/// makes the server compute a recursive unplayed count per folder, by far the
/// dominant cost of folder browsing (see [_fetchFolderChildren]).
const _folderRowFields = 'SortName';

/// What Jellyfin puts on every list row by itself and Emby (4.10.3 and
/// 4.11.0.27) only sends when asked: the year and the ratings a catalog sorts,
/// filters and groups on, and the last-played date that orders Continue
/// Watching. Without that date the play count says 0 as well.
const _embyListFields =
    'ProductionYear,OfficialRating,CommunityRating,CriticRating,UserDataLastPlayedDate,UserDataPlayCount';

/// The `Fields` value of every media list. A list that names its own fields
/// goes through [_listFields], or Emby leaves the row half empty.
mixin _JellyfinListFields {
  JellyfinConnection get connection;

  String _listFields(String fields) => connection.isEmby ? '$fields,$_embyListFields' : fields;

  /// Slim field set for grid/list browsing — what the card UI actually
  /// renders (title, year, watched badge, episode count for series).
  ///
  /// The real Jellyfin web client + Findroid skip explicit `Fields` for
  /// list calls; we ask for the minimum extras needed to drive the
  /// MediaItem mapper:
  ///  - `RecursiveItemCount`/`ChildCount` for series leaf count
  ///  - `UserData` is included in defaults but pinned for safety
  ///  - `PremiereDate` for sort-by-release-date and episode metadata
  ///  - `OriginalTitle`/`SortName` for sort + alphabetised display
  ///  - `Overview` so list rows can show their description
  ///  - `DateCreated`, which the server leaves out unless asked: without it a
  ///    catalog sorted on date added cannot place a Jellyfin title against a Plex
  ///    one, and has no date to show under the poster
  ///
  /// Heavier fields (`MediaSources`, `People`, `Genres`, `Tags`, `Studios`,
  /// `Taglines`, `Chapters`) stay in [_detailFields] — together
  /// they added seconds to large-library pages on small home servers.
  ///
  /// `ProviderIds` is the exception among the identity fields: it is a small map
  /// (three short strings) and it lets unified grouping recognise the same title
  /// on another server without one detail request per title.
  String get _browseFields => _listFields(
    'RecursiveItemCount,ChildCount,UserData,PremiereDate,DateCreated,OriginalTitle,SortName,Overview,ProviderIds',
  );

  /// Existing episode-row requests can show Plex-style quality labels when the
  /// response includes `MediaSources`. Keep this off broad library/search/latest
  /// queries because it is the heaviest item field Jellyfin returns.
  String get _episodeRowFields => '$_browseFields,MediaSources';

  /// Candidate pool and Similar: genres and studio, so a Jellyfin candidate can
  /// fill a genre row and be scored on taste. `People` stays out for cost; person
  /// rows on a Jellyfin-only profile are deferred (recommendations register).
  String get _poolFields => '$_browseFields,Genres,Studios';

  /// Watch-history import: the taste features (genres, cast, director, studio)
  /// come along on the page, so a film costs no separate item lookup. Only the
  /// background history sync asks for these, never a visible list.
  String get _historyFields => '$_browseFields,Genres,People,Studios';

  /// Folder-tree field set for MEDIA children. The tree renders
  /// title/thumb/watch state plus default dto fields (year, runtime, ratings);
  /// it deliberately skips `RecursiveItemCount`/`ChildCount` — per-item COUNT
  /// queries the server runs for every folder/series row, which made large
  /// folder listings very slow — and `Overview`, which the tree never shows.
  /// Jellyfin web's folder view requests none of them either. The unwatched
  /// badge survives via `UserData.UnplayedItemCount`
  /// ([MediaItem.unwatchedCount] fallback).
  String get _folderBrowseFields => _listFields('UserData,PremiereDate,OriginalTitle,SortName');

  /// Even slimmer set used by [fetchClientSideEpisodeQueue]. Queue rows
  /// only need title, thumbnail (`ImageTags['Primary']`), season/episode
  /// index, watched state, and the air date that drives the watch order.
  /// Title + indices come back without any `Fields` request; we ask for
  /// `UserData` (watched indicator) and `PremiereDate` (air-date sort, so
  /// Specials interleave — see [compareEpisodesByWatchOrder]). Drops
  /// `Overview` etc. so even a thousand-episode shounen show fits in one
  /// response.
  String get _queueFields => _listFields('UserData,PremiereDate');
}

/// Page size for [fetchClientSideEpisodeQueue]. Keeps each server response
/// bounded while still returning the full series queue.
const _episodeQueuePageSize = 200;

/// How many recently played episodes to scan when stamping `/Shows/NextUp`
/// rows with their series' last-watched date (see [_attachSeriesLastPlayed]).
/// Mirrors [_episodeQueuePageSize]; covers far more distinct series than the
/// Next Up list ever returns, while keeping the response bounded.
const _continueWatchingSeriesLookback = 200;

/// Series with a new episode but no play inside that window get one lookup of
/// their own, at most this many per refresh.
const _freshSeriesLastPlayedLookups = 6;

typedef _FetchRows =
    Future<List<Map<String, dynamic>>> Function(
      String path,
      Map<String, dynamic> queryParameters, {
      _HubRetryPolicy? retry,
    });

const _childrenPageSize = 500;
const _pagedListPageSize = 200;
const _playableDescendantTypes = 'Movie,Episode';
const _playableFolderDescendantTypes = 'Movie,Episode,Video,MusicVideo';
const _episodeOrderQueryParameters = {
  'SortBy': 'ParentIndexNumber,IndexNumber,SortName',
  'SortOrder': 'Ascending,Ascending,Ascending',
};

bool _isJellyfinFolderDto(Map<String, dynamic> item) {
  final type = (item['Type'] as String?)?.toLowerCase();
  return type == 'folder' || type == 'collectionfolder' || (type == null && item['IsFolder'] == true);
}

String _jellyfinFolderSortName(Map<String, dynamic> item) {
  final raw = item['SortName'] as String? ?? item['Name'] as String? ?? '';
  return raw.toLowerCase();
}

int _fallbackPageTotal({required int offset, required int itemCount, int? requestedSize}) {
  if (requestedSize == null || requestedSize <= 0 || itemCount < requestedSize) {
    return offset + itemCount;
  }
  return offset + itemCount + 1;
}

/// `/Items/Filters` is a legacy unpaged endpoint; keep failures isolated from
/// the paged Browse tab so very large libraries can still open.
const _filtersTimeout = Duration(seconds: 8);

/// Full field set for the detail screen and the resume / next-up
/// pre-fetch paths. Mirrors what the Jellyfin web detail view requests.
const _detailFields =
    'Overview,Genres,People,Studios,ProductionLocations,Tags,Taglines,DateCreated,DateLastSaved,'
    'PremiereDate,RecursiveItemCount,ChildCount,UserData,MediaSources,OriginalTitle,SortName,'
    // Chapters: Jellyfin returns them at the item level; the playback
    // init flow plucks `raw['Chapters']` and feeds the seek-bar tick UI.
    'Chapters,'
    // Trickplay: per-resolution sprite-sheet manifest. The scrub-thumbnail
    // loader reads `raw['Trickplay']` and computes tile URLs from it.
    'Trickplay,'
    // ProviderIds carries Tmdb/Imdb/Tvdb keys — required for Trakt + the
    // unified tracker coordinator to scrobble Jellyfin items without
    // any extra round-trip.
    'ProviderIds';

mixin _JellyfinBrowseMethods on MediaServerCacheMixin, _JellyfinListFields {
  void assertCanManageServerMetadata();

  FailoverHttpClient get _http;
  MediaItem? _mapItem(Map<String, dynamic> json);
  List<MediaItem> _mapItems(Iterable<Map<String, dynamic>> items);
  String? _absolutizeImagePath(String? path);

  /// Implemented by `_JellyfinLiveTvMethods`, which owns the
  /// `/FavoriteItems` transport. Declared here so [setFavorite] can reach it
  /// without duplicating the endpoint.
  Future<void> setItemFavorite(String itemId, bool isFavorite);

  // Endpoint conventions follow what the official Jellyfin Kotlin SDK
  // generates (cross-checked against the Findroid client). The SDK mixes
  // `/Users/{userId}/...` for "user library" / "views" / "latest" / "single
  // item" calls and `/Items?userId=...` for the generic list and resume
  // endpoints. We mirror that exactly so requests hash the same way against
  // proxy rules and rate limiters as a stock Jellyfin app.

  @override
  Future<List<MediaLibrary>> fetchLibraries() async {
    final response = await _http.get('/Users/${_segment(connection.userId)}/Views');
    throwIfHttpError(response);
    final items = _itemsArray(response.data);
    // Jellyfin surfaces the user's collection (BoxSet) and playlist roots as
    // top-level views. We expose those as per-library tabs instead of
    // standalone library entries — matches the Plex shape and avoids
    // duplicating the same data in two navigation slots.
    return items
        .where((view) {
          final ct = (view['CollectionType'] as String?)?.toLowerCase();
          return ct != 'boxsets' && ct != 'playlists';
        })
        .map((view) => JellyfinMappers.library(view, serverId: serverId, serverName: serverName))
        .whereType<MediaLibrary>()
        .toList();
  }

  /// Two answers have to agree, as each names a library the other does not: the
  /// list has no grouped ones, and an item can be gone while its titles are
  /// still listed. Emby finds no library by `Ids`, and says 404 to its own page.
  Future<Set<String>> missingLibraries(Set<String> libraryIds) async {
    final user = _segment(connection.userId);
    final response = await _http.get('/Users/$user/Views', queryParameters: {'includeHidden': 'true'});
    throwIfHttpError(response);
    final views = _itemsArray(response.data);
    if (views.isEmpty) throw StateError('No libraries in the answer');
    final unnamed = libraryIds.where((id) => !views.any((view) => view['Id'] == id)).toSet();
    if (unnamed.isEmpty) return const {};
    if (connection.isEmby) {
      final missing = <String>{};
      for (final id in unnamed) {
        final page = await _http.get('/Users/$user/Items/${_segment(id)}');
        if (page.statusCode == 404) {
          missing.add(id);
        } else {
          throwIfHttpError(page);
        }
      }
      return missing;
    }
    // Along with one that is there, so that an empty answer is no proof.
    final there = views.firstWhere((view) => view['Type'] == 'CollectionFolder')['Id'] as String;
    final found = await _http.get(
      '/Items',
      queryParameters: {
        'userId': connection.userId,
        'Ids': [there, ...unnamed].join(','),
      },
    );
    throwIfHttpError(found);
    final ids = {for (final item in _itemsArray(found.data)) item['Id']};
    if (!ids.contains(there)) throw StateError('The server does not find its libraries by id');
    return unnamed.difference(ids);
  }

  /// Request evidence can require an explicit server count and lossless rows.
  /// Normal browsing retains its existing fallback pagination by default.
  @override
  Future<LibraryPage<MediaItem>> fetchLibraryContent(
    String libraryId,
    LibraryQuery query, {
    AbortController? abort,
    bool requireTotalCount = false,
  }) async {
    final translator = JellyfinLibraryQueryTranslator(
      userId: connection.userId,
      parentId: libraryId,
      fields: query.withTasteFields ? _poolFields : _browseFields,
    );
    final params = translator.toQueryParameters(query);

    final response = await _http.get('/Items', queryParameters: params, abort: abort);
    throwIfHttpError(response);
    final data = response.data;
    final items = _itemsArray(data);
    final rawTotal = data is Map<String, dynamic> ? data['TotalRecordCount'] : null;
    final mapped = _mapItems(items);
    if (requireTotalCount &&
        (rawTotal is! int ||
            rawTotal < 0 ||
            data is! Map ||
            data['Items'] is! List ||
            (data['Items'] as List).length != mapped.length)) {
      throw StateError('Unverified library page');
    }
    final total = rawTotal is int
        ? rawTotal
        : _fallbackPageTotal(offset: query.offset, itemCount: items.length, requestedSize: query.limit);
    return LibraryPage<MediaItem>(items: mapped, totalCount: total, offset: query.offset);
  }

  @override
  Future<void> setFavorite(MediaItem item, bool isFavorite) => setItemFavorite(item.id, isFavorite);

  /// Every external-id match counts: a server can hold more than one copy of a
  /// title (hoofdstuk 12.8 of docs/tvos-unified-experience.md).
  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async {
    return identity.pickAllMatches(await _identitySearchCandidates(identity));
  }

  /// The search behind [findAllByIdentity] and [findAllByIdentityInLibrary],
  /// before either picks its matches. Jellyfin has no server-side lookup by
  /// external id — the official SDK's `/Items` parameter list has
  /// `hasImdbId`/`hasTmdbId` as booleans and no value matcher — so the only
  /// route is: search on the title, ask for `ProviderIds`, and confirm on the
  /// client.
  Future<List<({MediaItem item, ExternalIds ids})>> _identitySearchCandidates(
    MediaIdentity identity, {
    String? libraryId,
  }) async {
    final title = identity.title;
    if (!identity.isSearchable || title == null || title.isEmpty) return const [];

    final response = await _http.get(
      '/Items',
      queryParameters: {
        'userId': connection.userId,
        'SearchTerm': title,
        'ParentId': ?libraryId,
        'Recursive': 'true',
        'Limit': '20',
        'IncludeItemTypes': _includeTypesForIdentity(identity.kind),
        'Fields': _browseFields,
        ...jellyfinImageQueryParameters,
      },
    );
    throwIfHttpError(response);
    // Not a list, a proxy's sign-in say, is not "the title is not here".
    if (!_isItemsAnswer(response.data)) throw StateError('No answer to the search for a title');

    final candidates = <({MediaItem item, ExternalIds ids})>[];
    for (final raw in _itemsArray(response.data)) {
      final item = _mapItem(raw);
      if (item == null) continue;
      final providerIds = raw['ProviderIds'];
      candidates.add((
        item: item,
        ids: providerIds is Map<String, Object?>
            ? ExternalIds.fromJellyfinProviderIds(providerIds)
            : const ExternalIds(),
      ));
    }
    return candidates;
  }

  static String _includeTypesForIdentity(MediaKind kind) => switch (kind) {
    MediaKind.movie => 'Movie',
    MediaKind.show => 'Series',
    _ => 'Movie,Series',
  };

  @override
  Future<LibraryPage<MediaItem>> fetchFavorites({MediaKind? kind, int offset = 0, int limit = 100}) =>
      _favoritesPage(kind: kind, offset: offset, limit: limit);

  /// Without [libraryId]: a favorite belongs to the user, not to one library.
  Future<LibraryPage<MediaItem>> _favoritesPage({
    MediaKind? kind,
    required int offset,
    required int limit,
    String? libraryId,
  }) async {
    final translator = JellyfinLibraryQueryTranslator(
      userId: connection.userId,
      parentId: libraryId,
      fields: _browseFields,
    );
    final params = translator.toQueryParameters(
      LibraryQuery(kind: kind, offset: offset, limit: limit, favoritesOnly: true),
    );
    // Without a kind the translator asks for the library default, which on a
    // recursive all-library sweep also drags in episodes, tracks and favorited
    // channels. A favorited channel is not a kijklijst item.
    if (kind == null) params['IncludeItemTypes'] = 'Movie,Series';

    final response = await _http.get('/Items', queryParameters: params);
    throwIfHttpError(response);
    final data = response.data;
    final items = _itemsArray(data);
    final rawTotal = data is Map<String, dynamic> ? data['TotalRecordCount'] : null;
    final total = rawTotal is int
        ? rawTotal
        : _fallbackPageTotal(offset: offset, itemCount: items.length, requestedSize: limit);
    return LibraryPage<MediaItem>(items: _mapItems(items), totalCount: total, offset: offset);
  }

  /// Jellyfin's `/Items/Filters` returns Genres / AudioLanguages /
  /// OfficialRatings / Tags / Categories + values in a single call. The unwatched
  /// boolean is synthetic because Jellyfin exposes it as an `/Items` query
  /// filter, not a filter-listing category. Keys are translated to Plex's
  /// filter naming so the existing filter-param map round-trips through
  /// `_buildFilterParams` unchanged; the synthesised `MediaFilter.key` is
  /// prefixed `jellyfin:` so FiltersBottomSheet can recognise it as cached and
  /// skip the per-category value fetch.
  @override
  Future<LibraryFilterResult> fetchLibraryFiltersWithValues(String libraryId) async {
    final filters = <MediaFilter>[
      MediaFilter(
        filter: 'unwatched',
        filterType: 'boolean',
        key: 'jellyfin:unwatched',
        title: t.libraries.filterCategories.unwatched,
        type: 'filter',
      ),
    ];
    final data = await _safeFetchFilterPayload(libraryId);
    if (data == null) return LibraryFilterResult(filters: filters, cachedValues: const {});
    List<String> stringList(Object? raw) {
      if (raw is! List) return const [];
      return raw.whereType<String>().where((s) => s.isNotEmpty).toList();
    }

    final raw = <String, List<String>>{
      'genre': stringList(data['Genres']),
      'audioLanguage': stringList(data['AudioLanguages']),
      'contentRating': stringList(data['OfficialRatings']),
      'tag': stringList(data['Tags']),
      'year': (data['Years'] is List)
          ? (data['Years'] as List).whereType<num>().map((y) => y.toInt().toString()).toList()
          : const <String>[],
    };

    const order = ['genre', 'audioLanguage', 'year', 'contentRating', 'tag'];
    final titles = {
      'genre': t.libraries.filterCategories.genre,
      'audioLanguage': t.libraries.filterCategories.audioLanguage,
      'year': t.libraries.filterCategories.year,
      'contentRating': t.libraries.filterCategories.contentRating,
      'tag': t.libraries.filterCategories.tag,
    };
    final values = <String, List<MediaFilterValue>>{};
    for (final key in order) {
      final entries = raw[key];
      if (entries == null || entries.isEmpty) continue;
      filters.add(
        MediaFilter(filter: key, filterType: 'string', key: 'jellyfin:$key', title: titles[key] ?? key, type: 'filter'),
      );
      final sorted = List<String>.from(entries);
      if (key == 'year') {
        sorted.sort((a, b) => (int.tryParse(b) ?? 0).compareTo(int.tryParse(a) ?? 0));
      } else {
        sorted.sort();
      }
      values[key] = sorted.map((v) => MediaFilterValue(key: v, title: v)).toList();
    }
    return LibraryFilterResult(filters: filters, cachedValues: values);
  }

  Future<Map<String, dynamic>?> _safeFetchFilterPayload(String libraryId) async {
    try {
      if (connection.isEmby) return await _fetchEmbyFilterPayload(libraryId);
      final response = await _http.get(
        '/Items/Filters',
        queryParameters: {'userId': connection.userId, 'ParentId': libraryId},
        timeout: _filtersTimeout,
      );
      throwIfHttpError(response);
      final data = response.data;
      return data is Map<String, dynamic> ? data : null;
    } on MediaServerHttpException catch (e, st) {
      if (!e.isTransient) rethrow;
      appLogger.w('JellyfinClient: /Items/Filters timed out (filters disabled)', error: e, stackTrace: st);
      return null;
    }
  }

  /// Emby has no `/Items/Filters`; it lists each facet on its own endpoint.
  /// Rebuilt into Jellyfin's payload shape so the parsing above is shared.
  Future<Map<String, dynamic>> _fetchEmbyFilterPayload(String libraryId) async {
    final query = {'UserId': connection.userId, 'ParentId': libraryId, 'Recursive': 'true'};
    // One facet the server refuses (an older build, a restricted user) drops
    // that facet only; the others still make it to the filter sheet.
    Future<List<String>> names(String path) async {
      try {
        final response = await _http.get(path, queryParameters: query, timeout: _filtersTimeout);
        throwIfHttpError(response);
        return [for (final item in _itemsArray(response.data)) ?item['Name'] as String?];
      } on MediaServerHttpException catch (e) {
        if (e.isTransient) rethrow;
        appLogger.w('JellyfinClient: Emby $path unavailable (facet skipped)', error: e);
        return const [];
      }
    }

    final [genres, ratings, tags, years] = await Future.wait([
      names('/Genres'),
      names('/OfficialRatings'),
      names('/Tags'),
      names('/Years'),
    ]);
    return {
      'Genres': genres,
      'OfficialRatings': ratings,
      'Tags': tags,
      'Years': [for (final y in years) ?int.tryParse(y)],
    };
  }

  /// Jellyfin has no `/sorts` listing endpoint, so this returns a hardcoded
  /// list based on the broad sort set Streamyfin exposes. Keys remain
  /// backend-neutral where Plezy already had saved preferences (`rating`,
  /// `lastViewedAt`, …); [JellyfinLibraryQueryTranslator] maps them to
  /// Jellyfin's `SortBy`/`SortOrder` at request time.
  @override
  Future<List<MediaSort>> fetchSortOptions(String libraryId, {String? libraryType}) async {
    final sorts = [
      MediaSort(key: 'title', descKey: 'title:desc', title: t.libraries.sortLabels.title, defaultDirection: 'asc'),
      MediaSort(
        key: 'rating',
        descKey: 'rating:desc',
        title: t.libraries.sortLabels.communityRating,
        defaultDirection: 'desc',
      ),
      MediaSort(
        key: 'criticRating',
        descKey: 'criticRating:desc',
        title: t.libraries.sortLabels.criticRating,
        defaultDirection: 'desc',
      ),
      MediaSort(
        key: 'addedAt',
        descKey: 'addedAt:desc',
        title: t.libraries.sortLabels.dateAdded,
        defaultDirection: 'desc',
      ),
      MediaSort(
        key: 'lastViewedAt',
        descKey: 'lastViewedAt:desc',
        title: t.libraries.sortLabels.datePlayed,
        defaultDirection: 'desc',
      ),
      MediaSort(
        key: 'viewCount',
        descKey: 'viewCount:desc',
        title: t.libraries.sortLabels.playCount,
        defaultDirection: 'desc',
      ),
      MediaSort(
        key: 'productionYear',
        descKey: 'productionYear:desc',
        title: t.libraries.sortLabels.productionYear,
        defaultDirection: 'desc',
      ),
      MediaSort(
        key: 'runtime',
        descKey: 'runtime:desc',
        title: t.libraries.sortLabels.runtime,
        defaultDirection: 'desc',
      ),
      MediaSort(
        key: 'officialRating',
        descKey: 'officialRating:desc',
        title: t.libraries.sortLabels.officialRating,
        defaultDirection: 'asc',
      ),
      MediaSort(
        key: 'originallyAvailableAt',
        descKey: 'originallyAvailableAt:desc',
        title: t.libraries.sortLabels.premiereDate,
        defaultDirection: 'desc',
      ),
      MediaSort(
        key: 'startDate',
        descKey: 'startDate:desc',
        title: t.libraries.sortLabels.startDate,
        defaultDirection: 'asc',
      ),
      MediaSort(
        key: 'airTime',
        descKey: 'airTime:desc',
        title: t.libraries.sortLabels.airTime,
        defaultDirection: 'asc',
      ),
      MediaSort(key: 'studio', descKey: 'studio:desc', title: t.libraries.sortLabels.studio, defaultDirection: 'asc'),
      MediaSort(key: 'random', title: t.libraries.sortLabels.random, defaultDirection: 'asc'),
    ];

    if (libraryType?.toLowerCase() == 'show') {
      sorts.insert(
        4,
        MediaSort(
          key: 'episode.addedAt',
          descKey: 'episode.addedAt:desc',
          title: t.libraries.sortLabels.lastEpisodeDateAdded,
          defaultDirection: 'desc',
        ),
      );
    }

    return sorts;
  }

  /// Jellyfin internalisation of the Plex-style filter map → [LibraryQuery]
  /// translation. Routes through [fetchLibraryContent] so the
  /// [JellyfinLibraryQueryTranslator] handles the actual `/Items` query.
  ///
  /// [libraryKind] threads through so a "Shows" library returns Series rows
  /// rather than the recursive episode expansion Jellyfin would otherwise
  /// produce.
  @override
  Future<LibraryPage<MediaItem>> fetchLibraryPagedContent(
    String libraryId, {
    required LibraryQuery query,
    MediaKind? libraryKind,
    AbortController? abort,
    bool requireTotalCount = false,
  }) async {
    // [libraryKind] is only a fallback for library-default browsing. Explicit
    // grouping types on [query] (seasons/episodes) must keep priority.
    final effective = (query.kind == null && libraryKind != null && libraryKind != MediaKind.unknown)
        ? query.copyWith(kind: libraryKind)
        : query;
    final fetch = Stopwatch()..start();
    var page = await fetchLibraryContent(libraryId, effective, abort: abort, requireTotalCount: requireTotalCount);
    if (connection.isEmby && query.dateLastContent && query.sort?.field == 'episode.addedAt') {
      final dated = await _embyEpisodeDates.date(
        libraryId,
        page.items,
        offset: query.offset,
        abort: abort,
        elapsed: fetch.elapsed,
        run: query.catalogRun,
      );
      page = LibraryPage<MediaItem>(items: dated, totalCount: page.totalCount, offset: page.offset);
    }
    if (requireTotalCount &&
        page.items.any((item) {
          final raw = item.raw;
          return raw != null &&
              raw.containsKey('ParentLibraryId') &&
              (raw['ParentLibraryId'] is! String || (raw['ParentLibraryId'] as String).isEmpty);
        })) {
      throw StateError('Unverified top-level library');
    }
    // A typed catalog page was queried recursively under this top-level
    // library. ParentId on individual DTOs may be a nested folder, or absent.
    // Preserve an explicit ParentLibraryId: conflicting scope must remain
    // visible to callers' hidden-library checks rather than being overwritten.
    if ((libraryKind == MediaKind.movie || libraryKind == MediaKind.show) && effective.kind == libraryKind) {
      return LibraryPage<MediaItem>(
        items: _inLibrary(page.items, libraryId),
        totalCount: page.totalCount,
        offset: page.offset,
      );
    }
    return page;
  }

  /// Emby (4.10.3) orders series on `DateLastContentAdded` but sends no date
  /// with them, whatever `Fields` asks. Their episodes have it.
  late final EpisodeDateScans _embyEpisodeDates = EpisodeDateScans(_embyEpisodesNewestFirst);

  /// The episodes of one library, or of all of them, for dating their series.
  EpisodePageReader _embyEpisodesNewestFirst([String? libraryId]) => (start, size, abort) async {
    final response = await _http.get(
      '/Users/${_segment(connection.userId)}/Items',
      queryParameters: {
        'ParentId': ?libraryId,
        'IncludeItemTypes': 'Episode',
        'Recursive': 'true',
        'SortBy': 'DateCreated',
        'SortOrder': 'Descending',
        'StartIndex': '$start',
        'Limit': '$size',
        'Fields': 'DateCreated',
        'EnableImages': 'false',
        'EnableUserData': 'false',
      },
      abort: abort,
    );
    throwIfHttpError(response);
    final data = response.data;
    if (!_isItemsAnswer(data)) throw const _NoListAnswer();
    final total = data is Map ? data['TotalRecordCount'] : null;
    return (items: _mapItems(_itemsArray(data)), total: total is int && total > 0 ? total : null);
  };

  /// Synthesised 27-letter alphabet — Jellyfin has no equivalent of Plex's
  /// `/firstCharacter` endpoint, so the UI treats the bar as a name-prefix
  /// filter instead of a scroll affordance. Each entry has `size: 1` so
  /// the alpha-jump helper renders it without trying to do offset math.
  @override
  Future<List<LibraryFirstCharacter>> fetchFirstCharacters(String libraryId, {Map<String, String>? filters}) async {
    const letters = [
      '#',
      'A',
      'B',
      'C',
      'D',
      'E',
      'F',
      'G',
      'H',
      'I',
      'J',
      'K',
      'L',
      'M',
      'N',
      'O',
      'P',
      'Q',
      'R',
      'S',
      'T',
      'U',
      'V',
      'W',
      'X',
      'Y',
      'Z',
    ];
    return [for (final l in letters) LibraryFirstCharacter(key: l, title: l, size: 1)];
  }

  /// Queue a metadata refresh for the library. Jellyfin treats a library
  /// view as an item, so we POST to `/Items/{id}/Refresh`. `FullRefresh`
  /// re-pulls metadata from configured providers; `replaceAllMetadata=false`
  /// preserves user edits — same UX as Plex's `refresh?force=1`.
  @override
  Future<void> refreshLibraryMetadata(String libraryId) async {
    assertCanManageServerMetadata();
    final response = await _http.post(
      '/Items/${_segment(libraryId)}/Refresh',
      queryParameters: {
        'metadataRefreshMode': 'FullRefresh',
        'imageRefreshMode': 'Default',
        'replaceAllMetadata': 'false',
        'replaceAllImages': 'false',
      },
    );
    throwIfHttpError(response);
  }

  /// Jellyfin has no single-round-trip equivalent of Plex's
  /// `?includeOnDeck=1`. We approximate it for shows by chaining a second
  /// request to `/Shows/NextUp` filtered by `seriesId`. NextUp's defaults
  /// (`enableResumable=true`, `disableFirstEpisode=false`) match Plex
  /// OnDeck semantics: returns the resume episode when one exists, or S1E1
  /// when the user hasn't started. Movies and other kinds short-circuit.
  @override
  Future<({MediaItem? item, MediaItem? onDeckEpisode})> fetchItemWithOnDeck(String id) async {
    final item = await fetchItem(id);
    if (item == null || item.kind != MediaKind.show) {
      return (item: item, onDeckEpisode: null);
    }
    final nextUp = await _safeFetchItemsArray('/Shows/NextUp', {
      'seriesId': id,
      'userId': connection.userId,
      'Limit': '1',
      'Fields': _episodeRowFields,
      ...jellyfinImageQueryParameters,
    });
    final onDeckEpisode = nextUp.isEmpty ? null : _mapItem(nextUp.first);
    return (item: item, onDeckEpisode: onDeckEpisode);
  }

  @override
  Future<MediaItem?> fetchItem(String id) => _fetchItem(id);

  Future<MediaItem?> readCopyState(String id) async {
    if (isOfflineMode) throw StateError('Offline: no answer about $id');
    final response = await _http.get('/Users/${_segment(connection.userId)}/Items/${_segment(id)}');
    if (response.statusCode == 404) return null;
    throwIfHttpError(response);
    final data = response.data;
    final item = data is Map<String, dynamic> ? _mapItem(data) : null;
    if (item == null) throw StateError('No item in the answer about $id');
    return item;
  }

  Future<MediaItem?> _fetchItem(String id, {bool allowCacheFallback = true}) async {
    final endpoint = '/Users/${_segment(connection.userId)}/Items/${_segment(id)}';
    // Contract:
    //   - 200 with parseable Map → MediaItem
    //   - 200 with non-Map body (HTML/text proxy page, empty) → null, and
    //     without cache fallback (a fresh read) → throw
    //   - 404 → null (item doesn't exist server-side)
    //   - 401/403/5xx → throw [MediaServerHttpException] so the UI can
    //     surface "auth required" / "server unavailable". Falling back to
    //     a cached row here would mislead the user into thinking they're
    //     still connected — explicit cache reads belong to the offline path.
    //   - Pure transport errors (no HTTP response) → fall back to cached row
    //     when present, otherwise rethrow.
    if (isOfflineMode) {
      if (!allowCacheFallback) return null;
      final cached = await cache.get(ServerId(cacheServerId), endpoint);
      if (cached is Map<String, dynamic>) return _mapItem(cached);
      return null;
    }
    try {
      final response = await _http.get(endpoint, queryParameters: {'Fields': _detailFields});
      throwIfHttpError(response);
      final data = response.data;
      // For a fresh read a page without the item, a proxy's sign-in say, is no
      // answer: null would read as "no position".
      final item = data is Map<String, dynamic> ? _mapItem(data) : null;
      if (item == null) {
        if (!allowCacheFallback) throw StateError('No item in the answer about $id');
        return null;
      }
      try {
        await cache.put(ServerId(cacheServerId), endpoint, data as Map<String, dynamic>);
      } catch (e, st) {
        appLogger.w('JellyfinClient.fetchItem cache write failed', error: e, stackTrace: st);
      }
      return item;
    } on MediaServerHttpException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    } catch (e) {
      if (!allowCacheFallback) rethrow;
      // Transport-layer failure: socket error, DNS, TLS, etc. Try cache.
      appLogger.w('JellyfinClient.fetchItem network call failed', error: e);
      try {
        final cached = await cache.get(ServerId(cacheServerId), endpoint);
        if (cached is Map<String, dynamic>) return _mapItem(cached);
      } catch (cacheError, st) {
        appLogger.w('JellyfinClient.fetchItem cache fallback failed', error: cacheError, stackTrace: st);
      }
      rethrow;
    }
  }

  /// The first stored list under [keys] with anything in it, else an empty one
  /// that was stored, else null.
  Future<List<MediaItem>?> _storedList(List<String> keys) async {
    List<MediaItem>? found;
    for (final key in keys) {
      final row = await cache.get(ServerId(cacheServerId), key);
      if (row == null) continue;
      found = _mapItems(_itemsArray(row));
      if (found.isNotEmpty) return found;
    }
    return found;
  }

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) => _fetchChildrenInternal(parentId);

  /// [fetchChildren] plus incremental delivery: [onPage] receives the
  /// accumulated items after each intermediate page of the generic
  /// direct-children query — never for single-page listings, the final page,
  /// or the single-shot seasons response.
  Future<List<MediaItem>> _fetchChildrenInternal(
    String parentId, {
    void Function(List<MediaItem> itemsSoFar)? onPage,
  }) async {
    // Cache keys include userId so two users on the same server don't share
    // per-user UserData (watched state) baked into the response.
    final seasonsKey = '/Shows/$parentId/Seasons?userId=${connection.userId}';
    final childrenKey = '/Items?ParentId=$parentId&userId=${connection.userId}';

    if (isOfflineMode) {
      return await _storedList([seasonsKey, childrenKey]) ?? const [];
    }

    // For a series, the direct children are SEASONS (not the recursive
    // episode expansion). Match Findroid: showsApi.getSeasons(seriesId)
    // → /Shows/{seriesId}/Seasons. If the parent isn't a series this
    // returns an empty list (or 404), so we fall through.
    try {
      final seasons = await _http.get(
        '/Shows/${_segment(parentId)}/Seasons',
        queryParameters: {'userId': connection.userId, 'Fields': _browseFields, ...jellyfinImageQueryParameters},
      );
      if (seasons.statusCode == 200) {
        final data = seasons.data;
        final items = _itemsArray(data);
        if (items.isNotEmpty && data is Map<String, dynamic>) {
          await cache.put(ServerId(cacheServerId), seasonsKey, data);
          return _mapItems(items);
        }
      }
    } on MediaServerHttpException {
      // Not a series — fall through to the generic ParentId query.
    }
    // Generic direct-children query: works for season → episodes,
    // collection → items, etc. Page it so large seasons/folders don't truncate
    // at Jellyfin's per-request limit.
    final allRaw = <Map<String, dynamic>>[];
    var startIndex = 0;
    int? totalRecordCount;
    while (totalRecordCount == null || startIndex < totalRecordCount) {
      final response = await _http.get(
        '/Items',
        queryParameters: {
          'userId': connection.userId,
          'ParentId': parentId,
          'Fields': _episodeRowFields,
          'StartIndex': '$startIndex',
          'Limit': '$_childrenPageSize',
          ..._episodeOrderQueryParameters,
          ...jellyfinImageQueryParameters,
        },
      );
      throwIfHttpError(response);
      final data = response.data;
      if (!_isItemsAnswer(data)) {
        return await _storedList([seasonsKey, childrenKey]) ?? (throw const _NoListAnswer());
      }
      final page = _itemsArray(data);
      allRaw.addAll(page);
      if (data is Map<String, dynamic>) {
        final rawTotal = data['TotalRecordCount'];
        if (rawTotal is int) totalRecordCount = rawTotal;
      }
      if (page.isEmpty || page.length < _childrenPageSize) break;
      startIndex += page.length;
      if (onPage != null && (totalRecordCount == null || startIndex < totalRecordCount)) {
        onPage(_mapItems(allRaw));
      }
    }
    try {
      await cache.put(ServerId(cacheServerId), childrenKey, {'Items': allRaw, 'TotalRecordCount': allRaw.length});
    } catch (e, st) {
      appLogger.w('JellyfinClient.fetchChildren cache write failed', error: e, stackTrace: st);
    }
    return _mapItems(allRaw);
  }

  @override
  Future<LibraryPage<MediaItem>> fetchChildrenPage(
    String parentId, {
    bool requireTotalCount = false,
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    final offset = start ?? 0;
    final pageSize = size ?? _pagedListPageSize;
    final seasonsKey = '/Shows/$parentId/Seasons?userId=${connection.userId}';
    final childrenKey = '/Items?ParentId=$parentId&userId=${connection.userId}';

    if (isOfflineMode) {
      final cachedSeasons = await cache.get(ServerId(cacheServerId), seasonsKey);
      if (cachedSeasons != null) {
        final allSeasons = _mapItems(_itemsArray(cachedSeasons));
        if (allSeasons.isNotEmpty) {
          final safeOffset = offset.clamp(0, allSeasons.length).toInt();
          final end = (safeOffset + pageSize).clamp(0, allSeasons.length).toInt();
          return LibraryPage<MediaItem>(
            items: allSeasons.sublist(safeOffset, end),
            totalCount: allSeasons.length,
            offset: offset,
          );
        }
      }
      final cached = await cache.get(ServerId(cacheServerId), childrenKey);
      final all = cached == null ? const <MediaItem>[] : _mapItems(_itemsArray(cached));
      final safeOffset = offset.clamp(0, all.length).toInt();
      final end = (safeOffset + pageSize).clamp(0, all.length).toInt();
      final pageItems = all.sublist(safeOffset, end);
      return LibraryPage<MediaItem>(items: pageItems, totalCount: all.length, offset: offset);
    }

    try {
      final seasons = await _http.get(
        '/Shows/${_segment(parentId)}/Seasons',
        queryParameters: {
          'userId': connection.userId,
          'StartIndex': offset.toString(),
          'Limit': pageSize.toString(),
          'EnableTotalRecordCount': 'true',
          'Fields': _browseFields,
          ...jellyfinImageQueryParameters,
        },
        abort: abort,
      );
      if (seasons.statusCode == 200) {
        final data = seasons.data;
        final items = _itemsArray(data);
        final rawTotal = data is Map<String, dynamic> ? data['TotalRecordCount'] : null;
        if (items.isNotEmpty || (rawTotal is int && rawTotal > 0)) {
          return _pagedMediaItems(data, offset: offset, requestedSize: pageSize, requireTotalCount: requireTotalCount);
        }
      }
    } on MediaServerHttpException {
      // Not a series — fall through to the generic ParentId query.
    }

    final response = await _http.get(
      '/Items',
      queryParameters: {
        'userId': connection.userId,
        'ParentId': parentId,
        'StartIndex': offset.toString(),
        'Limit': pageSize.toString(),
        'EnableTotalRecordCount': 'true',
        'Fields': _episodeRowFields,
        ..._episodeOrderQueryParameters,
        ...jellyfinImageQueryParameters,
      },
      abort: abort,
    );
    throwIfHttpError(response);
    return _pagedMediaItems(
      response.data,
      offset: offset,
      requestedSize: pageSize,
      requireTotalCount: requireTotalCount,
    );
  }

  Future<LibraryPage<MediaItem>> fetchSeasonEpisodesPage(
    String seriesId,
    String seasonId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    if (isOfflineMode) {
      return fetchChildrenPage(seasonId, start: start, size: size, abort: abort);
    }

    final offset = start ?? 0;
    final pageSize = size ?? _pagedListPageSize;
    final response = await _http.get(
      '/Shows/${_segment(seriesId)}/Episodes',
      queryParameters: {
        'userId': connection.userId,
        'SeasonId': seasonId,
        'StartIndex': offset.toString(),
        'Limit': pageSize.toString(),
        'EnableTotalRecordCount': 'true',
        'IsMissing': 'false',
        'IsVirtualUnaired': 'false',
        'Fields': _episodeRowFields,
        ...jellyfinImageQueryParameters,
      },
      abort: abort,
    );
    throwIfHttpError(response);
    return _pagedMediaItems(response.data, offset: offset, requestedSize: pageSize);
  }

  /// Jellyfin folder browsing mirrors Jellyfin Web/Findroid/Swiftfin: query
  /// direct children of the library/folder with `Recursive=false`. This is
  /// distinct from [fetchLibraryContent], which intentionally recurses through
  /// a library to show metadata groupings like albums, artists, shows, etc.
  @override
  Future<List<MediaItem>> fetchLibraryFolders(String libraryId, {void Function(List<MediaItem> itemsSoFar)? onPage}) =>
      _fetchFolderChildren(libraryId, onPage: onPage);

  /// Contents of a Jellyfin folder. Kept separate from [fetchChildren] so the
  /// folder tree can use direct-child semantics even for music libraries —
  /// except for show/season rows, which surface as expandable folders in the
  /// tree but whose children come from the metadata hierarchy.
  ///
  /// [onPage] surfaces the accumulated items (server order) after each
  /// intermediate page so callers can render while pagination continues; it is
  /// never called for single-page listings or the final page (the returned
  /// list covers those).
  @override
  Future<List<MediaItem>> fetchFolderChildren(
    MediaItem folder, {
    String? libraryId,
    String? libraryTitle,
    void Function(List<MediaItem> itemsSoFar)? onPage,
  }) {
    if (folder.kind == MediaKind.show || folder.kind == MediaKind.season) {
      return _fetchChildrenInternal(folder.id, onPage: onPage);
    }
    return _fetchFolderChildren(folder.id, onPage: onPage);
  }

  /// Page through `/Items?ParentId=...&Recursive=false` with the given type
  /// filter. [onRawPage] receives the accumulated rows after each intermediate
  /// page (never for single-page listings or the final page).
  Future<List<Map<String, dynamic>>> _pageFolderQuery(
    String parentId,
    Map<String, String> typeParams,
    String fields, {
    void Function(List<Map<String, dynamic>> rowsSoFar)? onRawPage,
  }) async {
    final out = <Map<String, dynamic>>[];
    var startIndex = 0;
    int? totalRecordCount;
    while (totalRecordCount == null || startIndex < totalRecordCount) {
      final response = await _http.get(
        '/Items',
        queryParameters: {
          'userId': connection.userId,
          'ParentId': parentId,
          'Recursive': 'false',
          'StartIndex': '$startIndex',
          'Limit': '$_childrenPageSize',
          'EnableTotalRecordCount': 'true',
          'SortBy': 'SortName',
          'SortOrder': 'Ascending',
          'Fields': fields,
          ...typeParams,
          ...jellyfinImageQueryParameters,
        },
      );
      throwIfHttpError(response);
      final data = response.data;
      if (!_isItemsAnswer(data)) throw const _NoListAnswer();
      final page = _itemsArray(data);
      out.addAll(page);
      if (data is Map<String, dynamic>) {
        final rawTotal = data['TotalRecordCount'];
        if (rawTotal is int) totalRecordCount = rawTotal;
      }
      if (page.isEmpty || page.length < _childrenPageSize) break;
      startIndex += page.length;
      if (onRawPage != null && (totalRecordCount == null || startIndex < totalRecordCount)) {
        onRawPage(out);
      }
    }
    return out;
  }

  Future<List<MediaItem>> _fetchFolderChildren(
    String parentId, {
    void Function(List<MediaItem> itemsSoFar)? onPage,
  }) async {
    final cacheKey = '/Items?ParentId=$parentId&Recursive=false&userId=${connection.userId}';
    if (isOfflineMode) {
      return await _storedList([cacheKey]) ?? const [];
    }

    // Two parallel queries split by type: attaching UserData to a folder dto
    // makes Jellyfin compute a recursive unplayed count PER FOLDER (measured
    // ~100-200ms each on a real 10.11 server — the dominant cost of folder
    // browsing), and the tree renders no watch state on plain folder rows.
    // Media children keep UserData: leaves resolve it with a cheap lookup and
    // series need it for the unwatched badge. Folders-then-media matches the
    // folders-first ordering the final sort below produces.
    List<Map<String, dynamic>>? folderRows;
    final foldersFuture = _pageFolderQuery(parentId, {
      'IncludeItemTypes': 'Folder,CollectionFolder',
      'EnableUserData': 'false',
    }, _folderRowFields).then((rows) => folderRows = rows);

    final mediaFuture = _pageFolderQuery(
      parentId,
      {'ExcludeItemTypes': 'Folder,CollectionFolder'},
      _folderBrowseFields,
      onRawPage: onPage == null
          ? null
          : (rowsSoFar) {
              // Only emit once the (typically single, fast) folders query has
              // landed so partial snapshots never reorder later.
              final folders = folderRows;
              if (folders == null) return;
              onPage(List<MediaItem>.unmodifiable(_mapItems([...folders, ...rowsSoFar])));
            },
    );

    final List<List<Map<String, dynamic>>> results;
    try {
      results = await Future.wait([foldersFuture, mediaFuture]);
    } on _NoListAnswer {
      final stored = await _storedList([cacheKey]);
      if (stored == null) rethrow;
      return stored;
    }
    final allRaw = <Map<String, dynamic>>[...results[0], ...results[1]];

    allRaw.sort((a, b) {
      final folderRank = (_isJellyfinFolderDto(a) ? 0 : 1).compareTo(_isJellyfinFolderDto(b) ? 0 : 1);
      if (folderRank != 0) return folderRank;
      return _jellyfinFolderSortName(a).compareTo(_jellyfinFolderSortName(b));
    });

    try {
      await cache.put(ServerId(cacheServerId), cacheKey, {'Items': allRaw, 'TotalRecordCount': allRaw.length});
    } catch (e, st) {
      appLogger.w('JellyfinClient.fetchFolderChildren cache write failed', error: e, stackTrace: st);
    }
    return _mapItems(allRaw);
  }

  /// All directly-playable descendants of [parentId] (Movies + Episodes),
  /// recursively expanded. Used by the playback launcher so a collection
  /// containing a Series plays its episodes instead of the unplayable
  /// Series entry, and a playlist mixing both comes through the same path.
  /// Direct browsing keeps using [fetchChildren] / [fetchPlaylistItems]
  /// since those preserve the container shape (Series rows, PlaylistItemId).
  ///
  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) {
    return _fetchAllPlayableDescendants(parentId, includeItemTypes: _playableDescendantTypes);
  }

  /// Playable video descendants for a folder browse row. This includes
  /// Jellyfin's generic `Video` / `MusicVideo` kinds for home-video libraries,
  /// but deliberately excludes `Audio` so folder playback never starts music.
  Future<List<MediaItem>> fetchPlayableFolderDescendants(String parentId) {
    return _fetchAllPlayableDescendants(parentId, includeItemTypes: _playableFolderDescendantTypes);
  }

  Future<List<MediaItem>> _fetchAllPlayableDescendants(String parentId, {required String includeItemTypes}) async {
    final all = <MediaItem>[];
    var start = 0;
    while (true) {
      final page = await _fetchPlayableDescendantsPage(
        parentId,
        start: start,
        size: _pagedListPageSize,
        includeItemTypes: includeItemTypes,
      );
      if (page.items.isEmpty) break;
      all.addAll(page.items);
      start += page.items.length;
      if (start >= page.totalCount) break;
    }
    return all;
  }

  @override
  Future<LibraryPage<MediaItem>> fetchPlayableDescendantsPage(
    String parentId, {
    int? start,
    int? size,
    AbortController? abort,
  }) {
    return _fetchPlayableDescendantsPage(
      parentId,
      start: start,
      size: size,
      abort: abort,
      includeItemTypes: _playableDescendantTypes,
    );
  }

  Future<LibraryPage<MediaItem>> _fetchPlayableDescendantsPage(
    String parentId, {
    int? start,
    int? size,
    AbortController? abort,
    required String includeItemTypes,
  }) async {
    final offset = start ?? 0;
    final pageSize = size ?? _pagedListPageSize;
    final response = await _http.get(
      '/Items',
      queryParameters: {
        'userId': connection.userId,
        'ParentId': parentId,
        'Recursive': 'true',
        'IncludeItemTypes': includeItemTypes,
        'StartIndex': offset.toString(),
        'Limit': pageSize.toString(),
        // A placeholder has no file: it is not something to play, and on a
        // series it would claim an episode this server does not hold.
        'IsMissing': 'false',
        'Fields': _episodeRowFields,
        ...jellyfinImageQueryParameters,
      },
      abort: abort,
    );
    throwIfHttpError(response);
    return _pagedMediaItems(response.data, offset: offset, requestedSize: pageSize);
  }

  /// All episodes of a series in the app's **aired watch order** — primarily by
  /// air date, so Specials interleave between regular episodes the way Plex's
  /// own play queue does — so the client-side next/previous queue matches
  /// streaming, downloads, and offline playback (#1416/#1414). The server sort
  /// ([_episodeOrderQueryParameters]) only keeps paging stable;
  /// [sortEpisodesByWatchOrder] then orders the assembled list, leaving a single
  /// definition of "episode order".
  ///
  /// Uses [_queueFields] (`UserData` + `PremiereDate`) instead of the full
  /// browse field set so the response stays small even for shows with thousands
  /// of episodes.
  ///
  /// Paged in [_episodeQueuePageSize] chunks so long-running shows still get
  /// a complete client-side next/previous queue without one huge response.
  @override
  Future<List<MediaItem>?> fetchClientSideEpisodeQueue(String seriesId) async {
    final all = <MediaItem>[];
    var startIndex = 0;
    int? totalRecordCount;

    while (totalRecordCount == null || startIndex < totalRecordCount) {
      final response = await _http.get(
        '/Shows/${_segment(seriesId)}/Episodes',
        queryParameters: {
          'userId': connection.userId,
          'Fields': _queueFields,
          'StartIndex': '$startIndex',
          'Limit': '$_episodeQueuePageSize',
          'IsMissing': 'false',
          'IsVirtualUnaired': 'false',
          ..._episodeOrderQueryParameters,
          ...jellyfinImageQueryParameters,
        },
      );
      throwIfHttpError(response);
      final data = response.data;
      final page = _mapItems(_itemsArray(data));
      all.addAll(page);
      if (data is Map<String, dynamic>) {
        final rawTotal = data['TotalRecordCount'];
        if (rawTotal is int) totalRecordCount = rawTotal;
      }
      if (page.length < _episodeQueuePageSize) break;
      startIndex += page.length;
    }

    // Server lists Specials first (ParentIndexNumber asc); reorder into the
    // shared aired watch order so online next/prev matches offline + downloads.
    sortEpisodesByWatchOrder(all);
    return all;
  }

  @override
  Future<List<MediaItem>> searchItems(String query, {int limit = 100}) => _search(query, limit: limit);

  Future<List<MediaItem>> _search(String query, {required int limit, String? libraryId}) async {
    final response = await _http.get(
      '/Items',
      queryParameters: {
        'userId': connection.userId,
        'SearchTerm': query,
        'ParentId': ?libraryId,
        'Recursive': 'true',
        'Limit': limit.toString(),
        'IncludeItemTypes': 'Movie,Series,Episode',
        'Fields': _browseFields,
        ...jellyfinImageQueryParameters,
      },
    );
    throwIfHttpError(response);
    return _mapItems(_itemsArray(response.data));
  }

  /// SRCH-2: actor/person hits, via Jellyfin's own `/Persons` endpoint
  /// (distinct from `/Items` — a person is not a `BaseItemDto` playable item,
  /// it is filtered on `searchTerm` and returns its own `Items[]` of person
  /// records with `Id`/`Name`/`PrimaryImageTag`). Never throws: a person
  /// search failure must not fail the movie/show search alongside it.
  ///
  /// No `@override` — [PersonSearchClient] is only in `JellyfinClient`'s own
  /// `implements` clause, not this mixin's `on` constraint, the same reason
  /// `_absolutizeImagePath`'s forward declaration above carries none either.
  Future<List<MediaItem>> searchPeople(String query, {int limit = 100}) async {
    try {
      final response = await _http.get(
        '/Persons',
        queryParameters: {
          'userId': connection.userId,
          'searchTerm': query,
          'Limit': limit.toString(),
          'enableImages': 'true',
        },
      );
      throwIfHttpError(response);
      final results = <MediaItem>[];
      for (final person in _itemsArray(response.data)) {
        final id = person['Id'] as String?;
        final name = person['Name'] as String?;
        if (id == null || name == null || name.isEmpty) continue;
        final tag = person['PrimaryImageTag'] as String?;
        final thumbPath = tag != null ? _absolutizeImagePath('/Items/${_segment(id)}/Images/Primary?tag=$tag') : null;
        results.add(
          MediaItem(
            id: id,
            backend: MediaBackend.jellyfin,
            kind: MediaKind.unknown,
            title: name,
            thumbPath: thumbPath,
            serverId: serverId.value,
            serverName: serverName,
          ),
        );
      }
      return results;
    } catch (e, st) {
      appLogger.w('Jellyfin person search failed', error: e, stackTrace: st);
      return const [];
    }
  }

  @override
  Future<List<MediaItem>> fetchPersonMedia(String personId) async {
    final all = <MediaItem>[];
    var start = 0;
    while (true) {
      final page = await fetchPersonMediaPage(personId, start: start, size: _pagedListPageSize);
      if (page.items.isEmpty) break;
      all.addAll(page.items);
      start += page.items.length;
      if (start >= page.totalCount) break;
    }
    return all;
  }

  @override
  Future<LibraryPage<MediaItem>> fetchPersonMediaPage(
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) => _personMediaPage(personId, start: start, size: size, abort: abort);

  // The lists below are asked with `ParentId` alone, which Jellyfin and Emby
  // both answer exactly; not every server combines it with `Ids`.

  /// No NextUp for films, and no look at when a series was last watched: the
  /// list of the whole server has these rows and that date.
  Future<List<MediaItem>> fetchContinueWatchingInLibrary(MediaLibrary library) async {
    final rows = await Future.wait([
      _resumeRows(libraryId: library.id),
      if (library.kind != MediaKind.movie) _nextUpRows(_fetchItemsArray, libraryId: library.id),
    ]);
    return _inLibrary(_mapItems(rows.expand((row) => row).toList()), library.id);
  }

  Future<List<MediaItem>> fetchFavoritesInLibrary(MediaLibrary library) async {
    const size = 200;
    final items = <MediaItem>[];
    LibraryPage<MediaItem> page;
    do {
      page = await _favoritesPage(offset: items.length, limit: size, libraryId: library.id);
      items.addAll(page.items);
    } while (page.items.isNotEmpty && items.length < page.totalCount);
    return _inLibrary(items, library.id);
  }

  Future<List<MediaItem>> searchItemsInLibrary(MediaLibrary library, String query, {int limit = 100}) async =>
      _inLibrary(await _search(query, limit: limit, libraryId: library.id), library.id);

  Future<List<MediaItem>> findAllByIdentityInLibrary(MediaLibrary library, MediaIdentity identity) async =>
      _inLibrary(identity.pickAllMatches(await _identitySearchCandidates(identity, libraryId: library.id)), library.id);

  Future<LibraryPage<MediaItem>> fetchPersonMediaPageInLibrary(
    String libraryId,
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    final page = await _personMediaPage(personId, libraryId: libraryId, start: start, size: size, abort: abort);
    return page.copyWith(items: _inLibrary(page.items, libraryId));
  }

  /// Titles asked of [libraryId] are in it, whatever folder their own row
  /// names. Only a row that names its library itself keeps that.
  List<MediaItem> _inLibrary(List<MediaItem> items, String libraryId) => [
    for (final item in items)
      if (item.raw?['ParentLibraryId'] case final String topId when topId.isNotEmpty)
        item
      else
        item.copyWith(libraryId: libraryId),
  ];

  Future<LibraryPage<MediaItem>> _personMediaPage(
    String personId, {
    String? libraryId,
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    final offset = start ?? 0;
    final pageSize = size ?? _pagedListPageSize;
    final response = await _http.get(
      '/Items',
      queryParameters: {
        'userId': connection.userId,
        'PersonIds': personId,
        'ParentId': ?libraryId,
        'IncludeItemTypes': 'Movie,Series',
        'Recursive': 'true',
        'StartIndex': offset.toString(),
        'Limit': pageSize.toString(),
        'Fields': _browseFields,
        'SortBy': 'PremiereDate,ProductionYear,SortName',
        'SortOrder': 'Descending,Descending,Ascending',
        'CollapseBoxSetItems': 'false',
        ...jellyfinImageQueryParameters,
      },
      abort: abort,
    );
    throwIfHttpError(response);
    return _pagedMediaItems(response.data, offset: offset, requestedSize: pageSize);
  }

  @override
  Future<List<MediaItem>> fetchRecentlyAdded({int limit = 50}) async {
    // Matches userLibraryApi.getLatestMedia in the Jellyfin SDK.
    final response = await _http.get(
      '/Users/${_segment(connection.userId)}/Items/Latest',
      queryParameters: {
        'Limit': limit.toString(),
        // The candidate pool reads this list; the home hero shares the call.
        'Fields': _poolFields,
        'IncludeItemTypes': 'Movie,Series,Episode',
        ...jellyfinImageQueryParameters,
      },
    );
    throwIfHttpError(response);
    final data = response.data;
    // Latest returns a bare array, not an Items wrapper.
    if (data is List) {
      return _mapItems(data.whereType<Map<String, dynamic>>());
    }
    return _mapItems(_itemsArray(data));
  }

  /// One request with nothing to load per series, so [hiddenLibraryKeys] is
  /// left to the caller's filter. Only the size changes: with hidden libraries
  /// it asks for at least fifty, so hidden series do not leave the row short.
  @override
  Future<List<MediaItem>> fetchRecentlyAddedShows({int limit = 50, Set<String>? hiddenLibraryKeys}) =>
      _seriesByLastContent(limit: (hiddenLibraryKeys?.isNotEmpty ?? false) && limit < 50 ? 50 : limit);

  /// The most time the row waits for dates, as `EpisodeDateScans.budget`.
  static const _embyRowDatesBudget = Duration(seconds: 6);

  /// Series ordered on `DateLastContentAdded`: the series that most recently
  /// got a new season or episode first, one item per series. The mapper puts
  /// `DateLastMediaAdded` on `lastContentAddedAt`, which the cross-server row
  /// sorts on. Emby's `/Items` takes no user parameter, so Emby gets
  /// `/Users/{id}/Items`, as `listPlayedItemsOf` does, and it sends no date
  /// with a series: that is read from its newest episodes.
  ///
  /// Not `/Items/Latest`: that leaves out a series the user has watched, and
  /// Jellyfin 10.11 calls a series watched after one episode.
  ///
  /// Throws when the server gave no list.
  Future<List<MediaItem>> _seriesByLastContent({required int limit, String? libraryId}) async {
    final response = await _http.get(
      connection.isEmby ? '/Users/${_segment(connection.userId)}/Items' : '/Items',
      queryParameters: {
        if (!connection.isEmby) 'userId': connection.userId,
        'ParentId': ?libraryId,
        'IncludeItemTypes': 'Series',
        'Recursive': 'true',
        'SortBy': 'DateLastContentAdded',
        'SortOrder': 'Descending',
        'Limit': limit.toString(),
        'Fields': '$_browseFields,DateLastMediaAdded',
        ...jellyfinImageQueryParameters,
      },
    );
    throwIfHttpError(response);
    if (!_isItemsAnswer(response.data)) throw const _NoListAnswer();
    final series = _mapItems(_itemsArray(response.data));
    if (!connection.isEmby || series.isEmpty) return series;
    // The dates only order the row: without them, or without them in time, the
    // series stand on what is known.
    final scan = EpisodeDateScan(_embyEpisodesNewestFirst(libraryId), cap: 900);
    final abort = AbortController();
    try {
      await scan.dateShows([for (final item in series) item.id], abort: abort).timeout(_embyRowDatesBudget);
    } catch (e, st) {
      scan.cancel();
      abort.abort(timedOut: e is TimeoutException);
      appLogger.w('Emby $serverId: no episode dates for the series row', error: e, stackTrace: st);
    }
    return [
      for (final item in series)
        if (scan.latestOf(item.id) case final at?)
          item.copyWith(lastContentAddedAt: at)
        else
          item.copyWith(lastContentSortKey: scan.bound),
    ];
  }

  /// Films by `/Items/Latest`, with `GroupItems` off: Emby (4.10.3) only gives
  /// films by themselves when nothing is grouped. Series by
  /// [_seriesByLastContent], as the row over all libraries.
  Future<List<MediaItem>> fetchNewestInLibrary(String libraryId, {required MediaKind kind, required int limit}) async {
    if (kind == MediaKind.show) {
      return _inLibrary(await _seriesByLastContent(limit: limit, libraryId: libraryId), libraryId);
    }
    final response = await _http.get(
      '/Users/${_segment(connection.userId)}/Items/Latest',
      queryParameters: {
        'ParentId': libraryId,
        'Limit': limit.toString(),
        'Fields': _poolFields,
        'IncludeItemTypes': 'Movie',
        'GroupItems': 'false',
        ...jellyfinImageQueryParameters,
      },
    );
    throwIfHttpError(response);
    if (!_isItemsAnswer(response.data)) throw const _NoListAnswer();
    final items = _mapItems(_itemsArray(response.data)).where((item) => item.kind == kind).toList();
    return _inLibrary(items, libraryId);
  }

  /// Complete, uncached current-user resume evidence for spoiler context.
  /// Unlike the Home row this never merges NextUp or collapses by series.
  /// Null means unsupported/incomplete/malformed coverage, never "no progress".
  Future<List<MediaItem>?> readCurrentUserResumePositions({
    required List<MediaLibrary> visibleLibraries,
    required void Function() checkCurrent,
  }) async {
    if (isOfflineMode || connection.isEmby || visibleLibraries.length > 12) return null;
    List<Map<String, dynamic>>? complete(Object? data) {
      if (data is! Map<String, dynamic> || data['Items'] is! List || data['TotalRecordCount'] is! int) return null;
      final raw = data['Items'] as List, total = data['TotalRecordCount'] as int;
      if (total < 0 || total > 100 || total != raw.length || raw.any((item) => item is! Map<String, dynamic>)) {
        return null;
      }
      final items = raw.cast<Map<String, dynamic>>();
      if (items.any((item) => item['Id'] is! String || (item['Id'] as String).isEmpty) ||
          items.map((item) => item['Id']).toSet().length != items.length) {
        return null;
      }
      return items;
    }

    MediaItem? position(Map<String, dynamic> dto) {
      final user = dto['UserData'];
      if (user is! Map<String, dynamic> ||
          user['Played'] is! bool ||
          user['PlaybackPositionTicks'] is! int ||
          (user['PlaybackPositionTicks'] as int) < 0) {
        return null;
      }
      // Resume context needs no names, summaries, cast, images or raw payload.
      return _mapItem({
        for (final key in [
          'Id',
          'Type',
          'SeasonId',
          'ParentId',
          'SeriesId',
          'ParentIndexNumber',
          'IndexNumber',
          'RunTimeTicks',
          'UserData',
        ])
          if (dto.containsKey(key)) key: dto[key],
      });
    }

    final positions = <String, MediaItem>{};
    for (final library in visibleLibraries) {
      checkCurrent();
      if (library.serverId != serverId.value || library.id.isEmpty) return null;
      final response = await _http.get(
        connection.resumeItemsPath,
        queryParameters: {
          'userId': connection.userId,
          'ParentId': library.id,
          'Recursive': 'true',
          'StartIndex': '0',
          'Limit': '101',
          'EnableUserData': 'true',
          'EnableTotalRecordCount': 'true',
          'ExcludeActiveSessions': 'false',
          'MediaTypes': 'Video',
          'Fields': 'UserData',
        },
      );
      checkCurrent();
      throwIfHttpError(response);
      final rows = complete(response.data);
      if (rows == null) return null;
      for (final dto in rows) {
        final item = position(dto);
        if (item == null || (dto.containsKey('ParentLibraryId') && dto['ParentLibraryId'] != library.id)) return null;
        // Zero-progress NextUp-like records confer no boundary.
        if ((dto['UserData']['PlaybackPositionTicks'] as int) == 0) continue;
        if (item.viewOffsetMs == null ||
            item.viewOffsetMs! <= 0 ||
            item.durationMs == null ||
            item.durationMs! <= item.viewOffsetMs!) {
          return null;
        }
        // One title can be in two libraries that share a folder.
        positions.putIfAbsent(item.id, () => item.copyWith(libraryId: library.id, raw: null));
      }
    }
    return positions.values.toList();
  }

  @override
  Future<List<MediaItem>> fetchContinueWatching({int? count = 20}) async {
    final results = await Future.wait([_resumeRows(count: count), _nextUpRows(_safeFetchItemsArray, count: count)]);

    return mergeContinueWatchingAndNextUp(
      resume: _mapItems(results.first),
      nextUp: await _attachSeriesLastPlayed(_mapItems(results[1])),
      limit: count,
    );
  }

  Future<List<Map<String, dynamic>>> _resumeRows({int? count, String? libraryId}) =>
      _fetchItemsArray(connection.resumeItemsPath, {
        'userId': connection.userId,
        'ParentId': ?libraryId,
        'Limit': ?count?.toString(),
        'Fields': _browseFields,
        'MediaTypes': 'Video',
        'Recursive': 'true',
        'EnableTotalRecordCount': 'false',
        ...jellyfinImageQueryParameters,
      }, retry: _continueWatchingRetry);

  /// [fetch] decides whether a failure throws or leaves the row empty.
  Future<List<Map<String, dynamic>>> _nextUpRows(_FetchRows fetch, {int? count, String? libraryId}) =>
      fetch('/Shows/NextUp', {
        'userId': connection.userId,
        'ParentId': ?libraryId,
        'Limit': ?count?.toString(),
        // DateCreated: when the episode reached the server, the other half of
        // "new since the series was last watched" (continueWatchingFreshness).
        'Fields': '$_browseFields,DateCreated',
        'EnableResumable': 'false',
        // To someone who has not watched one episode yet, Jellyfin 10.10 gives
        // the first episode of every series. 10.11 and Emby never do.
        'DisableFirstEpisode': 'true',
        'EnableTotalRecordCount': 'false',
        ...jellyfinImageQueryParameters,
      }, retry: _continueWatchingRetry);

  @override
  Future<List<MediaHub>> fetchGlobalHubs({int limit = defaultHubPreviewLimit, bool includePlaybackHubs = true}) async {
    // Jellyfin doesn't expose a single "hubs" endpoint, so we synthesise the
    // home rows from Latest plus optional playback rows. The richer Plex Discover surface
    // is intentionally left untranslated — see ServerCapabilities.richHubs.
    final latestFuture = _safeFetchItemsArray('/Users/${_segment(connection.userId)}/Items/Latest', {
      'Limit': limit.toString(),
      'Fields': _browseFields,
      'IncludeItemTypes': 'Movie,Series,Episode',
      ...jellyfinImageQueryParameters,
    }, retry: _homeHubRetry);

    if (!includePlaybackHubs) {
      final latest = await latestFuture;
      return [
        JellyfinMappers.syntheticHub(
          mapItem: _mapItem,
          identifier: 'home.recent',
          title: t.discover.recentlyAdded,
          items: latest,
          previewLimit: limit,
          serverId: serverId,
          serverName: serverName,
        ),
      ].where((h) => h.items.isNotEmpty).toList();
    }

    final results = await Future.wait([
      latestFuture,
      _safeFetchItemsArray(connection.resumeItemsPath, {
        'userId': connection.userId,
        'Limit': limit.toString(),
        'Fields': _browseFields,
        'MediaTypes': 'Video',
        'Recursive': 'true',
        'EnableTotalRecordCount': 'false',
        ...jellyfinImageQueryParameters,
      }, retry: _homeHubRetry),
      _safeFetchItemsArray('/Shows/NextUp', {
        'userId': connection.userId,
        'Limit': limit.toString(),
        'Fields': _browseFields,
        'EnableResumable': 'false',
        'EnableTotalRecordCount': 'false',
        ...jellyfinImageQueryParameters,
      }, retry: _homeHubRetry),
      // Same wave, no extra round-trip: quality + serendipity rows the
      // Jellyfin web home never surfaces.
      _safeFetchItemsArray('/Items', {
        'userId': connection.userId,
        'Recursive': 'true',
        'IncludeItemTypes': 'Movie,Series',
        'SortBy': 'CommunityRating',
        'SortOrder': 'Descending',
        'Limit': limit.toString(),
        'Fields': _browseFields,
        'EnableTotalRecordCount': 'false',
        ...jellyfinImageQueryParameters,
      }, retry: _homeHubRetry),
      _safeFetchItemsArray('/Items', {
        'userId': connection.userId,
        'Recursive': 'true',
        'IncludeItemTypes': 'Movie,Series',
        'SortBy': 'Random',
        'Filters': 'IsUnplayed',
        'Limit': limit.toString(),
        'Fields': _browseFields,
        'EnableTotalRecordCount': 'false',
        ...jellyfinImageQueryParameters,
      }, retry: _homeHubRetry),
    ]);

    return [
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'home.continue',
        title: t.discover.continueWatching,
        items: results[1],
        previewLimit: limit,
        serverId: serverId,
        serverName: serverName,
      ),
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'home.nextup',
        title: t.discover.nextUp,
        type: 'episode',
        items: results[2],
        previewLimit: limit,
        serverId: serverId,
        serverName: serverName,
      ),
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'home.recent',
        title: t.discover.recentlyAdded,
        items: results.first,
        previewLimit: limit,
        serverId: serverId,
        serverName: serverName,
      ),
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'home.toprated',
        title: t.discover.topRated,
        items: results[3],
        previewLimit: limit,
        serverId: serverId,
        serverName: serverName,
      ),
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'home.somethingdifferent',
        title: t.discover.somethingDifferent,
        items: results[4],
        previewLimit: limit,
        serverId: serverId,
        serverName: serverName,
      ),
    ].where((h) => h.items.isNotEmpty).toList();
  }

  @override
  Future<List<MediaHub>> fetchLibraryHubs(
    String libraryId, {
    required String libraryName,
    int limit = defaultHubPreviewLimit,
    bool includePlaybackHubs = true,
    MediaKind? libraryKind,
  }) async {
    // Mirror the Jellyfin web client's per-library "Suggestions" tab:
    // Continue Watching + Next Up (TV libraries) + Recently Added.
    //
    // Issued in parallel so the recommended tab loads in one round-trip.
    // When the caller knows the library kind, skip NextUp for movie libraries;
    // Jellyfin can otherwise spend time scanning TV state only to return [].
    final latestFuture = _safeFetchItemsArray('/Users/${_segment(connection.userId)}/Items/Latest', {
      'Limit': limit.toString(),
      'ParentId': libraryId,
      'Fields': _browseFields,
      ...jellyfinImageQueryParameters,
    }, retry: _libraryHubRetry);

    if (!includePlaybackHubs) {
      final latest = await latestFuture;
      return [
        JellyfinMappers.syntheticHub(
          mapItem: _mapItem,
          identifier: 'library.$libraryId.recent',
          title: t.discover.recentlyAddedIn(library: libraryName),
          items: latest,
          previewLimit: limit,
          serverId: serverId,
          serverName: serverName,
        ),
      ].where((h) => h.items.isNotEmpty).toList();
    }

    final includeNextUp = libraryKind == null || libraryKind == MediaKind.show;
    final results = await Future.wait([
      latestFuture,
      _safeFetchItemsArray(connection.resumeItemsPath, {
        'userId': connection.userId,
        'ParentId': libraryId,
        'Limit': limit.toString(),
        'Fields': _browseFields,
        'MediaTypes': 'Video',
        'Recursive': 'true',
        'EnableTotalRecordCount': 'false',
        ...jellyfinImageQueryParameters,
      }, retry: _libraryHubRetry),
      includeNextUp
          ? _safeFetchItemsArray('/Shows/NextUp', {
              'userId': connection.userId,
              'ParentId': libraryId,
              'Limit': limit.toString(),
              'Fields': _browseFields,
              'EnableResumable': 'false',
              'EnableTotalRecordCount': 'false',
              ...jellyfinImageQueryParameters,
            }, retry: _libraryHubRetry)
          : Future.value(const <Map<String, dynamic>>[]),
    ]);

    return [
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'library.$libraryId.continue',
        title: t.discover.continueWatchingIn(library: libraryName),
        items: results[1],
        previewLimit: limit,
        serverId: serverId,
        serverName: serverName,
      ),
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'library.$libraryId.nextup',
        title: t.discover.nextUpIn(library: libraryName),
        type: 'episode',
        items: results[2],
        previewLimit: limit,
        serverId: serverId,
        serverName: serverName,
      ),
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'library.$libraryId.recent',
        title: t.discover.recentlyAddedIn(library: libraryName),
        items: results.first,
        previewLimit: limit,
        serverId: serverId,
        serverName: serverName,
      ),
    ].where((h) => h.items.isNotEmpty).toList();
  }

  /// Re-run the synthetic hub query without the preview limit so the
  /// hub-detail screen can render the full list. Branches on the
  /// identifier emitted by [fetchGlobalHubs] / [fetchLibraryHubs]:
  /// `home.recent` / `library.{id}.recent` → Latest, `*.continue` → Resume,
  /// `*.nextup` → NextUp. Unknown ids return an empty list.
  @override
  Future<List<MediaItem>> fetchMoreHubItems(String hubId, {int? limit}) async {
    try {
      final page = await fetchMoreHubItemsPage(hubId, start: 0, size: limit ?? 50);
      return page.items;
    } catch (e, st) {
      appLogger.w('JellyfinClient: failed to fetch hub items for $hubId (treating as empty)', error: e, stackTrace: st);
      return const [];
    }
  }

  @override
  Future<LibraryPage<MediaItem>> fetchMoreHubItemsPage(
    String hubId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    final offset = start ?? 0;
    final pageSize = size ?? 50;
    final effectiveLimit = pageSize.toString();
    String? parentId;
    if (hubId.startsWith('library.')) {
      final rest = hubId.substring('library.'.length);
      final dot = rest.lastIndexOf('.');
      if (dot > 0) parentId = rest.substring(0, dot);
    }
    final tail = hubId.split('.').last;
    switch (tail) {
      case 'recent':
        // Jellyfin's Latest endpoint has a Limit but no StartIndex. Expose it
        // as one bounded page so callers don't infer endless fake pages.
        if (offset > 0) return LibraryPage<MediaItem>(items: const [], totalCount: offset, offset: offset);
        return _safeFetchMediaPage(
          '/Users/${_segment(connection.userId)}/Items/Latest',
          {
            'Limit': effectiveLimit,
            'Fields': _browseFields,
            if (parentId != null) 'ParentId': parentId else 'IncludeItemTypes': 'Movie,Series,Episode',
            ...jellyfinImageQueryParameters,
          },
          offset: offset,
          requestedSize: pageSize,
          singlePage: true,
          abort: abort,
        );
      case 'continue':
        return _safeFetchMediaPage(
          connection.resumeItemsPath,
          {
            'userId': connection.userId,
            'StartIndex': offset.toString(),
            'Limit': effectiveLimit,
            'Fields': _browseFields,
            'Recursive': 'true',
            'EnableTotalRecordCount': 'true',
            if (parentId != null) 'ParentId': parentId else 'MediaTypes': 'Video',
            ...jellyfinImageQueryParameters,
          },
          offset: offset,
          requestedSize: pageSize,
          abort: abort,
        );
      case 'nextup':
        return _safeFetchMediaPage(
          '/Shows/NextUp',
          {
            'userId': connection.userId,
            'StartIndex': offset.toString(),
            'Limit': effectiveLimit,
            'Fields': _browseFields,
            'ParentId': ?parentId,
            'EnableResumable': 'false',
            'EnableTotalRecordCount': 'true',
            ...jellyfinImageQueryParameters,
          },
          offset: offset,
          requestedSize: pageSize,
          abort: abort,
        );
      case 'toprated':
        return _safeFetchMediaPage(
          '/Items',
          {
            'userId': connection.userId,
            'Recursive': 'true',
            'IncludeItemTypes': 'Movie,Series',
            'SortBy': 'CommunityRating',
            'SortOrder': 'Descending',
            'StartIndex': offset.toString(),
            'Limit': effectiveLimit,
            'Fields': _browseFields,
            'ParentId': ?parentId,
            'EnableTotalRecordCount': 'true',
            ...jellyfinImageQueryParameters,
          },
          offset: offset,
          requestedSize: pageSize,
          abort: abort,
        );
      case 'somethingdifferent':
        // Random sort re-shuffles per request, so expose one bounded page
        // instead of pretending stable pagination exists.
        if (offset > 0) return LibraryPage<MediaItem>(items: const [], totalCount: offset, offset: offset);
        return _safeFetchMediaPage(
          '/Items',
          {
            'userId': connection.userId,
            'Recursive': 'true',
            'IncludeItemTypes': 'Movie,Series',
            'SortBy': 'Random',
            'Filters': 'IsUnplayed',
            'Limit': effectiveLimit,
            'Fields': _browseFields,
            'ParentId': ?parentId,
            'EnableTotalRecordCount': 'false',
            ...jellyfinImageQueryParameters,
          },
          offset: offset,
          requestedSize: pageSize,
          singlePage: true,
          abort: abort,
        );
      default:
        return LibraryPage<MediaItem>(items: const [], totalCount: 0, offset: offset);
    }
  }

  Future<LibraryPage<MediaItem>> _safeFetchMediaPage(
    String path,
    Map<String, dynamic> queryParameters, {
    required int offset,
    required int requestedSize,
    bool singlePage = false,
    AbortController? abort,
  }) async {
    try {
      final response = await _http.get(path, queryParameters: queryParameters, abort: abort);
      throwIfHttpError(response);
      final data = response.data;
      final rawItems = data is List ? data.whereType<Map<String, dynamic>>().toList() : _itemsArray(data);
      final rawTotal = data is Map<String, dynamic> ? data['TotalRecordCount'] : null;
      final fallbackTotal = singlePage
          ? offset + rawItems.length
          : _fallbackPageTotal(offset: offset, itemCount: rawItems.length, requestedSize: requestedSize);
      return LibraryPage<MediaItem>(
        items: _mapItems(rawItems),
        totalCount: rawTotal is int ? rawTotal : fallbackTotal,
        offset: offset,
      );
    } catch (e, st) {
      appLogger.w('JellyfinClient: $path failed', error: e, stackTrace: st);
      rethrow;
    }
  }

  LibraryPage<MediaItem> _pagedMediaItems(
    Object? data, {
    required int offset,
    required int requestedSize,
    bool requireTotalCount = false,
  }) {
    final rawItems = _itemsArray(data);
    final rawTotal = data is Map<String, dynamic> ? data['TotalRecordCount'] : null;
    if (requireTotalCount &&
        (rawTotal is! int ||
            rawTotal < 0 ||
            data is! Map ||
            data['Items'] is! List ||
            (data['Items'] as List).length != _mapItems(rawItems).length))
      throw StateError('Unverified child page');
    if (!_isItemsAnswer(data)) throw const _NoListAnswer();
    final fallbackTotal = _fallbackPageTotal(offset: offset, itemCount: rawItems.length, requestedSize: requestedSize);
    return LibraryPage<MediaItem>(
      items: _mapItems(rawItems),
      totalCount: rawTotal is int ? rawTotal : fallbackTotal,
      offset: offset,
    );
  }

  @override
  Future<List<MediaItem>> fetchRecentlyWatched({int limit = 5}) async {
    final items = await _safeFetchItemsArray('/Items', {
      'userId': connection.userId,
      'Recursive': 'true',
      'IncludeItemTypes': 'Movie,Series',
      'Filters': 'IsPlayed',
      'SortBy': 'DatePlayed',
      'SortOrder': 'Descending',
      'Limit': limit.toString(),
      'Fields': _browseFields,
      ...jellyfinImageQueryParameters,
    });
    return _mapItems(items);
  }

  /// [JellyfinHistorySource]: only this connection's own user, never another
  /// account on the server (DEC-062).
  ///
  /// Both history reads throw on failure instead of reading as empty: an empty
  /// page ends the importer's paging as if it were the last one, and the
  /// watermark would then skip the plays it never read.
  Future<List<MediaItem>> fetchPlayedHistoryPage({required int startIndex, int limit = kJellyfinPageLength}) async {
    final items = await _fetchItemsArray('/Items', {
      'userId': connection.userId,
      'Recursive': 'true',
      'IncludeItemTypes': 'Movie,Episode',
      'Filters': 'IsPlayed',
      'SortBy': 'DatePlayed',
      'SortOrder': 'Descending',
      'StartIndex': startIndex.toString(),
      'Limit': limit.toString(),
      'Fields': _historyFields,
      ...jellyfinImageQueryParameters,
    });
    return _mapItems(items);
  }

  Future<List<MediaItem>> fetchResumableItems({int limit = kJellyfinResumeLimit}) async {
    final items = await _fetchItemsArray('/Items', {
      'userId': connection.userId,
      'Recursive': 'true',
      'IncludeItemTypes': 'Movie,Episode',
      'Filters': 'IsResumable',
      'Limit': limit.toString(),
      'Fields': _historyFields,
      ...jellyfinImageQueryParameters,
    });
    return _mapItems(items);
  }

  @override
  Future<List<MediaHub>> fetchRelatedHubs(String id, {int count = 10}) async {
    final response = await _http.get(
      '/Items/${_segment(id)}/Similar',
      queryParameters: {
        'userId': connection.userId,
        'Limit': count.toString(),
        'Fields': _poolFields,
        ...jellyfinImageQueryParameters,
      },
    );
    throwIfHttpError(response);
    return [
      JellyfinMappers.syntheticHub(
        mapItem: _mapItem,
        identifier: 'item.$id.similar',
        title: t.discover.moreLikeThis,
        type: 'mixed',
        items: _itemsArray(response.data),
        serverId: serverId,
        serverName: serverName,
      ),
    ].where((h) => h.items.isNotEmpty).toList();
  }

  /// Jellyfin exposes local trailers separately from special features. Combine
  /// both into Plezy's existing extras row, but keep remote/YouTube trailers
  /// out of scope because they are external URLs, not playable Jellyfin items.
  @override
  Future<List<MediaItem>> fetchExtras(String id) async {
    if (isOfflineMode) return const [];

    final results = await Future.wait([
      _safeFetchItemsArray(connection.itemExtrasPath(id, 'LocalTrailers'), {
        'userId': connection.userId,
        ...jellyfinImageQueryParameters,
      }),
      _safeFetchItemsArray(connection.itemExtrasPath(id, 'SpecialFeatures'), {
        'userId': connection.userId,
        ...jellyfinImageQueryParameters,
      }),
    ]);

    return _playableExtrasFromRaw(results.expand((items) => items));
  }

  List<MediaItem> _playableExtrasFromRaw(Iterable<Map<String, dynamic>> rawExtras) {
    final extras = <MediaItem>[];
    final seenIds = <String>{};

    for (final raw in rawExtras) {
      final item = _mapItem(raw);
      if (item == null || !item.kind.isVideo || !seenIds.add(item.id)) continue;
      extras.add(item);
    }

    return extras;
  }

  /// Jellyfin's `/Shows/NextUp` returns the *next* (unwatched) episode for each
  /// series, so those rows have no `LastPlayedDate` of their own and a Series DTO
  /// doesn't expose an aggregated one. To let the Continue Watching shelf
  /// interleave Next Up with resume items by recency, stamp each Next Up episode
  /// with its series' last-watched date, read from the most recently played
  /// episode of that series.
  Future<List<MediaItem>> _attachSeriesLastPlayed(List<MediaItem> nextUp) async {
    final pendingSeriesIds = <String>{
      for (final item in nextUp)
        if (item.kind == MediaKind.episode && item.lastViewedAt == null && item.grandparentId != null)
          item.grandparentId!,
    };
    if (pendingSeriesIds.isEmpty) return nextUp;

    // One lightweight pass over the most recently played episodes server-wide,
    // ordered DatePlayed-descending so the first time we see a series is its
    // newest play. We deliberately do NOT filter on the Played flag: Jellyfin's
    // own NextUp ranks series by MAX(LastPlayedDate) across every episode, and an
    // episode can carry a LastPlayedDate while Played==false (started but not
    // finished, or later marked unwatched). Filtering to IsPlayed would miss
    // those and leave such series un-dated. Null dates sort last, so the limit
    // still captures the genuinely-recent episodes; a series whose last play
    // falls beyond the window keeps a null date and degrades to its addedAt in
    // the sort — it would rank near the bottom anyway, being least-recent.
    final rawPlayed = await _safeFetchItemsArray('/Items', {
      'userId': connection.userId,
      'IncludeItemTypes': 'Episode',
      'Recursive': 'true',
      'SortBy': 'DatePlayed',
      'SortOrder': 'Descending',
      'Fields': _queueFields,
      'Limit': _continueWatchingSeriesLookback.toString(),
      'EnableImages': 'false',
      'EnableTotalRecordCount': 'false',
    });

    final lastPlayedBySeries = <String, int>{};
    for (final episode in _mapItems(rawPlayed)) {
      final seriesId = episode.grandparentId;
      final playedAt = episode.lastViewedAt;
      if (seriesId == null || playedAt == null) continue;
      if (!pendingSeriesIds.contains(seriesId)) continue;
      lastPlayedBySeries.putIfAbsent(seriesId, () => playedAt);
    }
    await _fillFreshSeriesLastPlayed(nextUp, pendingSeriesIds, lastPlayedBySeries);
    if (lastPlayedBySeries.isEmpty) return nextUp;

    return [
      for (final item in nextUp)
        if (item.lastViewedAt == null && lastPlayedBySeries[item.grandparentId] != null)
          item.copyWith(lastViewedAt: lastPlayedBySeries[item.grandparentId])
        else
          item,
    ];
  }

  /// A series last watched before the lookback window above keeps no date, and
  /// that is exactly the series a new episode brings back after months. For the
  /// next-up rows added in the last two weeks whose series is still undated, ask
  /// for the one newest played episode of that series. Bounded, parallel, and a
  /// failed lookup leaves the series undated, so it is never called new.
  Future<void> _fillFreshSeriesLastPlayed(
    List<MediaItem> nextUp,
    Set<String> pendingSeriesIds,
    Map<String, int> lastPlayedBySeries,
  ) async {
    final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final seriesIds = <String>{
      for (final item in nextUp)
        if (item.kind == MediaKind.episode &&
            item.grandparentId != null &&
            pendingSeriesIds.contains(item.grandparentId) &&
            !lastPlayedBySeries.containsKey(item.grandparentId) &&
            item.addedAt != null &&
            nowSeconds - item.addedAt! <= continueWatchingFreshWindow.inSeconds)
          item.grandparentId!,
    }.take(_freshSeriesLastPlayedLookups);

    await Future.wait([
      for (final seriesId in seriesIds)
        () async {
          final raw = await _safeFetchItemsArray('/Items', {
            'userId': connection.userId,
            'ParentId': seriesId,
            'IncludeItemTypes': 'Episode',
            'Recursive': 'true',
            'SortBy': 'DatePlayed',
            'SortOrder': 'Descending',
            'Fields': _queueFields,
            'Limit': '1',
            'EnableImages': 'false',
            'EnableTotalRecordCount': 'false',
          });
          final playedAt = _mapItems(raw).firstOrNull?.lastViewedAt;
          if (playedAt != null) lastPlayedBySeries[seriesId] = playedAt;
        }(),
    ]);
  }

  /// GET [path], optionally under a hub-surface transport policy ([retry]):
  /// bounded transient retries with per-attempt timeouts and **no endpoint
  /// failover** — a slow hub row must not move the whole client off an
  /// otherwise working endpoint (same policy as Plex's three hub fetches;
  /// see [retryTransientMediaServerCall] / [FailoverHttpClient]).
  Future<MediaServerResponse> _getItemsResponse(
    String path,
    Map<String, dynamic> queryParameters,
    _HubRetryPolicy? retry,
  ) {
    if (retry == null) return _http.get(path, queryParameters: queryParameters);
    return retryTransientMediaServerCall(
      operation: retry.operation,
      attemptTimeouts: retry.attemptTimeouts,
      call: (timeout, abort) => _http.get(
        path,
        queryParameters: queryParameters,
        timeout: timeout,
        abort: abort,
        allowEndpointFailover: false,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _fetchItemsArray(
    String path,
    Map<String, dynamic> queryParameters, {
    _HubRetryPolicy? retry,
  }) async {
    final response = await _getItemsResponse(path, queryParameters, retry);
    throwIfHttpError(response);
    return _itemsArray(response.data);
  }

  Future<List<Map<String, dynamic>>> _safeFetchItemsArray(
    String path,
    Map<String, dynamic> queryParameters, {
    _HubRetryPolicy? retry,
  }) async {
    try {
      final response = await _getItemsResponse(path, queryParameters, retry);
      throwIfHttpError(response);
      final data = response.data;
      if (data is List) {
        return data.whereType<Map<String, dynamic>>().toList();
      }
      return _itemsArray(data);
    } catch (e, st) {
      appLogger.w('JellyfinClient: $path failed (treating as empty)', error: e, stackTrace: st);
      return const [];
    }
  }
}
