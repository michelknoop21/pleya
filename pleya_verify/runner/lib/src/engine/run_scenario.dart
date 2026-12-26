import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../driver/instance_discovery.dart';
import '../driver/verification_driver.dart';
import '../fixture/fixture_server_handle.dart';
import '../focus_walk.dart';
import '../geometry.dart';
import '../redact.dart';
import '../transport/verify_client.dart';
import '../scenario/model.dart';
import '../scenario/remote_keys.dart';
import '../scenario/walk_args.dart';
import 'evidence_bundle.dart';
import 'geometry_assertions.dart';
import 'node_assertions.dart';
import 'render_stall.dart';
import 'screenshot_metadata.dart';

class ScenarioRunResult {
  final bool passed;
  final String? failureMessage;
  final Directory bundleDir;

  /// What a reader has to know about this run also when it passed: extra
  /// waiting, or a simulator that would not draw. Same text as in the report.
  final List<String> notices;

  const ScenarioRunResult({
    required this.passed,
    this.failureMessage,
    required this.bundleDir,
    this.notices = const [],
  });
}

/// Setup/step verbs whose dispatch needs a fixture server running —
/// [runScenario] only spawns one when a scenario actually uses one.
const Set<String> _fixtureVerbs = {'seed', 'sign_in', 'seed_seerr', 'fixture_mutate'};

bool _needsFixture(Scenario scenario) =>
    [...scenario.setup, ...scenario.steps].any((s) => _fixtureVerbs.contains(s.verb));

/// A second fixture server, for a scenario with two servers at once (unified,
/// DEC-192). Started only when a scenario names it, with its own server id so
/// the app sees two servers and not one twice.
const Set<String> _secondFixtureVerbs = {'seed_second', 'fixture_mutate_second'};

/// The server id the second fixture answers `/info` with.
const String secondFixtureServerId = 'srv-2';

bool _needsSecondFixture(Scenario scenario) => [
  ...scenario.setup,
  ...scenario.steps,
].any((s) => _secondFixtureVerbs.contains(s.verb) || jsonEncode(s.args).contains('{{fixture_second'));

/// Runs a validated [Scenario] against [driver] end to end, dispatching
/// `setup` then `steps` verbs in file order — there is no engine-injected
/// implicit launch: `install`/`launch` are explicit setup verbs a scenario
/// author sequences themselves, exactly as `reset_app` must precede
/// `launch` (it wipes app state a running app would just repersist) and
/// `sign_in` must follow it (it calls the app's own `/v1/signin`, which
/// does not exist before the app is up). Always collects final evidence
/// and tears down — even on failure — before writing the bundle to
/// `.build/pleya-verify/<run-id>/`.
Future<ScenarioRunResult> runScenario({
  required Scenario scenario,
  required String scenarioSource,
  required VerificationDriver driver,
  required Directory repoRoot,
  RenderStallPolicy renderStall = const RenderStallPolicy(),
  Map<String, String>? environment,
}) async {
  final runId = '${scenario.name.replaceAll('.', '-')}-${DateTime.now().millisecondsSinceEpoch}';
  final bundle = EvidenceBundle(Directory('${repoRoot.path}/.build/pleya-verify/$runId'));
  final stopwatch = Stopwatch()..start();
  final stepRecords = <Map<String, Object?>>[];
  var passed = true;
  String? failureMessage;
  // Two flags, deliberately. [launchAttempted] is set *before* `launch()`
  // and gates teardown: a `launch()` that throws (a health-check timeout, an
  // identity mismatch) has usually already started a process, and gating
  // `terminate()` on success leaves it running. That leftover process then
  // owns the automation port and answers a later run's health check
  // convincingly — the exact contamination traced by hand in Fase 10.
  // [launched] gates only the transport evidence, which genuinely needs a
  // live client.
  var launchAttempted = false;
  var launched = false;
  FixtureServerHandle? fixture;
  FixtureServerHandle? fixtureSecond;
  VerifyInstance? instance;
  String? snapshotHash;
  final stallProbe = _AppStallProbe(driver, bundle);
  ScenarioStep? timedOutStep;
  final notices = <String>[];
  final extraWait = ExtraWaitBudget(renderStall.maxExtraWait);
  var warmupLeft = renderStall.warmupLimit;

  // After every start, not only the first: a new process has a new connection
  // to the compiler service, and the wait of 26 December came after a
  // `restart`. One that has nothing to wait for takes a fraction of a second.
  Future<void> warmUp(ScenarioStep step, Map<String, Object?> record) async {
    final client = driver.client;
    if (client == null || !simulatorTargets.contains(driver.target)) return;
    if (warmupLeft <= Duration.zero) {
      stallProbe.log.add('render warm-up (${step.verb}, line ${step.line}): skipped, no time left for it');
      return;
    }
    final result = await warmUpRendering(client, renderStall, warmupLeft);
    warmupLeft -= Duration(milliseconds: result['ms']! as int);
    record['render_warmup'] = result;
    stallProbe.log.add('render warm-up (${step.verb}, line ${step.line}): ${jsonEncode(result)}');
    if (result['outcome'] == 'timed_out') {
      notices.add(
        'Render warm-up after `${step.verb}` (line ${step.line}) saw no frame within ${result['ms']} ms. '
        'The scenario went on.',
      );
    } else if (result['outcome'] == 'ready' && result['ms']! as int > renderStall.slowWarmup.inMilliseconds) {
      notices.add('Render warm-up after `${step.verb}` (line ${step.line}) took ${result['ms']} ms.');
    }
  }

  Object resolvePlaceholders(
    Object? value,
    FixtureServerHandle? fixture,
    String? setupCode, {
    Map<String, String> seededIds = const {},
  }) {
    if (value is String) {
      if (value == '{{fixture}}') {
        return fixture?.baseUrl ?? (throw StateError('"{{fixture}}" used but no fixture server is running'));
      }
      if (value == '{{fixture_jellyfin}}') {
        return fixture != null
            ? '${fixture.baseUrl}/jellyfin'
            : throw StateError('"{{fixture_jellyfin}}" used but no fixture server is running');
      }
      if (value == '{{fixture_second}}') {
        return fixtureSecond?.baseUrl ??
            (throw StateError('"{{fixture_second}}" used but no second fixture server is running'));
      }
      if (value == '{{fixture_seerr}}') {
        return fixture != null
            ? '${fixture.baseUrl}/seerr'
            : throw StateError('"{{fixture_seerr}}" used but no fixture server is running');
      }
      if (value == '{{fixture_tautulli}}') {
        return fixture != null
            ? '${fixture.baseUrl}/tautulli'
            : throw StateError('"{{fixture_tautulli}}" used but no fixture server is running');
      }
      if (value == '{{fixture_setup_code}}') {
        return setupCode ?? (throw StateError('"{{fixture_setup_code}}" used but no fixture server is running'));
      }
      // `{{fixture_id:season/testserie-s01}}` — fixture ids are truncated
      // sha256 hashes, so a scenario names the thing it means by the slug
      // the fixture seeded it under and the server hands back the id. See
      // `PleyaFakeServer.seededIds`.
      if (value.startsWith('{{fixture_id:') && value.endsWith('}}')) {
        final key = value.substring('{{fixture_id:'.length, value.length - 2);
        final id = seededIds[key];
        if (id == null) {
          throw StateError(
            '"$value" does not match anything the fixture seeded — known keys: ${seededIds.keys.join(', ')}',
          );
        }
        return id;
      }
      return value;
    }
    if (value is Map<String, Object?>) {
      return {
        for (final e in value.entries) e.key: resolvePlaceholders(e.value, fixture, setupCode, seededIds: seededIds),
      };
    }
    return value ?? '';
  }

  Future<void> runStep(ScenarioStep step) async {
    final record = <String, Object?>{'verb': step.verb, 'line': step.line};
    final resetWatch = step.verb == 'reset_app' ? (Stopwatch()..start()) : null;
    if (resetWatch != null) record['started_at_utc'] = DateTime.now().toUtc().toIso8601String();
    try {
      switch (step.verb) {
        case 'reset_app':
          await driver.installFresh();
        case 'install':
          // The build driver.build() already produced is the "install" —
          // nothing further is needed on a target with no simulator to
          // install onto.
          break;
        case 'restart':
          await driver.terminate();
          launchAttempted = true;
          await driver.launch();
          launched = true;
          await warmUp(step, record);
        case 'launch':
          launchAttempted = true;
          await driver.launch();
          launched = true;
          // Captured now, because terminate() clears it — the manifest has
          // to name the instance this run actually drove.
          instance = driver.instance;
          record['instance'] = instance?.toJson();
          await warmUp(step, record);
        case 'configure_view':
          final args = step.args as Map<String, Object?>;
          final width = (args['width'] as num?)?.toDouble();
          final height = (args['height'] as num?)?.toDouble();
          final orientation = args['orientation'] as String?;
          await driver.configureView(width: width, height: height, orientation: orientation);
          record['requested'] = {
            if (width != null) 'width': width,
            if (height != null) 'height': height,
            if (orientation != null) 'orientation': orientation,
          };
          record['viewport'] = await driver.viewport();
        case 'sign_in':
          final setupCode = fixture == null ? null : (await fixture.verifyState())['setupCode'] as String?;
          final args = resolvePlaceholders(step.args, fixture, setupCode) as Map<String, Object?>;
          final signinResult = await _requireClient(driver, 'sign_in').signin(
            baseUrl: args['base_url'] as String,
            username: args['username'] as String,
            password: args['password'] as String,
            setupCode: args['setup_code'] as String?,
            backend: args['backend'] as String?,
          );
          if (signinResult['ok'] != true) {
            throw StateError('sign_in failed: ${signinResult['error']} (full response: $signinResult)');
          }
        case 'seed_seerr':
          final args = resolvePlaceholders(step.args, fixture, null) as Map<String, Object?>;
          final seedResult = await _requireClient(
            driver,
            'seed_seerr',
          ).seedSeerr(baseUrl: args['base_url'] as String, apiKey: args['api_key'] as String);
          if (seedResult['ok'] != true) {
            throw StateError('seed_seerr failed: ${seedResult['error']} (full response: $seedResult)');
          }
        case 'seed_profile':
          final args = step.args;
          if (args is! Map<String, Object?> || args['name'] is! String) {
            throw ArgumentError('seed_profile needs a name: $args');
          }
          final client = _requireClient(driver, 'seed_profile');
          final watch = Stopwatch()..start();
          final profileResult = await client.seedProfile(
            displayName: args['name'] as String,
            pin: args['pin'] as String?,
          );
          record['answer_ms'] = watch.elapsedMilliseconds;
          if (watch.elapsed > client.timeout) {
            notices.add(
              '`seed_profile` (line ${step.line}) got its answer after ${watch.elapsedMilliseconds} ms. '
              'The app log says whether its main thread stood still.',
            );
          }
          if (profileResult['ok'] != true) {
            throw StateError('seed_profile failed: ${profileResult['error']} (full response: $profileResult)');
          }
        case 'seed':
          if (step.args case final String fixtureName) {
            await fixture!.seed(fixtureName);
          } else {
            throw ArgumentError('seed needs a fixture name: ${step.args}');
          }
        case 'fixture_mutate':
          if (fixture == null) {
            throw StateError('fixture_mutate needs a fixture server, but this scenario never starts one');
          }
          final raw = step.args;
          if (raw is! Map<String, Object?> || raw['op'] is! String) {
            throw ArgumentError('fixture_mutate needs an "op" field naming a /__verify/ route: $raw');
          }
          final args =
              resolvePlaceholders(raw, fixture, null, seededIds: await fixture.seededIds()) as Map<String, Object?>;
          final op = args.remove('op') as String;
          record['op'] = op;
          // A generic pass-through to the fixture's own control plane (see
          // `fixture.mutate`'s doc) — a future op is free to echo back
          // whatever the caller sent it, including a credential-shaped
          // field, and this record lands straight in `manifest.json`. Same
          // invariant as `record['error']` below: redact at the point data
          // enters the bundle, not by trusting every future op to be benign.
          record['result'] = redactJson(await fixture.mutate(op, args));
        case 'seed_second':
          if (step.args case final String fixtureName) {
            await fixtureSecond!.seed(fixtureName);
          } else {
            throw ArgumentError('seed_second needs a fixture name: ${step.args}');
          }
        case 'fixture_mutate_second':
          final second = fixtureSecond;
          if (second == null) {
            throw StateError('fixture_mutate_second needs a second fixture server, but none is running');
          }
          final raw = step.args;
          if (raw is! Map<String, Object?> || raw['op'] is! String) {
            throw ArgumentError('fixture_mutate_second needs an "op" field naming a /__verify/ route: $raw');
          }
          final args = Map<String, Object?>.from(
            resolvePlaceholders(raw, second, null, seededIds: await second.seededIds()) as Map<String, Object?>,
          );
          final op = args.remove('op') as String;
          record['op'] = op;
          record['result'] = redactJson(await second.mutate(op, args));
        case 'connections_seed':
          // A connection that exists before the scenario starts, without the
          // sign-in flow: `/v1/connections/seed`. The refresh token is a
          // fixture value and never reaches the bundle.
          final raw = step.args;
          if (raw is! Map<String, Object?>) {
            throw ArgumentError('connections_seed needs base_url, server_id, server_name, user_name, refresh_token');
          }
          final args = resolvePlaceholders(raw, fixture, null) as Map<String, Object?>;
          String need(String key) => args[key] is String && (args[key] as String).isNotEmpty
              ? args[key] as String
              : throw ArgumentError('connections_seed needs "$key"');
          final seeded = await _requireClient(driver, 'connections_seed').connectionsSeed(
            baseUrl: need('base_url'),
            serverId: need('server_id'),
            userId: args['user_id'] as String?,
            serverName: need('server_name'),
            userName: need('user_name'),
            refreshToken: need('refresh_token'),
          );
          if (seeded['ok'] != true) {
            throw StateError('connections_seed failed: ${redact('${seeded['error']}')}');
          }
          record['server_id'] = args['server_id'];
        case 'open':
          final screen = step.args;
          if (screen is! String) {
            throw ArgumentError('open needs a screen id: $screen');
          }
          final result = await _requireClient(driver, 'open').open(screen);
          if (result['ok'] != true) {
            throw StateError('open "$screen" failed: ${result['error']} (full response: $result)');
          }
        case 'wait_until':
          await _dispatchWaitUntil(step, driver, stallProbe, record, renderStall, extraWait, notices);
        case 'assert':
          // `{{fixture_id:kind/slug}}` is as legitimate inside an assert's
          // `state:`/binary-predicate values as it is inside `fixture_mutate`
          // — a scenario naming an item by the fixture's own seeded slug
          // rather than a hash it has no way to know. Resolved unconditionally
          // (a `{{fixture_id:...}}` in an assert step with no running fixture
          // throws the same clear error `fixture_mutate` already does).
          final resolvedArgs =
              resolvePlaceholders(
                    step.args,
                    fixture,
                    null,
                    seededIds: fixture == null ? const {} : await fixture.seededIds(),
                  )
                  as Map<String, Object?>;
          final (:geometry, :node) = await _dispatchAssert(resolvedArgs, driver);
          if (geometry.isNotEmpty) record['geometry'] = [for (final g in geometry) g.toJson()];
          if (node.isNotEmpty) record['state'] = [for (final n in node) n.toJson()];
        case 'assert_viewport':
          final args = step.args as Map<String, Object?>;
          final expected = args['orientation'] as String;
          final view = await driver.viewport();
          record['viewport'] = view;
          final width = view['width'];
          final height = view['height'];
          if (width is! num || height is! num) {
            throw StateError('assert_viewport cannot measure a live width and height: $view');
          }
          final actual = width > height
              ? 'landscape'
              : height > width
              ? 'portrait'
              : 'square';
          record['orientation'] = actual;
          if (actual != expected) {
            throw StateError('assert_viewport expected $expected but measured $actual ($width×$height logical)');
          }
        case 'overlay':
          // The diagnostic overlay draws ids and bounds *into the app's own
          // render tree*, so a screenshot taken while it is on shows what
          // the runner thinks it is measuring. Turn it on, capture, turn it
          // off — never leave it on across an assertion, because it changes
          // what is on screen.
          final raw = step.args;
          final overlayArgs = raw is Map<String, Object?> ? raw : {'enabled': raw == true};
          await _requireClient(driver, 'overlay').overlay(
            enabled: overlayArgs['enabled'] as bool?,
            showIds: overlayArgs['showIds'] as bool?,
            showBounds: overlayArgs['showBounds'] as bool?,
          );
        case 'snapshot':
          final name = step.args is String ? step.args as String : 'step-${step.line}';
          final bytes = await driver.screenshot();
          bundle.saveScreenshot(name, bytes);
          record['screenshot'] = '$name.png';
          // [C5]: every image in a bundle says where it came from. These are
          // always the platform compositor's own capture (screencapture,
          // simctl io) — never Flutter's `/v1/screenshot`, which is
          // diagnostic-only and would happily agree with a broken layout
          // because it renders from the same tree the layout came from.
          record['screenshot_source'] = 'platform-compositor';
          final viewport = await driver.viewport();
          record['viewport'] = viewport;
          final pixelSize = pngPixelSize(bytes);
          if (pixelSize != null) {
            record['screenshot_pixels'] = {'width': pixelSize.width, 'height': pixelSize.height};
          }
          // A screenshot answers "what does it look like"; the audit question
          // "where exactly does the content edge sit" needs numbers, and the
          // only ui_tree a bundle used to keep was the one at teardown. So a
          // snapshot now captures the measurable half of the same moment
          // under the same name: the tree the screenshot was taken of, plus
          // the viewport it was measured against. Additive — every existing
          // scenario gains the dump without changing what it asserts.
          bundle.saveUiTree(name, {'viewport': viewport, 'tree': await driver.uiTree()});
          record['ui_tree'] = '$name.json';
        case 'settle':
          // Bare `- settle` keeps the old fixed 500ms; `- settle: 3000` lets
          // a scenario wait out something with no automation-observable
          // signal of its own — e.g. IntroGate's ~2.8s cosmetic splash
          // overlay, which mounts *above* an already-ready screen rather
          // than gating it, so no `wait_until` can see it finish.
          await Future<void>.delayed(Duration(milliseconds: (step.args as int?) ?? 500));
        case 'walk':
          final walkRecord = await _dispatchWalk(step, driver, bundle);
          record.addAll(walkRecord);
        case 'press':
          final press = parsePressArgs(step.args);
          record['input_route'] = driver.inputRoute;
          record['key'] = press.key;
          if (press.hold != null) record['hold_ms'] = press.hold!.inMilliseconds;
          await _recordInput(driver, record, () => driver.press(press.key, hold: press.hold));
        case 'tap':
          record['input_route'] = driver.inputRoute;
          final args = step.args as Map<String, Object?>;
          final (x, y) = await _resolveTapPoint(args, driver);
          final holdMs = args['holdMs'] as int?;
          if (holdMs != null) record['hold_ms'] = holdMs;
          await driver.tap(x, y, hold: holdMs == null ? null : Duration(milliseconds: holdMs));
        case 'drag':
          record['input_route'] = driver.inputRoute;
          final args = step.args as Map<String, Object?>;
          final startX = (args['startX'] as num).toDouble();
          final startY = (args['startY'] as num).toDouble();
          final endX = (args['endX'] as num).toDouble();
          final endY = (args['endY'] as num).toDouble();
          final durationMs = args['durationMs'] as int;
          record['from'] = {'x': startX, 'y': startY};
          record['to'] = {'x': endX, 'y': endY};
          record['duration_ms'] = durationMs;
          await driver.drag(startX, startY, endX, endY, duration: Duration(milliseconds: durationMs));
        case 'type':
          record['input_route'] = driver.inputRoute;
          // `{{fixture}}`/`{{fixture_seerr}}` resolve here too: a scenario
          // typing a fixture URL into a settings field is the same need
          // `sign_in`'s `base_url` already has, just through the keyboard
          // instead of the control plane.
          final text = resolvePlaceholders(step.args, fixture, null) as String;
          await _recordInput(driver, record, () => driver.typeText(text));
        default:
          throw UnsupportedError('the run-scenario engine does not implement verb "${step.verb}" yet');
      }
      record['ok'] = true;
    } catch (e) {
      record['ok'] = false;
      // Redacted at the point it enters the bundle: an error string can
      // quote a request URL or an Authorization header, and manifest.json
      // plus report.md are files a developer pastes into an issue.
      record['error'] = redact('$e');
      rethrow;
    } finally {
      if (resetWatch != null) {
        record['duration_ms'] = resetWatch.elapsedMilliseconds;
        record['finished_at_utc'] = DateTime.now().toUtc().toIso8601String();
      }
      stepRecords.add(record);
    }
  }

  try {
    await driver.build();
    if (_needsFixture(scenario)) {
      fixture = await FixtureServerHandle.start(
        fixtureServerPackageDir: Directory('${repoRoot.path}/pleya_verify/fixture_server'),
      );
    }
    if (_needsSecondFixture(scenario)) {
      fixtureSecond = await FixtureServerHandle.start(
        fixtureServerPackageDir: Directory('${repoRoot.path}/pleya_verify/fixture_server'),
        serverId: secondFixtureServerId,
      );
    }
    for (final step in [...scenario.setup, ...scenario.steps]) {
      try {
        await runStep(step);
      } on VerifyClientTimeoutException {
        timedOutStep = step;
        rethrow;
      }
    }
  } catch (e) {
    passed = false;
    failureMessage = '$e';
  } finally {
    // Always written — even empty, and even if the app never launched (a
    // scenario can fail during build() itself) — per the plan's "volledige
    // bundel" requirement rather than a file silently missing.
    if (launched) {
      try {
        bundle.saveUiTree('final', await driver.uiTree());
      } catch (_) {
        bundle.saveUiTree('final', const {});
      }
      try {
        bundle.writeFocusTrace(await driver.focusLogSince(0));
      } catch (_) {
        bundle.writeFocusTrace(const []);
      }
      try {
        bundle.writeAppLog(await driver.logsSince(0));
      } catch (_) {
        bundle.writeAppLog(const []);
      }
    } else {
      bundle.saveUiTree('final', const {});
      bundle.writeFocusTrace(const []);
      bundle.writeAppLog(const []);
    }
    // A call that ran into the client's deadline outside a `wait_until` ended
    // the run. The silence is probably over by now, but the memory of the host
    // is not back yet. After the evidence above, so the sampling cannot spoil it.
    if (timedOutStep case final step?) stallProbe.start(step);
    // Before the teardown: the sample is of the process the scenario ran
    // against, and the bundle is not written while a diagnosis still is.
    await stallProbe.settle();
    // Also for a launch that failed: that is when it matters most.
    if (driver case final LaunchNoticing d) notices.insertAll(0, d.launchNotices);
    final conclusion = stallProbe.conclusion;
    if (conclusion != null) notices.add('Stall diagnosis: $conclusion.');
    if (extraWait.used && !(conclusion?.contains('compiler service') ?? false)) {
      notices.add(
        'No sample shows the Metal compiler service as the cause of the extra time. '
        'The app itself can have stopped the drawing.',
      );
    }
    if (launchAttempted) {
      try {
        await driver.terminate();
      } catch (e) {
        // Never let teardown overwrite the real failure — record it and
        // move on, but do record it: a terminate that fails is how a
        // leftover process survives into the next run. Redacted the same
        // way every other step's `error` field is (see `runStep`'s catch
        // clause) — a terminate failure can quote the same URLs/headers a
        // step failure can.
        stepRecords.add({'verb': 'terminate', 'ok': false, 'error': redact('$e')});
      }
    }
    if (fixtureSecond != null) {
      try {
        bundle.writeFixtureRequests(await fixtureSecond.requestsSince(0), name: 'requests-second');
      } catch (_) {
        bundle.writeFixtureRequests(const [], name: 'requests-second');
      }
      await fixtureSecond.stop();
    }
    if (fixture != null) {
      try {
        final state = await fixture.verifyState();
        snapshotHash = state['snapshotHash'] as String?;
        bundle.writeFixtureRequests(await fixture.requestsSince(0));
      } catch (_) {
        bundle.writeFixtureRequests(const []);
      }
      await fixture.stop();
    } else {
      bundle.writeFixtureRequests(const []);
    }
  }

  stopwatch.stop();

  final manifest = <String, Object?>{
    'run_id': runId,
    'git_commit': await _gitCommit(repoRoot),
    'dirty': await _gitDirty(repoRoot),
    'target': driver.target,
    'device': driver.deviceDescriptor,
    'os': Platform.operatingSystemVersion,
    'scenario_hash': sha256.convert(utf8.encode(scenarioSource)).toString(),
    'snapshot_hash': snapshotHash,
    // Which app instance produced this evidence, and how it was identified.
    // Without it a bundle cannot answer "was this really the app you
    // launched?" — see instance_discovery.dart.
    'instance': instance?.toJson(),
    'result': passed ? 'PASS' : 'FAILED',
    'duration_ms': stopwatch.elapsedMilliseconds,
    if (failureMessage != null) 'failure_message': redact(failureMessage),
    if (notices.isNotEmpty) 'notices': [for (final n in notices) redact(n)],
    'steps': stepRecords,
  };
  bundle.writeManifest(manifest);
  bundle.writeReport(_buildReport(scenario, manifest));
  bundle.writeResolvedScenario(scenarioSource);
  bundle.writeDriverLog([
    ...driver.driverLog,
    ...stallProbe.log,
    if (fixture != null) ...fixture.diagnostics.map((event) => '[fixture-diagnostic] ${jsonEncode(event)}'),
  ]);

  appendJobSummary(
    (environment ?? Platform.environment)['GITHUB_STEP_SUMMARY'],
    scenario.name,
    passed ? 'PASS' : 'FAILED',
    notices,
  );
  return ScenarioRunResult(
    passed: passed,
    failureMessage: failureMessage,
    bundleDir: bundle.dir,
    notices: List.unmodifiable(notices),
  );
}

/// Walks [step]'s direction, judging every hop in the frame the press was
/// issued in.
///
/// Two facts from the exploration shape this. Rects move under the press being
/// judged — a rail scrolls the moment focus enters it — so the *pre* frame is
/// the only honest one to measure against, and the landing has to be found
/// back in it by `node` number rather than by geometry. And a `discovered`
/// node has no identity of its own beyond that number, which is why
/// `AutomationRegistry` hands one out at all.
///
/// Fails fast: the first red hop throws with the source, the landing and every
/// passed-over candidate named, because a walk that carried on would measure
/// its remaining hops from a position the app should never have been in.
Future<Map<String, Object?>> _dispatchWalk(ScenarioStep step, VerificationDriver driver, EvidenceBundle bundle) async {
  final walk = parseWalkArgs(step.args);
  final direction = WalkDirection.parse(walk.direction)!;
  final allow = walk.allow.toSet();
  final name = 'walk-${step.line}';
  final deadline = DateTime.now().add(walk.timeout);

  final hops = <Map<String, Object?>>[];
  var stop = 'steps';
  var inconclusive = 0;

  Never failHop(String message, Map<String, Object?> hop) {
    hops.add(hop);
    bundle.saveWalk(name, {'direction': walk.direction, 'stop': 'failed', 'hops': hops});
    throw StateError(message);
  }

  for (var k = 1; k <= walk.steps; k++) {
    if (DateTime.now().isAfter(deadline)) {
      failHop('walk timed out after ${walk.timeout.inMilliseconds}ms at hop $k', {'hop': k, 'kind': 'timeout'});
    }

    final preTree = await driver.uiTree();
    final preViewportRaw = await driver.viewport();
    final preCandidates = walkCandidatesFrom(preTree);
    final preFocus = await driver.focus();
    final from = locateFocus(preFocus, preCandidates);
    final hop = <String, Object?>{'hop': k, 'direction': walk.direction};

    if (from == null) {
      failHop('walk hop $k has nothing focused to start from — the app has no primary focus', hop);
    }
    hop['from'] = from.toJson();

    await _recordInput(driver, hop, () => driver.press(direction.name));
    if (walk.settle > Duration.zero) await Future<void>.delayed(walk.settle);

    final postFocus = await driver.focus();
    final postTree = await driver.uiTree();
    final postCandidates = walkCandidatesFrom(postTree);
    final landed = locateFocus(postFocus, postCandidates);
    hop['to'] = landed?.toJson();

    // Every hop keeps the frame it was judged in, so a verdict can be
    // re-derived offline from the bundle alone.
    bundle.saveUiTree('$name-hop-$k', {
      'viewport': preViewportRaw,
      'pre': preTree,
      'focus_before': preFocus,
      'focus_after': postFocus,
    });

    if (landed == null || _sameNode(from, landed)) {
      // "A walk that does not move proves nothing" — but only on the first
      // hop. After a hop that did move, standing still is the edge of the
      // surface, which is an answer.
      hop['kind'] = 'edge';
      hop['message'] = 'the focus did not move';
      if (k == 1) {
        failHop('walk hop 1 did not move the focus, so this walk proves nothing', hop);
      }
      if (walk.stopAt != null) {
        failHop("walk reached the edge at hop $k without ever focusing '${walk.stopAt}'", hop);
      }
      if (walk.expect.isNotEmpty) {
        failHop('walk reached the edge at hop $k, but expect names ${walk.expect.length} landings', hop);
      }
      hops.add(hop);
      stop = 'edge';
      break;
    }

    final expectedId = walk.expect.length >= k ? walk.expect[k - 1] : null;
    if (expectedId != null && landed.id != expectedId) {
      hop['kind'] = 'expectMismatch';
      hop['message'] = "hop $k was expected to land on '$expectedId' and landed on ${landed.describe}";
      failHop(hop['message']! as String, hop);
    }

    // The landing, back in the frame the press was issued in. Absent means the
    // node was built by the scroll this press caused.
    final toInPre = _matchInPre(preCandidates, landed);
    if (toInPre != null &&
        ((landed.rect.left - toInPre.rect.left).abs() > 0.5 || (landed.rect.top - toInPre.rect.top).abs() > 0.5)) {
      // The landing moved under the press that reached it — a rail scrolling
      // itself into place. Worth recording next to the verdict, because it is
      // the reason the judgement is made in the pre-frame at all.
      hop['scrolled'] = true;
    }

    final viewport = _viewportRect(preViewportRaw, preTree);
    final verdict = judgeHop(
      from: from,
      to: toInPre,
      direction: direction,
      candidates: preCandidates,
      viewport: viewport,
      allow: allow,
      expected: expectedId != null,
    );
    hop['kind'] = verdict.kind.name;
    hop['message'] = verdict.message;
    if (verdict.passedOver.isNotEmpty) {
      hop['passedOver'] = [for (final n in verdict.passedOver) n.toJson()];
    }

    switch (verdict.kind) {
      case HopVerdictKind.inconclusive:
        inconclusive++;
      case HopVerdictKind.ok:
        break;
      case HopVerdictKind.skipped:
      case HopVerdictKind.notForward:
        bundle.saveUiTree('$name-hop-$k-post', postTree);
        try {
          bundle.saveScreenshot('$name-hop-$k', await driver.screenshot());
        } catch (_) {
          // A missing screenshot must not replace the real failure.
        }
        failHop(verdict.message, hop);
    }

    hops.add(hop);

    if (walk.stopAt != null && landed.id == walk.stopAt) {
      stop = 'stopAt';
      break;
    }
  }

  if (hops.isNotEmpty && inconclusive == hops.length) {
    bundle.saveWalk(name, {'direction': walk.direction, 'stop': 'failed', 'hops': hops});
    throw StateError(
      'every hop of this walk landed on a node that did not exist in the frame its press was issued in, so the '
      'walk judged nothing — raise `settle`, or walk a surface that does not rebuild under the press',
    );
  }
  if (walk.stopAt != null && stop != 'stopAt') {
    bundle.saveWalk(name, {'direction': walk.direction, 'stop': 'failed', 'hops': hops});
    throw StateError("walk finished its ${walk.steps} steps without ever focusing '${walk.stopAt}'");
  }

  final record = {'direction': walk.direction, 'stop': stop, 'hops': hops};
  bundle.saveWalk(name, record);
  return {'walk': '$name.json', 'stop': stop, 'hops': hops};
}

/// Two measurements of the same focusable. By number when both have one; a
/// rect otherwise, which is all a node with no `FocusNode` of its own leaves.
bool _sameNode(WalkNode a, WalkNode b) {
  if (a.node != null && b.node != null) return a.node == b.node;
  if (a.id != null && a.id == b.id) return true;
  return (a.rect.left - b.rect.left).abs() < 0.5 && (a.rect.top - b.rect.top).abs() < 0.5;
}

/// The landing as it stood *before* the press, or null when it was not there.
WalkNode? _matchInPre(List<WalkNode> preCandidates, WalkNode landed) {
  for (final c in preCandidates) {
    if (_sameNode(c, landed)) return c;
  }
  return null;
}

/// `/v1/viewport` as a rect in the same root space `/v1/ui_tree` reports
/// bounds in. Falls back to the union of everything measurable when the app
/// cannot answer, so a walk still runs on a target whose viewport endpoint is
/// unavailable rather than silently treating every candidate as offscreen.
GeoRect _viewportRect(Map<String, Object?> raw, Map<String, Object?> tree) {
  final width = raw['width'];
  final height = raw['height'];
  if (width is num && height is num) {
    return GeoRect(left: 0, top: 0, width: width.toDouble(), height: height.toDouble());
  }
  var right = 0.0;
  var bottom = 0.0;
  for (final node in walkCandidatesFrom(tree)) {
    if (node.rect.right > right) right = node.rect.right;
    if (node.rect.bottom > bottom) bottom = node.rect.bottom;
  }
  return GeoRect(left: 0, top: 0, width: right, height: bottom);
}

/// `tap`'s two ways to say where: `{x, y}` in raw viewport points, or
/// `{id}` naming an automation id whose centre is looked up in the live
/// `GET /v1/ui_tree`: the same call and the same [rectForNode] parser
/// `assert`'s geometry predicates already use, applied at a second call
/// site rather than duplicated.
///
/// `{id}` exists because a fixed `{x, y}` on a pushed screen (no tab, so
/// `open` cannot reach it) is exactly the coordinate brittleness
/// `ios.landing.northstar`'s own comment on `open` rejects for a bar slot: a
/// layout change would silently break the tap without touching the
/// scenario, and there is no automation capability being invented here,
/// only an existing lookup reused.
Future<(double, double)> _resolveTapPoint(Map<String, Object?> args, VerificationDriver driver) async {
  if (args['id'] case final String id) {
    final rect = rectForNode(id, await driver.uiTree());
    return (rect.centerX, rect.centerY);
  }
  if (args case {'x': final num x, 'y': final num y}) {
    return (x.toDouble(), y.toDouble());
  }
  throw ArgumentError('tap needs either {id} or {x, y}: $args');
}

/// The transport client, or a message naming the verb that needed it.
/// `driver.client` is null until a successful `launch`, and a scenario that
/// forgets that step should read "sign_in needs a launched app", not a null
/// dereference from inside the engine.
VerifyClient _requireClient(VerificationDriver driver, String verb) {
  final client = driver.client;
  if (client == null) {
    throw StateError('$verb needs a launched app — add a `launch` step to this scenario\'s setup first');
  }
  return client;
}

/// Captures, once per scenario, what the app process is doing while it does
/// not answer: the driver's [AppStallDiagnosing.diagnoseAppStall] into
/// `stall-diagnosis.txt` of the bundle.
///
/// It is evidence and nothing else. It runs beside the scenario and no poll
/// and no step waits for it, so neither the timeout of the wait that asked for
/// it nor the moment a later step starts moves; it is not a poll and cannot
/// satisfy one; and a diagnosis that throws is a line in the driver log, not a
/// verdict. Only the end of the run waits for it ([settle], before the app is
/// terminated), by at most the ceilings of the driver's commands.
///
/// What it does cost: the app is being sampled while the steps after the wait
/// run. `sample` stops the process briefly for each sample and its analysis
/// uses CPU on the host, in a run where the app already failed to answer for
/// ten seconds. How much that slows a recovering app is not measured.
class _AppStallProbe {
  _AppStallProbe(this._driver, this._bundle);

  final VerificationDriver _driver;
  final EvidenceBundle _bundle;
  Future<void>? _running;

  /// Lines for `driver.log`: what was captured, or why nothing was.
  final List<String> log = [];

  /// The conclusion the driver drew from the sample, when there was one.
  String? conclusion;

  /// Starts the one diagnosis of this scenario; a later call does nothing.
  void start(ScenarioStep step) {
    if (_running != null) return;
    final Object driver = _driver;
    if (driver is! AppStallDiagnosing) {
      log.add('stall diagnosis: not available for target ${_driver.target} (${step.verb}, line ${step.line})');
      _running = Future<void>.value();
      return;
    }
    _running = () async {
      final watch = Stopwatch()..start();
      try {
        final text = await driver.diagnoseAppStall();
        _bundle.writeStallDiagnosis(text);
        conclusion = RegExp(r'^conclusion: (.+)$', multiLine: true).firstMatch(text)?.group(1);
        log.add(
          'stall diagnosis: written to stall-diagnosis.txt in ${watch.elapsedMilliseconds} ms '
          '(${step.verb}, line ${step.line})',
        );
      } catch (e) {
        log.add('stall diagnosis: failed and ignored after ${watch.elapsedMilliseconds} ms: ${redact('$e')}');
      }
    }();
  }

  /// Completes when a started diagnosis has finished. Never throws.
  Future<void> settle() async => _running;
}

/// Ceiling for the one `/v1/health` call that reads the app's frame stats.
/// Shorter than the client's own: it is asked beside a wait and after one
/// that already failed, and an app that does not answer it is exactly the
/// case the stall diagnosis covers.
const Duration _frameStatsTimeout = Duration(seconds: 3);

/// The `frames` field of the app's `/v1/health`, or null when there is none
/// to be had: no launched app, an app from before the field existed, a call
/// that failed or did not answer in time. Never throws, and null is never a
/// verdict.
Future<Map<String, Object?>?> _appFrameStats(VerificationDriver driver) async {
  try {
    final client = driver.client;
    if (client == null) return null;
    final health = await client.health().timeout(_frameStatsTimeout);
    final frames = health['frames'];
    return frames is Map ? frames.cast<String, Object?>() : null;
  } catch (_) {
    return null;
  }
}

/// Whether the app wanted to draw and did not: no frame built between the two
/// readings while a frame was scheduled, or while the platform had frames
/// switched off. An idle app that needs no frame also builds none; that is
/// not standing still, so the count alone does not decide.
bool framesStoodStill(Map<String, Object?>? start, Map<String, Object?>? end) {
  if (start == null || end == null) return false;
  final before = start['built'];
  final after = end['built'];
  if (before is! int || after is! int || after != before) return false;
  return end['hasScheduledFrame'] == true || end['framesEnabled'] == false;
}

/// The frame stats at the start and the end of a failed wait, as the tail of
/// its failure message. Empty when neither reading exists, so a run against
/// an app without the field reads as it always did.
String describeFrameStats(Map<String, Object?>? start, Map<String, Object?>? end) {
  if (start == null && end == null) return '';
  String pair(String key) => '${start == null ? 'n/a' : start[key]} -> ${end == null ? 'n/a' : end[key]}';
  return ' [app frames: built ${pair('built')}, rasterized ${pair('rasterized')}, '
      'lifecycle ${pair('lifecycleState')}, framesEnabled ${pair('framesEnabled')}, '
      'hasScheduledFrame ${pair('hasScheduledFrame')}]';
}

Future<void> _dispatchWaitUntil(
  ScenarioStep step,
  VerificationDriver driver,
  _AppStallProbe stallProbe,
  Map<String, Object?> record,
  RenderStallPolicy policy,
  ExtraWaitBudget budget,
  List<String> notices,
) async {
  final args = step.args as Map<String, Object?>;
  final timeoutMs = (args['timeout'] as num).toInt();
  String? lastMismatch;

  Future<bool> predicate() async {
    if (args['focused'] case final String id) return (await _focusedIds(driver)).contains(id);
    if (args['id'] case final String id) {
      if (!await _idReady(driver, id)) return false;
      if (!args.containsKey('state')) return true;
      final state = args['state'];
      if (state is! Map || state.isEmpty) throw ArgumentError('wait_until state must be a non-empty map: $args');
      // Same check as `assert: {id, state}`; a node without that state yet
      // keeps the wait going, and the timeout names the last mismatch.
      try {
        final results = evaluateNodeAssertions({'id': id, 'state': state}, uiTree: await driver.uiTree());
        lastMismatch = results.where((r) => !r.ok).map((r) => r.message).firstOrNull;
        return lastMismatch == null;
      } on NodeAssertionException catch (e) {
        lastMismatch = e.message;
        return false;
      }
    }
    if (args['event'] case final String eventName) {
      final events = await driver.eventsSince(0);
      return events.any((e) => e['name'] == eventName);
    }
    throw ArgumentError('wait_until needs a "focused", "id" or "event" field: $args');
  }

  // How long the app did not answer at all during this step: from the start
  // of the first poll that ran into the client's deadline until the next poll
  // that got an answer. Measured so a real stall stays visible in the manifest
  // and the driver log, also in a run that went on to pass.
  final clock = Stopwatch()..start();
  int? silentSinceMs;
  var silenceMs = 0;

  // Whether the app draws. Read beside the polls, one reading at a time: no
  // poll and no passing wait ever waits for it.
  final frames = RenderStallTracker(policy.minStill);
  var lastReadAt = Duration.zero;
  Future<void>? reading;
  Future<Map<String, Object?>?> readFrames() async {
    lastReadAt = clock.elapsed;
    final stats = await _appFrameStats(driver);
    final quick = clock.elapsed - lastReadAt <= policy.maxAnswer;
    frames.add(clock.elapsed, quick ? stats : null);
    return stats;
  }

  final framesAtStart = readFrames();
  reading = framesAtStart.whenComplete(() => reading = null);

  // The clock at the moment this wait went past its own timeout, when it was
  // allowed to: only for an app that answers, wants a frame and draws none.
  Duration? extraFrom;
  Duration? extraUntil;
  var extraPassed = false;
  Map<String, Object?>? framesAfter;

  // True while the wait still has time. At its own deadline it looks once
  // whether the app stands still; past it, the wait gets back the time in which
  // nothing was drawn and no more than what is left for the scenario. So a wait
  // on an app that draws again ends, right or wrong.
  Future<bool> hasTime() async {
    final from = extraFrom;
    if (from == null) {
      if (clock.elapsedMilliseconds < timeoutMs) return true;
      await reading;
      framesAfter = await readFrames();
      if (!simulatorTargets.contains(driver.target)) return false;
      if (silentSinceMs != null || !frames.stalled || budget.left <= Duration.zero) return false;
      extraFrom = clock.elapsed;
      // Now, while it stands still, and not after the wait.
      stallProbe.start(step);
      return true;
    }
    final extra = clock.elapsed - from;
    return silentSinceMs == null && extra < budget.left && (frames.stalled || extra < frames.total);
  }

  try {
    while (await hasTime()) {
      if (reading == null && clock.elapsed - lastReadAt >= policy.sampleEvery) {
        reading = readFrames().whenComplete(() => reading = null);
      }
      // One poll that outlives the client's own deadline is a stalled app on
      // a starved simulator (CI, 16 Oct: 130 s `simctl launch`, 37 s between
      // two app log lines), not an answer. It counts as "not yet", so the step
      // keeps the rest of its own timeout; a stall that lasts past it fails
      // below with the stall named.
      final pollStartedMs = clock.elapsedMilliseconds;
      try {
        final from = extraFrom;
        final ready = from == null
            ? await predicate()
            : await predicate().timeout(budget.left - (clock.elapsed - from), onTimeout: () => false);
        if (silentSinceMs != null) {
          silenceMs += clock.elapsedMilliseconds - silentSinceMs;
          silentSinceMs = null;
        }
        if (ready) {
          extraPassed = extraFrom != null;
          extraUntil = clock.elapsed;
          return;
        }
      } on VerifyClientTimeoutException catch (e) {
        lastMismatch = e.toString();
        silentSinceMs ??= pollStartedMs;
        stallProbe.start(step);
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    // The wait has failed; what follows only describes the failure. Did the
    // app draw anything while the runner waited? An app that answers every
    // poll and draws no frame looks like a slow screen in every other field.
    final framesBefore = await framesAtStart;
    if (extraFrom != null) {
      extraUntil = clock.elapsed;
      framesAfter = await readFrames();
    }
    if (framesBefore != null || framesAfter != null) {
      record['app_frames'] = {'start': framesBefore, 'end': framesAfter};
    }
    if (framesStoodStill(framesBefore, framesAfter)) stallProbe.start(step);
    throw StateError(
      'wait_until timed out after ${timeoutMs}ms${extraFrom == null ? '' : ' and ${(extraUntil! - extraFrom!).inMilliseconds}ms extra'}: '
      '$args${lastMismatch == null ? '' : ' (last: $lastMismatch)'}'
      '${describeFrameStats(framesBefore, framesAfter)}',
    );
  } finally {
    if (extraFrom case final from?) {
      final extra = (extraUntil ?? clock.elapsed) - from;
      budget.spend(extra);
      record['render_stall'] = {
        'extra_ms': extra.inMilliseconds,
        'stalled_ms': frames.total.inMilliseconds,
        'recovered': extraPassed,
      };
      final notice =
          '`wait_until` (line ${step.line}) waited ${extra.inMilliseconds} ms past its timeout of $timeoutMs ms, because '
          'the app answered but drew no frame while one was scheduled. '
          '${extraPassed ? 'It passed in that extra time.' : 'It failed anyway.'}';
      notices.add(notice);
      stallProbe.log.add(notice);
    }
    final stillSilent = silentSinceMs != null;
    if (silentSinceMs != null) {
      silenceMs += clock.elapsedMilliseconds - silentSinceMs;
    }
    if (silenceMs > 0 || stillSilent) {
      record['app_silence_ms'] = silenceMs;
      record['app_silence_ended'] = !stillSilent;
      stallProbe.log.add(
        'wait_until (line ${step.line}): the app did not answer for $silenceMs ms'
        '${stillSilent ? ' and was still silent when the step ended' : ''}',
      );
    }
  }
}

/// Presence first, then any geometry and/or `state`/`focused` predicates the
/// step carries. Returns the evaluated verdicts so the caller can record
/// them — including the passing ones, because "the hero is 12px inside the
/// viewport" is the measurement a later regression gets compared against.
///
/// A failing verdict throws with every measured value in the message: the
/// point of `GeometryVerdict`/`NodeAssertionResult` is that a red run
/// explains itself without anyone re-deriving the measurement by hand.
Future<({List<GeometryAssertionResult> geometry, List<NodeAssertionResult> node})> _dispatchAssert(
  Map<String, Object?> args,
  VerificationDriver driver,
) async {
  final id = args['id'] as String;
  // `present: false` is the one negative claim: the node must not be in the
  // tree. It stands alone (the validator rejects it next to any predicate),
  // because nothing can be measured on a node that is not there.
  if (args['present'] == false) {
    if (await _idReady(driver, id)) throw StateError('assert failed: "$id" is present, expected absent');
    return (geometry: const <GeometryAssertionResult>[], node: const <NodeAssertionResult>[]);
  }
  if (!await _idReady(driver, id)) {
    throw StateError('assert failed: "$id" is not ready/present');
  }

  final hasGeometry = args.keys.any(geometryPredicates.contains);
  final hasNode = args.keys.any(nodeFieldPredicates.contains);
  if (!hasGeometry && !hasNode)
    return (geometry: const <GeometryAssertionResult>[], node: const <NodeAssertionResult>[]);

  // One fetch of each, shared by every predicate on this step: predicates
  // measured against different frames would not be comparable.
  final uiTree = await driver.uiTree();
  final geometry = hasGeometry
      ? evaluateGeometryAssertions(args, uiTree: uiTree, viewport: await driver.viewport())
      : const <GeometryAssertionResult>[];
  final node = hasNode ? evaluateNodeAssertions(args, uiTree: uiTree) : const <NodeAssertionResult>[];

  final failures = <String>[
    for (final r in geometry.where((r) => !r.verdict.ok))
      '${r.predicate}(${r.subjectId}${r.otherId == null ? '' : ', ${r.otherId}'}): ${r.verdict.message}',
    for (final r in node.where((r) => !r.ok))
      '${r.predicate}(${r.subjectId}${r.key == null ? '' : '.${r.key}'}): ${r.message}',
  ];
  if (failures.isNotEmpty) {
    throw StateError('assert failed: ${failures.join('; ')}');
  }
  return (geometry: geometry, node: node);
}

/// Which declared automation ids currently report `focused: true`.
///
/// `/v1/focus` answers with a `FocusNode.debugLabel`, not an id, so it can
/// say "something is focused" but not *what* in the vocabulary a scenario is
/// written in. `/v1/ui_tree`'s declared list carries both, so focus identity
/// comes from there. Plural because a duplicate id or a nested focus scope
/// can legitimately produce more than one, and collapsing that to a single
/// value would hide exactly the "two focus authorities" defect this round is
/// looking for.
Future<List<String>> _focusedIds(VerificationDriver driver) async {
  final tree = await driver.uiTree();
  final declared = (tree['declared'] as List?)?.cast<Map<String, Object?>>() ?? const [];
  return [
    for (final n in declared)
      if (n['focused'] == true) n['id'] as String,
  ];
}

/// One observation of everything an input could plausibly have changed.
Future<Map<String, Object?>> _observe(VerificationDriver driver) async {
  Future<T?> attempt<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  final screens = await attempt(driver.screensSnapshot);
  return {
    'focused_ids': await attempt(() => _focusedIds(driver)) ?? const <String>[],
    'focus': await attempt(driver.focus),
    'screens': [
      for (final s in screens ?? const <Map<String, Object?>>[])
        if (s['ready'] == true) s['id'],
    ],
    'route': await attempt(driver.route),
  };
}

/// Dispatches an input and records **what changed in the app because of
/// it** — the only evidence that distinguishes a working remote from a
/// driver call that returned zero while the app ignored it. A step that
/// merely says `press: down` and `ok: true` proves the process exited
/// cleanly, nothing more.
///
/// The wait after the input is bounded and *early-returning*, not a sleep:
/// it polls the same observation the record is built from and returns the
/// moment focus, the ready-screen set or the route differs from before, so
/// a responsive app costs one poll interval rather than the whole window.
/// When nothing changes it costs the full window and records
/// `changed: false` — which is a finding, not a timeout.
Future<void> _recordInput(
  VerificationDriver driver,
  Map<String, Object?> record,
  Future<void> Function() input, {
  Duration window = const Duration(milliseconds: 1500),
  Duration pollInterval = const Duration(milliseconds: 100),
}) async {
  final before = await _observe(driver);
  final eventSeqBefore = await _currentEventSeq(driver);
  record['before'] = before;

  await input();

  final deadline = DateTime.now().add(window);
  var after = await _observe(driver);
  while (DateTime.now().isBefore(deadline) && _sameObservation(before, after)) {
    await Future<void>.delayed(pollInterval);
    after = await _observe(driver);
  }

  record['after'] = after;
  record['changed'] = !_sameObservation(before, after);
  record['events'] = [
    for (final e in await driver.eventsSince(eventSeqBefore)) {'name': e['name'], 'data': e['data']},
  ];
}

Future<int> _currentEventSeq(VerificationDriver driver) async {
  try {
    final events = await driver.eventsSince(0);
    if (events.isEmpty) return 0;
    return (events.last['seq'] as num).toInt();
  } catch (_) {
    return 0;
  }
}

/// Two observations are "the same" only when nothing a viewer could see has
/// moved.
///
/// `focused_ids` alone is not enough, and the gap showed up in real evidence:
/// walking the action bar inside Logs en diagnose moved the ring from one
/// button to the next while every declared id stayed unfocused, because those
/// buttons carry no automation id. The record said `changed: false` about a
/// press that plainly did something. `/v1/focus`'s label and rect answer for
/// everything that has no id of its own, which is most of the app.
bool _sameObservation(Map<String, Object?> a, Map<String, Object?> b) =>
    jsonEncode(a['focused_ids']) == jsonEncode(b['focused_ids']) &&
    jsonEncode(a['screens']) == jsonEncode(b['screens']) &&
    jsonEncode(a['route']) == jsonEncode(b['route']) &&
    jsonEncode(_focusIdentity(a['focus'])) == jsonEncode(_focusIdentity(b['focus']));

/// The parts of `/v1/focus` that say *which* thing is focused. `_statusCode`
/// and anything else the transport adds are deliberately not part of it.
Map<String, Object?>? _focusIdentity(Object? focus) {
  if (focus is! Map<String, Object?>) return null;
  return {'label': focus['label'], 'focused': focus['focused'], 'bounds': focus['bounds']};
}

/// `screen.*` ids are checked against `/v1/screens` (readiness); anything
/// else against `/v1/ui_tree`'s declared nodes (mere presence — a
/// `FocusableWrapper`/`AutomationNode` id has no independent "ready" state
/// of its own the way an `AutomationScreen` does).
Future<bool> _idReady(VerificationDriver driver, String id) async {
  if (id.startsWith('screen.')) {
    final screens = await driver.screensSnapshot();
    return screens.any((s) => s['id'] == id && s['ready'] == true);
  }
  final tree = await driver.uiTree();
  final declared = (tree['declared'] as List).cast<Map<String, Object?>>();
  return declared.any((n) => n['id'] == id);
}

String _buildReport(Scenario scenario, Map<String, Object?> manifest) {
  final buffer = StringBuffer()
    ..writeln('# ${scenario.name}')
    ..writeln()
    ..writeln('- target: ${scenario.target}')
    ..writeln('- result: **${manifest['result']}**')
    ..writeln('- duration: ${manifest['duration_ms']}ms')
    ..writeln('- git commit: ${manifest['git_commit']} (dirty: ${manifest['dirty']})')
    ..writeln();
  if (manifest['failure_message'] != null) {
    buffer
      ..writeln('## Failure')
      ..writeln()
      ..writeln('```')
      ..writeln(manifest['failure_message'])
      ..writeln('```')
      ..writeln();
  }
  if (manifest['notices'] case final List<String> notices) {
    buffer
      ..writeln('## Read this first')
      ..writeln();
    for (final notice in notices) {
      buffer.writeln('- **$notice**');
    }
    buffer.writeln();
  }
  buffer.writeln('## Steps');
  for (final raw in manifest['steps'] as List<Map<String, Object?>>) {
    final ok = raw['ok'] == true ? 'PASS' : 'FAIL';
    buffer.writeln('- [$ok] `${raw['verb']}` (line ${raw['line']})${raw['error'] != null ? ' — ${raw['error']}' : ''}');
    // A walk's finding is per hop, and a report that only said PASS/FAIL for
    // the whole step would hide which press went wrong.
    for (final hop in (raw['hops'] as List?) ?? const []) {
      final h = hop as Map<String, Object?>;
      buffer.writeln('  - hop ${h['hop']}: ${h['kind']} — ${h['message']}');
    }
  }
  return buffer.toString();
}

Future<String?> _gitCommit(Directory repoRoot) async {
  final result = await Process.run('git', ['rev-parse', 'HEAD'], workingDirectory: repoRoot.path);
  if (result.exitCode != 0) return null;
  return (result.stdout as String).trim();
}

Future<bool> _gitDirty(Directory repoRoot) async {
  final result = await Process.run('git', ['status', '--porcelain'], workingDirectory: repoRoot.path);
  return (result.stdout as String).trim().isNotEmpty;
}
