import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/models/transcode_quality_preset.dart';
import 'package:pleya/services/device_capabilities_service.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/jellyfin_auth_header.dart';
import 'package:pleya/services/jellyfin_client/jellyfin_device_profile.dart';
import 'package:pleya/services/playback_initialization_types.dart';
import 'package:pleya/utils/continue_watching_order.dart';

JellyfinConnection _conn({String accessToken = 'tok-abc', String baseUrl = 'https://jf.example.com'}) =>
    JellyfinConnection(
      id: 'srv-1/user-1',
      baseUrl: baseUrl,
      serverName: 'Home',
      serverMachineId: 'srv-1',
      userId: 'user-1',
      userName: 'edde',
      accessToken: accessToken,
      deviceId: 'dev-xyz',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    );

/// URL-builder smoke tests. We can't unit-test a network round-trip without
/// spinning up a Jellyfin server, but the URL shape is a clear unit-of-work:
/// query parameters must include the right keys and the auth token. These
/// tests pin the contract so the next iteration of the player (Task 8 wiring)
/// has something to point at.
void main() {
  for (final count in [null, 'broken', -1]) {
    test('strict request title page rejects unverified Jellyfin total $count', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode({'Items': <Object>[], 'TotalRecordCount': ?count}),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      addTearDown(scoped.close);
      const query = LibraryQuery(search: 'The Matrix', limit: 100);
      await expectLater(scoped.fetchLibraryContent('lib', query, requireTotalCount: true), throwsStateError);
      await scoped.fetchLibraryContent('lib', query);
    });
  }

  test('strict request title page preserves Jellyfin matching count and rejects parse loss', () async {
    var broken = false;
    Uri? uri;
    final scoped = JellyfinClient.forTesting(
      connection: _conn(),
      httpClient: MockClient((request) async {
        uri = request.url;
        return http.Response(
          jsonEncode({
            'Items': broken ? [null] : <Object>[],
            'TotalRecordCount': broken ? 1 : 101,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(scoped.close);
    const query = LibraryQuery(search: 'The Matrix', limit: 100);
    final page = await scoped.fetchLibraryContent('lib', query, requireTotalCount: true);
    expect(page.totalCount, 101);
    expect(uri!.queryParameters['SearchTerm'], 'The Matrix');
    expect(uri!.queryParameters['ParentId'], 'lib');
    expect(uri!.queryParameters['Limit'], '100');
    broken = true;
    await expectLater(scoped.fetchLibraryContent('lib', query, requireTotalCount: true), throwsStateError);
  });

  test('a placeholder without a file is not asked for: it would count as a copy of the episode', () async {
    Uri? uri;
    final scoped = JellyfinClient.forTesting(
      connection: _conn(),
      httpClient: MockClient((request) async {
        uri = request.url;
        return http.Response('{"Items":[],"TotalRecordCount":0}', 200, headers: {'content-type': 'application/json'});
      }),
    );
    addTearDown(scoped.close);

    await scoped.fetchPlayableDescendants('series');

    expect(uri!.path, '/Items');
    expect(uri!.queryParameters['IsMissing'], 'false');
  });

  group('JellyfinClient URL builders', () {
    late JellyfinClient client;

    setUp(() async {
      client = await JellyfinClient.create(_conn());
    });

    tearDown(() {
      client.close();
    });

    test('buildDirectStreamUrl includes static flag, api_key, and device id', () {
      final url = client.buildDirectStreamUrl('item-99');
      final uri = Uri.parse(url);

      expect(uri.scheme, 'https');
      expect(uri.host, 'jf.example.com');
      expect(uri.path, '/Videos/item-99/stream');
      expect(uri.queryParameters['Static'], 'true');
      expect(uri.queryParameters['api_key'], 'tok-abc');
      expect(uri.queryParameters['DeviceId'], 'dev-xyz');
      expect(uri.queryParameters.containsKey('Container'), isFalse);
    });

    test('buildDirectStreamUrl appends Container when provided', () {
      final url = client.buildDirectStreamUrl('item-99', container: 'mp4');
      expect(Uri.parse(url).queryParameters['Container'], 'mp4');
    });

    test('buildDirectStreamUrl appends MediaSourceId when provided', () {
      // Items with multiple `MediaSources` need this param to disambiguate;
      // without it Jellyfin defaults to the primary source even if the URL's
      // {itemId} matches a non-primary.
      final url = client.buildDirectStreamUrl('item-99', mediaSourceId: 'src-2');
      expect(Uri.parse(url).queryParameters['MediaSourceId'], 'src-2');
    });

    test('buildDirectStreamUrl appends AudioStreamIndex when provided', () {
      final url = client.buildDirectStreamUrl('item-99', audioStreamIndex: 4);
      expect(Uri.parse(url).queryParameters['AudioStreamIndex'], '4');
    });

    test('buildDirectStreamUrl omits MediaSourceId by default', () {
      final url = client.buildDirectStreamUrl('item-99');
      expect(Uri.parse(url).queryParameters.containsKey('MediaSourceId'), isFalse);
    });

    test('buildDirectStreamUrl path-encodes reserved item id characters', () {
      final url = client.buildDirectStreamUrl('folder/item #1?x');
      expect(Uri.parse(url).path, '/Videos/folder%2Fitem%20%231%3Fx/stream');
    });

    test('fetchSortOptions exposes the broad Jellyfin sort set', () async {
      final sorts = await client.fetchSortOptions('lib-1');
      expect(sorts.map((sort) => sort.key).toList(), [
        'title',
        'rating',
        'criticRating',
        'addedAt',
        'lastViewedAt',
        'viewCount',
        'productionYear',
        'runtime',
        'officialRating',
        'originallyAvailableAt',
        'startDate',
        'airTime',
        'studio',
        'random',
      ]);
    });

    test('fetchSortOptions adds episode added sort only for shows', () async {
      final showSorts = await client.fetchSortOptions('lib-1', libraryType: 'show');
      expect(showSorts.map((sort) => sort.key).toList(), [
        'title',
        'rating',
        'criticRating',
        'addedAt',
        'episode.addedAt',
        'lastViewedAt',
        'viewCount',
        'productionYear',
        'runtime',
        'officialRating',
        'originallyAvailableAt',
        'startDate',
        'airTime',
        'studio',
        'random',
      ]);

      final movieSorts = await client.fetchSortOptions('lib-1', libraryType: 'movie');
      expect(movieSorts.map((sort) => sort.key), isNot(contains('episode.addedAt')));
    });

    test('fetchExtras combines local trailers and special features as playable videos', () async {
      const itemId = 'movie/id #1?x';
      final encodedItemId = Uri.encodeComponent(itemId);
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path == '/Items/$encodedItemId/LocalTrailers') {
            return http.Response(
              jsonEncode([
                {
                  'Id': 'trailer-1',
                  'Name': 'Trailer',
                  'Type': 'Trailer',
                  'ExtraType': 'Trailer',
                  'RunTimeTicks': 900000000,
                  'ImageTags': {'Primary': 'trailer-tag'},
                },
                {'Id': 'theme-song', 'Name': 'Theme Song', 'Type': 'Audio', 'ExtraType': 'ThemeSong'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/$encodedItemId/SpecialFeatures') {
            return http.Response(
              jsonEncode([
                {'Id': 'trailer-1', 'Name': 'Trailer Duplicate', 'Type': 'Trailer', 'ExtraType': 'Trailer'},
                {
                  'Id': 'featurette-1',
                  'Name': 'Making Of',
                  'Type': 'Video',
                  'ExtraType': 'Featurette',
                  'RunTimeTicks': 1800000000,
                  'BackdropImageTags': ['featurette-backdrop'],
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('unexpected ${request.url}', 500);
        }),
      );
      addTearDown(scoped.close);

      final extras = await scoped.fetchExtras(itemId);

      expect(requests.map((uri) => uri.path).toSet(), {
        '/Items/$encodedItemId/LocalTrailers',
        '/Items/$encodedItemId/SpecialFeatures',
      });
      expect(requests.every((uri) => uri.queryParameters['userId'] == 'user-1'), isTrue);
      expect(requests.every((uri) => uri.queryParameters['EnableImageTypes'] == 'Primary,Backdrop,Thumb,Logo'), isTrue);
      expect(requests.every((uri) => uri.queryParameters['ImageTypeLimit'] == '1'), isTrue);
      expect(extras.map((item) => item.id).toList(), ['trailer-1', 'featurette-1']);
      expect(extras.every((item) => item.kind.isVideo), isTrue);
      expect(extras.every((item) => item.serverId == 'srv-1'), isTrue);
      expect(extras.every((item) => item.serverName == 'Home'), isTrue);
      expect(extras[0].kind, MediaKind.clip);
      expect(extras[0].raw?['ExtraType'], 'Trailer');
      expect(extras[1].kind, MediaKind.clip);
      expect(extras[1].raw?['ExtraType'], 'Featurette');
      expect(extras[1].thumbPath, isNull);
      expect(extras[1].artPath, isNotNull);
      expect(extras[1].posterThumb(), extras[1].artPath);
    });

    test('fetchChildren requests media sources for episode-row quality labels', () async {
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path == '/Shows/season-1/Seasons') {
            return http.Response('not found', 404);
          }
          if (request.url.path == '/Items') {
            return http.Response(
              jsonEncode({'Items': <Object>[], 'TotalRecordCount': 0}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('unexpected ${request.url}', 500);
        }),
      );
      addTearDown(scoped.close);

      await scoped.fetchChildren('season-1');

      final directChildrenRequest = requests.firstWhere((uri) => uri.path == '/Items');
      expect(directChildrenRequest.queryParameters['Fields']!.split(','), contains('MediaSources'));
      expect(directChildrenRequest.queryParameters['SortBy'], 'ParentIndexNumber,IndexNumber,SortName');
      expect(directChildrenRequest.queryParameters['SortOrder'], 'Ascending,Ascending,Ascending');
    });

    test('fetchPlayableDescendantsPage requests media sources for episode-row quality labels', () async {
      Uri? capturedUri;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          capturedUri = request.url;
          return http.Response(
            jsonEncode({'Items': <Object>[], 'TotalRecordCount': 0}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      await scoped.fetchPlayableDescendantsPage('show-1');

      expect(capturedUri!.path, '/Items');
      expect(capturedUri!.queryParameters['Fields']!.split(','), contains('MediaSources'));
    });

    test('history import asks for its own user only, paged, with the taste fields', () async {
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          return http.Response(jsonEncode({'Items': <Object>[], 'TotalRecordCount': 0}), 200);
        }),
      );
      addTearDown(scoped.close);

      await scoped.fetchPlayedHistoryPage(startIndex: 400);
      await scoped.fetchResumableItems();

      final played = requests[0].queryParameters;
      expect(requests[0].path, '/Items');
      expect(played['userId'], 'user-1');
      expect(played['Filters'], 'IsPlayed');
      expect(played['SortBy'], 'DatePlayed');
      expect(played['SortOrder'], 'Descending');
      expect(played['IncludeItemTypes'], 'Movie,Episode');
      expect(played['StartIndex'], '400');
      expect(played['Limit'], '200');
      expect(played['Fields']!.split(','), containsAll(['UserData', 'Genres', 'People', 'Studios']));

      final resumable = requests[1].queryParameters;
      expect(resumable['userId'], 'user-1');
      expect(resumable['Filters'], 'IsResumable');
      expect(resumable['Limit'], '100');
    });

    test('a failing history page or resumable list throws instead of reading as the last page', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async => http.Response('boom', 500)),
      );
      addTearDown(scoped.close);
      await expectLater(scoped.fetchPlayedHistoryPage(startIndex: 200), throwsA(anything));
      await expectLater(scoped.fetchResumableItems(), throwsA(anything));
    });

    test('the candidate pool and Similar calls ask for Genres and Studios, not People', () async {
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          return http.Response(jsonEncode({'Items': <Object>[], 'TotalRecordCount': 0}), 200);
        }),
      );
      addTearDown(scoped.close);

      await scoped.fetchRecentlyAdded(limit: 10);
      await scoped.fetchRelatedHubs('m1');
      await scoped.fetchLibraryContent('lib-1', const LibraryQuery(withTasteFields: true));
      await scoped.fetchLibraryContent('lib-1', const LibraryQuery());

      for (final request in requests.take(3)) {
        final fields = request.queryParameters['Fields']!.split(',');
        expect(fields, containsAll(['Genres', 'Studios']), reason: request.path);
        expect(fields, isNot(contains('People')), reason: request.path);
      }
      final browse = requests[3].queryParameters['Fields']!.split(',');
      expect(browse, isNot(contains('Genres')), reason: 'a library page for the grid stays light');
    });

    test('reportPlaybackProgress sends media source and stream indexes', () async {
      Uri? capturedUri;
      String? capturedBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          capturedUri = request.url;
          capturedBody = request.body;
          return http.Response('', 204);
        }),
      );
      addTearDown(scoped.close);

      await scoped.reportPlaybackProgress(
        itemId: 'item-1',
        position: const Duration(seconds: 12),
        duration: const Duration(seconds: 100),
        isPaused: true,
        playSessionId: 'play-1',
        playMethod: 'Transcode',
        mediaSourceId: 'source-1',
        audioStreamIndex: 2,
        subtitleStreamIndex: -1,
      );

      expect(capturedUri!.path, '/Sessions/Playing/Progress');
      final body = jsonDecode(capturedBody!) as Map<String, dynamic>;
      expect(body['ItemId'], 'item-1');
      expect(body['MediaSourceId'], 'source-1');
      expect(body['AudioStreamIndex'], 2);
      expect(body['SubtitleStreamIndex'], -1);
      expect(body['PlaySessionId'], 'play-1');
      expect(body['PlayMethod'], 'Transcode');
      expect(body['IsPaused'], isTrue);
    });

    test('resolveDownload pins direct stream URL and subtitles to selected media source', () async {
      final requests = <Uri>[];
      String? playbackInfoBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {'Id': 'src-1', 'Container': 'mp4', 'MediaStreams': []},
                  {'Id': 'src-2', 'Container': 'mkv', 'MediaStreams': []},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            playbackInfoBody = request.body;
            return http.Response(
              jsonEncode({
                'MediaSources': [
                  {'Id': 'src-1', 'MediaStreams': []},
                  {
                    'Id': 'src-2',
                    'MediaStreams': [
                      {
                        'Index': 3,
                        'Type': 'Subtitle',
                        'Codec': 'srt',
                        'Language': 'eng',
                        'DisplayLanguage': 'English',
                        'DisplayTitle': 'English - SRT',
                        'IsExternal': true,
                        'DeliveryMethod': 'External',
                        'DeliveryUrl': '/Videos/item-1/src-2/Subtitles/3/Stream.srt',
                      },
                      {
                        'Index': 4,
                        'Type': 'Subtitle',
                        'Codec': 'srt',
                        'Language': 'fra',
                        'DisplayLanguage': 'French',
                        'DisplayTitle': 'French - SRT',
                        'DeliveryMethod': 'External',
                        'DeliveryUrl': '/Videos/item-1/src-2/Subtitles/4/Stream.srt',
                      },
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final resolution = await scoped.resolveDownload(
        MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
        mediaIndex: 1,
      );

      final uri = Uri.parse(resolution.videoUrl!);
      expect(uri.queryParameters['MediaSourceId'], 'src-2');
      expect(uri.queryParameters['Container'], 'mkv');
      expect(requests.map((u) => u.path), contains('/Items/item-1/PlaybackInfo'));
      final playbackInfoRequest = requests.firstWhere((u) => u.path == '/Items/item-1/PlaybackInfo');
      expect(playbackInfoRequest.queryParameters['MediaSourceId'], 'src-2');
      final body = jsonDecode(playbackInfoBody!) as Map<String, dynamic>;
      expect(body['MediaSourceId'], 'src-2');
      expect(resolution.externalSubtitles, hasLength(1));
      final subtitle = resolution.externalSubtitles.single;
      expect(subtitle.id, 3);
      expect(subtitle.language, 'English');
      expect(subtitle.languageCode, 'eng');
      final subtitleUri = Uri.parse(subtitle.url);
      expect(subtitleUri.path, '/Videos/item-1/src-2/Subtitles/3/Stream.srt');
      expect(subtitleUri.queryParameters['api_key'], 'tok-abc');
    });

    test('resolveExternalPlaybackUrl pins primary source id when alternates exist', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {'Id': 'item-1', 'Container': 'mp4', 'MediaStreams': []},
                  {'Id': 'src-alt', 'Container': 'mkv', 'MediaStreams': []},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final url = await scoped.resolveExternalPlaybackUrl(
        MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
        mediaIndex: 0,
        mediaSourceId: 'item-1',
      );

      final uri = Uri.parse(url!);
      expect(uri.queryParameters['MediaSourceId'], 'item-1');
      expect(uri.queryParameters['Container'], 'mp4');
    });

    test('getPlaybackInitialization sends resume ticks without rewriting TranscodingUrl', () async {
      final playbackInfoUris = <Uri>[];
      final playbackInfoBodies = <String>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {'Id': 'src-1', 'Container': 'mp4', 'MediaStreams': []},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            playbackInfoUris.add(request.url);
            playbackInfoBodies.add(request.body);
            return http.Response(
              jsonEncode({
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'TranscodingUrl': '/Videos/item-1/master.m3u8?MediaSourceId=src-1&PlaySessionId=play-session-1',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Audio', 'Codec': 'aac', 'Language': 'eng', 'DisplayTitle': 'English - AAC'},
                      {
                        'Index': 2,
                        'Type': 'Subtitle',
                        'Codec': 'srt',
                        'Language': 'eng',
                        'DisplayTitle': 'English - SRT',
                        'DeliveryMethod': 'External',
                        'DeliveryUrl': '/Videos/item-1/src-1/Subtitles/2/Stream.srt',
                      },
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(
            id: 'item-1',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.movie,
            serverId: 'srv-1',
            viewOffsetMs: 143894,
          ),
          selectedMediaIndex: 0,
          qualityPreset: TranscodeQualityPreset.p720_2mbps,
        ),
      );

      expect(result.isTranscoding, isTrue);
      expect(result.playMethod, 'Transcode');
      expect(result.playSessionId, 'play-session-1');
      expect(playbackInfoUris, hasLength(1));
      expect(playbackInfoUris.single.queryParameters['StartTimeTicks'], '1438940000');
      final body = jsonDecode(playbackInfoBodies.single) as Map<String, dynamic>;
      expect(body['StartTimeTicks'], 1438940000);
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.path, '/Videos/item-1/master.m3u8');
      expect(uri.queryParameters['MediaSourceId'], 'src-1');
      expect(uri.queryParameters['PlaySessionId'], 'play-session-1');
      expect(uri.queryParameters['api_key'], 'tok-abc');
      expect(uri.queryParameters.containsKey('StartTimeTicks'), isFalse);
      expect(result.mediaInfo!.subtitleTracks, hasLength(1));
      expect(result.mediaInfo!.subtitleTracks.single.isExternalFile, isFalse);
      expect(result.mediaInfo!.subtitleTracks.single.usesExternalDelivery, isTrue);
      expect(result.externalSubtitles, hasLength(1));
      expect(result.externalSubtitles.single.title, 'English');
      expect(result.externalSubtitles.single.language, 'eng');
      final subtitleUri = Uri.parse(result.externalSubtitles.single.uri!);
      expect(subtitleUri.path, '/Videos/item-1/src-1/Subtitles/2/Stream.srt');
      expect(subtitleUri.queryParameters['api_key'], 'tok-abc');
    });

    test('getPlaybackInitialization uses negotiated DirectStreamUrl when transcode URL is absent', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {'Id': 'src-1', 'Container': 'mp4', 'MediaStreams': []},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            return http.Response(
              jsonEncode({
                'PlaySessionId': 'play-session-direct',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'DirectStreamUrl': '/Videos/item-1/stream?MediaSourceId=src-1&PlaySessionId=play-session-direct',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
          qualityPreset: TranscodeQualityPreset.p720_2mbps,
        ),
      );

      expect(result.isTranscoding, isFalse);
      expect(result.playMethod, 'DirectStream');
      expect(result.fallbackReason, isNull);
      expect(result.playSessionId, 'play-session-direct');
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.path, '/Videos/item-1/stream');
      expect(uri.queryParameters['PlaySessionId'], 'play-session-direct');
      expect(uri.queryParameters['api_key'], 'tok-abc');
    });

    test('getPlaybackInitialization prefers DirectStreamUrl over TranscodingUrl for original playback', () async {
      final requests = <Uri>[];
      String? playbackInfoBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mp4',
                    'MediaStreams': [
                      {'Index': 1, 'Type': 'Audio', 'Codec': 'aac', 'Language': 'eng'},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            playbackInfoBody = request.body;
            return http.Response(
              jsonEncode({
                'PlaySessionId': 'play-session-direct',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mp4',
                    'DefaultAudioStreamIndex': 1,
                    'DirectStreamUrl': '/Videos/item-1/stream?MediaSourceId=src-1&PlaySessionId=play-session-direct',
                    'TranscodingUrl':
                        '/Videos/item-1/master.m3u8?MediaSourceId=src-1&PlaySessionId=play-session-transcode',
                    'MediaStreams': [
                      {'Index': 1, 'Type': 'Audio', 'Codec': 'aac', 'Language': 'eng', 'DisplayTitle': 'English - AAC'},
                      {
                        'Index': 3,
                        'Type': 'Subtitle',
                        'Codec': 'srt',
                        'Language': 'eng',
                        'DisplayTitle': 'English - SRT',
                        'IsExternal': true,
                        'DeliveryMethod': 'External',
                        'DeliveryUrl': '/Videos/item-1/src-1/Subtitles/3/Stream.srt',
                      },
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
        ),
      );

      final playbackInfoRequest = requests.firstWhere((uri) => uri.path == '/Items/item-1/PlaybackInfo');
      expect(playbackInfoRequest.queryParameters.containsKey('MaxStreamingBitrate'), isFalse);
      expect(playbackInfoRequest.queryParameters.containsKey('StartTimeTicks'), isFalse);
      expect(playbackInfoRequest.queryParameters['MediaSourceId'], 'src-1');
      final body = jsonDecode(playbackInfoBody!) as Map<String, dynamic>;
      expect(body.containsKey('MaxStreamingBitrate'), isFalse);
      expect(body.containsKey('StartTimeTicks'), isFalse);
      final profile = body['DeviceProfile'] as Map<String, dynamic>;
      expect(profile.containsKey('MaxStreamingBitrate'), isFalse);

      expect(result.isTranscoding, isFalse);
      expect(result.playMethod, 'DirectStream');
      expect(result.playSessionId, 'play-session-direct');
      expect(result.activeAudioStreamId, isNull);
      expect(result.mediaInfo!.audioTracks.single.selected, isTrue);
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.path, '/Videos/item-1/stream');
      expect(uri.queryParameters['PlaySessionId'], 'play-session-direct');
      expect(uri.queryParameters['PlaySessionId'], isNot('play-session-transcode'));
      expect(uri.queryParameters['api_key'], 'tok-abc');
      expect(result.mediaInfo!.subtitleTracks, hasLength(1));
      expect(result.externalSubtitles, hasLength(1));
      expect(result.externalSubtitles.single.title, 'English');
      final subtitleUri = Uri.parse(result.externalSubtitles.single.uri!);
      expect(subtitleUri.path, '/Videos/item-1/src-1/Subtitles/3/Stream.srt');
      expect(subtitleUri.queryParameters['api_key'], 'tok-abc');
    });

    test('getPlaybackInitialization skips negotiated subtitle delivery for original playback', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mkv',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video'},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            return http.Response(
              jsonEncode({
                'PlaySessionId': 'play-session-direct',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mkv',
                    'DirectStreamUrl': '/Videos/item-1/stream?MediaSourceId=src-1&PlaySessionId=play-session-direct',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video'},
                      {
                        'Index': 3,
                        'Type': 'Subtitle',
                        'Codec': 'srt',
                        'Language': 'eng',
                        'DisplayTitle': 'English - SRT',
                        'DeliveryMethod': 'External',
                        'DeliveryUrl': '/Videos/item-1/src-1/Subtitles/3/Stream.srt',
                      },
                      {
                        'Index': 4,
                        'Type': 'Subtitle',
                        'Codec': 'srt',
                        'Language': 'fra',
                        'DisplayTitle': 'French - SRT',
                        'DeliveryMethod': 'External',
                        'DeliveryUrl': '/Videos/item-1/src-1/Subtitles/4/Stream.srt',
                      },
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
        ),
      );

      expect(result.playMethod, 'DirectStream');
      expect(result.mediaInfo!.subtitleTracks, hasLength(2));
      expect(result.mediaInfo!.subtitleTracks.every((track) => track.usesExternalDelivery), isTrue);
      expect(result.externalSubtitles, isEmpty);
    });

    test('getPlaybackInitialization ignores TranscodingUrl for original playback static fallback', () async {
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mkv',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video'},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            return http.Response(
              jsonEncode({
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'TranscodingUrl':
                        '/Videos/item-1/master.m3u8?MediaSourceId=src-1&PlaySessionId=play-session-transcode',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video'},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
        ),
      );

      final playbackInfoRequest = requests.firstWhere((uri) => uri.path == '/Items/item-1/PlaybackInfo');
      expect(playbackInfoRequest.queryParameters.containsKey('MaxStreamingBitrate'), isFalse);
      expect(playbackInfoRequest.queryParameters.containsKey('StartTimeTicks'), isFalse);
      expect(result.isTranscoding, isFalse);
      expect(result.playMethod, 'DirectPlay');
      expect(result.playSessionId, isNull);
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.path, '/Videos/item-1/stream');
      expect(uri.queryParameters['Static'], 'true');
      expect(uri.queryParameters['MediaSourceId'], 'src-1');
      expect(uri.queryParameters['Container'], 'mkv');
      expect(uri.queryParameters['api_key'], 'tok-abc');
      expect(uri.queryParameters.containsKey('PlaySessionId'), isFalse);
      expect(uri.queryParameters.containsKey('StartTimeTicks'), isFalse);
    });

    test('selected external audio is sent to PlaybackInfo but omitted from static fallback URL', () async {
      Uri? playbackInfoUri;
      String? playbackInfoBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mkv',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video'},
                      {'Index': 1, 'Type': 'Audio', 'Codec': 'aac', 'Language': 'eng', 'IsDefault': true},
                      {'Index': 4, 'Type': 'Audio', 'Codec': 'flac', 'Language': 'jpn', 'DeliveryMethod': 'External'},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            playbackInfoUri = request.url;
            playbackInfoBody = request.body;
            return http.Response('server unavailable', 500);
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
          selectedAudioStreamId: 4,
        ),
      );

      expect(playbackInfoUri!.queryParameters['AudioStreamIndex'], '4');
      final body = jsonDecode(playbackInfoBody!) as Map<String, dynamic>;
      expect(body['AudioStreamIndex'], 4);

      expect(result.playMethod, 'DirectPlay');
      expect(result.activeAudioStreamId, 4);
      final selected = result.mediaInfo!.audioTracks.singleWhere((track) => track.id == 4);
      expect(selected.isExternal, isTrue);
      expect(selected.selected, isTrue);
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.queryParameters.containsKey('AudioStreamIndex'), isFalse);
      expect(uri.queryParameters['MediaSourceId'], 'src-1');
      expect(uri.queryParameters['Container'], 'mkv');
    });

    test('stale selected audio stream is not sent for a source without that stream', () async {
      Uri? playbackInfoUri;
      String? playbackInfoBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mkv',
                    'MediaStreams': [
                      {'Index': 1, 'Type': 'Audio', 'Codec': 'aac', 'Language': 'eng'},
                      {'Index': 4, 'Type': 'Audio', 'Codec': 'flac', 'Language': 'jpn'},
                    ],
                  },
                  {
                    'Id': 'src-2',
                    'Container': 'mp4',
                    'DefaultAudioStreamIndex': 8,
                    'MediaStreams': [
                      {'Index': 8, 'Type': 'Audio', 'Codec': 'aac', 'Language': 'eng'},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            playbackInfoUri = request.url;
            playbackInfoBody = request.body;
            return http.Response('server unavailable', 500);
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 1,
          selectedAudioStreamId: 4,
        ),
      );

      expect(playbackInfoUri!.queryParameters.containsKey('AudioStreamIndex'), isFalse);
      final body = jsonDecode(playbackInfoBody!) as Map<String, dynamic>;
      expect(body.containsKey('AudioStreamIndex'), isFalse);

      expect(result.activeAudioStreamId, isNull);
      expect(result.mediaInfo!.audioTracks.single.selected, isTrue);
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.queryParameters.containsKey('AudioStreamIndex'), isFalse);
      expect(uri.queryParameters['MediaSourceId'], 'src-2');
    });

    test('playback initialization pins selected media source id over index', () async {
      Uri? playbackInfoUri;
      String? playbackInfoBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'src-4k',
                    'Container': 'mkv',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video', 'Codec': 'hevc', 'Height': 1608, 'Width': 3840},
                    ],
                  },
                  {
                    'Id': 'src-1080',
                    'Container': 'mp4',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video', 'Codec': 'h264', 'Height': 804, 'Width': 1920},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            playbackInfoUri = request.url;
            playbackInfoBody = request.body;
            return http.Response('server unavailable', 500);
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
          selectedMediaSourceId: 'src-1080',
        ),
      );

      expect(playbackInfoUri!.queryParameters['MediaSourceId'], 'src-1080');
      final body = jsonDecode(playbackInfoBody!) as Map<String, dynamic>;
      expect(body['MediaSourceId'], 'src-1080');
      expect(result.availableVersions.map((version) => version.id), ['src-4k', 'src-1080']);
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.queryParameters['MediaSourceId'], 'src-1080');
      expect(uri.queryParameters['Container'], 'mp4');
    });

    test('playback initialization pins primary source id for multi-source direct fallback', () async {
      Uri? playbackInfoUri;
      String? playbackInfoBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'item-1',
                    'Container': 'mp4',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video', 'Codec': 'h264', 'Height': 1080, 'Width': 1920},
                    ],
                  },
                  {
                    'Id': 'src-4k',
                    'Container': 'mkv',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video', 'Codec': 'hevc', 'Height': 2160, 'Width': 3840},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            playbackInfoUri = request.url;
            playbackInfoBody = request.body;
            return http.Response('server unavailable', 500);
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
          selectedMediaSourceId: 'item-1',
        ),
      );

      expect(playbackInfoUri!.queryParameters['MediaSourceId'], 'item-1');
      final body = jsonDecode(playbackInfoBody!) as Map<String, dynamic>;
      expect(body['MediaSourceId'], 'item-1');
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.queryParameters['MediaSourceId'], 'item-1');
      expect(uri.queryParameters['Container'], 'mp4');
    });

    test('playback initialization ignores mismatched negotiated source', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'src-1080',
                    'Container': 'mp4',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video', 'Codec': 'h264', 'Height': 1080, 'Width': 1920},
                    ],
                  },
                  {
                    'Id': 'src-4k',
                    'Container': 'mkv',
                    'MediaStreams': [
                      {'Index': 0, 'Type': 'Video', 'Codec': 'hevc', 'Height': 2160, 'Width': 3840},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            return http.Response(
              jsonEncode({
                'PlaySessionId': 'wrong-session',
                'MediaSources': [
                  {
                    'Id': 'src-4k',
                    'Container': 'mkv',
                    'DirectStreamUrl': '/Videos/item-1/stream?MediaSourceId=src-4k&PlaySessionId=wrong-session',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
          selectedMediaSourceId: 'src-1080',
        ),
      );

      expect(result.playMethod, 'DirectPlay');
      expect(result.playSessionId, isNull);
      final uri = Uri.parse(result.videoUrl!);
      expect(uri.path, '/Videos/item-1/stream');
      expect(uri.queryParameters['MediaSourceId'], 'src-1080');
      expect(uri.queryParameters['Container'], 'mp4');
      expect(uri.queryParameters.containsKey('PlaySessionId'), isFalse);
    });

    test('getPlaybackInfo path-encodes reserved item id characters', () async {
      Uri? capturedUri;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          capturedUri = request.url;
          return http.Response(jsonEncode({'MediaSources': []}), 200, headers: {'content-type': 'application/json'});
        }),
      );
      addTearDown(scoped.close);

      await scoped.getPlaybackInfo('folder/item #1?x');

      expect(capturedUri.toString(), contains('/Items/folder%2Fitem%20%231%3Fx/PlaybackInfo'));
    });

    // The shape of the profile is a table test on the builder in
    // jellyfin_device_profile_test.dart. What this one proves is the seam: the
    // request body carries what that builder produced, for the capabilities
    // this device reports.
    test('getPlaybackInfo advertises external subtitle support', () async {
      Uri? capturedUri;
      String? capturedBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          capturedUri = request.url;
          capturedBody = request.body;
          return http.Response(jsonEncode({'MediaSources': []}), 200, headers: {'content-type': 'application/json'});
        }),
      );
      addTearDown(scoped.close);

      await scoped.getPlaybackInfo(
        'item-1',
        maxStreamingBitrate: 5000000,
        mediaSourceId: 'src-1',
        audioStreamIndex: 1,
        subtitleStreamIndex: 2,
      );

      expect(capturedUri!.queryParameters['MaxStreamingBitrate'], '5000000');
      expect(capturedUri!.queryParameters.containsKey('IsPlayback'), isFalse);
      expect(capturedUri!.queryParameters.containsKey('AutoOpenLiveStream'), isFalse);
      expect(capturedUri!.queryParameters['MediaSourceId'], 'src-1');
      expect(capturedUri!.queryParameters['AudioStreamIndex'], '1');
      expect(capturedUri!.queryParameters['SubtitleStreamIndex'], '2');

      final body = jsonDecode(capturedBody!) as Map<String, dynamic>;
      final profile = body['DeviceProfile'] as Map<String, dynamic>;
      expect(profile['MaxStreamingBitrate'], 5000000);
      expect(profile.containsKey('MaxStaticBitrate'), isFalse);
      expect(profile.containsKey('MusicStreamingTranscodingBitrate'), isFalse);
      expect(profile['DirectPlayProfiles'], isNotEmpty);
      final directPlayProfile = (profile['DirectPlayProfiles'] as List<dynamic>).first as Map<String, dynamic>;
      expect(directPlayProfile['VideoCodec'], contains('mpeg2video'));
      expect(directPlayProfile['AudioCodec'], contains('mp2'));
      expect(profile['TranscodingProfiles'], isNotEmpty);
      expect(profile['CodecProfiles'], isEmpty);
      final subtitleProfiles = profile['SubtitleProfiles'] as List<dynamic>;
      expect(
        subtitleProfiles.map((profile) => (profile as Map<String, dynamic>)['Format']),
        containsAll(['srt', 'ass', 'ssa', 'vtt', 'pgssub', 'dvdsub', 'dvbsub']),
      );
      expect(subtitleProfiles.every((profile) => (profile as Map<String, dynamic>)['Method'] == 'External'), isTrue);

      expect(
        profile,
        jsonDecode(
          jsonEncode(
            buildJellyfinDeviceProfile(DeviceCapabilitiesService.currentSnapshot, maxStreamingBitrate: 5000000),
          ),
        ),
        reason: 'the body has to be the builder output, not a second copy of it',
      );
    });

    test('path-encodes reserved ids for browse and watch-state endpoints', () async {
      final captured = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          captured.add(request.url);
          return http.Response(jsonEncode({'Items': <Object>[]}), 200, headers: {'content-type': 'application/json'});
        }),
      );
      addTearDown(scoped.close);

      final item = MediaItem(
        id: 'folder/item #1?x',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.movie,
        serverId: 'srv-1',
      );

      try {
        await scoped.fetchChildren('folder/show #1?x');
      } catch (_) {
        // This URL-only test does not initialize JellyfinApiCache; fetchChildren
        // may fail after the request when it tries to cache the mock response.
      }
      await scoped.fetchClientSideEpisodeQueue('folder/show #1?x');
      await scoped.markWatched(item);
      await scoped.markUnwatched(item);
      await scoped.rate(item, 7);
      await scoped.rate(item, -1);

      final paths = captured.map((u) => u.path).toList();
      expect(paths, contains('/Shows/folder%2Fshow%20%231%3Fx/Seasons'));
      expect(paths, contains('/Shows/folder%2Fshow%20%231%3Fx/Episodes'));
      expect(paths, contains('/UserPlayedItems/folder%2Fitem%20%231%3Fx'));
      expect(paths.where((p) => p == '/UserPlayedItems/folder%2Fitem%20%231%3Fx'), hasLength(2));
      expect(paths.where((p) => p == '/UserItems/folder%2Fitem%20%231%3Fx/Rating'), hasLength(2));
    });

    test('removeFromContinueWatching is unsupported for Jellyfin and does not call the server', () async {
      var requested = false;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requested = true;
          return http.Response('', 500);
        }),
      );
      addTearDown(scoped.close);

      final item = MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1');

      await expectLater(scoped.removeFromContinueWatching(item), throwsA(isA<UnsupportedError>()));
      expect(requested, isFalse);
    });

    test('getPlaybackInitialization URL-encodes appended api_key', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(accessToken: 'tok+with spaces/?&'),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {'Id': 'src-1', 'Container': 'mp4', 'MediaStreams': []},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/Items/item-1/PlaybackInfo') {
            return http.Response(
              jsonEncode({
                'MediaSources': [
                  {'Id': 'src-1', 'TranscodingUrl': '/Videos/item-1/master.m3u8?MediaSourceId=src-1'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
          qualityPreset: TranscodeQualityPreset.p720_2mbps,
        ),
      );

      expect(result.videoUrl, contains('api_key=tok%2Bwith+spaces%2F%3F%26'));
      expect(Uri.parse(result.videoUrl!).queryParameters['api_key'], 'tok+with spaces/?&');
    });

    test('getPlaybackInitialization builds fallback URL for external subtitle without DeliveryUrl', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mp4',
                    'MediaStreams': [
                      {'Index': 3, 'Type': 'Subtitle', 'Codec': 'srt', 'Language': 'eng', 'IsExternal': true},
                    ],
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
        ),
      );

      expect(result.externalSubtitles, hasLength(1));
      expect(result.playMethod, 'DirectPlay');
      final uri = Uri.parse(result.externalSubtitles.single.uri!);
      expect(uri.path, '/Videos/item-1/src-1/Subtitles/3/Stream.srt');
      expect(uri.queryParameters['api_key'], 'tok-abc');
    });

    test('live TV stream resolution opens a direct stream instead of HLS transcode', () async {
      final requests = <Uri>[];
      String? capturedBody;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          capturedBody = request.body;
          if (request.url.path == '/Items/channel-1/PlaybackInfo') {
            return http.Response(
              jsonEncode({
                'PlaySessionId': 'live-session-1',
                'MediaSources': [
                  {
                    'Id': 'source-1',
                    'Container': 'ts',
                    'LiveStreamId': 'open-stream-1',
                    'TranscodingUrl': '/Videos/channel-1/live.m3u8?PlaySessionId=live-session-1',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final resolution = await scoped.liveTv.resolveStreamUrl('channel-1');

      expect(requests.single.path, '/Items/channel-1/PlaybackInfo');
      expect(requests.single.queryParameters['AutoOpenLiveStream'], 'true');
      expect(requests.single.queryParameters['EnableTranscoding'], 'false');
      expect(requests.single.queryParameters['EnableDirectPlay'], 'true');
      expect(requests.single.queryParameters['EnableDirectStream'], 'true');
      expect(requests.single.queryParameters['AllowVideoStreamCopy'], 'true');
      expect(requests.single.queryParameters['AllowAudioStreamCopy'], 'true');
      final body = jsonDecode(capturedBody!) as Map<String, dynamic>;
      expect(body['AutoOpenLiveStream'], isTrue);
      expect(body['EnableTranscoding'], isFalse);
      expect(resolution, isNotNull);
      expect(resolution!.playSessionId, 'live-session-1');
      final uri = Uri.parse(resolution.url);
      expect(uri.path, '/Videos/channel-1/stream');
      expect(uri.queryParameters['Static'], 'true');
      expect(uri.queryParameters['Container'], 'ts');
      expect(uri.queryParameters['MediaSourceId'], 'source-1');
      expect(uri.queryParameters['LiveStreamId'], 'open-stream-1');
      expect(uri.queryParameters['PlaySessionId'], 'live-session-1');
      expect(uri.queryParameters['DeviceId'], 'dev-xyz');
      expect(uri.queryParameters['api_key'], 'tok-abc');
    });

    test('buildTrickplayTileUrl wires width, sheet index, ApiKey, and DeviceId', () {
      final url = client.buildTrickplayTileUrl('item-99', 320, 4);
      final uri = Uri.parse(url);

      expect(uri.scheme, 'https');
      expect(uri.host, 'jf.example.com');
      expect(uri.path, '/Videos/item-99/Trickplay/320/4.jpg');
      // Jellyfin 12 answers `api_key` with a 401 on this route by default.
      expect(uri.queryParameters['ApiKey'], 'tok-abc');
      expect(uri.queryParameters.containsKey('api_key'), isFalse);
      expect(uri.queryParameters['DeviceId'], 'dev-xyz');
      expect(uri.queryParameters.containsKey('MediaSourceId'), isFalse);
    });

    test('buildTrickplayTileUrl appends MediaSourceId when provided', () {
      // Multi-source items need the param; without it Jellyfin returns the
      // primary source's tiles even if the user picked a non-default version.
      final url = client.buildTrickplayTileUrl('item-99', 320, 0, mediaSourceId: 'src-2');
      expect(Uri.parse(url).queryParameters['MediaSourceId'], 'src-2');
    });

    test('buildTrickplayTileUrl URL-encodes special chars in itemId', () {
      final url = client.buildTrickplayTileUrl('item with spaces & chars', 160, 1);
      // Path segments are encoded once; the `+` form for spaces is also
      // valid per RFC 3986 — Uri.parse normalizes back to the original.
      expect(url, contains('/Videos/item%20with%20spaces%20%26%20chars/Trickplay/160/1.jpg'));
    });

    test('thumbnailUrl resolves a relative path against baseUrl with api_key', () {
      final url = client.thumbnailUrl('/Items/item-99/Images/Primary?tag=abc');
      final uri = Uri.parse(url);
      expect(uri.scheme, 'https');
      expect(uri.host, 'jf.example.com');
      expect(uri.path, '/Items/item-99/Images/Primary');
      expect(uri.queryParameters['tag'], 'abc');
      expect(uri.queryParameters['api_key'], 'tok-abc');
    });

    test('thumbnailUrl preserves reverse-proxy subpaths for relative artwork paths', () {
      final proxied = JellyfinClient.forTesting(
        connection: _conn(baseUrl: 'https://jf.example.com/jellyfin'),
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(proxied.close);

      final url = proxied.thumbnailUrl('/Items/item-99/Images/Primary?tag=abc');
      final uri = Uri.parse(url);

      expect(uri.path, '/jellyfin/Items/item-99/Images/Primary');
      expect(uri.queryParameters['tag'], 'abc');
      expect(uri.queryParameters['api_key'], 'tok-abc');
    });

    test('negotiated bare relative DirectStreamUrl preserves reverse-proxy subpaths', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(baseUrl: 'https://jf.example.com/jellyfin'),
        httpClient: MockClient((request) async {
          if (request.url.path == '/jellyfin/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                'MediaSources': [
                  {'Id': 'src-1', 'Container': 'mp4', 'MediaStreams': []},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/jellyfin/Items/item-1/PlaybackInfo') {
            return http.Response(
              jsonEncode({
                'PlaySessionId': 'play-session-direct',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'DirectStreamUrl': 'Videos/item-1/stream?MediaSourceId=src-1&PlaySessionId=play-session-direct',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv-1'),
          selectedMediaIndex: 0,
          qualityPreset: TranscodeQualityPreset.p720_2mbps,
        ),
      );

      final uri = Uri.parse(result.videoUrl!);
      expect(uri.path, '/jellyfin/Videos/item-1/stream');
      expect(uri.queryParameters['PlaySessionId'], 'play-session-direct');
      expect(uri.queryParameters['api_key'], 'tok-abc');
    });

    test('thumbnailUrl honours width/height hints', () {
      final url = client.thumbnailUrl('/Items/x/Images/Primary', width: 200, height: 300);
      final uri = Uri.parse(url);
      expect(uri.queryParameters['maxWidth'], '200');
      expect(uri.queryParameters['maxHeight'], '300');
    });

    test('thumbnailUrl does not prefix already absolute artwork URLs', () {
      final url = client.thumbnailUrl('https://jf.example.com/Items/x/Images/Primary?tag=abc', width: 200);
      final uri = Uri.parse(url);
      expect(uri.scheme, 'https');
      expect(uri.host, 'jf.example.com');
      expect(uri.path, '/Items/x/Images/Primary');
      expect(url, isNot(contains('https://jf.example.comhttps://jf.example.com')));
      expect(uri.queryParameters['tag'], 'abc');
      expect(uri.queryParameters['maxWidth'], '200');
      expect(uri.queryParameters['api_key'], 'tok-abc');
    });

    test('thumbnailUrl preserves existing auth and size parameters', () {
      final url = client.thumbnailUrl(
        'https://other.example/Items/x/Images/Primary?api_key=existing&maxWidth=100',
        width: 200,
        height: 300,
      );
      final uri = Uri.parse(url);
      expect(uri.host, 'other.example');
      expect(uri.queryParameters['api_key'], 'existing');
      expect(uri.queryParameters['maxWidth'], '100');
      expect(uri.queryParameters['maxHeight'], '300');
    });

    test('thumbnailUrl returns empty string for null/empty path', () {
      expect(client.thumbnailUrl(null), '');
      expect(client.thumbnailUrl(''), '');
    });

    test('every request carries the SDK-style MediaBrowser Authorization header', () {
      // Findroid + the official Jellyfin SDK send this exact header shape.
      // Some setups (Jellyfin 10.9+ behind reverse proxies) reject requests
      // that only carry the legacy X-Emby-Token header, returning a 404 from
      // the proxy/routing layer instead of a 401. We send both.
      final headers = client.defaultHeadersForTesting;

      final auth = headers['Authorization'];
      expect(auth, isNotNull);
      expect(auth, startsWith('MediaBrowser '));
      expect(auth, contains('Client="Pleya"'));
      expect(auth, contains('Device="Pleya"'));
      expect(auth, contains('DeviceId="dev-xyz"'));
      expect(auth, contains(RegExp(r'Version="[^"]+"')));
      expect(auth, contains('Token="tok-abc"'));

      // Belt-and-suspenders: legacy Emby token header is still present for
      // older servers that prefer it.
      expect(headers['X-Emby-Token'], 'tok-abc');
      expect(headers['Accept'], 'application/json');
    });

    test('fetchLibraryContent sends a bounded paged Items request', () async {
      Uri? captured;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          captured = req.url;
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'movie-1', 'Type': 'Movie', 'Name': 'Movie'},
              ],
              'TotalRecordCount': 123,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final page = await scoped.fetchLibraryContent(
        'lib-1',
        const LibraryQuery(kind: MediaKind.movie, offset: 50, limit: 25),
      );

      expect(page.items.single.id, 'movie-1');
      expect(page.totalCount, 123);
      expect(captured, isNotNull);
      expect(captured!.path, '/Items');
      expect(captured!.queryParameters['ParentId'], 'lib-1');
      expect(captured!.queryParameters['StartIndex'], '50');
      expect(captured!.queryParameters['Limit'], '25');
      expect(captured!.queryParameters['EnableTotalRecordCount'], 'true');
      expect(captured!.queryParameters['IncludeItemTypes'], 'Movie');
      expect(captured!.queryParameters['Fields'], isNot(contains('MediaSources')));
      expect(captured!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(captured!.queryParameters['ImageTypeLimit'], '1');
    });

    test('fetchLibraryFiltersWithValues adds unwatched boolean filter', () async {
      Uri? captured;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          captured = req.url;
          return http.Response(
            jsonEncode({
              'Genres': ['Drama', 'Action'],
              'AudioLanguages': ['nld', 'eng'],
              'OfficialRatings': ['PG-13'],
              'Tags': ['Holiday'],
              'Years': [2024, 1999],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.fetchLibraryFiltersWithValues('lib-1');

      expect(captured, isNotNull);
      expect(captured!.path, '/Items/Filters');
      expect(captured!.queryParameters['ParentId'], 'lib-1');
      expect(captured!.queryParameters['userId'], 'user-1');
      expect(result.filters.map((filter) => filter.filter), [
        'unwatched',
        'genre',
        'audioLanguage',
        'year',
        'contentRating',
        'tag',
      ]);
      expect(result.filters.first.filterType, 'boolean');
      expect(result.filters.first.key, 'jellyfin:unwatched');
      expect(result.filters.first.title, 'Unwatched');
      expect(result.cachedValues.containsKey('unwatched'), isFalse);
      expect(result.cachedValues['genre']!.map((value) => value.key), ['Action', 'Drama']);
      expect(result.cachedValues['audioLanguage']!.map((value) => value.key), ['eng', 'nld']);
      expect(result.cachedValues['year']!.map((value) => value.key), ['2024', '1999']);
    });

    test('fetchLibraryContent uses sentinel total fallback when server omits total', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          final start = int.parse(req.url.queryParameters['StartIndex'] ?? '0');
          final limit = int.parse(req.url.queryParameters['Limit'] ?? '25');
          return http.Response(
            jsonEncode({
              'Items': [
                for (var i = start; i < start + limit; i++) {'Id': 'movie-$i', 'Type': 'Movie', 'Name': 'Movie $i'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final page = await scoped.fetchLibraryContent(
        'lib-1',
        const LibraryQuery(kind: MediaKind.movie, offset: 50, limit: 25),
      );

      expect(page.items.length, 25);
      expect(page.totalCount, 76);
    });

    test('fetchLibraryPagedContent uses library kind only when query kind is absent', () async {
      final captured = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          captured.add(req.url);
          return http.Response(
            jsonEncode({'Items': const [], 'TotalRecordCount': 0}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      await scoped.fetchLibraryPagedContent(
        'lib-1',
        query: const LibraryQuery(offset: 0, limit: 20),
        libraryKind: MediaKind.show,
      );
      await scoped.fetchLibraryPagedContent(
        'lib-1',
        query: const LibraryQuery(kind: MediaKind.episode, offset: 0, limit: 20),
        libraryKind: MediaKind.show,
      );

      expect(captured.first.queryParameters['IncludeItemTypes'], 'Series');
      expect(captured[1].queryParameters['IncludeItemTypes'], 'Episode');
    });

    test('fetchLibraryFolders splits folder/media queries and orders folders first', () async {
      const allChildren = [
        {'Id': 'track-z', 'Type': 'Audio', 'Name': 'Z Track', 'IsFolder': false},
        {'Id': 'series-a', 'Type': 'Series', 'Name': 'A Show', 'IsFolder': true},
        {'Id': 'folder-z', 'Type': 'Folder', 'Name': 'Z Folder', 'IsFolder': true},
        {'Id': 'movie-m', 'Type': 'Movie', 'Name': 'Movie', 'IsFolder': false},
      ];
      final captured = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          captured.add(req.url);
          final foldersOnly = req.url.queryParameters['IncludeItemTypes'] == 'Folder,CollectionFolder';
          final items = allChildren.where((c) => (c['Type'] == 'Folder') == foldersOnly).toList();
          return http.Response(
            jsonEncode({'Items': items, 'TotalRecordCount': items.length}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final items = await scoped.fetchLibraryFolders('lib-1');

      expect(captured, hasLength(2));
      final folderQuery = captured.firstWhere((u) => u.queryParameters.containsKey('IncludeItemTypes'));
      final mediaQuery = captured.firstWhere((u) => u.queryParameters.containsKey('ExcludeItemTypes'));
      for (final uri in [folderQuery, mediaQuery]) {
        expect(uri.path, '/Items');
        expect(uri.queryParameters['ParentId'], 'lib-1');
        expect(uri.queryParameters['Recursive'], 'false');
        expect(uri.queryParameters['EnableTotalRecordCount'], 'true');
        expect(uri.queryParameters['SortBy'], 'SortName');
        expect(uri.queryParameters['SortOrder'], 'Ascending');
        // Slim field sets: per-item count fields are expensive server-side
        // and Overview is never rendered in the tree.
        expect(uri.queryParameters['Fields'], isNot(contains('MediaSources')));
        expect(uri.queryParameters['Fields'], isNot(contains('RecursiveItemCount')));
        expect(uri.queryParameters['Fields'], isNot(contains('ChildCount')));
        expect(uri.queryParameters['Fields'], isNot(contains('Overview')));
      }
      // User data on folder dtos triggers a per-folder recursive unplayed
      // count on the server; folder rows render no watch state, so skip it.
      expect(folderQuery.queryParameters['IncludeItemTypes'], 'Folder,CollectionFolder');
      expect(folderQuery.queryParameters['EnableUserData'], 'false');
      expect(folderQuery.queryParameters['Fields'], isNot(contains('UserData')));
      // Media rows keep user data (watched state, series unwatched badge).
      expect(mediaQuery.queryParameters['ExcludeItemTypes'], 'Folder,CollectionFolder');
      expect(mediaQuery.queryParameters['Fields'], contains('UserData'));
      expect(items.map((item) => item.id), ['folder-z', 'series-a', 'movie-m', 'track-z']);
      // Folder rows classify as MediaKind.folder so the tree never reads raw.
      expect(items.first.kind, MediaKind.folder);
      expect(items.first.raw?['IsFolder'], isTrue);
      expect(items[1].kind, MediaKind.show);
    });

    test('fetchFolderChildren pages direct folder contents', () async {
      final mediaStarts = <String?>[];
      final pages = <List<MediaItem>>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.queryParameters.containsKey('IncludeItemTypes')) {
            // Folders query — this directory has none.
            return http.Response(
              jsonEncode({'Items': const [], 'TotalRecordCount': 0}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          mediaStarts.add(req.url.queryParameters['StartIndex']);
          final start = int.parse(req.url.queryParameters['StartIndex'] ?? '0');
          const total = 501;
          final end = start == 0 ? 500 : total;
          return http.Response(
            jsonEncode({
              'Items': [
                for (var i = start; i < end; i++)
                  {'Id': 'child-$i', 'Type': 'Movie', 'Name': 'Child $i', 'IsFolder': false},
              ],
              'TotalRecordCount': total,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final items = await scoped.fetchFolderChildren(
        MediaItem(id: 'folder-1', backend: MediaBackend.jellyfin, kind: MediaKind.folder),
        onPage: pages.add,
      );

      expect(mediaStarts, ['0', '500']);
      expect(items, hasLength(501));
      // onPage surfaces accumulated items after intermediate pages only; the
      // final page is covered by the returned list.
      expect(pages, hasLength(1));
      expect(pages.single, hasLength(500));
      expect(pages.single.first.id, 'child-0');
    });

    test('fetchFolderChildren pages show/season children through onPage', () async {
      final starts = <String?>[];
      final pages = <List<MediaItem>>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.path.contains('/Shows/')) {
            // A season id is not a series — falls through to the ParentId query.
            return http.Response('Not Found', 404);
          }
          starts.add(req.url.queryParameters['StartIndex']);
          final start = int.parse(req.url.queryParameters['StartIndex'] ?? '0');
          const total = 501;
          final end = start == 0 ? 500 : total;
          return http.Response(
            jsonEncode({
              'Items': [
                for (var i = start; i < end; i++) {'Id': 'ep-$i', 'Type': 'Episode', 'Name': 'Episode $i'},
              ],
              'TotalRecordCount': total,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final items = await scoped.fetchFolderChildren(
        MediaItem(id: 'season-1', backend: MediaBackend.jellyfin, kind: MediaKind.season),
        onPage: pages.add,
      );

      expect(starts, ['0', '500']);
      expect(items, hasLength(501));
      // Large seasons render incrementally in the folder tree too: the
      // metadata-hierarchy path must not sever the onPage chain.
      expect(pages, hasLength(1));
      expect(pages.single, hasLength(500));
      expect(pages.single.first.id, 'ep-0');
    });

    test('fetchClientSideEpisodeQueue pages past the first 200 episodes', () async {
      final starts = <String?>[];
      final sortBy = <String?>[];
      final sortOrder = <String?>[];
      final pagedClient = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          starts.add(req.url.queryParameters['StartIndex']);
          sortBy.add(req.url.queryParameters['SortBy']);
          sortOrder.add(req.url.queryParameters['SortOrder']);
          final start = int.parse(req.url.queryParameters['StartIndex'] ?? '0');
          const total = 250;
          final end = (start + 200).clamp(0, total);
          final items = [
            for (var i = start; i < end; i++)
              {
                'Id': 'ep-$i',
                'Type': 'Episode',
                'Name': 'Episode $i',
                'SeriesId': 'show-1',
                'UserData': {'PlayCount': 0},
              },
          ];
          return http.Response(
            jsonEncode({'Items': items, 'TotalRecordCount': total}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(pagedClient.close);

      final result = await pagedClient.fetchClientSideEpisodeQueue('show-1');

      expect(result, hasLength(250));
      expect(starts, ['0', '200']);
      expect(sortBy, everyElement('ParentIndexNumber,IndexNumber,SortName'));
      expect(sortOrder, everyElement('Ascending,Ascending,Ascending'));
    });

    test('fetchPersonMedia queries items by person id', () async {
      Uri? captured;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          captured = req.url;
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'movie-1', 'Type': 'Movie', 'Name': 'Movie'},
              ],
              'TotalRecordCount': 1,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.fetchPersonMedia('person-1');

      expect(result.single.id, 'movie-1');
      expect(captured, isNotNull);
      expect(captured!.path, '/Items');
      expect(captured!.queryParameters['userId'], 'user-1');
      expect(captured!.queryParameters['PersonIds'], 'person-1');
      expect(captured!.queryParameters['IncludeItemTypes'], 'Movie,Series');
      expect(captured!.queryParameters['Recursive'], 'true');
      expect(captured!.queryParameters['SortBy'], 'PremiereDate,ProductionYear,SortName');
      expect(captured!.queryParameters['SortOrder'], 'Descending,Descending,Ascending');
      expect(captured!.queryParameters['CollapseBoxSetItems'], 'false');
      expect(captured!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(captured!.queryParameters['ImageTypeLimit'], '1');
    });

    test('fetchItemWithOnDeck keeps resumable NextUp semantics for show detail lookup', () async {
      Uri? capturedNextUp;
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.path == '/Users/user-1/Items/show-1') {
            return http.Response(
              jsonEncode({'Id': 'show-1', 'Type': 'Series', 'Name': 'Show 1'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/Shows/NextUp') {
            capturedNextUp = req.url;
            return http.Response(jsonEncode({'Items': []}), 200, headers: {'content-type': 'application/json'});
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(scoped.close);

      await scoped.fetchItemWithOnDeck('show-1');

      expect(capturedNextUp, isNotNull);
      expect(capturedNextUp!.queryParameters['seriesId'], 'show-1');
      expect(capturedNextUp!.queryParameters['Limit'], '1');
      expect(capturedNextUp!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(capturedNextUp!.queryParameters['ImageTypeLimit'], '1');
      expect(capturedNextUp!.queryParameters.containsKey('EnableResumable'), isFalse);
      // The show page does want the first episode of a series not started.
      expect(capturedNextUp!.queryParameters.containsKey('DisableFirstEpisode'), isFalse);
      expect(capturedNextUp!.queryParameters.containsKey('NextUpDateCutoff'), isFalse);
    });

    test('fetchPlaybackExtras loads native Jellyfin media segments', () async {
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          requests.add(req.url);
          if (req.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({'Id': 'item-1', 'Type': 'Episode', 'Name': 'Episode', 'Chapters': []}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/MediaSegments/item-1') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {'Type': 'Intro', 'StartTicks': 50000000, 'EndTicks': 450000000},
                  {'Type': 'Outro', 'StartTicks': 900000000, 'EndTicks': 1000000000},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(scoped.close);

      final extras = await scoped.fetchPlaybackExtras('item-1');

      expect(requests.map((uri) => uri.path), contains('/MediaSegments/item-1'));
      expect(extras.markers.map((m) => m.type), ['intro', 'credits']);
      expect(extras.markers.first.startTimeOffset, 5000);
      expect(extras.markers.first.endTimeOffset, 45000);
    });

    test('fetchPlaybackExtras falls back to OP/ED chapters when media segments are unavailable', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.path == '/Users/user-1/Items/item-1') {
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Episode',
                'Name': 'Episode',
                'RunTimeTicks': 1200000000,
                'Chapters': [
                  {'Name': 'OP', 'StartPositionTicks': 100000000},
                  {'Name': 'Episode', 'StartPositionTicks': 450000000},
                  {'Name': 'ED', 'StartPositionTicks': 900000000},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/MediaSegments/item-1') {
            return http.Response('not found', 404);
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(scoped.close);

      final extras = await scoped.fetchPlaybackExtras('item-1');

      expect(extras.markers.map((m) => m.type), ['intro', 'credits']);
      expect(extras.markers.first.endTimeOffset, 45000);
      expect(extras.markers.last.endTimeOffset, 120000);
    });

    test('fetchContinueWatching merges resume with non-resumable Next Up', () async {
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          requests.add(req.url);
          if (req.url.path == '/UserItems/Resume') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {'Id': 'resume-show-1', 'Type': 'Episode', 'Name': 'Resume Show 1', 'SeriesId': 'show-1'},
                  {'Id': 'resume-movie-1', 'Type': 'Movie', 'Name': 'Resume Movie 1'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/Shows/NextUp') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {'Id': 'next-show-1', 'Type': 'Episode', 'Name': 'Next Show 1', 'SeriesId': 'show-1'},
                  {'Id': 'next-show-2', 'Type': 'Episode', 'Name': 'Next Show 2', 'SeriesId': 'show-2'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(scoped.close);

      final items = await scoped.fetchContinueWatching(count: 3);

      expect(items.map((item) => item.id), ['resume-show-1', 'resume-movie-1', 'next-show-2']);
      final resume = requests.singleWhere((uri) => uri.path == '/UserItems/Resume');
      expect(resume.queryParameters['userId'], 'user-1');
      expect(resume.queryParameters['Limit'], '3');
      expect(resume.queryParameters['MediaTypes'], 'Video');
      expect(resume.queryParameters['Recursive'], 'true');
      expect(resume.queryParameters['EnableTotalRecordCount'], 'false');
      expect(resume.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(resume.queryParameters['ImageTypeLimit'], '1');
      final nextUp = requests.singleWhere((uri) => uri.path == '/Shows/NextUp');
      expect(nextUp.queryParameters['userId'], 'user-1');
      expect(nextUp.queryParameters['Limit'], '3');
      expect(nextUp.queryParameters['EnableResumable'], 'false');
      // Without it, Jellyfin 10.10 offers S01E01 of every untouched series.
      expect(nextUp.queryParameters['DisableFirstEpisode'], 'true');
      expect(nextUp.queryParameters['EnableTotalRecordCount'], 'false');
      expect(nextUp.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(nextUp.queryParameters['ImageTypeLimit'], '1');
      expect(nextUp.queryParameters.containsKey('NextUpDateCutoff'), isFalse);
    });

    test('fetchContinueWatching orders a recently watched series Next Up above an older resume item', () async {
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          requests.add(req.url);
          if (req.url.path == '/UserItems/Resume') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {
                    'Id': 'resume-old',
                    'Type': 'Movie',
                    'Name': 'Old Movie',
                    'UserData': {'LastPlayedDate': '2020-01-01T00:00:00.0000000Z'},
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/Shows/NextUp') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {'Id': 'next-recent', 'Type': 'Episode', 'Name': 'Next Recent', 'SeriesId': 'show-recent'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/Items') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {
                    'Id': 'ep-played',
                    'Type': 'Episode',
                    'SeriesId': 'show-recent',
                    'UserData': {'LastPlayedDate': '2026-06-01T00:00:00.0000000Z'},
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(scoped.close);

      final items = await scoped.fetchContinueWatching(count: 10);

      // The Next Up episode inherits its series' recent last-played date, so it
      // sorts above the older resume item (issue #1266).
      expect(items.map((item) => item.id), ['next-recent', 'resume-old']);

      final lookup = requests.singleWhere((uri) => uri.path == '/Items');
      expect(lookup.queryParameters['userId'], 'user-1');
      expect(lookup.queryParameters['IncludeItemTypes'], 'Episode');
      expect(lookup.queryParameters['Recursive'], 'true');
      expect(lookup.queryParameters['SortBy'], 'DatePlayed');
      expect(lookup.queryParameters['SortOrder'], 'Descending');
      expect(lookup.queryParameters['Limit'], '200');
      // No Filters=IsPlayed: a series' newest engagement can sit on an episode
      // with a LastPlayedDate but Played==false (see _attachSeriesLastPlayed).
      expect(lookup.queryParameters.containsKey('Filters'), isFalse);
    });

    test('fetchContinueWatching does not let resume items starve Next Up under the limit', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.path == '/UserItems/Resume') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {
                    'Id': 'resume-old-1',
                    'Type': 'Movie',
                    'Name': 'Old Movie 1',
                    'UserData': {'LastPlayedDate': '2021-01-01T00:00:00.0000000Z'},
                  },
                  {
                    'Id': 'resume-old-2',
                    'Type': 'Movie',
                    'Name': 'Old Movie 2',
                    'UserData': {'LastPlayedDate': '2022-01-01T00:00:00.0000000Z'},
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/Shows/NextUp') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {'Id': 'next-recent', 'Type': 'Episode', 'Name': 'Next Recent', 'SeriesId': 'show-recent'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/Items') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {
                    'Id': 'ep-played',
                    'Type': 'Episode',
                    'SeriesId': 'show-recent',
                    'UserData': {'LastPlayedDate': '2026-06-01T00:00:00.0000000Z'},
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(scoped.close);

      // count equals the number of resume items: the old resume-first merge would
      // have filled the limit and dropped Next Up entirely.
      final items = await scoped.fetchContinueWatching(count: 2);

      expect(items.map((item) => item.id), ['next-recent', 'resume-old-2']);
    });

    test('fetchContinueWatching keeps resume items when Next Up fails', () async {
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          if (req.url.path == '/UserItems/Resume') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {'Id': 'resume-movie-1', 'Type': 'Movie', 'Name': 'Resume Movie 1'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/Shows/NextUp') {
            return http.Response('server error', 500);
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(scoped.close);

      final items = await scoped.fetchContinueWatching();

      expect(items.map((item) => item.id), ['resume-movie-1']);
    });

    test('fetchContinueWatching omits Limit when count is null', () async {
      final requests = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          requests.add(req.url);
          if (req.url.path == '/UserItems/Resume') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {'Id': 'resume-movie-1', 'Type': 'Movie', 'Name': 'Resume Movie 1'},
                  {'Id': 'resume-movie-2', 'Type': 'Movie', 'Name': 'Resume Movie 2'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path == '/Shows/NextUp') {
            return http.Response(
              jsonEncode({
                'Items': [
                  {'Id': 'next-show-1', 'Type': 'Episode', 'Name': 'Next Show 1', 'SeriesId': 'show-1'},
                  {'Id': 'next-show-2', 'Type': 'Episode', 'Name': 'Next Show 2', 'SeriesId': 'show-2'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('not found', 404);
        }),
      );
      addTearDown(scoped.close);

      final items = await scoped.fetchContinueWatching(count: null);

      expect(items.map((item) => item.id), ['resume-movie-1', 'resume-movie-2', 'next-show-1', 'next-show-2']);
      final resume = requests.singleWhere((uri) => uri.path == '/UserItems/Resume');
      expect(resume.queryParameters.containsKey('Limit'), isFalse);
      final nextUp = requests.singleWhere((uri) => uri.path == '/Shows/NextUp');
      expect(nextUp.queryParameters.containsKey('Limit'), isFalse);
    });

    group('new episodes of a series watched long ago', () {
      String iso(Duration ago) => DateTime.now().toUtc().subtract(ago).toIso8601String();

      /// A server whose Next Up holds one episode per entry of [addedDaysAgo]
      /// (series `show-<n>`), whose recent-plays window knows no series, and
      /// whose per-series lookup answers from [lastPlayedDaysAgo] (a series
      /// missing from it has never been played).
      ({JellyfinClient client, List<Uri> requests}) server({
        required List<int> addedDaysAgo,
        Map<String, int> lastPlayedDaysAgo = const {},
        Set<String> failingSeries = const {},
      }) {
        final requests = <Uri>[];
        final client = JellyfinClient.forTesting(
          connection: _conn(),
          httpClient: MockClient((req) async {
            requests.add(req.url);
            final json = {'content-type': 'application/json'};
            if (req.url.path == '/UserItems/Resume')
              return http.Response(jsonEncode({'Items': []}), 200, headers: json);
            if (req.url.path == '/Shows/NextUp') {
              return http.Response(
                jsonEncode({
                  'Items': [
                    for (var i = 0; i < addedDaysAgo.length; i++)
                      {
                        'Id': 'next-$i',
                        'Type': 'Episode',
                        'Name': 'Next $i',
                        'SeriesId': 'show-$i',
                        'ParentIndexNumber': 2,
                        'IndexNumber': 1,
                        'DateCreated': iso(Duration(days: addedDaysAgo[i])),
                      },
                  ],
                }),
                200,
                headers: json,
              );
            }
            if (req.url.path == '/Items') {
              final parent = req.url.queryParameters['ParentId'];
              if (parent == null) return http.Response(jsonEncode({'Items': []}), 200, headers: json);
              if (failingSeries.contains(parent)) return http.Response('server error', 500);
              final ago = lastPlayedDaysAgo[parent];
              return http.Response(
                jsonEncode({
                  'Items': [
                    if (ago != null)
                      {
                        'Id': 'played-$parent',
                        'Type': 'Episode',
                        'SeriesId': parent,
                        'UserData': {'LastPlayedDate': iso(Duration(days: ago))},
                      },
                  ],
                }),
                200,
                headers: json,
              );
            }
            return http.Response('not found', 404);
          }),
        );
        addTearDown(client.close);
        return (client: client, requests: requests);
      }

      List<Uri> perSeriesLookups(List<Uri> requests) =>
          requests.where((uri) => uri.path == '/Items' && uri.queryParameters.containsKey('ParentId')).toList();

      test('Next Up asks for DateCreated, so the episode carries when it reached the server', () async {
        final s = server(addedDaysAgo: [3], lastPlayedDaysAgo: {'show-0': 100});

        final items = await s.client.fetchContinueWatching(count: 20);

        final nextUp = s.requests.singleWhere((uri) => uri.path == '/Shows/NextUp');
        expect(nextUp.queryParameters['Fields'], contains('DateCreated'));
        expect(items.single.addedAt, isNotNull);
      });

      test('a series played before the recent-plays window is looked up once and becomes a new episode', () async {
        final s = server(addedDaysAgo: [3], lastPlayedDaysAgo: {'show-0': 100});

        final items = await s.client.fetchContinueWatching(count: 20);

        expect(perSeriesLookups(s.requests), hasLength(1));
        final lookup = perSeriesLookups(s.requests).single;
        expect(lookup.queryParameters['ParentId'], 'show-0');
        expect(lookup.queryParameters['Limit'], '1');
        expect(lookup.queryParameters['SortBy'], 'DatePlayed');
        expect(items.single.lastViewedAt, isNotNull);
        expect(continueWatchingFreshness(items.single, now: DateTime.now()), ContinueWatchingFreshness.newSeason);
      });

      test('an episode added more than two weeks ago costs no extra lookup', () async {
        final s = server(addedDaysAgo: [30], lastPlayedDaysAgo: {'show-0': 100});

        final items = await s.client.fetchContinueWatching(count: 20);

        expect(perSeriesLookups(s.requests), isEmpty);
        expect(items.single.lastViewedAt, isNull);
      });

      test('at most six series are looked up in one refresh', () async {
        final s = server(
          addedDaysAgo: List.filled(9, 2),
          lastPlayedDaysAgo: {for (var i = 0; i < 9; i++) 'show-$i': 100},
        );

        await s.client.fetchContinueWatching(count: 20);

        expect(perSeriesLookups(s.requests), hasLength(6));
      });

      test('a lookup that fails leaves the series undated, so it is not called new', () async {
        final s = server(addedDaysAgo: [3], failingSeries: {'show-0'});

        final items = await s.client.fetchContinueWatching(count: 20);

        expect(items.single.lastViewedAt, isNull);
        expect(continueWatchingFreshness(items.single, now: DateTime.now()), ContinueWatchingFreshness.none);
      });

      test('a series that was never played stays undated', () async {
        final s = server(addedDaysAgo: [3]);

        final items = await s.client.fetchContinueWatching(count: 20);

        expect(items.single.lastViewedAt, isNull);
      });
    });
  });

  test('the Next Up rows keep the first episode of a series: only Continue Watching leaves it out', () async {
    final nextUp = <Uri>[];
    final client = JellyfinClient.forTesting(
      connection: _conn(),
      httpClient: MockClient((req) async {
        if (req.url.path == '/Shows/NextUp') nextUp.add(req.url);
        return http.Response(jsonEncode({'Items': <Object>[]}), 200, headers: {'content-type': 'application/json'});
      }),
    );
    addTearDown(client.close);

    await client.fetchGlobalHubs();
    await client.fetchLibraryHubs('lib-99', libraryName: 'Shows', libraryKind: MediaKind.show);
    await client.fetchMoreHubItems('home.nextup');
    await client.fetchMoreHubItems('library.lib-99.nextup');

    expect(nextUp.map((u) => u.queryParameters['ParentId']), [null, 'lib-99', null, 'lib-99']);
    expect(nextUp.where((u) => u.queryParameters.containsKey('DisableFirstEpisode')), isEmpty);
  });

  group('JellyfinClient.fetchGlobalHubs URL builders', () {
    late List<Uri> captured;

    JellyfinClient buildClient() {
      captured = [];
      final mock = MockClient((req) async {
        captured.add(req.url);
        return http.Response(jsonEncode({'Items': []}), 200, headers: {'content-type': 'application/json'});
      });
      return JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
    }

    Uri capturedNextUpRequest() => captured.singleWhere((uri) => uri.path == '/Shows/NextUp');

    test('global preview defaults to shared limit and marks filled previews as more', () async {
      captured = [];
      final mock = MockClient((req) async {
        captured.add(req.url);
        return http.Response(
          jsonEncode({
            'Items': [
              for (var i = 0; i < defaultHubPreviewLimit; i++) {'Id': 'movie-$i', 'Type': 'Movie', 'Name': 'Movie $i'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final hubs = await client.fetchGlobalHubs(includePlaybackHubs: false);

      expect(captured.single.queryParameters['Limit'], defaultHubPreviewLimit.toString());
      expect(hubs.single.items, hasLength(defaultHubPreviewLimit));
      expect(hubs.single.more, isTrue);
    });

    test('global Next Up excludes resumable episodes without date cutoff', () async {
      final client = buildClient();
      addTearDown(client.close);

      await client.fetchGlobalHubs(limit: 12);

      final resume = captured.singleWhere((uri) => uri.path == '/UserItems/Resume');
      expect(resume.queryParameters['EnableTotalRecordCount'], 'false');

      final nextUp = capturedNextUpRequest();
      expect(nextUp.queryParameters['userId'], 'user-1');
      expect(nextUp.queryParameters['Limit'], '12');
      expect(nextUp.queryParameters['EnableResumable'], 'false');
      expect(nextUp.queryParameters['EnableTotalRecordCount'], 'false');
      expect(nextUp.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(nextUp.queryParameters['ImageTypeLimit'], '1');
      expect(nextUp.queryParameters.containsKey('NextUpDateCutoff'), isFalse);
    });

    test('can skip global playback hubs', () async {
      final client = buildClient();
      addTearDown(client.close);

      await client.fetchGlobalHubs(limit: 12, includePlaybackHubs: false);

      expect(captured.map((uri) => uri.path), ['/Users/user-1/Items/Latest']);
      expect(captured.single.queryParameters['IncludeItemTypes'], 'Movie,Series,Episode');
      expect(captured.single.queryParameters['Limit'], '12');
    });
  });

  group('JellyfinClient.fetchLibraryHubs URL builders', () {
    late List<Uri> captured;

    JellyfinClient buildClient() {
      captured = [];
      final mock = MockClient((req) async {
        captured.add(req.url);
        return http.Response(jsonEncode({'Items': []}), 200, headers: {'content-type': 'application/json'});
      });
      return JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
    }

    test('show library Next Up excludes resumable episodes without date cutoff', () async {
      final client = buildClient();
      addTearDown(client.close);

      await client.fetchLibraryHubs('lib-99', libraryName: 'Shows', limit: 12, libraryKind: MediaKind.show);

      final nextUp = captured.singleWhere((uri) => uri.path == '/Shows/NextUp');
      expect(nextUp.queryParameters['ParentId'], 'lib-99');
      expect(nextUp.queryParameters['userId'], 'user-1');
      expect(nextUp.queryParameters['Limit'], '12');
      expect(nextUp.queryParameters['EnableResumable'], 'false');
      expect(nextUp.queryParameters['EnableTotalRecordCount'], 'false');
      expect(nextUp.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(nextUp.queryParameters['ImageTypeLimit'], '1');
      expect(nextUp.queryParameters.containsKey('NextUpDateCutoff'), isFalse);
    });

    test('movie library skips Next Up and disables resume total count', () async {
      final client = buildClient();
      addTearDown(client.close);

      await client.fetchLibraryHubs('lib-99', libraryName: 'Movies', limit: 12, libraryKind: MediaKind.movie);

      expect(captured.where((uri) => uri.path == '/Shows/NextUp'), isEmpty);
      final resume = captured.singleWhere((uri) => uri.path == '/UserItems/Resume');
      expect(resume.queryParameters['ParentId'], 'lib-99');
      expect(resume.queryParameters['Limit'], '12');
      expect(resume.queryParameters['EnableTotalRecordCount'], 'false');
    });

    test('can skip library playback hubs', () async {
      final client = buildClient();
      addTearDown(client.close);

      await client.fetchLibraryHubs('lib-99', libraryName: 'Movies', limit: 12, includePlaybackHubs: false);

      expect(captured.map((uri) => uri.path), ['/Users/user-1/Items/Latest']);
      expect(captured.single.queryParameters['ParentId'], 'lib-99');
      expect(captured.single.queryParameters['Limit'], '12');
    });
  });

  group('JellyfinClient.fetchMoreHubItems URL builders', () {
    Uri? captured;

    JellyfinClient buildClient() {
      captured = null;
      final mock = MockClient((req) async {
        captured = req.url;
        return http.Response('[]', 200, headers: {'content-type': 'application/json'});
      });
      return JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
    }

    test('global "home.recent" hits /Users/{userId}/Items/Latest with provided limit', () async {
      final client = buildClient();
      await client.fetchMoreHubItems('home.recent', limit: 80);

      expect(captured, isNotNull);
      expect(captured!.path, '/Users/user-1/Items/Latest');
      expect(captured!.queryParameters['Limit'], '80');
      expect(captured!.queryParameters['IncludeItemTypes'], 'Movie,Series,Episode');
      expect(captured!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(captured!.queryParameters['ImageTypeLimit'], '1');
      expect(captured!.queryParameters.containsKey('ParentId'), isFalse);
      client.close();
    });

    test('global "home.continue" hits /UserItems/Resume with userId', () async {
      final client = buildClient();
      await client.fetchMoreHubItems('home.continue');

      expect(captured, isNotNull);
      expect(captured!.path, '/UserItems/Resume');
      expect(captured!.queryParameters['userId'], 'user-1');
      expect(captured!.queryParameters['Limit'], '50');
      expect(captured!.queryParameters['StartIndex'], '0');
      expect(captured!.queryParameters['MediaTypes'], 'Video');
      expect(captured!.queryParameters['Recursive'], 'true');
      expect(captured!.queryParameters['EnableTotalRecordCount'], 'true');
      expect(captured!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(captured!.queryParameters['ImageTypeLimit'], '1');
      expect(captured!.queryParameters.containsKey('ParentId'), isFalse);
      client.close();
    });

    test('global "home.nextup" hits /Shows/NextUp with userId', () async {
      final client = buildClient();
      await client.fetchMoreHubItems('home.nextup', limit: 25);

      expect(captured, isNotNull);
      expect(captured!.path, '/Shows/NextUp');
      expect(captured!.queryParameters['userId'], 'user-1');
      expect(captured!.queryParameters['Limit'], '25');
      expect(captured!.queryParameters['StartIndex'], '0');
      expect(captured!.queryParameters.containsKey('ParentId'), isFalse);
      expect(captured!.queryParameters['EnableResumable'], 'false');
      expect(captured!.queryParameters['EnableTotalRecordCount'], 'true');
      expect(captured!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(captured!.queryParameters['ImageTypeLimit'], '1');
      expect(captured!.queryParameters.containsKey('NextUpDateCutoff'), isFalse);
      client.close();
    });

    test('library-scoped "library.{id}.recent" forwards ParentId to Latest', () async {
      final client = buildClient();
      await client.fetchMoreHubItems('library.lib-99.recent', limit: 30);

      expect(captured, isNotNull);
      expect(captured!.path, '/Users/user-1/Items/Latest');
      expect(captured!.queryParameters['ParentId'], 'lib-99');
      expect(captured!.queryParameters['Limit'], '30');
      expect(captured!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(captured!.queryParameters['ImageTypeLimit'], '1');
      // ParentId-scoped Latest should NOT also pin IncludeItemTypes (the
      // library already constrains the kinds returned).
      expect(captured!.queryParameters.containsKey('IncludeItemTypes'), isFalse);
      client.close();
    });

    test('library-scoped "library.{id}.continue" forwards ParentId to Resume', () async {
      final client = buildClient();
      await client.fetchMoreHubItems('library.lib-99.continue');

      expect(captured, isNotNull);
      expect(captured!.path, '/UserItems/Resume');
      expect(captured!.queryParameters['ParentId'], 'lib-99');
      expect(captured!.queryParameters['userId'], 'user-1');
      expect(captured!.queryParameters['StartIndex'], '0');
      expect(captured!.queryParameters['Recursive'], 'true');
      expect(captured!.queryParameters['EnableTotalRecordCount'], 'true');
      expect(captured!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(captured!.queryParameters['ImageTypeLimit'], '1');
      client.close();
    });

    test('library-scoped "library.{id}.nextup" forwards ParentId to NextUp', () async {
      final client = buildClient();
      await client.fetchMoreHubItems('library.lib-99.nextup');

      expect(captured, isNotNull);
      expect(captured!.path, '/Shows/NextUp');
      expect(captured!.queryParameters['ParentId'], 'lib-99');
      expect(captured!.queryParameters['userId'], 'user-1');
      expect(captured!.queryParameters['StartIndex'], '0');
      expect(captured!.queryParameters['EnableResumable'], 'false');
      expect(captured!.queryParameters['EnableTotalRecordCount'], 'true');
      expect(captured!.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(captured!.queryParameters['ImageTypeLimit'], '1');
      expect(captured!.queryParameters.containsKey('NextUpDateCutoff'), isFalse);
      client.close();
    });

    test('unknown identifier returns empty without hitting the network', () async {
      final client = buildClient();
      final items = await client.fetchMoreHubItems('totally.unknown');

      expect(items, isEmpty);
      expect(captured, isNull);
      client.close();
    });

    test('paged Resume hub sends requested offset and parses total count', () async {
      Uri? requestUri;
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          requestUri = req.url;
          return http.Response(
            jsonEncode({
              'TotalRecordCount': 30,
              'Items': [
                {'Id': 'resume-20', 'Name': 'Resume', 'Type': 'Movie'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.close);

      final page = await client.fetchMoreHubItemsPage('home.continue', start: 20, size: 10);

      expect(page.items.single.id, 'resume-20');
      expect(page.totalCount, 30);
      expect(page.offset, 20);
      expect(requestUri, isNotNull);
      expect(requestUri!.path, '/UserItems/Resume');
      expect(requestUri!.queryParameters['StartIndex'], '20');
      expect(requestUri!.queryParameters['Limit'], '10');
      expect(requestUri!.queryParameters['EnableTotalRecordCount'], 'true');
    });

    test('Latest hub is treated as a single page when offset is requested', () async {
      var requestCount = 0;
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          requestCount++;
          return http.Response('[]', 200, headers: {'content-type': 'application/json'});
        }),
      );
      addTearDown(client.close);

      final page = await client.fetchMoreHubItemsPage('home.recent', start: 20, size: 10);

      expect(page.items, isEmpty);
      expect(page.totalCount, 20);
      expect(page.offset, 20);
      expect(requestCount, 0);
    });

    test('paged hub first-page errors throw while list helper keeps empty fallback', () async {
      var requestCount = 0;
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          requestCount++;
          return http.Response('server error', 500);
        }),
      );
      addTearDown(client.close);

      await expectLater(client.fetchMoreHubItemsPage('home.continue', start: 0, size: 10), throwsA(isA<Exception>()));

      final items = await client.fetchMoreHubItems('home.continue');
      expect(items, isEmpty);
      expect(requestCount, 2);
    });

    test('paged hub later-page errors throw instead of truncating', () async {
      var requestCount = 0;
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((req) async {
          requestCount++;
          return http.Response('server error', 500);
        }),
      );
      addTearDown(client.close);

      await expectLater(client.fetchMoreHubItemsPage('home.continue', start: 20, size: 10), throwsA(isA<Exception>()));

      expect(requestCount, 1);
    });
  });

  group('JellyfinClient.fetchCollections', () {
    test('uses boxsets view instead of selected media library parent', () async {
      final requests = <Uri>[];
      final mock = MockClient((req) async {
        requests.add(req.url);
        if (req.url.path == '/Users/user-1/Views') {
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'lib-movies', 'Name': 'Movies', 'CollectionType': 'movies'},
                {'Id': 'lib-boxsets', 'Name': 'Collections', 'CollectionType': 'boxsets'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/Items') {
          return http.Response(
            jsonEncode({
              'TotalRecordCount': 1,
              'Items': [
                {'Id': 'collection-1', 'Name': 'Collection 1', 'Type': 'BoxSet'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final collections = await client.fetchCollections('lib-movies');

      expect(collections.map((c) => c.id).toList(), ['collection-1']);
      expect(collections.single.kind, MediaKind.collection);
      expect(requests.map((u) => u.path).toList(), ['/Users/user-1/Views', '/Items']);
      final itemsRequest = requests.singleWhere((u) => u.path == '/Items');
      expect(itemsRequest.queryParameters['ParentId'], 'lib-boxsets');
      expect(itemsRequest.queryParameters['ParentId'], isNot('lib-movies'));
      expect(itemsRequest.queryParameters['IncludeItemTypes'], 'BoxSet');
      expect(itemsRequest.queryParameters['Recursive'], 'true');
      expect(itemsRequest.queryParameters['StartIndex'], '0');
      expect(itemsRequest.queryParameters['Limit'], '36');
      expect(itemsRequest.queryParameters['SortBy'], 'SortName');
      expect(itemsRequest.queryParameters['SortOrder'], 'Ascending');
      // ProviderIds rides along so unified grouping needs no detail request.
      expect(
        itemsRequest.queryParameters['Fields'],
        'RecursiveItemCount,ChildCount,UserData,PremiereDate,DateCreated,OriginalTitle,SortName,Overview,ProviderIds',
      );
      expect(itemsRequest.queryParameters.containsKey('EnableTotalRecordCount'), isFalse);
      expect(itemsRequest.queryParameters['EnableImageTypes'], 'Primary,Backdrop,Thumb,Logo');
      expect(itemsRequest.queryParameters['ImageTypeLimit'], '1');
    });

    test('fetchCollectionsPage uses requested collection page bounds', () async {
      Uri? itemsRequest;
      final mock = MockClient((req) async {
        if (req.url.path == '/Users/user-1/Views') {
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'lib-boxsets', 'Name': 'Collections', 'CollectionType': 'boxsets'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/Items') {
          itemsRequest = req.url;
          return http.Response(
            jsonEncode({
              'TotalRecordCount': 30,
              'Items': [
                {'Id': 'collection-20', 'Name': 'Collection 20', 'Type': 'BoxSet'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchCollectionsPage('lib-movies', start: 20, size: 10);

      expect(page.totalCount, 30);
      expect(page.offset, 20);
      expect(page.items.single.id, 'collection-20');
      expect(itemsRequest, isNotNull);
      expect(itemsRequest!.queryParameters['ParentId'], 'lib-boxsets');
      expect(itemsRequest!.queryParameters['StartIndex'], '20');
      expect(itemsRequest!.queryParameters['Limit'], '10');
      expect(itemsRequest!.queryParameters.containsKey('EnableTotalRecordCount'), isFalse);
    });

    test('fetchCollectionsPage uses sentinel total when total count is missing', () async {
      final mock = MockClient((req) async {
        if (req.url.path == '/Users/user-1/Views') {
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'lib-boxsets', 'Name': 'Collections', 'CollectionType': 'boxsets'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/Items') {
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'collection-1', 'Name': 'Collection 1', 'Type': 'BoxSet'},
                {'Id': 'collection-2', 'Name': 'Collection 2', 'Type': 'BoxSet'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchCollectionsPage('lib-movies', size: 2);

      expect(page.items.map((c) => c.id).toList(), ['collection-1', 'collection-2']);
      expect(page.totalCount, 3);
    });

    test('walks boxsets view in pages', () async {
      final itemRequests = <Uri>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/Users/user-1/Views') {
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'lib-boxsets', 'Name': 'Collections', 'CollectionType': 'boxsets'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/Items') {
          itemRequests.add(req.url);
          final start = req.url.queryParameters['StartIndex'];
          return http.Response(
            jsonEncode({
              'TotalRecordCount': 2,
              'Items': [
                {'Id': start == '0' ? 'collection-1' : 'collection-2', 'Name': 'Collection', 'Type': 'BoxSet'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final collections = await client.fetchCollections('lib-movies');

      expect(collections.map((c) => c.id).toList(), ['collection-1', 'collection-2']);
      expect(itemRequests.map((u) => u.queryParameters['StartIndex']).toList(), ['0', '1']);
      expect(itemRequests.every((u) => u.queryParameters['Limit'] == '36'), isTrue);
    });

    test('returns empty when boxsets view is missing', () async {
      var itemsRequested = false;
      final mock = MockClient((req) async {
        if (req.url.path == '/Users/user-1/Views') {
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'lib-movies', 'Name': 'Movies', 'CollectionType': 'movies'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.path == '/Items') {
          itemsRequested = true;
          return http.Response(jsonEncode({'Items': []}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final collections = await client.fetchCollections('lib-movies');

      expect(collections, isEmpty);
      expect(itemsRequested, isFalse);
    });

    test('fetchCollectionPage uses Jellyfin item paging', () async {
      Uri? itemsRequest;
      final mock = MockClient((req) async {
        if (req.url.path == '/Items') {
          itemsRequest = req.url;
          return http.Response(
            jsonEncode({
              'TotalRecordCount': 25,
              'Items': [
                {'Id': 'movie-1', 'Name': 'Movie 1', 'Type': 'Movie'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchCollectionPage('collection-1', start: 20, size: 5);

      expect(page.totalCount, 25);
      expect(page.offset, 20);
      expect(page.items.single.id, 'movie-1');
      expect(itemsRequest, isNotNull);
      expect(itemsRequest!.queryParameters['ParentId'], 'collection-1');
      expect(itemsRequest!.queryParameters['StartIndex'], '20');
      expect(itemsRequest!.queryParameters['Limit'], '5');
      expect(itemsRequest!.queryParameters.containsKey('Recursive'), isFalse);
    });
  });

  group('JellyfinClient.fetchLibraries view filtering', () {
    test('drops boxsets and playlists views — they surface as per-library tabs instead', () async {
      // Jellyfin's `/Users/{userId}/Views` returns the user's collection
      // (BoxSet) and playlist roots as top-level "library" views. Surfacing
      // them in the library list duplicates content that's already exposed as
      // tabs on each real library, matching the Plex shape.
      final mock = MockClient((req) async {
        if (req.url.path == '/Users/user-1/Views') {
          return http.Response(
            '''
            {
              "Items": [
                {"Id": "lib-movies", "Name": "Movies", "CollectionType": "movies", "Type": "CollectionFolder"},
                {"Id": "lib-shows", "Name": "TV Shows", "CollectionType": "tvshows", "Type": "CollectionFolder"},
                {"Id": "lib-music", "Name": "Music", "CollectionType": "music", "Type": "CollectionFolder"},
                {"Id": "lib-coll", "Name": "Collections", "CollectionType": "boxsets", "Type": "CollectionFolder"},
                {"Id": "lib-pl", "Name": "Playlists", "CollectionType": "playlists", "Type": "ManualPlaylistsFolder"}
              ]
            }
            ''',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);

      final libraries = await client.fetchLibraries();

      expect(libraries.map((l) => l.id), ['lib-movies', 'lib-shows', 'lib-music']);
      client.close();
    });
  });

  group('JellyfinClient paged media lists', () {
    test('fetchPersonMediaPage uses requested page bounds', () async {
      Uri? requestUri;
      final mock = MockClient((req) async {
        if (req.url.path == '/Items') {
          requestUri = req.url;
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'movie-1', 'Name': 'Movie', 'Type': 'Movie'},
              ],
              'TotalRecordCount': 40,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchPersonMediaPage('person-1', start: 20, size: 10);

      expect(page.items.single.id, 'movie-1');
      expect(page.totalCount, 40);
      expect(page.offset, 20);
      expect(requestUri, isNotNull);
      expect(requestUri!.queryParameters['PersonIds'], 'person-1');
      expect(requestUri!.queryParameters['StartIndex'], '20');
      expect(requestUri!.queryParameters['Limit'], '10');
    });

    test('fetchPlayableDescendantsPage uses requested page bounds', () async {
      Uri? requestUri;
      final mock = MockClient((req) async {
        if (req.url.path == '/Items') {
          requestUri = req.url;
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'episode-1', 'Name': 'Episode', 'Type': 'Episode'},
              ],
              'TotalRecordCount': 40,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchPlayableDescendantsPage('show-1', start: 20, size: 10);

      expect(page.items.single.id, 'episode-1');
      expect(page.totalCount, 40);
      expect(page.offset, 20);
      expect(requestUri, isNotNull);
      expect(requestUri!.queryParameters['ParentId'], 'show-1');
      expect(requestUri!.queryParameters['Recursive'], 'true');
      expect(requestUri!.queryParameters['IncludeItemTypes'], 'Movie,Episode');
      expect(requestUri!.queryParameters['StartIndex'], '20');
      expect(requestUri!.queryParameters['Limit'], '10');
    });

    test('fetchSeasonEpisodesPage uses Jellyfin episode endpoint scoped to season', () async {
      Uri? requestUri;
      final mock = MockClient((req) async {
        if (req.url.path == '/Shows/show-1/Episodes') {
          requestUri = req.url;
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'episode-1', 'Name': 'Episode', 'Type': 'Episode'},
              ],
              'TotalRecordCount': 40,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchSeasonEpisodesPage('show-1', 'season-1', start: 20, size: 10);

      expect(page.items.single.id, 'episode-1');
      expect(page.totalCount, 40);
      expect(page.offset, 20);
      expect(requestUri, isNotNull);
      expect(requestUri!.queryParameters['SeasonId'], 'season-1');
      expect(requestUri!.queryParameters['StartIndex'], '20');
      expect(requestUri!.queryParameters['Limit'], '10');
      expect(requestUri!.queryParameters['EnableTotalRecordCount'], 'true');
      expect(requestUri!.queryParameters['IsMissing'], 'false');
      expect(requestUri!.queryParameters['IsVirtualUnaired'], 'false');
      expect(requestUri!.queryParameters['Fields']!.split(','), contains('MediaSources'));
      expect(requestUri!.queryParameters.containsKey('SortBy'), isFalse);
      expect(requestUri!.queryParameters.containsKey('SortOrder'), isFalse);
    });

    test('fetchChildrenPage orders direct episode children by season and episode index', () async {
      Uri? requestUri;
      final mock = MockClient((req) async {
        if (req.url.path == '/Shows/season-1/Seasons') {
          return http.Response(jsonEncode({'Items': <Object>[]}), 200, headers: {'content-type': 'application/json'});
        }
        if (req.url.path == '/Items') {
          requestUri = req.url;
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'episode-1', 'Name': 'Episode', 'Type': 'Episode'},
              ],
              'TotalRecordCount': 40,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchChildrenPage('season-1', start: 20, size: 10);

      expect(page.items.single.id, 'episode-1');
      expect(page.totalCount, 40);
      expect(page.offset, 20);
      expect(requestUri, isNotNull);
      expect(requestUri!.queryParameters['ParentId'], 'season-1');
      expect(requestUri!.queryParameters['StartIndex'], '20');
      expect(requestUri!.queryParameters['Limit'], '10');
      expect(requestUri!.queryParameters['SortBy'], 'ParentIndexNumber,IndexNumber,SortName');
      expect(requestUri!.queryParameters['SortOrder'], 'Ascending,Ascending,Ascending');
    });

    test('fetchPlayableFolderDescendants includes generic video but excludes audio', () async {
      Uri? requestUri;
      final mock = MockClient((req) async {
        if (req.url.path == '/Items') {
          requestUri = req.url;
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'video-1', 'Name': 'Home Video', 'Type': 'Video'},
              ],
              'TotalRecordCount': 1,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final items = await client.fetchPlayableFolderDescendants('folder-1');

      expect(items.single.kind, MediaKind.clip);
      expect(requestUri, isNotNull);
      expect(requestUri!.queryParameters['ParentId'], 'folder-1');
      expect(requestUri!.queryParameters['Recursive'], 'true');
      expect(requestUri!.queryParameters['IncludeItemTypes'], 'Movie,Episode,Video,MusicVideo');
      expect(requestUri!.queryParameters['IncludeItemTypes'], isNot(contains('Audio')));
    });

    test('fetchChildren walks generic children pages', () async {
      final itemRequests = <Uri>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/Shows/season-1/Seasons') {
          return http.Response(jsonEncode({'Items': []}), 200, headers: {'content-type': 'application/json'});
        }
        if (req.url.path == '/Items') {
          itemRequests.add(req.url);
          final start = int.parse(req.url.queryParameters['StartIndex'] ?? '0');
          final count = start == 0 ? 500 : 1;
          return http.Response(
            jsonEncode({
              'Items': List.generate(
                count,
                (i) => {'Id': 'episode-${start + i}', 'Name': 'Episode', 'Type': 'Episode'},
              ),
              'TotalRecordCount': 501,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final items = await client.fetchChildren('season-1');

      expect(items.length, 501);
      expect(itemRequests.map((u) => u.queryParameters['StartIndex']), ['0', '500']);
      expect(itemRequests.every((u) => u.queryParameters['Limit'] == '500'), isTrue);
    });
  });

  group('JellyfinClient.fetchPlaylists filtering', () {
    JellyfinClient buildClient() {
      final mock = MockClient((req) async {
        if (req.url.path == '/Items') {
          final requestedMediaType = req.url.queryParameters['MediaTypes']?.toLowerCase();
          final items =
              [
                {'Id': 'video-1', 'Name': 'Video Playlist', 'Type': 'Playlist', 'MediaType': 'Video'},
                {'Id': 'audio-1', 'Name': 'Audio Playlist', 'Type': 'Playlist', 'MediaType': 'Audio'},
                {'Id': 'photo-1', 'Name': 'Photo Playlist', 'Type': 'Playlist', 'MediaType': 'Photo'},
              ].where((item) {
                if (requestedMediaType == null) return true;
                return (item['MediaType'] as String).toLowerCase() == requestedMediaType;
              }).toList();
          return http.Response(
            jsonEncode({'Items': items, 'TotalRecordCount': items.length}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      return JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
    }

    test('returns only requested playlist media type', () async {
      final client = buildClient();

      final playlists = await client.fetchPlaylists(playlistType: 'video');

      expect(playlists.map((p) => p.id), ['video-1']);
      client.close();
    });

    test('fetchPlaylistsPage uses filtered playlist offsets', () async {
      final requests = <Uri>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/Items') {
          requests.add(req.url);
          final start = int.parse(req.url.queryParameters['StartIndex'] ?? '0');
          return http.Response(
            jsonEncode({
              'Items': List.generate(
                10,
                (i) => {'Id': 'video-${start + i}', 'Name': 'Video Playlist', 'Type': 'Playlist', 'MediaType': 'Video'},
              ),
              'TotalRecordCount': 50,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchPlaylistsPage(playlistType: 'video', start: 20, size: 10);

      expect(page.items.map((item) => item.id), List.generate(10, (i) => 'video-${20 + i}'));
      expect(page.totalCount, 31);
      expect(page.offset, 20);
      expect(requests.map((uri) => uri.queryParameters['StartIndex']), ['0', '10', '20']);
      expect(requests.every((uri) => uri.queryParameters['IncludeItemTypes'] == 'Playlist'), isTrue);
      expect(requests.every((uri) => uri.queryParameters.containsKey('MediaTypes')), isFalse);
      expect(requests.every((uri) => uri.queryParameters['Limit'] == '10'), isTrue);
    });

    test('fetchPlaylistsPage filters playlist type client-side', () async {
      final requests = <Uri>[];
      final allItems = [
        {'Id': 'audio-1', 'Name': 'Audio Playlist', 'Type': 'Playlist', 'MediaType': 'Audio'},
        {'Id': 'video-1', 'Name': 'Video Playlist', 'Type': 'Playlist', 'MediaType': 'Video'},
        {'Id': 'audio-2', 'Name': 'Audio Playlist', 'Type': 'Playlist', 'MediaType': 'Audio'},
        {'Id': 'video-2', 'Name': 'Video Playlist', 'Type': 'Playlist', 'MediaType': 'Video'},
      ];
      final mock = MockClient((req) async {
        if (req.url.path == '/Items') {
          requests.add(req.url);
          final start = int.parse(req.url.queryParameters['StartIndex'] ?? '0');
          final limit = int.parse(req.url.queryParameters['Limit'] ?? '2');
          return http.Response(
            jsonEncode({'Items': allItems.skip(start).take(limit).toList(), 'TotalRecordCount': allItems.length}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchPlaylistsPage(playlistType: 'video', start: 0, size: 2);

      expect(page.items.map((item) => item.id), ['video-1', 'video-2']);
      expect(page.totalCount, 2);
      expect(requests.map((uri) => uri.queryParameters['StartIndex']), ['0', '2']);
    });

    test('fetchPlaylistPage uses requested item page bounds', () async {
      Uri? requestUri;
      final mock = MockClient((req) async {
        if (req.url.path == '/Playlists/pl-1/Items') {
          requestUri = req.url;
          return http.Response(
            jsonEncode({
              'Items': [
                {'Id': 'movie-1', 'Name': 'Movie', 'Type': 'Movie'},
              ],
              'TotalRecordCount': 40,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchPlaylistPage('pl-1', start: 20, size: 10);

      expect(page.items.single.id, 'movie-1');
      expect(page.totalCount, 40);
      expect(page.offset, 20);
      expect(requestUri, isNotNull);
      expect(requestUri!.queryParameters['StartIndex'], '20');
      expect(requestUri!.queryParameters['Limit'], '10');
    });

    test('fetchPlaylistPage uses minimal fallback total when total count is missing', () async {
      final mock = MockClient((req) async {
        if (req.url.path == '/Playlists/pl-1/Items') {
          return http.Response(
            jsonEncode({
              'Items': List.generate(10, (i) => {'Id': 'movie-$i', 'Name': 'Movie', 'Type': 'Movie'}),
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(connection: _conn(), httpClient: mock);
      addTearDown(client.close);

      final page = await client.fetchPlaylistPage('pl-1', start: 20, size: 10);

      expect(page.items.length, 10);
      expect(page.totalCount, 31);
      expect(page.offset, 20);
    });

    test('absolutizes playlist thumbnail artwork with reverse-proxy subpath', () async {
      final mock = MockClient((req) async {
        if (req.url.path == '/jellyfin/Items') {
          return http.Response(
            jsonEncode({
              'Items': [
                {
                  'Id': 'video-1',
                  'Name': 'Video Playlist',
                  'Type': 'Playlist',
                  'MediaType': 'Video',
                  'ImageTags': {'Primary': 'tag 1'},
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });
      final client = JellyfinClient.forTesting(
        connection: _conn(baseUrl: 'https://jf.example.com/jellyfin'),
        httpClient: mock,
      );
      addTearDown(client.close);

      final playlists = await client.fetchPlaylists(playlistType: 'video');
      final uri = Uri.parse(playlists.single.thumbPath!);

      expect(uri.path, '/jellyfin/Items/video-1/Images/Primary');
      expect(uri.queryParameters['tag'], 'tag 1');
      expect(uri.queryParameters['api_key'], 'tok-abc');
    });

    test('fetchEditableMetadataItem requests full item dto without limited fields', () async {
      Uri? capturedUri;
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          capturedUri = request.url;
          return http.Response(
            jsonEncode({
              'Id': 'folder/item #1?x',
              'Name': 'Movie',
              'Type': 'Movie',
              'ProviderIds': {'Tmdb': '1'},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.close);

      final item = await client.fetchEditableMetadataItem('folder/item #1?x');

      expect(item?['ProviderIds'], {'Tmdb': '1'});
      expect(capturedUri!.path, '/Users/user-1/Items/folder%2Fitem%20%231%3Fx');
      expect(capturedUri!.queryParameters.containsKey('Fields'), isFalse);
    });

    test('updateMetadataItem posts full dto to item update endpoint', () async {
      Uri? capturedUri;
      String? capturedBody;
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          capturedUri = request.url;
          capturedBody = request.body;
          return http.Response('', 204);
        }),
      );
      addTearDown(client.close);
      // Metadata edits are owner-only; this test is about the wire format.
      client.canManageServerMetadata = () => true;

      final success = await client.updateMetadataItem('item-1', {
        'Id': 'item-1',
        'Name': 'Edited',
        'Type': 'Movie',
        'ProviderIds': {'Tmdb': '123'},
        'Tags': ['Favorite'],
      });

      expect(success, isTrue);
      expect(capturedUri!.path, '/Items/item-1');
      final body = jsonDecode(capturedBody!) as Map<String, dynamic>;
      expect(body['Name'], 'Edited');
      expect(body['ProviderIds'], {'Tmdb': '123'});
      expect(body['Tags'], ['Favorite']);
    });

    test('remote image search and apply use Jellyfin image endpoints', () async {
      final requests = <Uri>[];
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path == '/Items/item-1/RemoteImages') {
            return http.Response(
              jsonEncode({
                'TotalRecordCount': 1,
                'Providers': ['TheMovieDb'],
                'Images': [
                  {'ProviderName': 'TheMovieDb', 'Url': 'https://img.example/poster.jpg', 'Type': 'Primary'},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('', 204);
        }),
      );
      addTearDown(client.close);
      // Metadata edits are owner-only; this test is about the wire format.
      client.canManageServerMetadata = () => true;

      final result = await client.getRemoteImages(
        'item-1',
        imageType: 'Primary',
        limit: 20,
        providerName: 'TheMovieDb',
      );
      final success = await client.downloadRemoteImage(
        'item-1',
        imageType: 'Primary',
        imageUrl: 'https://img.example/poster.jpg',
      );

      expect((result['Images'] as List).single['Url'], 'https://img.example/poster.jpg');
      expect(success, isTrue);
      expect(requests[0].path, '/Items/item-1/RemoteImages');
      expect(requests[0].queryParameters['type'], 'Primary');
      expect(requests[0].queryParameters['limit'], '20');
      expect(requests[0].queryParameters['providerName'], 'TheMovieDb');
      expect(requests[1].path, '/Items/item-1/RemoteImages/Download');
      expect(requests[1].queryParameters['type'], 'Primary');
      expect(requests[1].queryParameters['imageUrl'], 'https://img.example/poster.jpg');
    });

    test('uploadItemImage sends the image base64-encoded with the image content type', () async {
      Uri? capturedUri;
      List<int>? capturedBody;
      Map<String, String>? capturedHeaders;
      final client = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          capturedUri = request.url;
          capturedBody = request.bodyBytes;
          capturedHeaders = request.headers;
          return http.Response('', 204);
        }),
      );
      addTearDown(client.close);
      // Metadata edits are owner-only; this test is about the wire format.
      client.canManageServerMetadata = () => true;

      final success = await client.uploadItemImage(
        'item-1',
        imageType: 'Primary',
        bytes: [0xff, 0xd8, 0xff, 0x00],
        contentType: 'image/jpeg',
      );

      expect(success, isTrue);
      expect(capturedUri!.path, '/Items/item-1/Images/Primary');
      expect(base64Decode(utf8.decode(capturedBody!)), [0xff, 0xd8, 0xff, 0x00]);
      expect(capturedHeaders!['Content-Type'] ?? capturedHeaders!['content-type'], 'image/jpeg');
    });

    test('smart=true returns empty because Jellyfin playlists are normal playlists', () async {
      final client = buildClient();

      final playlists = await client.fetchPlaylists(playlistType: 'video', smart: true);

      expect(playlists, isEmpty);
      client.close();
    });
  });

  group('Emby flavor (DEC-141)', () {
    final emby = JellyfinConnection(
      id: 'emby-1/user-1',
      baseUrl: 'https://emby.example.com',
      serverName: 'Emby',
      serverMachineId: 'emby-1',
      userId: 'user 1',
      userName: 'edde',
      accessToken: 'tok-abc',
      deviceId: 'dev-xyz',
      isEmby: true,
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    );

    test('buildTrickplayTileUrl keeps api_key: Emby answers ApiKey with a 401', () {
      final scoped = JellyfinClient.forTesting(
        connection: emby,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(scoped.close);

      final params = Uri.parse(scoped.buildTrickplayTileUrl('item-99', 320, 0)).queryParameters;
      expect(params['api_key'], 'tok-abc');
      expect(params.containsKey('ApiKey'), isFalse);
    });

    test('user-scoped routes use the /Users/{id} form Emby still serves', () async {
      final captured = <Uri>[];
      final scoped = JellyfinClient.forTesting(
        connection: emby,
        httpClient: MockClient((request) async {
          captured.add(request.url);
          return http.Response(jsonEncode({'Items': <Object>[]}), 200, headers: {'content-type': 'application/json'});
        }),
      );
      addTearDown(scoped.close);
      final item = MediaItem(id: 'i 1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'emby-1');

      await scoped.markWatched(item);
      await scoped.rate(item, 7);
      await scoped.fetchContinueWatching();
      await scoped.checkHealth();

      final paths = captured.map((u) => u.path).toList();
      expect(paths, contains('/Users/user%201/PlayedItems/i%201'));
      expect(paths, contains('/Users/user%201/Items/i%201/Rating'));
      expect(paths, contains('/Users/user%201/Items/Resume'));
      expect(paths, contains('/Users/user%201'));
      expect(
        paths.where((p) => p.startsWith('/UserItems') || p.startsWith('/UserPlayedItems') || p == '/Users/Me'),
        isEmpty,
      );
    });

    test('every media list asks Emby for the fields Jellyfin sends by itself', () async {
      const embyOnly = [
        'ProductionYear',
        'OfficialRating',
        'CommunityRating',
        'CriticRating',
        'UserDataLastPlayedDate',
        'UserDataPlayCount',
      ];
      Future<List<Uri>> walk(JellyfinConnection connection) async {
        final captured = <Uri>[];
        final scoped = JellyfinClient.forTesting(
          connection: connection,
          httpClient: MockClient((request) async {
            captured.add(request.url);
            final views = request.url.path.endsWith('/Views');
            return http.Response(
              jsonEncode({
                'Items': [
                  if (views) {'Id': 'sets', 'Name': 'Collections', 'CollectionType': 'boxsets'},
                ],
                'TotalRecordCount': 0,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        addTearDown(scoped.close);
        await scoped.fetchLibraryContent('lib', const LibraryQuery());
        await scoped.fetchContinueWatching();
        await scoped.fetchRecentlyAdded();
        await scoped.fetchGlobalHubs();
        await scoped.fetchLibraryHubs('lib', libraryName: 'Films');
        await scoped.fetchChildren('p');
        await scoped.fetchPlayableDescendants('p');
        await scoped.fetchClientSideEpisodeQueue('p');
        await scoped.fetchCollections('lib');
        await scoped.fetchCollectionPage('col');
        await scoped.fetchPlaylistPage('pl');
        await scoped.fetchFavorites();
        await scoped.fetchRelatedHubs('p');
        await scoped.searchItems('x');
        await scoped.fetchPlayedHistoryPage(startIndex: 0);
        await scoped.fetchResumableItems();
        await scoped.fetchFolderChildren(MediaItem(id: 'p', backend: MediaBackend.jellyfin, kind: MediaKind.folder));
        return captured
            .where((u) => u.queryParameters['Fields'] != null && u.queryParameters['EnableUserData'] != 'false')
            .toList();
      }

      final lists = await walk(emby);
      expect(lists.length, greaterThan(15));
      for (final uri in lists) {
        expect(uri.queryParameters['Fields']!.split(','), containsAll(embyOnly), reason: '$uri');
      }
      for (final uri in await walk(_conn())) {
        expect(uri.queryParameters['Fields']!.split(',').where(embyOnly.contains), isEmpty, reason: '$uri');
      }
    });

    test('Continue Watching stands in the order Emby was last watched, not added', () async {
      Map<String, Object> film(String id, {required String added, required String watched, required String fields}) => {
        'Id': id,
        'Name': id,
        'Type': 'Movie',
        'DateCreated': added,
        'RunTimeTicks': 6000000000,
        'UserData': {
          'PlaybackPositionTicks': 1000000000,
          'Played': false,
          // Emby 4.10.3 and 4.11.0.27: only when asked.
          if (fields.contains('UserDataLastPlayedDate')) 'LastPlayedDate': watched,
        },
      };
      final scoped = JellyfinClient.forTesting(
        connection: emby,
        httpClient: MockClient((request) async {
          final fields = request.url.queryParameters['Fields'] ?? '';
          return http.Response(
            jsonEncode({
              'Items': [
                if (request.url.path.endsWith('/Resume')) ...[
                  film('just-watched', added: '2020-01-01T00:00:00Z', watched: '2026-12-22T10:00:00Z', fields: fields),
                  film('newer-file', added: '2026-12-01T00:00:00Z', watched: '2026-12-15T10:00:00Z', fields: fields),
                ],
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      expect((await scoped.fetchContinueWatching()).map((i) => i.id), ['just-watched', 'newer-file']);
    });

    test('a DirectStreamUrl for the untouched file reports as DirectPlay', () async {
      Future<String?> method({required bool directPlay, required String url}) async {
        final scoped = JellyfinClient.forTesting(
          connection: emby,
          httpClient: MockClient((request) async {
            final info = request.url.path.endsWith('/PlaybackInfo');
            return http.Response(
              jsonEncode({
                'Id': 'item-1',
                'Type': 'Movie',
                'Name': 'Movie',
                if (info) 'PlaySessionId': 'ps',
                'MediaSources': [
                  {
                    'Id': 'src-1',
                    'Container': 'mkv',
                    'MediaStreams': <Object>[],
                    if (info) ...{'SupportsDirectPlay': directPlay, 'DirectStreamUrl': url},
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        addTearDown(scoped.close);
        final result = await scoped.getPlaybackInitialization(
          PlaybackInitializationOptions(
            metadata: MediaItem(id: 'item-1', backend: MediaBackend.jellyfin, kind: MediaKind.movie),
            selectedMediaIndex: 0,
          ),
        );
        return result.playMethod;
      }

      // Both answers as Emby 4.10.3 and 4.11.0.27 give them.
      expect(await method(directPlay: true, url: '/videos/1/original.mkv?PlaySessionId=ps'), 'DirectPlay');
      expect(await method(directPlay: false, url: '/videos/1/master.m3u8?PlaySessionId=ps'), 'DirectStream');
    });

    test('extras, Continue Watching removal and play-session reports follow Emby rules', () async {
      final requests = <http.Request>[];
      final scoped = JellyfinClient.forTesting(
        connection: emby,
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(jsonEncode({'Items': <Object>[]}), 200, headers: {'content-type': 'application/json'});
        }),
      );
      addTearDown(scoped.close);
      final item = MediaItem(id: 'i1', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'emby-1');

      await scoped.fetchExtras('i1');
      await scoped.removeFromContinueWatching(item);
      await scoped.reportPlaybackStarted(itemId: 'i1', position: Duration.zero);
      await scoped.reportPlaybackProgress(itemId: 'i1', position: Duration.zero, duration: const Duration(minutes: 1));

      final paths = requests.map((r) => r.url.path).toList();
      expect(
        paths,
        containsAll(['/Users/user%201/Items/i1/LocalTrailers', '/Users/user%201/Items/i1/SpecialFeatures']),
      );
      final hide = requests.singleWhere((r) => r.url.path.endsWith('/HideFromResume'));
      expect(hide.url.path, '/Users/user%201/Items/i1/HideFromResume');
      expect(hide.url.queryParameters['Hide'], 'true');
      expect(scoped.capabilities.continueWatchingRemoval, isTrue);
      // Emby 400s these without a PlaySessionId (live: "Value cannot be null. (Parameter 'key')").
      for (final r in requests.where((r) => r.url.path.startsWith('/Sessions/Playing'))) {
        expect(jsonDecode(r.body)['PlaySessionId'], 'pleya-dev-xyz-i1');
      }
    });

    test('Jellyfin keeps PlaySessionId optional and cannot hide from Continue Watching', () async {
      final requests = <http.Request>[];
      final scoped = JellyfinClient.forTesting(
        connection: _conn(),
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response('', 204);
        }),
      );
      addTearDown(scoped.close);

      await scoped.reportPlaybackStarted(itemId: 'i1', position: Duration.zero);

      expect(jsonDecode(requests.single.body).containsKey('PlaySessionId'), isFalse);
      expect(scoped.capabilities.continueWatchingRemoval, isFalse);
    });

    test('filters come from the four Emby facet endpoints, since /Items/Filters does not exist', () async {
      final paths = <String>[];
      final scoped = JellyfinClient.forTesting(
        connection: emby,
        httpClient: MockClient((request) async {
          paths.add(request.url.path);
          final name = switch (request.url.path) {
            '/Genres' => 'Animation',
            '/OfficialRatings' => 'PG',
            '/Tags' => 'blender',
            '/Years' => '2008',
            _ => throw StateError('unexpected ${request.url.path}'),
          };
          return http.Response(
            jsonEncode({
              'Items': [
                {'Name': name},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.fetchLibraryFiltersWithValues('lib-1');

      expect(paths, unorderedEquals(['/Genres', '/OfficialRatings', '/Tags', '/Years']));
      expect(result.filters.map((f) => f.filter), containsAll(['genre', 'year', 'contentRating', 'tag']));
      expect(result.cachedValues['year']!.single.key, '2008');
    });

    test('a facet Emby refuses drops only that facet, not the whole filter sheet', () async {
      final scoped = JellyfinClient.forTesting(
        connection: emby,
        httpClient: MockClient((request) async {
          if (request.url.path == '/Tags') return http.Response('', 403);
          return http.Response(
            jsonEncode({
              'Items': [
                {'Name': request.url.path == '/Years' ? '2008' : 'x'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(scoped.close);

      final result = await scoped.fetchLibraryFiltersWithValues('lib-1');

      expect(result.filters.map((f) => f.filter), containsAll(['genre', 'year', 'contentRating']));
      expect(result.filters.map((f) => f.filter), isNot(contains('tag')));
    });

    test('Emby gets the auth value under X-Emby-Authorization too; Jellyfin does not', () {
      expect(jellyfinAuthHeaders('MediaBrowser x', isEmby: true), {
        'Authorization': 'MediaBrowser x',
        'X-Emby-Authorization': 'MediaBrowser x',
      });
      expect(jellyfinAuthHeaders('MediaBrowser x', isEmby: false), {'Authorization': 'MediaBrowser x'});
    });

    test('the client registers its server so labels read Emby, and drops trickplay scrubbing', () {
      final client = JellyfinClient.forTesting(
        connection: emby,
        httpClient: MockClient((_) async => http.Response('', 200)),
      );
      addTearDown(client.close);
      addTearDown(() => embyServerIds.remove('emby-1'));
      expect(isEmbyServer('emby-1'), isTrue);
      expect(client.capabilities.scrubThumbnails, isFalse);
    });
  });
}
