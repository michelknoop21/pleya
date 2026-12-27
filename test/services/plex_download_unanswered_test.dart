import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';

void main() {
  late AppDatabase db;
  late Future<http.Response> Function() answer;
  late PlexClient client;
  final film = MediaItem(id: '7', backend: MediaBackend.plex, kind: MediaKind.movie, serverId: ServerId('plex'));

  /// With one subtitle that is a file of its own.
  http.Response metadata({bool file = true}) => http.Response(
    jsonEncode({
      'MediaContainer': {
        'Metadata': [
          {
            'ratingKey': '7',
            'type': 'movie',
            'title': 'Film',
            if (file)
              'Media': [
                {
                  'id': 1,
                  'Part': [
                    {
                      'id': 2,
                      'key': '/library/parts/2/file.mkv',
                      'container': 'mkv',
                      'Stream': [
                        {'id': 3, 'streamType': 3, 'codec': 'srt', 'key': '/library/streams/3'},
                      ],
                    },
                  ],
                },
              ],
          },
        ],
      },
    }),
    200,
    headers: {'content-type': 'application/json'},
  );

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    client = PlexClient.forTesting(
      config: PlexConfig(
        baseUrl: 'https://plex.invalid',
        token: 'token',
        clientIdentifier: 'client',
        product: 'Pleya',
        version: '1',
      ),
      serverId: ServerId('plex'),
      httpClient: MockClient((_) => answer()),
    );
  });

  tearDown(() async {
    client.close();
    await db.close();
  });

  for (final (what, reply, is5xx) in <(String, Future<http.Response> Function(), bool)>[
    ('a request that takes too long', () async => throw TimeoutException('slow'), false),
    ('a lost connection', () async => throw const SocketException('gone'), false),
    ('a proxy without its server', () async => http.Response('<html>', 503), true),
    (
      'a server that is in trouble',
      () async => http.Response('{}', 503, headers: {'content-type': 'application/json'}),
      true,
    ),
  ]) {
    test('$what is not "no file" for a download, and still nothing to play', () async {
      answer = reply;
      await expectLater(
        client.resolveDownload(film),
        throwsA(
          isA<MediaServerHttpException>()
              .having((e) => e.isTransient, 'transient', !is5xx)
              .having((e) => e.statusCode, 'status', is5xx ? 503 : null),
        ),
      );
      expect((await client.getVideoPlaybackData('7')).videoUrl, isNull);
      expect(await client.resolveExternalPlaybackUrl(film), isNull);
    });

    test('$what does not matter for a download when the file is known already', () async {
      answer = () async => metadata();
      final known = (await client.resolveDownload(film)).videoUrl;
      expect(known, contains('/library/parts/2/file.mkv'));
      answer = reply;
      expect((await client.resolveDownload(film)).videoUrl, known);
    });
  }

  test('playback does not look in the cache for a server error with a body', () async {
    answer = () async => metadata();
    expect((await client.getVideoPlaybackData('7')).videoUrl, isNotNull);
    answer = () async => http.Response('{}', 503, headers: {'content-type': 'application/json'});
    expect((await client.getVideoPlaybackData('7')).videoUrl, isNull);
  });

  /// The file and the subtitles for a download and for playback, null for none.
  Future<List<Object?>> found() async {
    final download = await client.resolveDownload(film);
    final playback = await client.getVideoPlaybackData('7');
    return [
      download.videoUrl,
      download.externalSubtitles.length,
      playback.videoUrl,
      playback.mediaInfo?.subtitleTracks.length,
      await client.resolveExternalPlaybackUrl(film),
    ];
  }

  const page = '<!DOCTYPE html><html><body>Sign in</body></html>';
  for (final status in [401, 403, 404]) {
    for (final (what, body, type) in [
      ('a page', page, 'text/html'),
      ('a page that says it is JSON', page, 'application/json'),
      ('JSON', '{}', 'application/json'),
      ('JSON of another shape', '[]', 'application/json'),
      ('nothing', '', 'text/plain'),
    ]) {
      test('$status with $what means there is no file, also when one is known', () async {
        answer = () async => metadata();
        expect((await found()).first, contains('/library/parts/2/file.mkv'));
        answer = () async => http.Response(body, status, headers: {'content-type': type});
        if (status == 401) {
          // Says nothing about the file, so the queue has to hear it.
          await expectLater(
            client.resolveDownload(film),
            throwsA(isA<MediaServerHttpException>().having((e) => e.statusCode, 'status', 401)),
          );
        } else {
          final download = await client.resolveDownload(film);
          expect(download.videoUrl, isNull);
          expect(download.externalSubtitles, isEmpty);
        }
        final playback = await client.getVideoPlaybackData('7');
        expect((playback.videoUrl, playback.mediaInfo), (null, null));
        expect(await client.resolveExternalPlaybackUrl(film), isNull);

        // What was known is kept for when there is no server to ask.
        client.setOfflineMode(true);
        expect((await found()).first, contains('/library/parts/2/file.mkv'));
      });
    }
  }

  for (final (what, reply) in <(String, Future<http.Response> Function())>[
    for (final status in [400, 429, 500, 502, 503, 504])
      ('$status with a page', () async => http.Response(page, status, headers: {'content-type': 'text/html'})),
    ('a request that takes too long', () async => throw TimeoutException('slow')),
    ('a lost connection', () async => throw const SocketException('gone')),
  ]) {
    test('$what leaves what is known, for a download, playback and subtitles', () async {
      answer = () async => metadata();
      final known = await found();
      expect(known, [isNotNull, 1, isNotNull, 1, isNotNull]);
      answer = reply;
      expect(await found(), known);
    });
  }

  test('an item without a file, or that is gone, has no file', () async {
    answer = () async => metadata(file: false);
    expect((await client.resolveDownload(film)).videoUrl, isNull);
    answer = () async => http.Response('', 404);
    expect((await client.resolveDownload(film.copyWith(id: '8'))).videoUrl, isNull);
  });
}
