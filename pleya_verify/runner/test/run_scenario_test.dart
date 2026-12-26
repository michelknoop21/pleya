import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya_verify_runner/src/driver/instance_discovery.dart';
import 'package:pleya_verify_runner/src/driver/verification_driver.dart';
import 'package:pleya_verify_runner/src/engine/run_scenario.dart';
import 'package:pleya_verify_runner/src/scenario/parser.dart';
import 'package:pleya_verify_runner/src/transport/verify_client.dart';
import 'package:test/test.dart';

/// An in-memory stand-in for a real driver, so the engine's dispatch logic,
/// bundle-writing, and PASS/FAIL determination are proven without needing a
/// macOS/Xcode build in `dart test` — that stays a manual, real-driver
/// proof (see docs/architecture/pleya-verify.md once Fase 15 lands, and the
/// Fase 8 commit message for how it was verified by hand).
class FakeDriver implements VerificationDriver {
  bool freshInstallDone = false;
  bool terminateCalled = false;
  final List<String> _log = [];
  final Set<String> readyScreens;
  final bool failWaitUntil;

  /// Simulates the real hazard: a `launch()` that starts a process and
  /// *then* throws (a health-check timeout, an instance-identity mismatch).
  final bool failLaunch;

  /// Gives `sidebar.rail` a measurable rect, so geometry predicates have
  /// something to evaluate against.
  final bool boundsForSidebar;

  /// Gives `sidebar.rail` a `state` map, so `state`/`focused` predicates
  /// have something to evaluate against.
  final Map<String, Object?>? stateForSidebar;
  final bool focusedForSidebar;

  /// How many `screensSnapshot` polls stall like a hung app does: the
  /// client's own deadline passes and it throws a timeout.
  int stalledScreenPolls;

  FakeDriver({
    this.readyScreens = const {'screen.main'},
    this.failWaitUntil = false,
    this.failLaunch = false,
    this.boundsForSidebar = false,
    this.stateForSidebar,
    this.focusedForSidebar = false,
    this.stalledScreenPolls = 0,
  });

  @override
  String get target => 'macos';

  @override
  Map<String, Object?> get deviceDescriptor => const {
    'name': 'Fake Retina Mac',
    'id': 'fake-device',
    'class': 'desktop',
  };

  @override
  VerifyClient? get client => null;

  @override
  VerifyInstance? get instance => const VerifyInstance(port: 47319, protocolVersion: 1, pid: 4242, source: 'fake');

  @override
  String get inputRoute => 'transport';

  @override
  List<String> get driverLog => List.unmodifiable(_log);

  @override
  Future<DriverDoctorReport> doctor() async => const DriverDoctorReport(ready: true, checks: {});

  @override
  Future<void> build() async => _log.add('build');

  @override
  Future<void> installFresh() async {
    freshInstallDone = true;
    _log.add('installFresh');
  }

  @override
  Future<void> launch({Duration timeout = const Duration(seconds: 20)}) async {
    _log.add('launch');
    if (failLaunch) {
      throw StateError('app did not respond on /v1/health within 20s');
    }
  }

  @override
  Future<void> terminate() async {
    terminateCalled = true;
    _log.add('terminate');
  }

  @override
  Future<Map<String, Object?>> uiTree() async => {
    'declared': [
      {
        'id': 'sidebar.rail',
        'role': 'sidebar',
        'focused': focusedForSidebar,
        if (boundsForSidebar) 'bounds': {'x': 0.0, 'y': 0.0, 'width': 200.0, 'height': 800.0},
        if (stateForSidebar != null) 'state': stateForSidebar,
      },
    ],
    'discovered': [],
    'duplicates': [],
  };

  @override
  Future<Map<String, Object?>> focus() async => {'focused': false};

  @override
  Future<Map<String, Object?>> viewport() async => {'available': true, 'width': 1280.0, 'height': 800.0};

  @override
  Future<List<Map<String, Object?>>> screensSnapshot() async {
    if (stalledScreenPolls > 0) {
      stalledScreenPolls--;
      throw const VerifyClientTimeoutException(method: 'GET', path: '/v1/screens', timeout: Duration(seconds: 10));
    }
    return [
      for (final id in readyScreens)
        if (!failWaitUntil) {'id': id, 'state': 'ready', 'ready': true},
    ];
  }

  @override
  Future<List<Map<String, Object?>>> eventsSince(int since) async => const [];

  @override
  Future<List<Map<String, Object?>>> focusLogSince(int since) async => const [];

  @override
  Future<List<Map<String, Object?>>> logsSince(int since) async => const [];

  @override
  Future<Uint8List> screenshot() async => Uint8List.fromList([1, 2, 3]);

  /// Every press this driver was asked for, in order — `key` plus the hold
  /// in milliseconds (null for a short press). What the engine's `press`
  /// dispatch is actually asserted against.
  final List<({String key, int? holdMs})> presses = [];

  /// Lets a test make a press *do* something, so the engine's before/after
  /// record has a real difference to notice.
  void Function(String key, Duration? hold)? onPress;

  @override
  Future<void> press(String key, {Duration? hold}) async {
    presses.add((key: key, holdMs: hold?.inMilliseconds));
    onPress?.call(key, hold);
  }

  @override
  Future<Map<String, Object?>> route() async => {
    'activeTab': activeTab,
    'tvDestination': null,
    'tvNestedRoute': nestedRoute,
    'navigatorDepth': 0,
    'navigatorStack': const <String>[],
  };

  /// Route fields the engine's input observation reads back. Public so a
  /// test can move them between presses and prove the record noticed.
  String? activeTab;
  String? nestedRoute;

  @override
  Future<void> typeText(String text) async {}

  /// Every tap this driver was asked for, in order — x/y plus the hold in
  /// milliseconds (null for an ordinary tap).
  final List<({double x, double y, int? holdMs})> tapPoints = [];

  final List<({double? width, double? height, String? orientation})> viewConfigurations = [];
  final List<({double startX, double startY, double endX, double endY, int durationMs})> drags = [];

  @override
  Future<void> configureView({double? width, double? height, String? orientation}) async =>
      viewConfigurations.add((width: width, height: height, orientation: orientation));

  @override
  Future<void> drag(double startX, double startY, double endX, double endY, {required Duration duration}) async =>
      drags.add((startX: startX, startY: startY, endX: endX, endY: endY, durationMs: duration.inMilliseconds));

  @override
  Future<void> tap(double x, double y, {Duration? hold}) async =>
      tapPoints.add((x: x, y: y, holdMs: hold?.inMilliseconds));
}

/// A [FakeDriver] that can describe its app process, the way the macOS and
/// iOS simulator drivers do with `ps` and `sample`.
class DiagnosingDriver extends FakeDriver implements AppStallDiagnosing {
  DiagnosingDriver({
    super.readyScreens,
    super.failWaitUntil,
    super.stalledScreenPolls,
    this.diagnosisThrows = false,
    this.diagnosisTakes = Duration.zero,
  });

  final bool diagnosisThrows;
  final Duration diagnosisTakes;

  /// What the app's `/v1/health` answers, call by call; the last one repeats.
  /// Null means no client at all, as in [FakeDriver].
  List<Future<http.Response> Function()>? health;
  int healthCalls = 0;

  @override
  VerifyClient? get client {
    final answers = health;
    if (answers == null) return null;
    return VerifyClient(
      baseUri: Uri.parse('http://127.0.0.1:47319'),
      httpClient: MockClient((_) => answers[healthCalls++ < answers.length ? healthCalls - 1 : answers.length - 1]()),
    );
  }

  String diagnosis = 'Call graph:\n  2400 Thread_1  DispatchQueue_1: com.apple.main-thread\n';
  int diagnoses = 0;
  bool diagnosisDone = false;

  /// Whether the diagnosis had finished when the app was terminated.
  bool? diagnosisDoneAtTerminate;

  @override
  Future<void> terminate() async {
    diagnosisDoneAtTerminate = diagnosisDone;
    await super.terminate();
  }

  @override
  Future<String> diagnoseAppStall() async {
    diagnoses++;
    await Future<void>.delayed(diagnosisTakes);
    diagnosisDone = true;
    if (diagnosisThrows) throw StateError('sample: cannot examine process 4242');
    return diagnosis;
  }
}

/// A driver whose launch had something to tell, like the iOS simulator's.
class NoticingDriver extends FakeDriver implements LaunchNoticing {
  NoticingDriver({super.failLaunch});

  @override
  final List<String> launchNotices = ['The simulator was still starting com.apple.Spotlight.'];
}

/// A row of focusables and a remote that moves through it, so the walk
/// dispatch can be proven without a simulator.
///
/// The row is horizontal, five nodes wide, laid out the way the TV nav bar is
/// (`nav.<name>` at y 54, 110 wide, 134 apart). [step] is what one press does:
/// 1 is a healthy remote, 2 is the NAV1 double step, 0 is the edge, and -1
/// walks backwards. [postShift] moves everything sideways after each press,
/// which is a rail scrolling itself into place — the case that makes rects
/// useless across a press and node numbers necessary.
class WalkDriver extends FakeDriver {
  WalkDriver({this.step = 1, this.postShift = 0, this.wrap = false, this.appearAfterPress = false, int startAt = 0})
    : index = startAt;

  final int step;
  final double postShift;
  final bool wrap;

  /// Nothing ahead of the focus exists yet: each landing is built by the press
  /// that reaches it, so it is absent from the frame the judgement is made in.
  /// That is the shape of a rail whose tiles are created as they scroll in.
  final bool appearAfterPress;

  static const List<String> ids = ['nav.search', 'nav.discover', 'nav.series', 'nav.movies', 'nav.myPleya'];

  int index;

  /// How many presses this driver has seen — named apart from [FakeDriver.presses],
  /// which records the key/hold of each one.
  int pressCount = 0;
  final List<String> pressedKeys = [];

  double get _shift => postShift * pressCount;

  Map<String, Object?> _bounds(int i) => {'x': 96 + i * 134 + _shift, 'y': 54.0, 'width': 110.0, 'height': 56.0};

  /// Node numbers are the app's own per-`FocusNode` identity: stable across
  /// frames, unrelated to position.
  int _node(int i) => 100 + i;

  @override
  Future<Map<String, Object?>> uiTree() async => {
    'declared': [
      for (var i = 0; i < ids.length; i++)
        if (!(appearAfterPress && i > index))
          {'id': ids[i], 'role': 'nav.item', 'focused': i == index, 'node': _node(i), 'bounds': _bounds(i)},
    ],
    'discovered': const [],
    'duplicates': const [],
  };

  @override
  Future<Map<String, Object?>> focus() async => {
    'label': ids[index],
    'focused': true,
    'node': _node(index),
    'bounds': _bounds(index),
  };

  @override
  Future<Map<String, Object?>> viewport() async => {'available': true, 'width': 1920.0, 'height': 1080.0};

  @override
  Future<void> press(String key, {Duration? hold}) async {
    pressedKeys.add(key);
    pressCount++;
    final next = index + step;
    if (wrap) {
      index = next % ids.length;
    } else {
      index = next.clamp(0, ids.length - 1);
    }
  }
}

Future<ScenarioRunResult> _runWalk(String walkStep, WalkDriver driver, Directory repoRoot) {
  final source = 'name: walk.test\ntarget: tvos-sim\nsetup:\n  - launch\nsteps:\n  - $walkStep\n';
  return runScenario(
    scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
    scenarioSource: source,
    driver: driver,
    repoRoot: repoRoot,
  );
}

void main() {
  late Directory repoRoot;

  setUp(() {
    repoRoot = Directory.systemTemp.createTempSync('pleya-verify-engine-test');
  });

  tearDown(() {
    if (repoRoot.existsSync()) repoRoot.deleteSync(recursive: true);
  });

  test('restart relaunches without clearing persisted app state', () async {
    const source =
        'name: fixture.restart\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - restart\n  - assert: {id: screen.main}\n';
    final driver = FakeDriver();
    final result = await runScenario(
      scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
      scenarioSource: source,
      driver: driver,
      repoRoot: repoRoot,
    );
    expect(result.passed, isTrue);
    expect(driver.driverLog.where((line) => line == 'launch'), hasLength(2));
    expect(driver.freshInstallDone, isFalse);
    expect(driver.terminateCalled, isTrue);
  });

  test('a passing scenario writes a bundle with result PASS and the expected files', () async {
    final scenario = parseScenarioString(
      'name: fixture.smoke\ntarget: macos\nsetup:\n  - reset_app\n  - launch\nsteps:\n  - wait_until: {id: screen.main, timeout: 2000}\n  - assert: {id: screen.main}\n  - snapshot: boot\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver();

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.smoke\n...',
      driver: driver,
      repoRoot: repoRoot,
    );

    expect(result.passed, isTrue);
    expect(driver.freshInstallDone, isTrue);

    expect(File('${result.bundleDir.path}/manifest.json').existsSync(), isTrue);
    expect(File('${result.bundleDir.path}/report.md').existsSync(), isTrue);
    expect(File('${result.bundleDir.path}/scenario.resolved.yaml').existsSync(), isTrue);
    expect(File('${result.bundleDir.path}/focus-trace.json').existsSync(), isTrue);
    expect(File('${result.bundleDir.path}/app.log').existsSync(), isTrue);
    expect(File('${result.bundleDir.path}/driver.log').existsSync(), isTrue);
    expect(File('${result.bundleDir.path}/fixture/requests.jsonl').existsSync(), isTrue);
    expect(File('${result.bundleDir.path}/screenshots/boot.png').existsSync(), isTrue);
    expect(File('${result.bundleDir.path}/ui-tree/final.json').existsSync(), isTrue);

    final manifest =
        jsonDecode(File('${result.bundleDir.path}/manifest.json').readAsStringSync()) as Map<String, Object?>;
    expect(manifest['result'], 'PASS');
    expect(manifest['device'], {'name': 'Fake Retina Mac', 'id': 'fake-device', 'class': 'desktop'});
    final snapshot = (manifest['steps'] as List).cast<Map<String, Object?>>().firstWhere(
      (step) => step['verb'] == 'snapshot',
    );
    expect(snapshot['viewport'], {'available': true, 'width': 1280.0, 'height': 800.0});
    expect(snapshot['screenshot_pixels'], isNull, reason: 'the fake screenshot is deliberately not a PNG');
  });

  test('fixture seed diagnostics survive prelaunch teardown in the existing driver log', () async {
    final scenario = parseScenarioString(
      'name: fixture.diagnostics\ntarget: macos\nsetup:\n  - reset_app\n  - seed: catalog.mixed.v1\nsteps: []\n',
      sourcePath: 'inline.yaml',
    );
    Directory('${repoRoot.path}/pleya_verify').createSync();
    Link('${repoRoot.path}/pleya_verify/fixture_server').createSync(Directory('../fixture_server').absolute.path);
    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'diagnostic seed',
      driver: FakeDriver(),
      repoRoot: repoRoot,
    );
    expect(result.passed, isTrue);
    final log = File('${result.bundleDir.path}/driver.log').readAsStringSync();
    expect(log, contains('"stage":"seed_received"'));
    expect(log, contains('"stage":"seed_response_closed"'));
    expect(log, contains('"stage":"process_exit"'));
    final manifest = jsonDecode(File('${result.bundleDir.path}/manifest.json').readAsStringSync()) as Map;
    final reset = (manifest['steps'] as List).first as Map;
    expect(DateTime.tryParse(reset['started_at_utc'] as String? ?? ''), isNotNull);
    expect(reset['duration_ms'], isA<int>());
  });

  group('a press is recorded by what it changed, not by whether it returned', () {
    test('a press that moves the app records before, after, changed and the events between', () async {
      final scenario = parseScenarioString(
        'name: press.observed\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - press: select\n',
        sourcePath: 'inline.yaml',
      );
      final driver = FakeDriver()..nestedRoute = null;
      driver.onPress = (_, _) => driver.nestedRoute = 'tvMyPleya_watchlist';

      final result = await runScenario(
        scenario: scenario,
        scenarioSource: 'name: press.observed\n',
        driver: driver,
        repoRoot: repoRoot,
      );

      expect(result.passed, isTrue);
      final manifest =
          jsonDecode(File('${result.bundleDir.path}/manifest.json').readAsStringSync()) as Map<String, Object?>;
      final press = (manifest['steps'] as List).cast<Map<String, Object?>>().firstWhere((s) => s['verb'] == 'press');

      expect(press['key'], 'select');
      expect(press['hold_ms'], isNull);
      expect(press['input_route'], isNotNull);
      expect(press['changed'], isTrue);
      expect((press['before'] as Map)['route'], isA<Map<String, Object?>>());
      expect(((press['before'] as Map)['route'] as Map)['tvNestedRoute'], isNull);
      expect(((press['after'] as Map)['route'] as Map)['tvNestedRoute'], 'tvMyPleya_watchlist');
      expect(press['events'], isA<List<Object?>>());
    });

    test('a press the app ignores records changed: false — the finding, not a green step', () async {
      final scenario = parseScenarioString(
        'name: press.inert\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - press: down\n',
        sourcePath: 'inline.yaml',
      );
      final driver = FakeDriver();

      final result = await runScenario(
        scenario: scenario,
        scenarioSource: 'name: press.inert\n',
        driver: driver,
        repoRoot: repoRoot,
      );

      final manifest =
          jsonDecode(File('${result.bundleDir.path}/manifest.json').readAsStringSync()) as Map<String, Object?>;
      final press = (manifest['steps'] as List).cast<Map<String, Object?>>().firstWhere((s) => s['verb'] == 'press');
      expect(press['ok'], isTrue, reason: 'the driver call succeeded');
      expect(press['changed'], isFalse, reason: 'and the app did nothing — the record has to say both');
    });

    test('a long press reaches the driver as a hold, and the manifest names it', () async {
      final scenario = parseScenarioString(
        'name: press.hold\ntarget: tvos-sim\nsetup:\n  - launch\nsteps:\n  - press: {key: select, holdMs: 1200}\n',
        sourcePath: 'inline.yaml',
      );
      final driver = FakeDriver();

      final result = await runScenario(
        scenario: scenario,
        scenarioSource: 'name: press.hold\n',
        driver: driver,
        repoRoot: repoRoot,
      );

      expect(driver.presses, [(key: 'select', holdMs: 1200)]);
      final manifest =
          jsonDecode(File('${result.bundleDir.path}/manifest.json').readAsStringSync()) as Map<String, Object?>;
      final press = (manifest['steps'] as List).cast<Map<String, Object?>>().firstWhere((s) => s['verb'] == 'press');
      expect(press['hold_ms'], 1200);
    });
  });

  test('tap: {x, y} still taps the literal point', () async {
    final scenario = parseScenarioString(
      'name: fixture.tap_xy\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - tap: {x: 12, y: 34}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver();

    final result = await runScenario(scenario: scenario, scenarioSource: 'source', driver: driver, repoRoot: repoRoot);

    expect(result.passed, isTrue);
    expect(driver.tapPoints, [(x: 12.0, y: 34.0, holdMs: null)]);
  });

  test('configure_view reaches the driver before the evidence snapshot', () async {
    final scenario = parseScenarioString(
      'name: fixture.configure_view\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - configure_view: {width: 1280, height: 800}\n  - snapshot: compact\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver();

    final result = await runScenario(scenario: scenario, scenarioSource: 'source', driver: driver, repoRoot: repoRoot);

    expect(result.passed, isTrue);
    expect(driver.viewConfigurations, [(width: 1280.0, height: 800.0, orientation: null)]);
  });

  test('assert_viewport rejects an orientation that does not match the live view', () async {
    final scenario = parseScenarioString(
      'name: fixture.orientation\ntarget: ios-sim\nsetup:\n  - launch\nsteps:\n  - assert_viewport: {orientation: portrait}\n',
      sourcePath: 'inline.yaml',
    );
    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'source',
      driver: FakeDriver(),
      repoRoot: repoRoot,
    );
    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('portrait'));
  });

  test('drag reaches the driver with coordinates and duration', () async {
    final scenario = parseScenarioString(
      'name: fixture.drag\ntarget: ios-sim\nsetup:\n  - launch\nsteps:\n  - drag: {startX: 200, startY: 700, endX: 200, endY: 200, durationMs: 450}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver();

    final result = await runScenario(scenario: scenario, scenarioSource: 'source', driver: driver, repoRoot: repoRoot);

    expect(result.passed, isTrue);
    expect(driver.drags, [(startX: 200.0, startY: 700.0, endX: 200.0, endY: 200.0, durationMs: 450)]);
  });

  test('tap: {x, y, holdMs} reaches the driver as a held tap and is recorded in the manifest', () async {
    final scenario = parseScenarioString(
      'name: fixture.tap_hold\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - tap: {x: 12, y: 34, holdMs: 600}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver();

    final result = await runScenario(scenario: scenario, scenarioSource: 'source', driver: driver, repoRoot: repoRoot);

    expect(result.passed, isTrue);
    expect(driver.tapPoints, [(x: 12.0, y: 34.0, holdMs: 600)]);

    final manifest =
        jsonDecode(File('${result.bundleDir.path}/manifest.json').readAsStringSync()) as Map<String, Object?>;
    final tap = (manifest['steps'] as List).cast<Map<String, Object?>>().firstWhere((s) => s['verb'] == 'tap');
    expect(tap['hold_ms'], 600);
  });

  test('tap: {id} resolves to the node\'s centre via the live ui_tree, not a hardcoded point', () async {
    final scenario = parseScenarioString(
      'name: fixture.tap_id\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - tap: {id: sidebar.rail}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver(boundsForSidebar: true);

    final result = await runScenario(scenario: scenario, scenarioSource: 'source', driver: driver, repoRoot: repoRoot);

    expect(result.passed, isTrue);
    // bounds x:0 y:0 width:200 height:800 -> centre (100, 400).
    expect(driver.tapPoints, [(x: 100.0, y: 400.0, holdMs: null)]);
  });

  test('tap: {id} on a node with no bounds fails the run rather than tapping (0, 0)', () async {
    final scenario = parseScenarioString(
      'name: fixture.tap_id_unmounted\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - tap: {id: sidebar.rail}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver();

    final result = await runScenario(scenario: scenario, scenarioSource: 'source', driver: driver, repoRoot: repoRoot);

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('sidebar.rail'));
    expect(driver.tapPoints, isEmpty);
  });

  test('assert on an id the driver never reports fails the run and still writes a bundle', () async {
    final scenario = parseScenarioString(
      'name: fixture.smoke_fail\ntarget: macos\nsteps:\n  - assert: {id: screen.main}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver(readyScreens: const {});

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.smoke_fail\n...',
      driver: driver,
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('assert failed'));
    expect(File('${result.bundleDir.path}/manifest.json').readAsStringSync(), contains('"result": "FAILED"'));
  });

  test('wait_until times out and the run fails with a clear message', () async {
    final scenario = parseScenarioString(
      'name: fixture.timeout\ntarget: macos\nsteps:\n  - wait_until: {id: screen.main, timeout: 200}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver(readyScreens: const {}, failWaitUntil: true);

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.timeout\n...',
      driver: driver,
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('timed out'));
  });

  test('wait_until keeps waiting through a poll that stalled past the client deadline (A-01)', () async {
    const source = 'name: fixture.stall\ntarget: macos\nsteps:\n  - wait_until: {id: screen.main, timeout: 2000}\n';
    final result = await runScenario(
      scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
      scenarioSource: source,
      driver: FakeDriver(stalledScreenPolls: 2),
      repoRoot: repoRoot,
    );

    expect(result.passed, isTrue, reason: result.failureMessage);
  });

  test('wait_until that only ever stalls still fails at its own deadline and names the stall (A-01)', () async {
    const source =
        'name: fixture.stall_forever\ntarget: macos\nsteps:\n  - wait_until: {id: screen.main, timeout: 300}\n';
    final result = await runScenario(
      scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
      scenarioSource: source,
      driver: FakeDriver(stalledScreenPolls: 1 << 20),
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('wait_until timed out after 300ms'));
    expect(result.failureMessage, contains('GET /v1/screens did not answer'));
  });

  group('app stall diagnosis (A-01)', () {
    Future<ScenarioRunResult> run(FakeDriver driver, String steps) {
      final source = 'name: fixture.stall_diagnosis\ntarget: macos\nsteps:\n$steps';
      return runScenario(
        scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
        scenarioSource: source,
        driver: driver,
        repoRoot: repoRoot,
      );
    }

    File diagnosisFile(ScenarioRunResult result) => File('${result.bundleDir.path}/stall-diagnosis.txt');
    String driverLogOf(ScenarioRunResult result) => File('${result.bundleDir.path}/driver.log').readAsStringSync();
    Map<String, Object?> firstStep(ScenarioRunResult result) {
      final manifest = jsonDecode(File('${result.bundleDir.path}/manifest.json').readAsStringSync()) as Map;
      return ((manifest['steps'] as List).first as Map).cast<String, Object?>();
    }

    test('a poll that ran into the client deadline is diagnosed exactly once and the run still passes', () async {
      final driver = DiagnosingDriver(stalledScreenPolls: 3);
      final result = await run(driver, '  - wait_until: {id: screen.main, timeout: 2000}\n');

      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(driver.diagnoses, 1);
      expect(diagnosisFile(result).readAsStringSync(), contains('com.apple.main-thread'));
      expect(driverLogOf(result), contains('stall diagnosis: written to stall-diagnosis.txt'));
      // The measured silence, also in a run that passed: three polls and the
      // two pauses of 150 ms between them.
      expect(firstStep(result)['app_silence_ms'], greaterThanOrEqualTo(300));
      expect(firstStep(result)['app_silence_ended'], isTrue);
      expect(driverLogOf(result), contains('the app did not answer for'));
    });

    test('a call that ran into the client deadline outside a wait is diagnosed before the app is terminated', () async {
      final driver = DiagnosingDriver();
      driver.onPress = (_, _) => throw const VerifyClientTimeoutException(
        method: 'POST',
        path: '/v1/connections/seed',
        timeout: Duration(seconds: 10),
      );
      final result = await run(driver, '  - press: {key: down}\n');

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('/v1/connections/seed did not answer within'));
      expect(driver.diagnoses, 1);
      expect(diagnosisFile(result).existsSync(), isTrue);
      expect(driverLogOf(result), contains('(press, line 4)'));
    });

    test('an ordinary mismatch is not diagnosed', () async {
      final driver = DiagnosingDriver(readyScreens: const {}, failWaitUntil: true);
      final result = await run(driver, '  - wait_until: {id: screen.main, timeout: 300}\n');

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('wait_until timed out after 300ms'));
      expect(driver.diagnoses, 0);
      expect(diagnosisFile(result).existsSync(), isFalse);
      expect(firstStep(result).containsKey('app_silence_ms'), isFalse);
      expect(driverLogOf(result), isNot(contains('stall diagnosis')));
    });

    test('a wait that only ever stalls fails with the same message and one diagnosis', () async {
      final driver = DiagnosingDriver(stalledScreenPolls: 1 << 20);
      final result = await run(driver, '  - wait_until: {id: screen.main, timeout: 300}\n');

      expect(result.passed, isFalse);
      expect(
        result.failureMessage,
        'Bad state: wait_until timed out after 300ms: {id: screen.main, timeout: 300} '
        '(last: VerifyClientTimeoutException: GET /v1/screens did not answer within 0:00:10.000000)',
      );
      expect(driver.diagnoses, 1);
      expect(diagnosisFile(result).existsSync(), isTrue);
      expect(firstStep(result)['app_silence_ms'], greaterThanOrEqualTo(300));
      expect(firstStep(result)['app_silence_ended'], isFalse);
      expect(driverLogOf(result), contains('was still silent when the step ended'));
    });

    test('one diagnosis per scenario, however many waits stall', () async {
      final driver = DiagnosingDriver(stalledScreenPolls: 1);
      driver.onPress = (_, _) => driver.stalledScreenPolls = 1;
      final result = await run(
        driver,
        '  - wait_until: {id: screen.main, timeout: 2000}\n'
        '  - press: select\n'
        '  - wait_until: {id: screen.main, timeout: 2000}\n',
      );

      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(driver.stalledScreenPolls, 0, reason: 'the second wait has to have stalled too');
      expect(driver.diagnoses, 1);
    });

    test('a diagnosis that throws is logged and changes neither a pass nor a failure', () async {
      final passing = DiagnosingDriver(stalledScreenPolls: 1, diagnosisThrows: true);
      final passed = await run(passing, '  - wait_until: {id: screen.main, timeout: 2000}\n');
      expect(passed.passed, isTrue, reason: passed.failureMessage);
      expect(passing.diagnoses, 1);
      expect(diagnosisFile(passed).existsSync(), isFalse);
      expect(driverLogOf(passed), contains('stall diagnosis: failed and ignored'));
      expect(driverLogOf(passed), contains('cannot examine process 4242'));

      final failing = DiagnosingDriver(stalledScreenPolls: 1 << 20, diagnosisThrows: true);
      final failed = await run(failing, '  - wait_until: {id: screen.main, timeout: 300}\n');
      expect(failed.passed, isFalse);
      expect(failed.failureMessage, startsWith('Bad state: wait_until timed out after 300ms'));
      expect(failed.failureMessage, isNot(contains('cannot examine process')));
    });

    test('a slow diagnosis does not use up the budget of the wait', () async {
      // One stalled poll, then the app answers. The diagnosis takes longer
      // than the whole timeout: a wait that sat behind it would be past its
      // deadline before the second poll.
      final driver = DiagnosingDriver(stalledScreenPolls: 1, diagnosisTakes: const Duration(milliseconds: 900));
      final result = await run(driver, '  - wait_until: {id: screen.main, timeout: 500}\n');

      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(diagnosisFile(result).existsSync(), isTrue, reason: 'the run waits for the diagnosis before it ends');
    });

    test('the next step does not wait for the diagnosis, the teardown does', () async {
      // Longer than everything the run does after the wait, so only a
      // teardown that waits can find it finished.
      final driver = DiagnosingDriver(stalledScreenPolls: 1, diagnosisTakes: const Duration(seconds: 3));
      bool? doneAtNextStep;
      driver.onPress = (_, _) => doneAtNextStep = driver.diagnosisDone;
      final result = await run(
        driver,
        '  - reset_app\n  - launch\n'
        '  - wait_until: {id: screen.main, timeout: 2000}\n'
        '  - press: select\n',
      );

      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(doneAtNextStep, isFalse, reason: 'the step after the wait started while the diagnosis still ran');
      expect(driver.diagnosisDoneAtTerminate, isTrue, reason: 'the app is terminated only after the diagnosis');
      expect(diagnosisFile(result).existsSync(), isTrue);
      expect(driverLogOf(result), contains('stall diagnosis: written to stall-diagnosis.txt'));
    });

    test('a driver without the capability is left alone and the outcome stands', () async {
      final result = await run(FakeDriver(stalledScreenPolls: 1), '  - wait_until: {id: screen.main, timeout: 2000}\n');

      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(diagnosisFile(result).existsSync(), isFalse);
      expect(driverLogOf(result), contains('stall diagnosis: not available for target macos'));
    });
  });

  group('app frame stats on a failed wait_until (A-01)', () {
    Future<http.Response> Function() healthWith(Map<String, Object?>? frames) =>
        () async =>
            http.Response(jsonEncode({'protocolVersion': 1, 'port': 47319, 'booted': true, 'frames': ?frames}), 200);
    Map<String, Object?> frames(int built, {bool scheduled = false, bool enabled = true, String state = 'resumed'}) => {
      'available': true,
      'built': built,
      'rasterized': built - 6,
      'lifecycleState': state,
      'framesEnabled': enabled,
      'hasScheduledFrame': scheduled,
    };

    Future<ScenarioRunResult> run(FakeDriver driver, {int timeout = 300}) {
      final source =
          'name: fixture.frames\ntarget: macos\nsteps:\n  - wait_until: {id: screen.main, timeout: $timeout}\n';
      return runScenario(
        scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
        scenarioSource: source,
        driver: driver,
        repoRoot: repoRoot,
      );
    }

    Map<String, Object?> firstStep(ScenarioRunResult result) {
      final manifest = jsonDecode(File('${result.bundleDir.path}/manifest.json').readAsStringSync()) as Map;
      return ((manifest['steps'] as List).first as Map).cast<String, Object?>();
    }

    const plainFailure = 'Bad state: wait_until timed out after 300ms: {id: screen.main, timeout: 300}';

    test('an app that answered but drew nothing: both readings in the message and the manifest, one sample', () async {
      final driver = DiagnosingDriver(readyScreens: const {}, failWaitUntil: true)
        ..health = [healthWith(frames(812)), healthWith(frames(812, scheduled: true))];
      final result = await run(driver);

      expect(result.passed, isFalse);
      expect(
        result.failureMessage,
        '$plainFailure [app frames: built 812 -> 812, rasterized 806 -> 806, lifecycle resumed -> resumed, '
        'framesEnabled true -> true, hasScheduledFrame false -> true]',
      );
      final recorded = firstStep(result)['app_frames'] as Map;
      expect((recorded['start'] as Map)['built'], 812);
      expect((recorded['end'] as Map)['hasScheduledFrame'], isTrue);
      expect(driver.diagnoses, 1, reason: 'a frame was wanted and none was built: that is worth a sample');
      expect(File('${result.bundleDir.path}/stall-diagnosis.txt').existsSync(), isTrue);
    });

    test('frames switched off by the platform also counts as standing still', () async {
      final driver = DiagnosingDriver(readyScreens: const {}, failWaitUntil: true)
        ..health = [healthWith(frames(40, enabled: false, state: 'paused'))];
      final result = await run(driver);

      expect(result.failureMessage, contains('lifecycle paused -> paused, framesEnabled false -> false'));
      expect(driver.diagnoses, 1);
    });

    test('an app that kept drawing is reported and not sampled', () async {
      final driver = DiagnosingDriver(readyScreens: const {}, failWaitUntil: true)
        ..health = [healthWith(frames(812)), healthWith(frames(1290, scheduled: true))];
      final result = await run(driver);

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('built 812 -> 1290'));
      expect(driver.diagnoses, 0);
    });

    test('an idle app that wanted no frame is reported and not sampled', () async {
      final driver = DiagnosingDriver(readyScreens: const {}, failWaitUntil: true)..health = [healthWith(frames(812))];
      final result = await run(driver);

      expect(result.failureMessage, contains('built 812 -> 812'));
      expect(result.failureMessage, contains('hasScheduledFrame false -> false'));
      expect(driver.diagnoses, 0);
    });

    test('an app without the field fails with the message it always had', () async {
      final driver = DiagnosingDriver(readyScreens: const {}, failWaitUntil: true)..health = [healthWith(null)];
      final result = await run(driver);

      expect(result.failureMessage, plainFailure);
      expect(firstStep(result).containsKey('app_frames'), isFalse);
      expect(driver.diagnoses, 0);
    });

    test('a health call that fails is swallowed and the failure stands as it was', () async {
      final driver = DiagnosingDriver(readyScreens: const {}, failWaitUntil: true)
        ..health = [() async => throw const SocketException('Connection refused')];
      final result = await run(driver);

      expect(result.passed, isFalse);
      expect(result.failureMessage, plainFailure);
      expect(driver.healthCalls, 2, reason: 'asked at the start and at the end');
    });

    test('one reading missing is named as that', () async {
      final driver = DiagnosingDriver(readyScreens: const {}, failWaitUntil: true)
        ..health = [() async => throw const SocketException('Connection refused'), healthWith(frames(9))];
      final result = await run(driver);

      expect(result.failureMessage, contains('built n/a -> 9'));
      expect(driver.diagnoses, 0, reason: 'one reading cannot show that nothing was drawn');
    });

    test('a wait that passes neither waits for the health call nor changes', () async {
      // The health call never answers. A wait that sat behind it would not
      // finish inside its own timeout, let alone in the time asserted here.
      final driver = DiagnosingDriver()..health = [() => Completer<http.Response>().future];
      final watch = Stopwatch()..start();
      final result = await run(driver, timeout: 500);

      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(watch.elapsedMilliseconds, lessThan(1500));
      expect(firstStep(result).containsKey('app_frames'), isFalse);
    });
  });

  test('wait_until with state waits for that state, not only for the node (VERIFY-WAIT1)', () async {
    Future<ScenarioRunResult> waitFor(bool collapsed) {
      final source =
          'name: fixture.wait_state\ntarget: macos\nsteps:\n'
          '  - wait_until: {id: sidebar.rail, state: {collapsed: $collapsed}, timeout: 300}\n';
      return runScenario(
        scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
        scenarioSource: source,
        driver: FakeDriver(stateForSidebar: const {'collapsed': false}),
        repoRoot: repoRoot,
      );
    }

    expect((await waitFor(false)).passed, isTrue);
    final wrong = await waitFor(true);
    expect(wrong.passed, isFalse);
    expect(wrong.failureMessage, contains('timed out'));
    expect(wrong.failureMessage, contains('collapsed is false, expected true'));
  });

  test('a verb the engine genuinely has no case for fails cleanly instead of silently no-opping', () async {
    // Every verb the validator's vocabulary advertises (`model.dart`'s
    // setupVerbs/stepVerbs) has a real case in run_scenario.dart's switch —
    // see `validator_test.dart`'s parity test for that invariant. This
    // exercises the engine's own default-case guard directly, bypassing
    // validation, so a *future* vocabulary/engine drift (a verb added to
    // one without the other) still fails the run cleanly rather than
    // reaching an engine no-op or a null dereference.
    final scenario = parseScenarioString(
      'name: fixture.unimplemented_verb\ntarget: macos\nsteps:\n  - swipe: left\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver();

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.unimplemented_verb\n...',
      driver: driver,
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('does not implement verb "swipe"'));
  });

  test('a launch() that throws still gets terminated — no process left owning the port', () async {
    // The zombie mechanism behind the port-47317 contamination traced by
    // hand in Fase 10: `launch()` starts the app, then fails its health
    // check. Gating teardown on a *successful* launch leaves that process
    // running, and it answers the next run's health check convincingly.
    final scenario = parseScenarioString(
      'name: fixture.launch_fail\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - assert: {id: screen.main}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver(failLaunch: true);

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.launch_fail\n...',
      driver: driver,
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(driver.terminateCalled, isTrue, reason: 'a started-but-unhealthy app must still be torn down');
  });

  test('what the driver noticed at the launch is in the report, and does not change the verdict', () async {
    final scenario = parseScenarioString(
      'name: fixture.launch_notice\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - assert: {id: screen.main}\n',
      sourcePath: 'inline.yaml',
    );
    for (final fails in [false, true]) {
      final result = await runScenario(
        scenario: scenario,
        scenarioSource: 'name: fixture.launch_notice\n...',
        driver: NoticingDriver(failLaunch: fails),
        repoRoot: repoRoot,
        environment: const {},
      );
      expect(result.passed, !fails);
      expect(result.notices, ['The simulator was still starting com.apple.Spotlight.']);
      expect(File('${result.bundleDir.path}/report.md').readAsStringSync(), contains('com.apple.Spotlight'));
    }
  });

  test('a run that never launched does not call terminate', () async {
    final scenario = parseScenarioString(
      'name: fixture.no_launch\ntarget: macos\nsteps:\n  - assert: {id: screen.main}\n',
      sourcePath: 'inline.yaml',
    );
    final driver = FakeDriver();

    await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.no_launch\n...',
      driver: driver,
      repoRoot: repoRoot,
    );

    expect(driver.terminateCalled, isFalse);
  });

  test('the manifest names the instance the run actually drove', () async {
    // Without this a bundle cannot answer "was this the app you launched?",
    // which is the question the port-discovery work exists to make
    // answerable.
    final scenario = parseScenarioString(
      'name: fixture.instance\ntarget: macos\nsetup:\n  - launch\nsteps:\n  - assert: {id: screen.main}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.instance\n...',
      driver: FakeDriver(),
      repoRoot: repoRoot,
    );

    final manifest = File('${result.bundleDir.path}/manifest.json').readAsStringSync();
    expect(manifest, contains('"port": 47319'));
    expect(manifest, contains('"source": "fake"'));
  });

  group('verbs that used to reach UnsupportedError only after a full build', () {
    // `fixture_mutate` and `open` were in the validator's vocabulary but had
    // no engine case, so a scenario using them validated fine and then died
    // at runtime — after a build, install and launch. These now fail on
    // their own preconditions, with a message that names what is missing.
    test('open before launch names the missing step rather than dereferencing null', () async {
      final scenario = parseScenarioString(
        'name: fixture.open_no_launch\ntarget: macos\nsetup:\n  - open: screen.discover\nsteps:\n'
        '  - assert: {id: screen.main}\n',
        sourcePath: 'inline.yaml',
      );

      final result = await runScenario(
        scenario: scenario,
        scenarioSource: 'name: fixture.open_no_launch\n...',
        driver: FakeDriver(),
        repoRoot: repoRoot,
      );

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('needs a launched app'));
    });
  });

  test(
    'a scenario with two fixture servers starts both, seeds and mutates the second, and stops both',
    () async {
      const source =
          'name: fixture.two_servers\ntarget: macos\nsetup:\n'
          '  - seed: unified.pair.a.v1\n'
          '  - seed_second: unified.pair.b.v1\n'
          'steps:\n'
          '  - fixture_mutate_second: {op: offline, enabled: true}\n'
          '  - fixture_mutate_second: {op: offline, enabled: false}\n';
      final result = await runScenario(
        scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
        scenarioSource: source,
        driver: FakeDriver(),
        repoRoot: Directory('../..'),
      );

      expect(result.passed, isTrue, reason: result.failureMessage);
      final manifest = File('${result.bundleDir.path}/manifest.json').readAsStringSync();
      expect(manifest, contains(RegExp(r'"offline": ?true')));
      expect(manifest, contains(RegExp(r'"offline": ?false')));
      // What the app asked the second server is evidence too: without it a
      // failing two-server run cannot show whether B was ever reached.
      expect(File('${result.bundleDir.path}/fixture/requests-second.jsonl').existsSync(), isTrue);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test('connections_seed without an app client fails the run with its own name', () async {
    const source =
        'name: fixture.seed_connection\ntarget: macos\nsetup:\n'
        '  - connections_seed: {base_url: "http://127.0.0.1:1", server_id: srv-2, server_name: B, '
        'user_name: u, refresh_token: rt}\nsteps: []\n';
    final result = await runScenario(
      scenario: parseScenarioString(source, sourcePath: 'inline.yaml'),
      scenarioSource: source,
      driver: FakeDriver(),
      repoRoot: Directory('../..'),
    );
    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('connections_seed'));
    final manifest = File('${result.bundleDir.path}/manifest.json').readAsStringSync();
    expect(manifest, isNot(contains('"rt"')), reason: 'the refresh token never reaches the bundle');
  });

  test(
    'a fixture_mutate response is redacted before it reaches the manifest, not written verbatim',
    () async {
      // `fixture.mutate` is a generic pass-through to the fixture server's
      // own control plane (see its doc) — a future op is free to echo back
      // whatever the caller sent it, and `/__verify/echo` stands in for
      // exactly that here. Proves the fix at the real boundary: a live
      // fixture server, the real `runScenario` engine, and the actual
      // bytes written to `manifest.json` — not just `redactJson` in
      // isolation (see `redact_test.dart` for that).
      final scenario = parseScenarioString(
        'name: fixture.redact_mutate\ntarget: macos\nsteps:\n'
        '  - fixture_mutate: {op: echo, nested: {oldPassword: "hunter2-super-secret", '
        'userAccessToken: "eyJ-plaintext-token"}}\n',
        sourcePath: 'inline.yaml',
      );

      final result = await runScenario(
        scenario: scenario,
        scenarioSource: 'name: fixture.redact_mutate\n...',
        driver: FakeDriver(),
        // Not the fake `repoRoot` every other test in this file uses: this
        // scenario needs `_needsFixture` to spawn a *real*
        // `pleya_verify/fixture_server` process, so it needs the real repo
        // root to find that package under — the same `../..` convention
        // `bin/verify.dart`'s own `_repoRoot` uses from this package's
        // directory. `.build/pleya-verify/` is gitignored, so the evidence
        // bundle this writes under the real repo root is harmless.
        repoRoot: Directory('../..'),
      );

      expect(result.passed, isTrue, reason: result.failureMessage);
      final manifest = File('${result.bundleDir.path}/manifest.json').readAsStringSync();
      expect(manifest, isNot(contains('hunter2-super-secret')));
      expect(manifest, isNot(contains('eyJ-plaintext-token')));
      expect(manifest, contains('[REDACTED]'));
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  test('a geometry assertion records its measurements in the manifest, passing ones included', () async {
    // A passing measurement is the baseline a later regression is compared
    // against, so it belongs in the bundle just as much as a failing one.
    final scenario = parseScenarioString(
      'name: fixture.geometry\ntarget: macos\nsteps:\n'
      '  - assert: {id: sidebar.rail, insideViewport: true}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.geometry\n...',
      driver: FakeDriver(boundsForSidebar: true),
      repoRoot: repoRoot,
    );

    expect(result.passed, isTrue, reason: result.failureMessage);
    final manifest = File('${result.bundleDir.path}/manifest.json').readAsStringSync();
    expect(manifest, contains('"predicate": "insideViewport"'));
    expect(manifest, contains('"ok": true'));
  });

  test('a failing geometry assertion fails the run and says by how much', () async {
    final scenario = parseScenarioString(
      'name: fixture.geometry_fail\ntarget: macos\nsteps:\n'
      '  - assert: {id: sidebar.rail, minimumTapTarget: 999}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.geometry_fail\n...',
      driver: FakeDriver(boundsForSidebar: true),
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('minimumTapTarget'));
    expect(result.failureMessage, contains('smaller than'));
  });

  test('a state assertion records its measurement in the manifest, passing ones included', () async {
    final scenario = parseScenarioString(
      'name: fixture.state\ntarget: macos\nsteps:\n'
      '  - assert: {id: sidebar.rail, state: {collapsed: true}}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.state\n...',
      driver: FakeDriver(stateForSidebar: const {'collapsed': true}),
      repoRoot: repoRoot,
    );

    expect(result.passed, isTrue, reason: result.failureMessage);
    final manifest = File('${result.bundleDir.path}/manifest.json').readAsStringSync();
    expect(manifest, contains('"predicate": "state"'));
    expect(manifest, contains('"key": "collapsed"'));
    expect(manifest, contains('"ok": true'));
  });

  test('a failing state assertion fails the run and names the actual value', () async {
    final scenario = parseScenarioString(
      'name: fixture.state_fail\ntarget: macos\nsteps:\n'
      '  - assert: {id: sidebar.rail, state: {collapsed: true}}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.state_fail\n...',
      driver: FakeDriver(stateForSidebar: const {'collapsed': false}),
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('state(sidebar.rail.collapsed)'));
    expect(result.failureMessage, contains('expected true'));
  });

  test('asserting state on a node with no state callback fails clearly', () async {
    final scenario = parseScenarioString(
      'name: fixture.state_missing\ntarget: macos\nsteps:\n'
      '  - assert: {id: sidebar.rail, state: {collapsed: true}}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.state_missing\n...',
      driver: FakeDriver(),
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('does not publish an AutomationNode.state'));
  });

  test('a focused assertion fails the run when focus is elsewhere', () async {
    final scenario = parseScenarioString(
      'name: fixture.focused_fail\ntarget: macos\nsteps:\n'
      '  - assert: {id: sidebar.rail, focused: true}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.focused_fail\n...',
      driver: FakeDriver(focusedForSidebar: false),
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('focused(sidebar.rail)'));
  });

  test('geometry and state predicates on the same step both land in the manifest', () async {
    final scenario = parseScenarioString(
      'name: fixture.mixed\ntarget: macos\nsteps:\n'
      '  - assert: {id: sidebar.rail, insideViewport: true, state: {collapsed: true}}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.mixed\n...',
      driver: FakeDriver(boundsForSidebar: true, stateForSidebar: const {'collapsed': true}),
      repoRoot: repoRoot,
    );

    expect(result.passed, isTrue, reason: result.failureMessage);
    final manifest = File('${result.bundleDir.path}/manifest.json').readAsStringSync();
    expect(manifest, contains('"geometry"'));
    expect(manifest, contains('"state"'));
  });

  test('a {{fixture_id:...}} in an assert step fails clearly rather than comparing the literal text', () async {
    // Before this, assert steps never went through resolvePlaceholders at
    // all — only sign_in/fixture_mutate did — so a `{{fixture_id:kind/slug}}`
    // inside `state:` silently compared the *literal placeholder string*
    // against whatever the driver reported, instead of resolving it. That
    // failure mode is strictly worse: a scenario with a real typo would
    // report "expected {{fixture_id:x}}" instead of naming the actual
    // resolution problem. No fixture verb here, so resolution still fails —
    // the point is *how* it fails.
    final scenario = parseScenarioString(
      'name: fixture.placeholder\ntarget: macos\nsteps:\n'
      '  - assert: {id: sidebar.rail, state: {item_id: "{{fixture_id:movie/aurora}}"}}\n',
      sourcePath: 'inline.yaml',
    );

    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.placeholder\n...',
      driver: FakeDriver(stateForSidebar: const {'item_id': 'not-a-placeholder'}),
      repoRoot: repoRoot,
    );

    expect(result.passed, isFalse);
    expect(result.failureMessage, contains('does not match anything the fixture seeded'));
  });

  test('run-id directories are unique and land under .build/pleya-verify/', () async {
    final scenario = parseScenarioString(
      'name: fixture.dir\ntarget: macos\nsteps:\n  - assert: {id: screen.main}\n',
      sourcePath: 'inline.yaml',
    );
    final result = await runScenario(
      scenario: scenario,
      scenarioSource: 'name: fixture.dir\n...',
      driver: FakeDriver(),
      repoRoot: repoRoot,
    );
    expect(result.bundleDir.path, startsWith('${repoRoot.path}/.build/pleya-verify/fixture-dir-'));
  });

  group('walk', () {
    test('a healthy row passes, and every hop lands in the bundle', () async {
      final driver = WalkDriver();
      final result = await _runWalk('walk: {direction: right, steps: 3, timeout: 5000, settle: 0}', driver, repoRoot);

      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(driver.pressedKeys, ['right', 'right', 'right']);

      final walk = jsonDecode(File('${result.bundleDir.path}/walks/walk-6.json').readAsStringSync());
      expect((walk['hops'] as List), hasLength(3));
      expect((walk['hops'] as List).every((h) => (h as Map)['kind'] == 'ok'), isTrue);
      expect(walk['stop'], 'steps');
      // The frame each hop was judged in, kept so a verdict is re-derivable
      // without the simulator that produced it.
      expect(File('${result.bundleDir.path}/ui-tree/walk-6-hop-1.json').existsSync(), isTrue);
      expect(File('${result.bundleDir.path}/report.md').readAsStringSync(), contains('hop 1: ok'));
    });

    test('a double step is reported with the destination it passed over', () async {
      final driver = WalkDriver(step: 2);
      final result = await _runWalk('walk: {direction: right, steps: 3, timeout: 5000, settle: 0}', driver, repoRoot);

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('nav.discover'));
      expect(result.failureMessage, contains('passing over'));
      // Fails fast: the second press is never issued from a position the app
      // should not have been in.
      expect(driver.pressedKeys, ['right']);
      expect(File('${result.bundleDir.path}/screenshots/walk-6-hop-1.png').existsSync(), isTrue);
    });

    test('allow silences exactly the candidate it names', () async {
      final driver = WalkDriver(step: 2);
      final result = await _runWalk(
        'walk: {direction: right, steps: 2, timeout: 5000, settle: 0, allow: [nav.discover, nav.movies]}',
        driver,
        repoRoot,
      );

      expect(result.passed, isTrue, reason: result.failureMessage);
    });

    test('stopAt ends the walk green as soon as that id has the focus', () async {
      final driver = WalkDriver();
      final result = await _runWalk(
        'walk: {direction: right, steps: 9, timeout: 5000, settle: 0, stopAt: nav.series}',
        driver,
        repoRoot,
      );

      expect(result.passed, isTrue, reason: result.failureMessage);
      expect(driver.pressedKeys, hasLength(2));
      final walk = jsonDecode(File('${result.bundleDir.path}/walks/walk-6.json').readAsStringSync());
      expect(walk['stop'], 'stopAt');
    });

    test('a stopAt that never arrives is a failure, not a quiet pass', () async {
      final driver = WalkDriver();
      final result = await _runWalk(
        'walk: {direction: right, steps: 2, timeout: 5000, settle: 0, stopAt: nav.myPleya}',
        driver,
        repoRoot,
      );

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('nav.myPleya'));
    });

    test('running out of row after a real hop is an edge, and green', () async {
      final driver = WalkDriver();
      final result = await _runWalk('walk: {direction: right, steps: 9, timeout: 5000, settle: 0}', driver, repoRoot);

      expect(result.passed, isTrue, reason: result.failureMessage);
      final walk = jsonDecode(File('${result.bundleDir.path}/walks/walk-6.json').readAsStringSync());
      expect(walk['stop'], 'edge');
    });

    test('a walk that never moves at all proves nothing and is red', () async {
      final driver = WalkDriver(step: 0);
      final result = await _runWalk('walk: {direction: right, steps: 3, timeout: 5000, settle: 0}', driver, repoRoot);

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('did not move'));
    });

    test('a wrap to the other end is notForward', () async {
      final driver = WalkDriver(wrap: true, startAt: 4);
      final result = await _runWalk('walk: {direction: right, steps: 2, timeout: 5000, settle: 0}', driver, repoRoot);

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('not in the direction pressed'));
    });

    test('expect names every landing, and a mismatch says which hop', () async {
      final driver = WalkDriver();
      final result = await _runWalk(
        'walk: {direction: right, timeout: 5000, settle: 0, expect: [nav.discover, nav.movies]}',
        driver,
        repoRoot,
      );

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('hop 2'));
      expect(result.failureMessage, contains('nav.movies'));
    });

    test('expect that matches passes', () async {
      final driver = WalkDriver();
      final result = await _runWalk(
        'walk: {direction: right, timeout: 5000, settle: 0, expect: [nav.discover, nav.series]}',
        driver,
        repoRoot,
      );

      expect(result.passed, isTrue, reason: result.failureMessage);
    });

    test('a row that scrolls under the press is still judged, on node identity', () async {
      // Every rect moves 240px left after each press. A walk that matched
      // frames by geometry would pair the landing with its neighbour.
      final driver = WalkDriver(postShift: -240);
      final result = await _runWalk('walk: {direction: right, steps: 3, timeout: 5000, settle: 0}', driver, repoRoot);

      expect(result.passed, isTrue, reason: result.failureMessage);
      final hops =
          (jsonDecode(File('${result.bundleDir.path}/walks/walk-6.json').readAsStringSync())
                  as Map<String, Object?>)['hops']
              as List;
      expect((hops.first as Map)['scrolled'], isTrue);
    });

    test('a walk whose every landing is built by the press itself is inconclusive, and red', () async {
      final driver = WalkDriver(appearAfterPress: true);
      final result = await _runWalk('walk: {direction: right, steps: 2, timeout: 5000, settle: 0}', driver, repoRoot);

      expect(result.passed, isFalse);
      expect(result.failureMessage, contains('judged nothing'));
    });
  });
}
