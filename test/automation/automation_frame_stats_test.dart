import 'dart:convert';
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/automation/automation_frame_stats.dart';
import 'package:pleya/automation/automation_server.dart';
import 'package:pleya/automation/pleya_verify.dart';

import '../test_helpers/local_network_only.dart';

void main() {
  setUp(AutomationFrameStats.debugReset);

  testWidgets('counts a frame for every frame the framework builds, and only after start', (tester) async {
    await tester.pumpWidget(const SizedBox());
    expect(AutomationFrameStats.instance.snapshot()['built'], 0, reason: 'not started: nothing is counted');
    expect(AutomationFrameStats.instance.snapshot()['available'], isFalse);

    AutomationFrameStats.instance.start();
    for (var i = 0; i < 3; i++) {
      tester.binding.scheduleFrame();
      await tester.pump();
    }
    // A pump without a requested frame draws nothing, and counts nothing.
    await tester.pump();

    final snapshot = AutomationFrameStats.instance.snapshot();
    expect(snapshot['available'], isTrue);
    expect(snapshot['built'], 3);

    // The frame callback is installed now and stays. A fresh instance that
    // was not started must not count through it.
    AutomationFrameStats.debugReset();
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(AutomationFrameStats.instance.snapshot()['built'], 0);
  });

  testWidgets('reads the scheduler state without requesting a frame', (tester) async {
    await tester.pumpWidget(const SizedBox());
    AutomationFrameStats.instance.start();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);

    final idle = AutomationFrameStats.instance.snapshot();
    expect(idle['hasScheduledFrame'], isFalse);
    expect(idle['framesEnabled'], tester.binding.framesEnabled);
    expect(idle['lifecycleState'], tester.binding.lifecycleState?.name);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'a snapshot must not schedule a frame');

    tester.binding.scheduleFrame();
    expect(AutomationFrameStats.instance.snapshot()['hasScheduledFrame'], isTrue);
    await tester.pump();
  });

  testWidgets('reports the lifecycle state the platform set', (tester) async {
    AutomationFrameStats.instance.start();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final paused = AutomationFrameStats.instance.snapshot();
    expect(paused['lifecycleState'], 'paused');
    expect(paused['framesEnabled'], isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final resumed = AutomationFrameStats.instance.snapshot();
    expect(resumed['lifecycleState'], 'resumed');
    expect(resumed['framesEnabled'], isTrue);
  });

  test('counts the frames the engine reports as rasterized, per frame and not per batch', () {
    AutomationFrameStats.instance.onTimings(_timings(2));
    expect(AutomationFrameStats.instance.snapshot()['rasterized'], 0, reason: 'not started');

    TestWidgetsFlutterBinding.ensureInitialized();
    AutomationFrameStats.instance.start();
    AutomationFrameStats.instance.onTimings(_timings(2));
    AutomationFrameStats.instance.onTimings(_timings(3));
    expect(AutomationFrameStats.instance.snapshot()['rasterized'], 5);
  });

  group('/v1/health', () {
    late AutomationServer server;

    setUp(() async {
      server = AutomationServer();
      await server.start();
    });

    tearDown(() => server.stop());

    test('carries the frame stats next to the fields it already had', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      // The test binding answers every HttpClient request itself; this test
      // talks to the real server on loopback.
      final overrides = HttpOverrides.current;
      HttpOverrides.global = LocalNetworkOnly();
      addTearDown(() => HttpOverrides.global = overrides);
      AutomationFrameStats.instance.start();
      // The request below is real time, in which the engine delivers its report
      // of the frames the widget tests above drew. Those would count as well,
      // so its line to the framework is cut and the four here stay four.
      final dispatcher = SchedulerBinding.instance.platformDispatcher;
      final reportTimings = dispatcher.onReportTimings;
      expect(reportTimings, isNotNull, reason: 'start() listens to the engine; otherwise nothing is cut here');
      dispatcher.onReportTimings = null;
      addTearDown(() => dispatcher.onReportTimings = reportTimings);
      AutomationFrameStats.instance.onTimings(_timings(4));

      final request = await HttpClient().getUrl(Uri.parse('http://127.0.0.1:${server.port}/v1/health'));
      request.headers.set('X-Pleya-Verify', kAutomationProtocolMarker);
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${server.debugToken}');
      final response = await request.close();
      final body = jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;

      expect(response.statusCode, HttpStatus.ok);
      expect(body['port'], server.port, reason: 'the fields a driver checks the instance on are still there');
      expect(body['bootedAt'], isA<String>());
      final frames = body['frames'] as Map<String, dynamic>;
      expect(
        frames.keys,
        containsAll(['available', 'built', 'rasterized', 'lifecycleState', 'framesEnabled', 'hasScheduledFrame']),
      );
      expect(frames['rasterized'], 4);
      expect(frames['framesEnabled'], SchedulerBinding.instance.framesEnabled);
    });
  });
}

List<FrameTiming> _timings(int count) => [
  for (var i = 0; i < count; i++)
    FrameTiming(vsyncStart: 0, buildStart: 0, buildFinish: 1, rasterStart: 1, rasterFinish: 2, rasterFinishWallTime: 2),
];
