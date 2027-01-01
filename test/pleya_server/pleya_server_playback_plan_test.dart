import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/device_capabilities.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_version.dart';
import 'package:pleya/media/media_part.dart';
import 'package:pleya/media/media_stream.dart';
import 'package:pleya/media/playback_report_metadata.dart';
import 'package:pleya/models/transcode_quality_preset.dart';
import 'package:pleya/services/playback_initialization_types.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/pleya_server_client/pleya_device_capabilities_wire.dart';

import 'pleya_fake_server.dart';

/// S17 on the client side: the capabilities that go out, and following the plan
/// that comes back.
void main() {
  late PleyaFakeServer server;
  late PleyaServerClient client;

  Future<PleyaServerClient> connected(PleyaFakeServer fake) async {
    final c = fake.client();
    await c.refreshCapabilities();
    return c;
  }

  MediaItem twoVersions(PleyaFakeServer fake) {
    fake.addLibrary(id: 'lib-films', title: 'Films', kind: 'movies');
    fake.addItem(id: 'movie-1', kind: 'movie', title: 'Grease', libraryId: 'lib-films', durationMs: 6720000);
    return MediaItem(
      backend: MediaBackend.pleyaServer,
      kind: MediaKind.movie,
      id: 'movie-1',
      title: 'Grease',
      mediaVersions: const [
        MediaVersion(id: 'version-1', container: 'mkv'),
        MediaVersion(id: 'version-2', container: 'mp4'),
      ],
    );
  }

  Future<PlaybackInitializationResult> play(MediaItem item, {int index = 0}) =>
      client.getPlaybackInitialization(PlaybackInitializationOptions(metadata: item, selectedMediaIndex: index));

  tearDown(() => client.close());

  group('following the plan', () {
    test('the default selection lets the server pick the version', () async {
      server = PleyaFakeServer(watchState: true)
        ..playbackPlanCapability = true
        ..planVersionId = 'version-2';
      final item = twoVersions(server);
      client = await connected(server);

      final result = await play(item);

      expect(result.videoUrl, 'http://nas.lan:8832/pleya/v1/stream/version-2?ss=ss-1');
      expect(result.selectedMediaIndex, 1);
      expect(server.planRequests.single.containsKey('version_id'), isFalse);
      expect(server.planRequests.single['item_id'], 'movie-1');
      expect(server.planRequests.single['capabilities'], isA<Map>());
    });

    test('an explicit version choice goes out as version_id', () async {
      server = PleyaFakeServer(watchState: true)..playbackPlanCapability = true;
      final item = twoVersions(server);
      client = await connected(server);

      final result = await play(item, index: 1);

      expect(server.planRequests.single['version_id'], 'version-2');
      expect(result.selectedMediaIndex, 1);
    });

    test('a stable id makes explicitly choosing the first version unambiguous', () async {
      server = PleyaFakeServer()
        ..playbackPlanCapability = true
        ..planVersionId = 'version-2';
      final item = twoVersions(server);
      client = await connected(server);
      final result = await client.getPlaybackInitialization(
        PlaybackInitializationOptions(metadata: item, selectedMediaIndex: 0, selectedMediaSourceId: 'version-1'),
      );
      expect(server.planRequests.single['version_id'], 'version-1');
      expect(result.selectedVersion?.id, 'version-1');
    });

    test('a stable version id wins over reordered metadata indexes', () async {
      server = PleyaFakeServer()..playbackPlanCapability = true;
      final original = twoVersions(server);
      final item = original.copyWith(mediaVersions: original.mediaVersions!.reversed.toList());
      client = await connected(server);
      final result = await client.getPlaybackInitialization(
        PlaybackInitializationOptions(metadata: item, selectedMediaIndex: 0, selectedMediaSourceId: 'version-1'),
      );
      expect(result.selectedMediaIndex, 1);
      expect(server.planRequests.single['version_id'], 'version-1');
    });

    test('a missing explicit version cannot silently play a different file', () async {
      server = PleyaFakeServer()..playbackPlanCapability = true;
      final item = twoVersions(server);
      client = await connected(server);
      await expectLater(
        client.getPlaybackInitialization(
          PlaybackInitializationOptions(metadata: item, selectedMediaIndex: 0, selectedMediaSourceId: 'removed'),
        ),
        throwsA(isA<PlaybackException>()),
      );
      expect(server.planRequests, isEmpty);
    });

    test('without the capability there is no plan call and nothing changes', () async {
      server = PleyaFakeServer(watchState: true);
      final item = twoVersions(server);
      client = await connected(server);

      final result = await play(item);

      expect(server.requests.where((r) => r.contains('/playback/plan')), isEmpty);
      expect(result.videoUrl, endsWith('/stream/version-1?ss=ss-1'));
    });

    test('quality sends explicit output limits only to a supporting server and validates the result', () async {
      server = PleyaFakeServer()
        ..playbackPlanCapability = true
        ..playbackQualityCapability = true
        ..planDeliveryMode = 'transcode';
      final item = twoVersions(server);
      client = await connected(server);
      final result = await client.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: item,
          selectedMediaIndex: 0,
          qualityPreset: TranscodeQualityPreset.p720_2mbps,
        ),
      );
      expect(server.planRequests.single['quality'], {'max_video_bitrate_kbps': 2000, 'max_height': 720});
      expect(result.isTranscoding, isTrue);
      expect(result.mediaInfo?.videoUrl, result.videoUrl);
    });

    test('failed explicit quality is visible rather than playing the original', () async {
      server = PleyaFakeServer()
        ..playbackPlanCapability = true
        ..playbackQualityCapability = true
        ..planFailureStatus = 415;
      final item = twoVersions(server);
      client = await connected(server);
      await expectLater(
        client.getPlaybackInitialization(
          PlaybackInitializationOptions(
            metadata: item,
            selectedMediaIndex: 0,
            qualityPreset: TranscodeQualityPreset.p720_2mbps,
          ),
        ),
        throwsA(isA<PlaybackException>()),
      );
    });

    test('an old server receives no quality request', () async {
      server = PleyaFakeServer()..playbackPlanCapability = true;
      final item = twoVersions(server);
      client = await connected(server);
      await expectLater(
        client.getPlaybackInitialization(
          PlaybackInitializationOptions(
            metadata: item,
            selectedMediaIndex: 0,
            qualityPreset: TranscodeQualityPreset.p720_2mbps,
          ),
        ),
        throwsA(isA<PlaybackException>()),
      );
      expect(server.planRequests, isEmpty);
      expect(client.capabilities.videoTranscoding, isFalse);
    });

    test(
      'audio selection translates the source index into its stable wire id and retains effective selection',
      () async {
        server = PleyaFakeServer()
          ..playbackPlanCapability = true
          ..playbackAudioSelectionCapability = true
          ..planDeliveryMode = 'remux';
        final item = twoVersions(server).copyWith(
          mediaVersions: const [
            MediaVersion(
              id: 'version-1',
              parts: [
                MediaPart(
                  id: 'part',
                  streams: [
                    MediaStream(
                      id: 'audio-uuid',
                      kind: MediaStreamKind.audio,
                      index: 7,
                      codec: 'aac',
                      languageCode: 'nld',
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        client = await connected(server);
        final result = await client.getPlaybackInitialization(
          PlaybackInitializationOptions(metadata: item, selectedMediaIndex: 0, selectedAudioStreamId: 7),
        );
        expect(server.planRequests.single['audio_stream_id'], 'audio-uuid');
        expect(server.planRequests.single['version_id'], 'version-1');
        expect(result.activeAudioStreamId, 7);
      },
    );

    test('a failed plan keeps direct play of the selected version', () async {
      server = PleyaFakeServer(watchState: true)
        ..playbackPlanCapability = true
        ..planFailureStatus = 415;
      final item = twoVersions(server);
      client = await connected(server);

      final result = await play(item);

      expect(result.videoUrl, endsWith('/stream/version-1?ss=ss-1'));
      expect(result.playMethod, 'DirectPlay');
    });

    test('a delivery the build does not know keeps direct play', () async {
      server = PleyaFakeServer(watchState: true)
        ..playbackPlanCapability = true
        ..planDeliveryMode = 'warp'
        ..planVersionId = 'version-2';
      final item = twoVersions(server);
      client = await connected(server);

      final result = await play(item);

      expect(result.videoUrl, endsWith('/stream/version-1?ss=ss-1'));
      expect(result.isTranscoding, isFalse);
      expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1']);
    });

    test('a transcode plan opens the HLS playlist of its session', () async {
      server = PleyaFakeServer(watchState: true)
        ..playbackPlanCapability = true
        ..planDeliveryMode = 'transcode'
        ..planVersionId = 'version-2';
      final item = twoVersions(server);
      client = await connected(server);

      final result = await play(item);

      expect(result.videoUrl, 'http://nas.lan:8832/pleya/v1/playback/sessions/sess-1/index.m3u8?ss=ss-1');
      expect(result.isTranscoding, isTrue);
      expect(result.playMethod, 'Transcode');
      expect(result.selectedMediaIndex, 1);
      expect(server.sessionCalls, isEmpty, reason: 'nothing is called before the first heartbeat is due');
    });

    test('replacing a held conversion stops it before requesting its successor', () async {
      server = PleyaFakeServer()
        ..playbackPlanCapability = true
        ..planDeliveryMode = 'remux';
      final item = twoVersions(server);
      client = await connected(server);
      await play(item);
      server.planDeliveryMode = 'direct_play';
      final start = server.requests.length;
      await play(item);
      final calls = server.requests.skip(start).toList();
      expect(calls, ['/pleya/v1/playback/sessions/sess-1', '/pleya/v1/playback/plan']);
      await client.closeGracefully();
      expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1']);
    });

    group('two overlapping starts of one item', () {
      late Completer<void> firstPlan, secondPlan;
      late MediaItem item;

      setUp(() async {
        server = PleyaFakeServer(watchState: true)
          ..playbackPlanCapability = true
          ..planDeliveryMode = 'transcode'
          ..numberPlanSessions = true;
        firstPlan = Completer<void>();
        secondPlan = Completer<void>();
        server.planGates.addAll([firstPlan.future, secondPlan.future]);
        item = twoVersions(server);
        client = await connected(server);
      });

      test('the older one finishing first is stopped by the newer one', () async {
        final first = play(item);
        final second = play(item);
        await pumpEventQueue();
        firstPlan.complete();
        await first;
        expect(server.sessionCalls, isEmpty);
        secondPlan.complete();
        await second;
        await pumpEventQueue();
        expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1']);

        await client.closeGracefully();
        expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1', 'DELETE /playback/sessions/sess-2']);
      });

      test('the older one finishing last does not push out the newer one', () async {
        final first = play(item);
        final second = play(item);
        await pumpEventQueue();
        secondPlan.complete();
        await second;
        firstPlan.complete();
        await first;
        await pumpEventQueue();
        expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1']);

        await client.closeGracefully();
        expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1', 'DELETE /playback/sessions/sess-2']);
      });
    });

    test('of two overlapping starts only the session that stays gets a heartbeat', () {
      fakeAsync((time) {
        server = PleyaFakeServer(watchState: true)
          ..playbackPlanCapability = true
          ..planDeliveryMode = 'transcode'
          ..numberPlanSessions = true;
        final item = twoVersions(server);
        final gate = Completer<void>();
        server.planGates.addAll([Future<void>.value(), gate.future]);
        late PleyaServerClient local;
        connected(server).then((c) => local = client = c);
        time.flushMicrotasks();
        unawaited(play(item));
        unawaited(play(item));
        time.flushMicrotasks();
        gate.complete();
        time.flushMicrotasks();
        server.sessionCalls.clear();

        time.elapse(const Duration(seconds: 16));
        expect(server.sessionCalls, ['POST /playback/sessions/sess-2/heartbeat']);
        local.close();
      });
    });

    test('a refused replacement leaves nothing held, and reopening the old selection holds a new session', () async {
      server = PleyaFakeServer(watchState: true)
        ..playbackPlanCapability = true
        ..playbackQualityCapability = true
        ..planDeliveryMode = 'transcode';
      final item = twoVersions(server);
      client = await connected(server);
      Future<PlaybackInitializationResult> withQuality(TranscodeQualityPreset preset) =>
          client.getPlaybackInitialization(
            PlaybackInitializationOptions(metadata: item, selectedMediaIndex: 0, qualityPreset: preset),
          );

      await withQuality(TranscodeQualityPreset.p720_2mbps);
      server.planFailureStatus = 503;
      await expectLater(withQuality(TranscodeQualityPreset.p1080_8mbps), throwsA(isA<PlaybackException>()));
      expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1'], reason: 'the stream on screen is already gone');

      server.planFailureStatus = null;
      final reopened = await withQuality(TranscodeQualityPreset.p720_2mbps);
      expect(reopened.videoUrl, contains('/playback/sessions/sess-1/'));

      await client.reportPlaybackStopped(itemId: 'movie-1', position: const Duration(minutes: 3));
      expect(server.sessionCalls, hasLength(2), reason: 'held again, so it has a heartbeat and a stop');
    });

    test('offline reports leave the same title playing until its live stop', () {
      fakeAsync((time) {
        server = PleyaFakeServer(watchState: true, watchStateOwnership: true)
          ..playbackPlanCapability = true
          ..planDeliveryMode = 'transcode';
        final item = twoVersions(server);
        connected(server).then((c) => client = c);
        time.flushMicrotasks();
        unawaited(play(item));
        time.flushMicrotasks();
        unawaited(client.reportPlaybackStarted(itemId: item.id, position: Duration.zero));
        time.flushMicrotasks();
        final live = server.watchEvents.single['session_id'];
        const heartbeat = 'POST /playback/sessions/sess-1/heartbeat';
        time.elapse(const Duration(seconds: 16));
        expect(server.sessionCalls, [heartbeat]);

        final at = DateTime.utc(2026, 8, 20);
        const position = Duration(minutes: 40);
        unawaited(client.reportOfflineViewing(itemId: item.id, position: position, recordedAt: at, rowKey: '1'));
        time.flushMicrotasks();
        unawaited(
          client.reportPlaybackStopped(
            itemId: item.id,
            position: position,
            report: PlaybackReportMetadata.offlineReplay(recordedAt: at),
          ),
        );
        time.elapse(const Duration(seconds: 16));
        expect(server.watchEvents.skip(1).map((e) => e['backlog']), [true, true]);
        expect(server.watchEvents.skip(1).map((e) => e['session_id']), isNot(contains(live)));
        expect(server.sessionCalls, [heartbeat, heartbeat]);

        unawaited(client.reportPlaybackStopped(itemId: item.id, position: const Duration(minutes: 3)));
        time.elapse(const Duration(seconds: 16));
        expect(server.watchEvents, hasLength(4));
        expect(server.watchEvents.last['session_id'], live);
        expect(server.sessionCalls, [heartbeat, heartbeat, 'DELETE /playback/sessions/sess-1']);
      });
    });

    test('reporting the playback stopped stops the session', () async {
      server = PleyaFakeServer(watchState: true)
        ..playbackPlanCapability = true
        ..planDeliveryMode = 'direct_stream';
      final item = twoVersions(server);
      client = await connected(server);

      final result = await play(item);
      expect(result.playMethod, 'DirectStream');
      await client.reportPlaybackStopped(itemId: 'movie-1', position: const Duration(minutes: 3));

      expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1']);
    });

    test('closing the client stops a session it still holds', () async {
      server = PleyaFakeServer(watchState: true)
        ..playbackPlanCapability = true
        ..planDeliveryMode = 'remux';
      final item = twoVersions(server);
      client = await connected(server);

      await play(item);
      await client.closeGracefully();

      expect(server.sessionCalls, ['DELETE /playback/sessions/sess-1']);
    });
  });

  group('starting a conversion where the viewer was (DEC-213, startpositie in het afspeelplan)', () {
    MediaItem resumed({int offsetMs = 70000}) =>
        twoVersions(server).copyWith(viewOffsetMs: offsetMs, durationMs: 6720000);

    PleyaFakeServer startServer({String mode = 'transcode', bool capability = true, bool watchState = false}) =>
        PleyaFakeServer(watchState: watchState)
          ..playbackPlanCapability = true
          ..playbackStartPositionCapability = capability
          ..planDeliveryMode = mode;

    Future<PlaybackInitializationResult> start(MediaItem item, {bool playerKeepsTimestamps = true}) =>
        client.getPlaybackInitialization(
          PlaybackInitializationOptions(
            metadata: item,
            selectedMediaIndex: 0,
            startAtViewOffset: playerKeepsTimestamps,
          ),
        );

    test('the view offset goes out, and the measured start comes back as where the stream begins', () async {
      server = startServer();
      final item = resumed();
      client = await connected(server);

      final result = await start(item);

      expect(server.planRequests.single['start_position_ms'], 70000);
      // The segment holding 70 s begins at 60.186 s: the server's measurement,
      // not the request, is what the player's first frame stands for.
      expect(result.streamStart, const Duration(milliseconds: 60186));
      expect(result.videoUrl, contains('/playback/sessions/sess-1/from-4.m3u8'));
    });

    test('without the capability the request is the one from before', () async {
      server = startServer(capability: false);
      final item = resumed();
      client = await connected(server);

      final result = await start(item);

      expect(server.planRequests.single.containsKey('start_position_ms'), isFalse);
      expect(result.streamStart, isNull);
      expect(result.videoUrl, contains('/playback/sessions/sess-1/index.m3u8'));
    });

    test('a player that counts from zero gets a stream from the start', () async {
      server = startServer();
      final item = resumed();
      client = await connected(server);

      final result = await start(item, playerKeepsTimestamps: false);

      expect(server.planRequests.single.containsKey('start_position_ms'), isFalse);
      expect(result.streamStart, isNull);
    });

    test('nothing to resume sends nothing, and an offset past the end is not asked for', () async {
      server = startServer();
      client = await connected(server);

      await start(resumed(offsetMs: 0));
      await start(resumed(offsetMs: 6720000));

      expect(server.planRequests.map((r) => r.containsKey('start_position_ms')), [false, false]);
    });

    test('an unknown duration sends no start, or the stream length would pass for the title length', () async {
      server = startServer();
      final item = twoVersions(server).copyWith(viewOffsetMs: 70000);
      expect(item.durationMs, isNull);
      client = await connected(server);

      final result = await start(item);

      expect(server.planRequests.single.containsKey('start_position_ms'), isFalse);
      expect(result.streamStart, isNull);
    });

    test('direct play starts at zero and the player seeks itself', () async {
      server = startServer(mode: 'direct_play');
      final item = resumed();
      client = await connected(server);

      final result = await start(item);

      expect(server.planRequests.single['start_position_ms'], 70000);
      expect(result.streamStart, isNull);
      expect(result.playMethod, 'DirectPlay');
    });

    test('a server that ignores the start streams from zero, and the conversion still plays', () async {
      server = startServer()..planIgnoresStartPosition = true;
      final item = resumed();
      client = await connected(server);

      final result = await start(item);

      expect(server.planRequests.single['start_position_ms'], 70000);
      expect(result.streamStart, isNull, reason: 'no start in the answer: the player seeks to the resume point');
      expect(result.playMethod, 'Transcode');
      expect(result.videoUrl, contains('/playback/sessions/sess-1/index.m3u8'));
      expect(server.sessionCalls.where((c) => c.startsWith('DELETE')), isEmpty);
    });

    test('another position stops the held conversion before planning the new one', () async {
      server = startServer()..numberPlanSessions = true;
      client = await connected(server);
      await start(resumed());
      final before = server.requests.length;

      final result = await start(resumed(offsetMs: 20000));

      expect(server.requests.skip(before).toList(), ['/pleya/v1/playback/sessions/sess-1', '/pleya/v1/playback/plan']);
      expect(server.sessionCalls.first, 'DELETE /playback/sessions/sess-1');
      expect(server.planRequests.last['start_position_ms'], 20000);
      expect(result.streamStart, const Duration(milliseconds: 15046));
    });

    test('a switch that plans twice keeps the start position on the second plan', () async {
      server = startServer()..playbackAudioSelectionCapability = true;
      final item = resumed().copyWith(
        mediaVersions: const [
          MediaVersion(
            id: 'version-1',
            parts: [
              MediaPart(
                id: 'part',
                streams: [
                  MediaStream(id: 'audio-a', kind: MediaStreamKind.audio, index: 1, codec: 'aac', selected: true),
                  MediaStream(id: 'audio-b', kind: MediaStreamKind.audio, index: 2, codec: 'aac', languageCode: 'nld'),
                ],
              ),
            ],
          ),
        ],
      );
      client = await connected(server);

      final result = await client.getPlaybackInitialization(
        PlaybackInitializationOptions(
          metadata: item,
          selectedMediaIndex: 0,
          startAtViewOffset: true,
          selectSourceTracks: (_) async => (audioStreamId: 2, subtitleStreamId: null),
        ),
      );

      expect(server.planRequests, hasLength(2));
      expect(server.planRequests.map((r) => r['start_position_ms']), [70000, 70000]);
      expect(server.planRequests.last['audio_stream_id'], 'audio-b');
      expect(result.streamStart, const Duration(milliseconds: 60186));
    });
  });

  group('capabilities on the wire', () {
    test('an unknown capability goes out as null with confidence unknown', () {
      final wire = pleyaDeviceCapabilitiesToWire(DeviceCapabilities.unknown);
      final codecs = (wire['decoder'] as Map)['video_codecs'] as Map;
      expect(codecs['value'], isNull);
      expect(codecs['confidence'], 'unknown');
    });

    test('a known set keeps the order of the client, an override says so, and confidence follows the observation', () {
      final caps = DeviceCapabilities.unknown.copyWith(
        decoder: DeviceDecoderCapabilities(
          engine: PlayerEngine.mpv,
          videoCodecs: const Capability.inferred({'hevc', 'h264'}),
          audioCodecs: const Capability<Set<String>>.unknown(),
          containers: const Capability<Set<String>>.unknown(),
          maxBitDepth: const Capability<int>.detected(10).overriddenWith(8),
        ),
      );
      final decoder = pleyaDeviceCapabilitiesToWire(caps)['decoder'] as Map;
      expect((decoder['video_codecs'] as Map)['value'], ['hevc', 'h264']);
      expect((decoder['video_codecs'] as Map)['confidence'], 'inferred');
      final depth = decoder['max_bit_depth'] as Map;
      expect(depth['value'], 8);
      expect(depth['overridden'], true);
      expect(depth['confidence'], 'detected');
    });
  });
}
