/// WRITES TO THE SERVER. Run it only against a throwaway test server: it
/// signs in as an admin, replaces the first movie's primary image, creates and
/// deletes a playlist and a collection, and toggles watch state, rating and
/// favorite. The overview edit is restored; the uploaded poster is not.
///
/// Live smoke test against a real Emby server (DEC-141). Skipped unless
/// `PLEYA_EMBY_URL`, `PLEYA_EMBY_USER` and `PLEYA_EMBY_PASSWORD` are set; the PR
/// checks never run it. Expects at least one movie with an external subtitle and one
/// series episode. Every step runs even when an earlier one fails, and every
/// non-2xx response is printed, so one run shows every place Emby differs.
///
///   PLEYA_EMBY_URL=http://localhost:18096 PLEYA_EMBY_USER=pleya \
///   PLEYA_EMBY_PASSWORD=... flutter test test/live/emby_live_test.dart
///
/// `scripts/media_server_proof.sh` runs it weekly against throwaway containers
/// with made-up titles and sets `PLEYA_LIVE_SEEDED=1`: then the exact titles,
/// tracks and rows are known and checked too. `PLEYA_LIVE_MEDIA` is the media
/// folder on this machine; the test adds an episode there.
library;

import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/metadata_edit/jellyfin_metadata_edit_adapter.dart';
import 'package:pleya/models/transcode_quality_preset.dart';
import 'package:pleya/services/jellyfin_api_cache.dart';
import 'package:pleya/services/jellyfin_auth_header.dart';
import 'package:pleya/services/jellyfin_auth_service.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/playback_initialization_types.dart';
import 'package:pleya/services/playlist_items_loader.dart';

class _LoggingClient extends http.BaseClient {
  _LoggingClient(this.headers);
  final Map<String, String> headers;
  final http.Client _inner = http.Client();
  final failures = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    headers.forEach((k, v) => request.headers.putIfAbsent(k, () => v));
    final response = await _inner.send(request);
    // fetchChildren tries `/Shows/{id}/Seasons` first and falls back on 404
    // for a season id; Jellyfin answers the same way.
    final seasonsProbe = response.statusCode == 404 && request.url.path.endsWith('/Seasons');
    if (response.statusCode >= 300 && !seasonsProbe)
      failures.add('${request.method} ${request.url.path}?${request.url.query} -> ${response.statusCode}');
    return response;
  }
}

void main() {
  final env = Platform.environment;
  final url = env['PLEYA_EMBY_URL'];
  final skip = url == null ? 'PLEYA_EMBY_URL not set' : null;
  // PLEYA_LIVE_EXPECT=jellyfin runs the same walk against a Jellyfin server,
  // to prove the Emby branches left Jellyfin alone.
  final expectEmby = env['PLEYA_LIVE_EXPECT'] != 'jellyfin';
  final seeded = env['PLEYA_LIVE_SEEDED'] == '1';

  test('the Jellyfin client works end to end against ${expectEmby ? 'Emby' : 'Jellyfin'}', skip: skip, () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    JellyfinApiCache.initialize(db);
    addTearDown(db.close);

    final auth = JellyfinConnectionAuthService(clientName: 'Pleya', clientVersion: '1.0', deviceName: 'Pleya');
    final info = await auth.probe(url!);
    expect(info.isEmby, expectEmby, reason: 'probe must tell Emby and Jellyfin apart');
    final connection = await auth.authenticateByName(
      baseUrl: url,
      username: env['PLEYA_EMBY_USER']!,
      password: env['PLEYA_EMBY_PASSWORD'] ?? '',
      deviceId: 'pleya-live-test',
      serverInfo: info,
    );
    expect(connection.isEmby, expectEmby);
    expect(await auth.validate(connection), isTrue, reason: 'validate uses the current-user route');
    expect(
      await auth.isQuickConnectEnabled(url),
      !expectEmby,
      reason: 'Emby has no QuickConnect; Jellyfin 10.7+ enables it by default',
    );

    final authValue = buildJellyfinAuthHeader(
      clientName: 'Pleya',
      clientVersion: '1.0',
      deviceName: 'Pleya',
      deviceId: connection.deviceId,
      accessToken: connection.accessToken,
    );
    final net = _LoggingClient({
      ...jellyfinAuthHeaders(authValue, isEmby: expectEmby),
      'Content-Type': 'application/json',
    });
    final client = JellyfinClient.forTesting(connection: connection, httpClient: net);
    // MultiServerManager wires this from Policy.IsAdministrator in the app.
    client.canManageServerMetadata = () => connection.isAdministrator;
    expect(connection.isAdministrator, isTrue, reason: 'Emby admin must arrive as isAdministrator');
    addTearDown(client.close);

    final errors = <String>[];
    Future<T?> step<T>(String name, Future<T> Function() body) async {
      final before = net.failures.length;
      try {
        final result = await body();
        final failed = net.failures.sublist(before);
        stdout.writeln('${failed.isEmpty ? 'OK  ' : 'HTTP'} $name ${failed.isEmpty ? '' : failed}');
        if (failed.isNotEmpty) errors.add('$name: $failed');
        return result;
      } catch (e) {
        stdout.writeln('FAIL $name: $e ${net.failures.sublist(before)}');
        errors.add('$name: $e');
        return null;
      }
    }

    void check(String name, bool ok) {
      stdout.writeln('${ok ? 'OK  ' : 'FAIL'} $name');
      if (!ok) errors.add(name);
    }

    void checkTitles(String name, Iterable<MediaItem>? items, List<String> wanted) {
      final got = [...?items?.map((i) => i.title ?? '')]..sort();
      check('$name: $got, expected $wanted', const ListEquality<String>().equals(got, wanted));
    }

    check('health', await step('checkHealth', client.isHealthy) == true);
    // A connection saved before Emby support has isEmby false; the health
    // check must detect Emby, migrate and come online, and leave Jellyfin alone.
    final legacy = JellyfinClient.forTesting(
      connection: connection.copyWith(isEmby: false),
      httpClient: _LoggingClient({
        ...jellyfinAuthHeaders(authValue, isEmby: false),
        'Content-Type': 'application/json',
      }),
    );
    addTearDown(legacy.close);
    check('legacy connection healthy', await step('legacy checkHealth', legacy.isHealthy) == true);
    check('legacy connection migrated', legacy.connection.isEmby == expectEmby);
    await step('fetchUserProfile', client.fetchUserProfile);
    final libraries = await step('fetchLibraries', client.fetchLibraries) ?? const [];
    check('two libraries', libraries.length >= 2);
    final movies = libraries.firstWhere((l) => l.kind == MediaKind.movie);
    final shows = libraries.firstWhere((l) => l.kind == MediaKind.show);

    final page = await step('fetchLibraryContent', () => client.fetchLibraryContent(movies.id, const LibraryQuery()));
    // The list comes in the server's own order; seeded, the film with the
    // external subtitle is this one.
    final movie = page?.items.firstWhereOrNull((i) => !seeded || i.title == 'Bunny Bos');
    check('a movie', movie != null);
    if (movie == null) fail(errors.join('\n'));
    // Emby leaves these out of a list unless asked (see `_embyListFields`).
    check('a list row has its year', page!.items.any((i) => i.year != null));

    final filters = await step('fetchLibraryFiltersWithValues', () => client.fetchLibraryFiltersWithValues(movies.id));
    check('year filter offered', filters?.filters.any((f) => f.filter == 'year') ?? false);
    await step('fetchFirstCharacters', () => client.fetchFirstCharacters(movies.id));
    final detail = await step('fetchItem', () => client.fetchItem(movie.id));
    check('item detail', detail?.id == movie.id);
    await step('fetchItemWithOnDeck', () => client.fetchItemWithOnDeck(movie.id));
    await step('fetchExtras', () => client.fetchExtras(movie.id));
    await step('fetchRelatedHubs', () => client.fetchRelatedHubs(movie.id));
    await step('fetchExternalIds', () => client.fetchExternalIds(movie.id));
    await step('getFileInfo', () => client.getFileInfo(movie));
    final search = await step('searchItems', () => client.searchItems('Bunny'));
    check('search finds the movie', search?.any((i) => i.id == movie.id) ?? false);
    await step('searchPeople', () => client.searchPeople('a'));
    final recent = await step('fetchRecentlyAdded', client.fetchRecentlyAdded);
    final recentShows = await step('fetchRecentlyAddedShows', client.fetchRecentlyAddedShows);
    final homeRows = await step('fetchGlobalHubs', client.fetchGlobalHubs);
    final filmRows = await step(
      'fetchLibraryHubs',
      () => client.fetchLibraryHubs(movies.id, libraryName: movies.title, libraryKind: MediaKind.movie),
    );
    await step('fetchSortOptions', () => client.fetchSortOptions(movies.id));

    final showPage = await step(
      'fetchLibraryContent shows',
      () => client.fetchLibraryContent(shows.id, const LibraryQuery(kind: MediaKind.show)),
    );
    const films = ['Bunny Bos', 'Citroen Straat', 'Duin en Dal'];
    const series = ['Proefserie 1', 'Proefserie 2', 'Proefserie 3'];
    if (seeded) {
      checkTitles('film list', page.items, films);
      checkTitles('film search', search, ['Bunny Bos']);
      checkTitles('series list', showPage?.items, series);
      checkTitles('recently added films', recent?.where((i) => i.kind == MediaKind.movie), films);
      // Emby puts films between the series; the app leaves those out.
      checkTitles('recently added series', recentShows?.where((i) => i.kind == MediaKind.show), series);
      final newFilms = await step(
        'fetchNewestInLibrary films',
        () => client.fetchNewestInLibrary(movies.id, kind: MediaKind.movie, limit: 50),
      );
      checkTitles('newest films per library', newFilms, films);
      final newSeries = await step(
        'fetchNewestInLibrary series',
        () => client.fetchNewestInLibrary(shows.id, kind: MediaKind.show, limit: 50),
      );
      checkTitles('newest series per library', newSeries, series);
      final found = await step('searchItems series', () => client.searchItems('Proefserie'));
      checkTitles('series search', found?.where((i) => i.kind == MediaKind.show), series);
      // The home rows, one title each: Jellyfin lists a series twice in Recent.
      for (final row in ['recent', 'toprated', 'somethingdifferent']) {
        final items = homeRows?.firstWhereOrNull((h) => h.id == 'home.$row')?.items;
        final named = items?.where((i) => i.kind == MediaKind.movie || i.kind == MediaKind.show);
        checkTitles('home row $row', named?.groupListsBy((i) => i.title).values.map((l) => l.first), [
          ...films,
          ...series,
        ]);
      }
      final filmRow = filmRows?.firstWhereOrNull((h) => h.id == 'library.${movies.id}.recent')?.items;
      checkTitles('library row recent', filmRow, films);
    }
    final show = showPage?.items.firstOrNull;
    if (show != null) {
      final seasons = await step('fetchChildren seasons', () => client.fetchChildren(show.id)) ?? const [];
      if (seasons.isNotEmpty) {
        final episodes = await step('fetchChildren episodes', () => client.fetchChildren(seasons.first.id));
        check('an episode', episodes?.isNotEmpty ?? false);
        if (seeded && episodes != null && episodes.length == 2) {
          // Next up: with the first episode watched, the second one is offered.
          await step('markWatched episode', () => client.markWatched(episodes.first));
          final next = await step('fetchContinueWatching next up', client.fetchContinueWatching);
          check('next episode offered', next?.map((i) => i.id).join() == episodes.last.id);
          await step('markUnwatched episode', () => client.markUnwatched(episodes.first));
          check('episode unwatched', (await client.fetchItem(episodes.first.id))?.viewCount == 0);
        } else if (seeded) {
          check('two episodes ${episodes?.map((e) => '${e.title} ${e.index}').toList()}', false);
        }
      }
      await step('fetchPlayableDescendants', () => client.fetchPlayableDescendants(show.id));
    }

    // Playback: direct play, then a transcode. The player has only the key in
    // the address, so these requests go without the client's sign-in headers.
    final player = http.Client();
    addTearDown(player.close);
    // A server may hand out video and subtitles without any key. A wrong key then
    // shows only on a route that does ask for it.
    Future<void> checkKey(String name, String address) async {
      final route = Uri.parse('${connection.baseUrl}/Users/${connection.userId}');
      final res = await player.get(route.replace(queryParameters: Uri.parse(address).queryParameters));
      check('$name address signs in (${res.statusCode})', res.statusCode == 200);
    }

    final direct = await step(
      'getPlaybackInitialization direct',
      () => client.getPlaybackInitialization(
        PlaybackInitializationOptions(metadata: detail ?? movie, selectedMediaIndex: 0),
      ),
    );
    check('direct play url', direct?.videoUrl != null && !direct!.isTranscoding);
    check('reported as DirectPlay (${direct?.playMethod})', direct?.playMethod == 'DirectPlay');
    // Only when the library has scrub previews. Jellyfin 12 needs `ApiKey` here.
    final trickplay = direct?.mediaInfo?.trickplayByWidth;
    if (!expectEmby && trickplay != null && trickplay.isNotEmpty) {
      final tile = client.buildTrickplayTileUrl(
        movie.id,
        trickplay.keys.first,
        0,
        mediaSourceId: direct?.mediaInfo?.mediaSourceId,
      );
      final res = await player.get(Uri.parse(tile));
      check('scrub preview serves (${res.statusCode})', res.statusCode == 200);
    }
    check('external subtitle listed', direct?.externalSubtitles.isNotEmpty ?? false);
    if (seeded) {
      final audio = [...?direct?.mediaInfo?.audioTracks.map((t) => t.languageCode)];
      check('audio tracks $audio', const ListEquality<String?>().equals(audio, ['eng', 'nld']));
      final subs = [...?direct?.mediaInfo?.subtitleTracks];
      check('subtitle tracks ${subs.map((t) => t.languageCode).toList()}', subs.length == 2);
    }
    if (direct?.videoUrl != null) {
      await checkKey('stream', direct!.videoUrl!);
      final res = await player.send(
        http.Request('GET', Uri.parse(direct.videoUrl!))..headers['Range'] = 'bytes=0-1023',
      );
      check('stream url serves bytes (${res.statusCode})', res.statusCode == 200 || res.statusCode == 206);
      await res.stream.drain<void>();
    }
    for (final sub in direct?.externalSubtitles ?? const []) {
      await checkKey('subtitle', sub.uri);
      final res = await player.get(Uri.parse(sub.uri));
      check('subtitle url serves (${res.statusCode})', res.statusCode == 200 && res.body.contains('Emby'));
    }
    final transcode = await step(
      'getPlaybackInitialization transcode',
      () => client.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: detail ?? movie,
          selectedMediaIndex: 0,
          qualityPreset: TranscodeQualityPreset.values.firstWhere((p) => p != TranscodeQualityPreset.original),
        ),
      ),
    );
    check('transcode url', transcode?.videoUrl != null && transcode!.isTranscoding);
    if (transcode?.videoUrl != null) {
      await checkKey('transcode', transcode!.videoUrl!);
      final res = await player.get(Uri.parse(transcode.videoUrl!));
      check('transcode playlist serves (${res.statusCode})', res.statusCode == 200 && res.body.contains('#EXTM3U'));
    }

    // Progress, resume and watch state.
    const pos = Duration(seconds: 120);
    const dur = Duration(seconds: 480);
    await step('reportPlaybackStarted', () => client.reportPlaybackStarted(itemId: movie.id, position: Duration.zero));
    await step(
      'reportPlaybackProgress',
      () => client.reportPlaybackProgress(itemId: movie.id, position: pos, duration: dur),
    );
    await step(
      'reportPlaybackStopped',
      () => client.reportPlaybackStopped(itemId: movie.id, position: pos, duration: dur),
    );
    final resume = await step('fetchContinueWatching', client.fetchContinueWatching);
    check('movie is resumable', resume?.any((i) => i.id == movie.id) ?? false);
    // Only what was started has a date.
    final started = resume?.where((i) => (i.viewOffsetMs ?? 0) > 0).toList();
    check('resume row has its date', started?.every((i) => i.lastViewedAt != null) ?? false);
    if (seeded) {
      // No episode is watched at this point, so no series may be here.
      checkTitles('Continue Watching holds only what was started', resume, ['Bunny Bos']);
    }
    final resumed = await step('fetchItem after progress', () => client.fetchItem(movie.id));
    check('resume offset stored (${resumed?.viewOffsetMs})', (resumed?.viewOffsetMs ?? 0) > 110000);
    check('Continue Watching removal only on Emby', client.capabilities.continueWatchingRemoval == expectEmby);
    if (expectEmby) {
      await step('removeFromContinueWatching', () => client.removeFromContinueWatching(movie));
      final afterHide = await step('fetchContinueWatching after hide', client.fetchContinueWatching);
      check('hidden from Continue Watching', !(afterHide?.any((i) => i.id == movie.id) ?? true));
    }

    await step('markWatched', () => client.markWatched(movie));
    check('watched', ((await client.fetchItem(movie.id))?.viewCount ?? 0) > 0);
    await step('markUnwatched', () => client.markUnwatched(movie));
    check('unwatched', (await client.fetchItem(movie.id))?.viewCount == 0);
    await step('rate like', () => client.rate(movie, 8));
    await step('rate clear', () => client.rate(movie, -1));
    await step('setFavorite on', () => client.setFavorite(movie, true));
    final favs = await step('fetchFavorites', client.fetchFavorites);
    check('favorite listed', favs?.items.any((i) => i.id == movie.id) ?? false);
    await step('setFavorite off', () => client.setFavorite(movie, false));
    final noFavs = await step('fetchFavorites after off', client.fetchFavorites);
    check('favorite gone', !(noFavs?.items.any((i) => i.id == movie.id) ?? true));

    // Metadata editing (admin), through the adapter the edit screen uses: the
    // server cannot read every field it sends, so the raw item does not go back.
    final adapter = JellyfinMetadataEditAdapter(client);
    final draft = await step('load metadata draft', () => adapter.load(movie));
    if (draft != null) {
      final before = draft.extras['raw'] as Map<String, dynamic>;
      final overview = draft.values['summary'];
      draft.values['summary'] = 'Pleya live edit';
      check('metadata saved', await step('save metadata', () => adapter.save(draft)) ?? false);
      final edited = await client.fetchEditableMetadataItem(movie.id);
      check('overview saved', edited?['Overview'] == 'Pleya live edit');
      for (final field in ['Trickplay', 'Chapters', 'People', 'ProviderIds', 'LockedFields', 'LockData', 'Genres']) {
        final kept = const DeepCollectionEquality.unordered().equals(edited?[field], before[field]);
        check('$field kept (${jsonEncode(before[field]).length} chars)', kept);
      }
      draft.values['summary'] = overview;
      await step('restore overview', () => adapter.save(draft));
    }
    // A 1x1 PNG, uploaded raw the way JellyfinMetadataEditAdapter does.
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );
    await step(
      'uploadItemImage',
      () => client.uploadItemImage(movie.id, imageType: 'Primary', bytes: png, contentType: 'image/png'),
    );
    final images = await step('getItemImageInfos', () => client.getItemImageInfos(movie.id));
    check('uploaded poster present', images?.any((i) => i['ImageType'] == 'Primary') ?? false);
    await step('getRemoteImages', () => client.getRemoteImages(movie.id, imageType: 'Primary'));

    // Playlists and collections.
    final playlist = await step('createPlaylist', () => client.createPlaylist(title: 'Pleya live', items: [movie]));
    if (playlist != null) {
      final items = await step('fetchPlaylistItems', () => client.fetchPlaylistItems(playlist.id));
      check('playlist holds the movie', items?.any((i) => i.id == movie.id) ?? false);
      await step('fetchPlaylists', client.fetchPlaylists);
      await step('deletePlaylist', () => client.deletePlaylist(playlist));
    }
    final collectionId = await step(
      'createCollection',
      () => client.createCollection(
        title: 'Pleya live ${DateTime.now().millisecondsSinceEpoch}',
        items: [movie],
        libraryId: movies.id,
      ),
    );
    if (collectionId != null) {
      await step('fetchCollections', () => client.fetchCollections(movies.id));
      final outer = MediaItem(id: collectionId, backend: movie.backend, kind: MediaKind.collection);
      final titles = await step('fetchSubCollectionItems', () => fetchSubCollectionItems(client, outer));
      check('a collection opens into its films', titles?.map((i) => i.id).join() == movie.id);
      await step('removeFromCollection', () => client.removeFromCollection(collectionId: collectionId, item: movie));
      await step(
        'deleteCollection',
        () => client.deleteCollection(MediaItem(id: collectionId, backend: movie.backend, kind: MediaKind.collection)),
      );
    }

    // A series that was begun, and one that gets a new episode (A-06). Last: the
    // titles above are counted exactly.
    final media = env['PLEYA_LIVE_MEDIA'];
    if (seeded && media != null) {
      Future<Map<String, List<MediaItem>>> newestSeries() async => {
        'all libraries':
            await step('fetchRecentlyAddedShows again', () => client.fetchRecentlyAddedShows(limit: 16)) ?? const [],
        'one library':
            await step(
              'fetchNewestInLibrary again',
              () => client.fetchNewestInLibrary(shows.id, kind: MediaKind.show, limit: 16),
            ) ??
            const [],
        'Nieuwste aflevering':
            (await step(
              'fetchLibraryPagedContent on the newest episode',
              () => client.fetchLibraryPagedContent(
                shows.id,
                query: const LibraryQuery(
                  kind: MediaKind.show,
                  limit: 16,
                  sort: LibrarySort(field: 'episode.addedAt', direction: LibrarySortDirection.descending),
                  dateLastContent: true,
                ),
              ),
            ))?.items ??
            const [],
      };

      final before = await newestSeries();
      final last = before['one library']!.lastOrNull;
      if (last == null) fail('no series: ${errors.join('\n')}');
      final season = (await client.fetchChildren(last.id)).first;
      final episodes = await client.fetchChildren(season.id);
      await step('markWatched begun', () => client.markWatched(episodes.first));
      final latest = await net.get(
        Uri.parse(
          '${connection.baseUrl}/Users/${connection.userId}/Items/Latest'
          '?IncludeItemTypes=Series&GroupItems=$expectEmby&Limit=50',
        ),
      );
      stdout.writeln(
        'Items/Latest with ${last.title} begun: ${[for (final i in jsonDecode(latest.body) as List) (i as Map)['Name']]}',
      );
      for (final MapEntry(key: name, value: items) in (await newestSeries()).entries) {
        checkTitles('$name keeps a series that was begun', items, series);
        stdout.writeln('$name: ${[for (final i in items) (i.title, i.addedAt, i.lastContentAddedAt)]}');
      }

      final folder = '$media/series/${last.title} (2020)/Season 01';
      File('$folder/${last.title} S01E01.mkv').copySync('$folder/${last.title} S01E03.mkv');
      final refreshed = await net.post(
        Uri.parse('${connection.baseUrl}/Library/Refresh'),
        body: expectEmby ? '{}' : null,
      );
      check('library refresh (${refreshed.statusCode})', refreshed.statusCode == 204);
      for (var i = 0; i < 60 && (await client.fetchChildren(season.id)).length < 3; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      await Future<void>.delayed(const Duration(seconds: 5));
      check('the new episode was scanned', (await client.fetchChildren(season.id)).length == 3);
      // Jellyfin 10.10.7 leaves the date and the place of a series it already
      // had as they were, also after another scan.
      final server = await net.get(Uri.parse('${connection.baseUrl}/System/Info/Public'));
      final version = '${(jsonDecode(server.body) as Map)['Version']}';
      final keepsOldDate = !expectEmby && version.startsWith('10.10.');
      for (final MapEntry(key: name, value: items) in (await newestSeries()).entries) {
        stdout.writeln('$name: ${[for (final i in items) (i.title, i.addedAt, i.lastContentAddedAt)]}');
        if (keepsOldDate) {
          final known = items.firstWhereOrNull((i) => i.id == last.id);
          check('$name: $version still keeps the old date', known?.lastContentAddedAt == last.lastContentAddedAt);
          continue;
        }
        check('$name starts with the series that got an episode', items.firstOrNull?.id == last.id);
        final first = items.firstOrNull;
        check(
          '$name says when, and keeps the day the series came',
          first?.lastContentAddedAt != null &&
              first!.lastContentAddedAt! > (last.lastContentAddedAt ?? 0) &&
              first.addedAt == last.addedAt,
        );
      }
    }

    expect(errors, isEmpty, reason: errors.join('\n'));
  });
}
