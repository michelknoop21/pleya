import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya_verify_runner/src/engine/render_stall.dart';
import 'package:pleya_verify_runner/src/engine/run_scenario.dart';
import 'package:pleya_verify_runner/src/scenario/parser.dart';
import 'package:pleya_verify_runner/src/transport/verify_client.dart';
import 'package:test/test.dart';

import 'run_scenario_test.dart' show DiagnosingDriver;

/// The app as this feature sees it: a clock, the state of its scheduler at any
/// moment, and whether the screen the scenario waits for is there.
class _App extends DiagnosingDriver {
  _App({
    required this.at,
    required this.ready,
    this.silentFrom,
    this.screensSilentFrom,
    this.warmup,
    this.screenTakes = Duration.zero,
    this.healthTakes = Duration.zero,
    this.target = 'ios-sim',
  });

  final Map<String, Object?> Function(int ms) at;
  final bool Function(int ms) ready;

  /// From here on the main thread hangs: no call is answered any more.
  final int? silentFrom;

  /// From here on only the question about the screen gets no answer.
  final int? screensSilentFrom;

  /// How long an answer about the screen and about the frames takes.
  final Duration screenTakes;
  final Duration healthTakes;
  final http.Response Function(int call)? warmup;

  @override
  final String target;

  final watch = Stopwatch()..start();
  int warmupCalls = 0;

  bool get _silent => silentFrom != null && watch.elapsedMilliseconds >= silentFrom!;

  @override
  late final VerifyClient client = VerifyClient(
    baseUri: Uri.parse('http://127.0.0.1:47319'),
    httpClient: MockClient((request) async {
      if (_silent) return Completer<http.Response>().future;
      if (request.url.path == '/v1/warmup') return warmup!(++warmupCalls);
      if (healthTakes > Duration.zero) await Future<void>.delayed(healthTakes);
      return http.Response(jsonEncode({'frames': at(watch.elapsedMilliseconds)}), 200);
    }),
  );

  @override
  Future<List<Map<String, Object?>>> screensSnapshot() async {
    if (_silent || (screensSilentFrom != null && watch.elapsedMilliseconds >= screensSilentFrom!)) {
      throw const VerifyClientTimeoutException(method: 'GET', path: '/v1/screens', timeout: Duration(seconds: 10));
    }
    if (watch.elapsedMilliseconds > 600) await Future<void>.delayed(screenTakes);
    return [
      if (ready(watch.elapsedMilliseconds)) {'id': 'screen.main', 'ready': true},
    ];
  }
}

Map<String, Object?> _frames(int built, {int? rasterized, bool scheduled = true, bool enabled = true}) => {
  'available': true,
  'built': built,
  'rasterized': rasterized ?? built,
  'lifecycleState': 'resumed',
  'framesEnabled': enabled,
  'hasScheduledFrame': scheduled,
};

void main() {
  late Directory repoRoot;
  setUp(() => repoRoot = Directory.systemTemp.createTempSync('render-stall-test-'));
  tearDown(() => repoRoot.deleteSync(recursive: true));

  const policy = RenderStallPolicy(
    warmupLimit: Duration(milliseconds: 600),
    warmupPoll: Duration(milliseconds: 20),
    minStill: Duration(milliseconds: 200),
    sampleEvery: Duration(milliseconds: 50),
    maxExtraWait: Duration(milliseconds: 1500),
    maxAnswer: Duration(milliseconds: 100),
    slowWarmup: Duration(milliseconds: 200),
  );

  Future<ScenarioRunResult> run(_App app, {String setup = '', String? steps}) {
    final source =
        'name: fixture.stall\ntarget: macos\n${setup}steps:\n'
        '${steps ?? '  - wait_until: {id: screen.main, timeout: 500}\n'}';
    return runScenario(
      scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
      scenarioSource: source,
      driver: app,
      repoRoot: repoRoot,
      renderStall: policy,
      environment: {'GITHUB_STEP_SUMMARY': '${repoRoot.path}/summary.md'},
    );
  }

  Map<String, Object?> manifestOf(ScenarioRunResult r) =>
      jsonDecode(File('${r.bundleDir.path}/manifest.json').readAsStringSync()) as Map<String, Object?>;
  Map<String, Object?> firstStep(ScenarioRunResult r) =>
      (manifestOf(r)['steps']! as List).first as Map<String, Object?>;
  String reportOf(ScenarioRunResult r) => File('${r.bundleDir.path}/report.md').readAsStringSync();

  group('wait_until past its timeout', () {
    /// Everything that must fail at the old moment, without a word about extra time.
    void expectOldFailure(ScenarioRunResult result, _App app) {
      expect(result.passed, isFalse);
      expect(result.failureMessage, startsWith('Bad state: wait_until timed out after 500ms: '));
      expect(firstStep(result).containsKey('render_stall'), isFalse);
      expect(manifestOf(result).containsKey('notices'), isFalse);
      expect(result.notices, isEmpty);
    }

    test('a screen that is not drawn gets more time, passes when it comes, and says so everywhere', () async {
      final app = _App(at: (ms) => _frames(ms < 900 ? 195 : 195 + ms), ready: (ms) => ms >= 1000);
      final result = await run(app);

      expect(result.passed, isTrue, reason: result.failureMessage);
      final stall = firstStep(result)['render_stall']! as Map;
      expect(stall['recovered'], isTrue);
      expect(stall['extra_ms'], inInclusiveRange(300, 1200));
      expect(manifestOf(result)['notices'], result.notices);
      expect(result.notices, hasLength(2));
      expect(result.notices.first, contains('waited ${stall['extra_ms']} ms past its timeout of 500 ms'));
      expect(result.notices.last, contains('No sample shows the Metal compiler service'));
      final summary = File('${repoRoot.path}/summary.md').readAsStringSync();
      expect(summary, startsWith('### fixture.stall (PASS)'));
      expect(summary, contains('waited ${stall['extra_ms']} ms'));
      expect(reportOf(result), contains('## Read this first'));
      expect(reportOf(result), contains('It passed in that extra time.'));
      expect(app.diagnoses, 1, reason: 'the sample has to be taken while it stands still');
    });

    test('a screen that is never drawn stays red, after the extra time and not later', () async {
      final watch = Stopwatch()..start();
      final result = await run(_App(at: (_) => _frames(195), ready: (_) => false));

      expect(result.passed, isFalse);
      expect(result.failureMessage, matches(r'timed out after 500ms and \d+ms extra: '));
      expect(result.failureMessage, contains('hasScheduledFrame true -> true'));
      final stall = firstStep(result)['render_stall']! as Map;
      expect(stall['recovered'], isFalse);
      expect(stall['extra_ms'], inInclusiveRange(1400, 1900));
      expect(watch.elapsedMilliseconds, lessThan(3500));
      expect(reportOf(result), contains('It failed anyway.'));
    });

    test('a wrong screen after the drawing resumed is red before the budget is gone', () async {
      // Stood still until 700 ms: the wait gets that time back and no more.
      final result = await run(_App(at: (ms) => _frames(ms < 700 ? 195 : 195 + ms), ready: (_) => false));
      expect(result.passed, isFalse);
      expect((firstStep(result)['render_stall']! as Map)['extra_ms'], lessThan(1100));
    });

    test('the extra time is for the whole scenario, not per wait', () async {
      final watch = Stopwatch()..start();
      // The first wait uses 700 ms of the 1500, the second finds the rest.
      final result = await run(
        _App(at: (ms) => _frames(ms < 1200 || ms > 1400 ? 195 : 195 + ms), ready: (ms) => ms >= 1200 && ms < 1400),
        steps:
            '  - wait_until: {id: screen.main, timeout: 500}\n  - settle: 300\n'
            '  - wait_until: {id: screen.main, timeout: 500}\n',
      );
      expect(result.passed, isFalse);
      final steps = (manifestOf(result)['steps']! as List).cast<Map<String, Object?>>();
      final used = [
        for (final s in steps)
          if (s['render_stall'] case final Map stall) stall['extra_ms'] as int,
      ];
      expect(used, hasLength(2));
      expect(used[0] + used[1], lessThan(1900));
      expect(watch.elapsedMilliseconds, lessThan(4500));
    });

    test('macOS has no simulator to wait for and fails at the old moment', () async {
      final app = _App(at: (_) => _frames(195), ready: (_) => false, target: 'macos');
      expectOldFailure(await run(app), app);
    });

    test('a sample that shows the compiler service leaves no doubt in the report', () async {
      final app = _App(at: (_) => _frames(195), ready: (ms) => ms >= 900)
        ..diagnosis = 'conclusion: the raster thread waits, and the Metal compiler service does not answer\n\nrest';
      final result = await run(app);
      expect(result.notices, hasLength(2));
      expect(result.notices.last, startsWith('Stall diagnosis: the raster thread waits'));
    });

    test('answers that come slowly are not those of an app that is free', () async {
      final app = _App(at: (_) => _frames(195), ready: (_) => false, healthTakes: const Duration(milliseconds: 160));
      expectOldFailure(await run(app), app);
    });

    test('one question about the screen does not outlive the extra time', () async {
      final app = _App(at: (_) => _frames(195), ready: (_) => false, screenTakes: const Duration(seconds: 5));
      final result = await run(app);
      expect((firstStep(result)['render_stall']! as Map)['extra_ms'], lessThan(1900));
    });

    test('a hanging main thread fails at the old moment', () async {
      final app = _App(at: (_) => _frames(195), ready: (_) => false, silentFrom: 300);
      expectOldFailure(await run(app), app);
    });

    test('an app that answers about frames but not about the screen counts as silent', () async {
      final app = _App(at: (_) => _frames(195), ready: (_) => false, screensSilentFrom: 300);
      expectOldFailure(await run(app), app);
    });

    test('a main thread that hangs during the extra time ends it', () async {
      final result = await run(_App(at: (_) => _frames(195), ready: (_) => false, silentFrom: 800));
      expect(result.passed, isFalse);
      expect((firstStep(result)['render_stall']! as Map)['extra_ms'], lessThan(900));
    });

    test('a wrong screen while frames keep coming fails at the old moment', () async {
      final app = _App(at: _frames, ready: (_) => false);
      expectOldFailure(await run(app), app);
      expect(app.diagnoses, 0);
    });

    test('built frames alone count as drawing, and so do rasterized ones', () async {
      final built = _App(at: (ms) => _frames(ms, rasterized: 9), ready: (_) => false);
      expectOldFailure(await run(built), built);
      final rasterized = _App(
        at: (ms) => _frames(9, rasterized: ms),
        ready: (_) => false,
      );
      expectOldFailure(await run(rasterized), rasterized);
    });

    test('a still screen without a scheduled frame fails at the old moment', () async {
      final app = _App(at: (_) => _frames(195, scheduled: false), ready: (_) => false);
      expectOldFailure(await run(app), app);
    });

    test('frames that the platform switched off fail at the old moment', () async {
      final app = _App(at: (_) => _frames(195, enabled: false), ready: (_) => false);
      expectOldFailure(await run(app), app);
    });

    test('drawing that stopped only just before the deadline is too short to say', () async {
      final app = _App(at: (ms) => _frames(ms < 420 ? ms : 420), ready: (_) => false);
      expectOldFailure(await run(app), app);
    });

    test('a stall that was over before the deadline earns nothing', () async {
      final app = _App(at: (ms) => _frames(ms < 300 ? 195 : 195 + ms), ready: (_) => false);
      expectOldFailure(await run(app), app);
    });

    test('a wait that passes in its own time says nothing, also when nothing was drawn meanwhile', () async {
      final result = await run(_App(at: (_) => _frames(195), ready: (ms) => ms >= 350));
      expect(result.passed, isTrue);
      expect(firstStep(result).containsKey('render_stall'), isFalse);
      expect(result.notices, isEmpty);
    });
  });

  group('render warm-up', () {
    http.Response answer(String state, int rasterized) =>
        http.Response(jsonEncode({'state': state, 'elapsedMs': 1, 'frames': _frames(9, rasterized: rasterized)}), 200);
    const launch = 'setup:\n  - launch\n';
    Map<String, Object?>? warmupOf(ScenarioRunResult r) => firstStep(r)['render_warmup'] as Map<String, Object?>?;

    _App app(http.Response Function(int call) warmup, {String target = 'ios-sim'}) =>
        _App(at: _frames, ready: (_) => true, warmup: warmup, target: target);

    for (final target in ['ios-sim', 'tvos-sim']) {
      test('$target: waits until the drawing is done and a frame came after it', () async {
        final driver = app((n) => answer(n < 3 ? 'running' : 'done', n < 5 ? 4 : 5), target: target);
        final result = await run(driver, setup: launch);
        expect(result.passed, isTrue, reason: result.failureMessage);
        expect(driver.warmupCalls, 5, reason: 'done at call 3, the frame at call 5');
        expect(warmupOf(result)!['outcome'], 'ready');
        expect(result.notices, isEmpty);
        expect(File('${result.bundleDir.path}/driver.log').readAsStringSync(), contains('render warm-up (launch'));
      });
    }

    test('a warm-up that worked but took long is named', () async {
      final result = await run(app((n) => answer(n < 14 ? 'running' : 'done', n < 14 ? 4 : 5)), setup: launch);
      expect(warmupOf(result)!['outcome'], 'ready');
      expect(result.notices.single, matches(r'Render warm-up after `launch` \(line 4\) took \d+ ms'));
    });

    test('macOS is not warmed up', () async {
      final driver = app((_) => answer('done', 1), target: 'macos');
      final result = await run(driver, setup: launch);
      expect(driver.warmupCalls, 0);
      expect(warmupOf(result), isNull);
    });

    test('a simulator that never draws costs the limit once, is named, and is not a verdict', () async {
      final driver = app((_) => answer('running', 4));
      final watch = Stopwatch()..start();
      final result = await run(driver, setup: '$launch  - restart\n');
      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(watch.elapsedMilliseconds, lessThan(1500));
      expect(warmupOf(result)!['outcome'], 'timed_out');
      expect(result.notices.single, contains('Render warm-up after `launch`'));
      final log = File('${result.bundleDir.path}/driver.log').readAsStringSync();
      expect(log, contains('render warm-up (restart, line 5): skipped'));
    });

    test('an app without the endpoint and an app that cannot draw go on at once', () async {
      final old = await run(app((_) => http.Response('', 404)), setup: launch);
      expect(old.passed, isTrue);
      expect(warmupOf(old)!['outcome'], 'unsupported');

      final broken = app((_) => http.Response(jsonEncode({'state': 'failed', 'error': 'no surface'}), 200));
      final result = await run(broken, setup: launch);
      expect(result.passed, isTrue);
      expect(warmupOf(result)!['outcome'], 'failed');
      expect(warmupOf(result)!['detail'], 'no surface');
    });
  });

  test('the job summary gets the notices, and nothing when there are none', () {
    final file = File('${repoRoot.path}/summary.md')..writeAsStringSync('before\n');
    appendJobSummary(file.path, 'a.b', 'PASS', const []);
    expect(file.readAsStringSync(), 'before\n');
    appendJobSummary(null, 'a.b', 'PASS', const ['x']);
    appendJobSummary(file.path, 'a.b', 'PASS', const ['waited 12 ms']);
    expect(file.readAsStringSync(), 'before\n### a.b (PASS)\n\n- waited 12 ms\n\n');
  });

  test('the default limits stay inside what the job in CI has', () {
    const limits = RenderStallPolicy();
    expect(limits.maxExtraWait, const Duration(seconds: 60));
    // Four scenarios in one job, on top of the 35 minutes it took at most.
    expect((limits.maxExtraWait + limits.warmupLimit) * 4, lessThanOrEqualTo(const Duration(minutes: 6)));
  });
}
