import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_part.dart';
import 'package:pleya/media/media_stream.dart';
import 'package:pleya/media/media_version.dart';
import 'package:pleya/services/playback_initialization_types.dart';
import 'package:pleya/services/pleya_server_client.dart';

import 'pleya_fake_server.dart';

/// The app against a server that counts devices that watch
/// (`capabilities.stream_session_end`): it gives its place back when a title
/// stops, keeps it only while someone watches, and does not step around the
/// limit. `pleya_server_stream_session_test.dart` holds the behaviour against a
/// server without that flag.
void main() {
  late PleyaFakeServer server;
  late PleyaServerClient client;

  setUp(() => server = PleyaFakeServer(watchState: true)..streamSessionEndCapability = true);
  tearDown(() => client.close());

  MediaItem movie({String id = '1', bool sidecar = false}) {
    server.addLibrary(id: 'lib-films', title: 'Films', kind: 'movies');
    server.addItem(id: 'movie-$id', kind: 'movie', title: 'Film $id', libraryId: 'lib-films', durationMs: 6720000);
    server.versionBytes['version-$id'] = List<int>.generate(64, (i) => i);
    return MediaItem(
      backend: MediaBackend.pleyaServer,
      kind: MediaKind.movie,
      id: 'movie-$id',
      title: 'Film $id',
      durationMs: 6720000,
      mediaVersions: [
        MediaVersion(
          id: 'version-$id',
          container: 'mkv',
          parts: [
            if (sidecar)
              MediaPart(
                id: 'version-$id',
                streams: const [
                  MediaStream(
                    id: 'sidecar',
                    kind: MediaStreamKind.subtitle,
                    codec: 'srt',
                    languageCode: 'nld',
                    sidecarPath: 'pleya-subtitle:sidecar',
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  Future<PleyaServerClient> connected() async {
    final c = server.client();
    await c.refreshCapabilities();
    return c;
  }

  Future<PlaybackInitializationResult> play(MediaItem item) =>
      client.getPlaybackInitialization(PlaybackInitializationOptions(metadata: item, selectedMediaIndex: 0));

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

  List<String> ended() => [for (final e in server.endedStreamSessions) e.id];

  PlaybackInitializationResult resolve(FakeAsync time, MediaItem item) {
    final local = client = server.client();
    unawaited(local.refreshCapabilities());
    time.flushMicrotasks();
    late PlaybackInitializationResult result;
    play(item).then((r) => result = r);
    time.flushMicrotasks();
    return result;
  }

  group('giving the session back', () {
    test('a title that stops gives its session back once, and the next start opens a new one', () async {
      final item = movie();
      client = await connected();
      final result = await play(item);
      result.hold!();

      result.release!();
      result.release!();
      await settle();
      expect(ended(), ['ss-1']);

      expect((await play(item)).videoUrl, endsWith('?ss=ss-2'));
    });

    test('a switch on the same version keeps the session, the last one gives it back', () async {
      final item = movie();
      client = await connected();
      final before = await play(item);
      before.hold!();
      final after = await play(item);

      after.hold!();
      before.release!();
      await settle();
      expect(after.videoUrl, before.videoUrl);
      expect(ended(), isEmpty, reason: 'the new result plays on it');

      after.release!();
      await settle();
      expect(ended(), ['ss-1']);
    });

    test('a stop while the next start checks the session does not take it away', () async {
      final item = movie();
      client = await connected();
      final before = await play(item);
      before.hold!();
      server.queueLatency(const Duration(milliseconds: 20), pathPrefix: '/stream/');

      final starting = play(item);
      while (!server.requests.any((r) => r.startsWith('/pleya/v1/stream/'))) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      before.release!();
      final after = await starting;
      await settle();
      expect(ended(), isEmpty);
      expect(server.streamSessions.keys, [Uri.parse(after.videoUrl!).queryParameters['ss']]);
    });

    test('a result the player never takes gives its session back when it is dropped', () async {
      client = await connected();
      final result = await play(movie());

      result.release!();
      await settle();
      expect(ended(), ['ss-1']);
    });

    test('a next episode that is dropped gives back its own session, the playing one keeps its', () async {
      final playing = movie();
      final next = movie(id: '2');
      client = await connected();
      final current = await play(playing);
      current.hold!();

      (await play(next)).release!();
      await settle();
      expect(ended(), ['ss-2']);
      expect(server.streamSessions.keys, ['ss-1']);
    });

    test('subtitles without a token: the session goes back before the bearer takes over', () async {
      final item = movie(sidecar: true);
      client = await connected();
      server.queueFailure(status: 500, errorCode: 'server.internal', pathPrefix: '/auth/stream-token');

      final result = await play(item);
      await settle();
      expect(result.streamHeaders, isNull);
      expect(ended(), ['ss-1']);
    });

    test('after a profile switch the account that opened it gives it back', () async {
      client = await connected();
      final result = await play(movie());
      result.hold!();
      client.close();
      server.requests.clear();

      result.release!();
      await settle();
      expect(server.endedStreamSessions, [(id: 'ss-1', bearer: 'Bearer at-1')]);
      expect(server.requests, ['/pleya/v1/auth/stream-session/ss-1'], reason: 'a closed session mints no token');
    });

    test('a closed connection without a token skips it', () async {
      client = await connected();
      final result = await play(movie());
      client.tokenSession.invalidateAccessToken();
      client.close();
      server.requests.clear();

      result.release!();
      await settle();
      expect(server.requests, isEmpty);
    });

    test('a graceful close waits for the session that is on its way back', () async {
      client = await connected();
      final result = await play(movie());
      server.queueLatency(const Duration(milliseconds: 20), pathPrefix: '/auth/stream-session/');

      result.release!();
      await client.closeGracefully();
      expect(ended(), ['ss-1']);
    });

    test('a server without the route keeps the session for the next start', () async {
      server.streamSessionEndCapability = false;
      final item = movie();
      client = await connected();
      final result = await play(item);
      result.hold!();
      result.release!();
      await settle();

      expect((await play(item)).videoUrl, result.videoUrl);
      expect(server.requests.where((r) => r.startsWith('/pleya/v1/auth/stream-session/')), isEmpty);
      expect(result.streamLease, isNull);
    });
  });

  group('the place while someone watches', () {
    test('every thirty seconds', () {
      fakeAsync((time) {
        resolve(time, movie()).hold!();
        time.elapse(const Duration(minutes: 10));
        expect(server.streamSessionUses.length, 20);
        client.close();
      });
    });

    test('a pause stops it after seven minutes, playing on asks at once', () {
      fakeAsync((time) {
        final result = resolve(time, movie());
        var lost = 0;
        result.streamLease!.onLost = () => lost++;
        result.hold!();

        result.streamLease!.setPlaying(false);
        time.elapse(const Duration(minutes: 6, seconds: 59));
        expect(server.streamSessionUses.length, 13);
        time.elapse(const Duration(hours: 1));
        expect(server.streamSessionUses.length, inInclusiveRange(13, 14));
        server.streamSessionUses.clear();

        result.streamLease!.setPlaying(true);
        time.flushMicrotasks();
        expect(server.streamSessionUses.length, 1);
        time.elapse(const Duration(minutes: 1));
        expect(server.streamSessionUses.length, 3);
        expect(lost, 0);
        client.close();
      });
    });

    test('a short pause that is resumed starts the seven minutes over', () {
      fakeAsync((time) {
        final result = resolve(time, movie());
        result.hold!();
        for (var i = 0; i < 3; i++) {
          result.streamLease!.setPlaying(false);
          time.elapse(const Duration(minutes: 5));
          result.streamLease!.setPlaying(true);
        }
        time.flushMicrotasks();
        server.streamSessionUses.clear();
        time.elapse(const Duration(minutes: 5));
        expect(server.streamSessionUses.length, 10);
        client.close();
      });
    });

    test('a session the server ended is reported once and not asked for again', () {
      fakeAsync((time) {
        final result = resolve(time, movie());
        var lost = 0;
        result.streamLease!.onLost = () => lost++;
        result.hold!();

        server.streamSessions.clear();
        time.elapse(const Duration(seconds: 30));
        expect(lost, 1);
        final asked = server.requests.length;
        time.elapse(const Duration(hours: 1));
        result.streamLease!.setPlaying(false);
        result.streamLease!.setPlaying(true);
        time.flushMicrotasks();
        expect(server.requests.length, asked);
        expect(lost, 1);
        client.close();
      });
    });

    test('a failing server is not a lost session', () {
      fakeAsync((time) {
        final result = resolve(time, movie());
        var lost = 0;
        result.streamLease!.onLost = () => lost++;
        result.hold!();
        server.queueFailure(status: 503, errorCode: 'server.unavailable', pathPrefix: '/stream/');
        time.elapse(const Duration(minutes: 1));
        expect(lost, 0);
        expect(server.streamSessionUses.length, 1);
        client.close();
      });
    });

    for (final (status, code) in [(403, 'auth.forbidden'), (404, 'resource.not_found')]) {
      test('a $status says the title is gone, not the session', () {
        fakeAsync((time) {
          final result = resolve(time, movie());
          var lost = 0;
          result.streamLease!.onLost = () => lost++;
          result.hold!();
          server.queueFailure(status: status, errorCode: code, pathPrefix: '/stream/');
          time.elapse(const Duration(minutes: 1));
          expect(lost, 0);
          client.close();
        });
      });
    }

    test('asked directly it says whether the session is gone', () async {
      client = await connected();
      final result = await play(movie());
      var lost = 0;
      result.streamLease!.onLost = () => lost++;
      result.hold!();

      expect(await result.streamLease!.check(), isFalse);
      server.streamSessions.clear();
      expect(await result.streamLease!.check(), isTrue);
      expect(lost, 1);
    });
  });

  group('the limit', () {
    test('no result and no bearer, but the number the server gave', () async {
      server.streamSessionDeviceLimit = 3;
      client = await connected();

      await expectLater(play(movie()), throwsA(isA<PlaybackDeviceLimitException>().having((e) => e.limit, 'limit', 3)));
      expect(server.streamSessionUses, isEmpty);
    });

    test('a conversion that was planned first is stopped', () async {
      server
        ..streamSessionDeviceLimit = 1
        ..playbackPlanCapability = true
        ..planDeliveryMode = 'transcode';
      client = await connected();

      await expectLater(play(movie()), throwsA(isA<PlaybackDeviceLimitException>()));
      expect(server.requests.where((r) => r == '/pleya/v1/playback/sessions/sess-1'), hasLength(1));
    });

    test('a server without the flag: on with the bearer, as before', () async {
      server
        ..streamSessionEndCapability = false
        ..streamSessionDeviceLimit = 8;
      client = await connected();

      final result = await play(movie());
      expect(result.videoUrl, 'http://nas.lan:8832/pleya/v1/stream/version-1');
      expect(result.streamHeaders, isNull);
    });

    test('another failure, and a 429 about something else, still fall back to the bearer', () async {
      client = await connected();
      final item = movie();
      for (final (status, code) in [(500, 'server.internal'), (429, 'auth.rate_limited')]) {
        server.queueFailure(status: status, errorCode: code, pathPrefix: '/auth/stream-session');
        final result = await play(item);
        expect(result.videoUrl, 'http://nas.lan:8832/pleya/v1/stream/version-1', reason: code);
        expect(result.streamHeaders, isNull, reason: code);
      }
    });
  });
}
