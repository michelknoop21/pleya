import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../transport/verify_client.dart';
import 'instance_discovery.dart';
import 'screenshot_probe.dart';
import 'verification_driver.dart';
import 'app_stall_diagnosis.dart';
import 'bounded_process.dart';
import 'simulator_boot.dart';
import 'simulator_launch_queue.dart';
import 'ios_bundle_runpaths.dart';

/// Drives a local iOS-simulator build of Pleya via `xcrun simctl`.
///
/// **Bundle-id-rewrite trick, same as [MacosDriver] — proven necessary by
/// hand, not just assumed harmless.** The original reasoning here was that a
/// simulator device's on-disk container
/// (`~/Library/Developer/CoreSimulator/Devices/<udid>/data/…`) is isolated
/// by construction, so no rewrite would be needed. That reasoning missed a
/// second channel: `ios/Runner/Runner.entitlements` (and macOS's, and
/// tvOS's) all declare `com.apple.developer.ubiquity-kvstore-identifier` as
/// `$(TeamIdentifierPrefix)$(CFBundleIdentifier)` — a cross-device sync
/// identifier keyed by bundle id, not by device. Running the *real* bundle
/// id (`nl.michelknoop.pleya`) on a brand-new, never-before-used **tvOS**
/// simulator surfaced a real signed-in "applereview" Jellyfin session within
/// seconds of first launch, before any fixture sign-in ran — proven by hand
/// during Fase 10, not hypothetical. iOS shares the identical entitlement
/// pattern, so it gets the identical fix even though a Fase-9 run happened
/// not to observe contamination (most likely timing, not a structural
/// difference): [build] copies the compiled `.app`, rewrites
/// `CFBundleIdentifier` to [verifyBundleId], and re-signs ad hoc — the same
/// technique [MacosDriver] already validated.
///
/// **Pointer/key input goes through the transport**, unlike the tvOS driver
/// (Fase 10): iOS-sim has no HID-injection requirement equivalent to the
/// tvOS-invoerroute-invariant ([C2]) — a touch-driven target's own
/// `/v1/input/*` is a faithful enough stand-in for a tap. [screenshot] still
/// always goes through `simctl io … screenshot`, the [C5] authoritative
/// capture, never `/v1/screenshot`.
class IosSimulatorDriver implements VerificationDriver, AppStallDiagnosing, LaunchNoticing {
  final Directory repoRoot;
  final String verifyBundleId;

  /// Escape hatch only — see [MacosDriver.portOverride] and
  /// `instance_discovery.dart`. Leave null so [launch] discovers the port
  /// the app actually bound.
  final int? portOverride;

  /// Paired with [portOverride] — see `instance_discovery.dart`'s auth note.
  /// `/v1/*` now requires a bearer token unconditionally, so bypassing
  /// discovery via [portOverride] with no token would just trade "wrong
  /// instance" for "every request 401s". Leave both null for the normal
  /// path, which reads the real per-launch token out of `instance.json`.
  final String? tokenOverride;
  final void Function(String line)? onDriverLog;

  /// Overrides device auto-resolution — an already-booted iOS simulator, or
  /// (falling back) `PLEYA_VERIFY_IOS_UDID` env var. Mirrors
  /// `TVOS_SIM_UDID` in `scripts/tvos_sim.sh`.
  final String? deviceUdidOverride;

  /// Use the app of an earlier [build] when it is of this commit; build when it
  /// is not. Defaults to `PLEYA_VERIFY_REUSE_BUILD=1`.
  final bool reuseBuild;

  /// Runs the external tools. Only the tests pass another one.
  final Future<ProcessResult> Function(
    String executable,
    List<String> args, {
    String? workingDirectory,
    Duration timeout,
  })
  runProcess;

  String? _resolvedUdid;
  String? _resolvedDeviceName;
  String? _resolvedRuntime;
  final List<String> _driverLog = [];

  @override
  final List<String> launchNotices = [];
  VerifyClient? _client;
  VerifyInstance? _instance;

  IosSimulatorDriver({
    required this.repoRoot,
    this.verifyBundleId = 'nl.michelknoop.pleya.verify',
    this.portOverride,
    this.tokenOverride,
    this.onDriverLog,
    this.deviceUdidOverride,
    this.runProcess = runBounded,
    bool? reuseBuild,
  }) : reuseBuild = reuseBuild ?? Platform.environment['PLEYA_VERIFY_REUSE_BUILD'] == '1';

  @override
  VerifyInstance? get instance => _instance;

  @override
  String get target => 'ios-sim';

  @override
  Map<String, Object?> get deviceDescriptor {
    final name = _resolvedDeviceName ?? 'unresolved iOS simulator';
    return {
      'name': name,
      'id': _resolvedUdid,
      'class': name.startsWith('iPad') ? 'tablet' : 'phone',
      if (_resolvedRuntime != null) 'runtime': _resolvedRuntime,
    };
  }

  @override
  VerifyClient? get client => _client;

  @override
  String get inputRoute => 'transport';

  Directory get _sourceAppDir => Directory('${repoRoot.path}/build/ios/iphonesimulator/Runner.app');

  /// The isolated, re-signed copy this driver actually installs — kept
  /// outside any per-run evidence bundle so repeated runs reuse one build
  /// instead of copying+re-signing the `.app` every time.
  Directory get isolatedAppDir => Directory('${repoRoot.path}/.build/pleya-verify/ios-app/Runner.app');

  /// The commit [isolatedAppDir] was built from. Written as the last step of a
  /// build and removed before the next one, so an app without it is not whole.
  File get _buildCommitFile => File('${isolatedAppDir.parent.path}/build-commit');

  /// Whether the isolated app is a whole build of the commit that is checked out
  /// now. It does not see changes that were not committed.
  Future<bool> _isBuildOfThisCommit() async {
    if (!isolatedAppDir.existsSync()) return false;
    final built = _buildCommitFile.existsSync() ? _buildCommitFile.readAsStringSync().trim() : null;
    final wanted = await _gitCommit();
    if (built != null && built == wanted) return true;
    _log('not reusing ${isolatedAppDir.path}: built from ${built ?? 'an unknown commit'}, checked out is $wanted');
    return false;
  }

  void _log(String line) {
    _driverLog.add(line);
    onDriverLog?.call(line);
  }

  @override
  List<String> get driverLog => List.unmodifiable(_driverLog);

  @override
  Future<String> diagnoseAppStall() async {
    final pid = _instance?.pid;
    if (pid == null) throw StateError('no app process to diagnose: the instance announced no pid');
    return appStallDiagnosis(pid: pid, run: _run, log: _log);
  }

  @override
  Future<DriverDoctorReport> doctor() async {
    final checks = <String, Object?>{};

    final flutterVersion = await _run('flutter', ['--version']);
    checks['flutter'] = flutterVersion.exitCode == 0;

    final xcodebuild = await _run('xcodebuild', ['-version']);
    checks['xcodebuild'] = xcodebuild.exitCode == 0;

    checks['sourceAppBuilt'] = _sourceAppDir.existsSync();
    checks['isolatedAppReady'] = isolatedAppDir.existsSync();

    String? deviceError;
    try {
      checks['device'] = await _resolveDevice();
    } catch (e) {
      deviceError = '$e';
      checks['device'] = false;
    }

    final ready = deviceError == null && checks.values.every((v) => v == true || v is! bool);
    return DriverDoctorReport(ready: ready, checks: checks);
  }

  @override
  Future<void> build() async {
    if (reuseBuild && await _isBuildOfThisCommit()) {
      await _assertBundleId(File('${isolatedAppDir.path}/Info.plist'), expected: verifyBundleId);
      _log(
        'reusing the isolated iOS app built from ${_buildCommitFile.readAsStringSync().trim()}: ${isolatedAppDir.path}',
      );
      return;
    }
    if (_buildCommitFile.existsSync()) _buildCommitFile.deleteSync();
    // Resolve the simulator first: an ambiguous device choice should fail in
    // seconds, not after a build of up to [buildProcessTimeout].
    await _resolveDevice();
    // Buildmappen naar de externe SSD (no-op zonder SSD of op CI).
    final linkScript = File('${repoRoot.absolute.path}/scripts/link_build_dirs.sh');
    if (linkScript.existsSync()) await _run('bash', [linkScript.path]);
    _log('flutter build ios --simulator --debug --dart-define=PLEYA_VERIFY=true');
    final gitCommit = await _gitCommit();
    final result = await _run(
      'flutter',
      [
        'build',
        'ios',
        '--simulator',
        '--debug',
        '--dart-define=PLEYA_VERIFY=true',
        if (gitCommit != null) '--dart-define=GIT_COMMIT=$gitCommit',
        // The Big P rollout gate, passed through as tvos/scripts/xcode_appletv.sh does.
        if (Platform.environment['PLEYA_ASSISTANT_ENABLED'] == 'true') '--dart-define=PLEYA_ASSISTANT_ENABLED=true',
      ],
      workingDirectory: repoRoot.path,
      timeout: buildProcessTimeout,
    );
    _log(result.stdout.toString());
    if (result.exitCode != 0) {
      _log(result.stderr.toString());
      throw StateError('flutter build ios --simulator failed (exit ${result.exitCode})');
    }
    if (!_sourceAppDir.existsSync()) {
      throw StateError('flutter build ios --simulator reported success but ${_sourceAppDir.path} does not exist');
    }

    if (isolatedAppDir.existsSync()) {
      isolatedAppDir.deleteSync(recursive: true);
    }
    isolatedAppDir.parent.createSync(recursive: true);
    _log('copying ${_sourceAppDir.path} -> ${isolatedAppDir.path}');
    final copy = await _run('cp', ['-R', _sourceAppDir.path, isolatedAppDir.path]);
    if (copy.exitCode != 0) {
      throw StateError('cp of the app bundle failed (exit ${copy.exitCode}): ${copy.stderr}');
    }

    dropAppExtensions(isolatedAppDir);
    final infoPlist = File('${isolatedAppDir.path}/Info.plist');
    final rewrite = await _run('plutil', ['-replace', 'CFBundleIdentifier', '-string', verifyBundleId, infoPlist.path]);
    if (rewrite.exitCode != 0) {
      throw StateError(
        'rewriting CFBundleIdentifier failed (exit ${rewrite.exitCode}): ${rewrite.stderr} — '
        'without it the app runs under the real bundle id and inherits the iCloud-KVS-synced session '
        'this class\'s doc describes',
      );
    }
    await _assertBundleId(infoPlist, expected: verifyBundleId);

    // An iPad app that takes part in multitasking gets its orientation from the
    // device, so iOS ignores what the app asks for. configure_view needs that
    // request, and only this isolated copy gives the multitasking up.
    final fullScreen = await _run('plutil', ['-replace', 'UIRequiresFullScreen', '-bool', 'YES', infoPlist.path]);
    if (fullScreen.exitCode != 0) {
      throw StateError('marking the app full screen failed (exit ${fullScreen.exitCode}): ${fullScreen.stderr}');
    }

    await signIsolatedIosBundle(
      app: isolatedAppDir,
      packageFrameworks: Directory('${repoRoot.path}/build/ios/Debug-iphonesimulator/PackageFrameworks'),
      run: _run,
      log: _log,
    );
    if (gitCommit != null) _buildCommitFile.writeAsStringSync(gitCommit);
  }

  /// Reads the identifier back — a zero exit from `plutil -replace` says the
  /// command ran, not that the bundle carries the isolated identity, and that
  /// identity is the whole isolation guarantee.
  Future<void> _assertBundleId(File plist, {required String expected}) async {
    final read = await _run('plutil', ['-extract', 'CFBundleIdentifier', 'raw', plist.path]);
    final actual = (read.stdout as String).trim();
    if (read.exitCode != 0 || actual != expected) {
      throw StateError(
        '${plist.path} reports CFBundleIdentifier "$actual" after the rewrite, expected "$expected" — '
        'refusing to install, the isolation this driver depends on did not hold',
      );
    }
  }

  // Reinstalling an ad-hoc Verify copy is not a cold restart (same boundary as tvOS).
  bool _installed = false;

  @override
  Future<void> installFresh() async {
    final udid = await _resolveDevice();
    await _boot(udid);
    await uninstallApp(udid: udid, bundleId: verifyBundleId, run: _run, log: _log);
    _installed = false;
  }

  @override
  Future<void> launch({Duration timeout = simulatorHealthTimeout}) async {
    if (!isolatedAppDir.existsSync()) {
      throw StateError('${isolatedAppDir.path} does not exist — call build() first');
    }
    final udid = await _resolveDevice();
    await _boot(udid);

    if (!_installed) {
      _log('installing ${isolatedAppDir.path} on $udid');
      final install = await _run('xcrun', ['simctl', 'install', udid, isolatedAppDir.path]);
      if (install.exitCode != 0) {
        throw StateError('simctl install failed (exit ${install.exitCode}): ${install.stderr}');
      }
      _installed = true;
    } else {
      _log('relaunching $verifyBundleId on $udid (already installed this run)');
    }

    // Before the moment below: an announcement of this launch cannot be older.
    final queue = launchQueueNotice(await awaitLaunchQueue(udid: udid, run: _run, log: _log));
    if (queue != null) launchNotices.add(queue);

    // Simulator networking shares the host's loopback stack — which is
    // exactly why the port matters: a leftover process anywhere on this Mac
    // can own the base port and answer as if it were this app. Clear the
    // announcement first, so whatever appears was written by this launch.
    // A second of slack absorbs filesystem mtime granularity and any host/
    // guest clock skew. It does not weaken the leftover-instance check:
    // a process from an earlier run is minutes old, not sub-second.
    final launchedAt = DateTime.now().subtract(const Duration(seconds: 1));
    clearInstanceFile(await _instanceFiles(udid));

    _log('launching $verifyBundleId on $udid');
    final launch = await launchApp(udid: udid, bundleId: verifyBundleId, run: _run, log: _log);
    if (launch.exitCode != 0) {
      throw StateError('simctl launch failed (exit ${launch.exitCode}): ${launch.stderr}');
    }

    final candidates = await _announcementFiles(udid);
    VerifyInstance? announced;
    await awaitHealthyInstance(
      announced: (timeout) => _resolveInstance(candidates: candidates, launchedAt: launchedAt, timeout: timeout),
      connect: (instance) {
        if (announced case final before?) {
          launchNotices.add(
            'The app announced itself again while it was starting (pid ${before.pid}, then ${instance.pid}). It stopped '
            'and was started again, or a killed launch was retried; driver.log says which.',
          );
        }
        announced = instance;
        _instance = instance;
        _log('resolved instance: $instance');
        _client?.close();
        return _client = VerifyClient(baseUri: Uri.parse('http://127.0.0.1:${instance.port}'), token: instance.token);
      },
      notBefore: launchedAt,
      timeout: timeout,
    );
    _log(
      'health check succeeded on port ${_instance!.port} '
      '${DateTime.now().difference(launchedAt).inMilliseconds} ms after launch',
    );
  }

  /// Where `AutomationServer` publishes its port inside the simulator's data
  /// container, most-likely path first. `simctl get_app_container … data`
  /// names that container from the host.
  ///
  /// `path_provider`'s `getTemporaryDirectory()` maps to `NSCachesDirectory`
  /// on Apple platforms despite the name, so the file lands in
  /// `Library/Caches/pleya-verify/`, not `tmp/` — established by running it,
  /// after a first attempt that assumed otherwise found nothing and failed
  /// the launch. `tmp/` stays a second candidate so a `path_provider` change
  /// degrades into "still works". Empty when the container cannot be
  /// resolved (the app is not installed yet).
  Future<List<File>> _instanceFiles(String udid) async {
    final result = await _run('xcrun', ['simctl', 'get_app_container', udid, verifyBundleId, 'data']);
    if (result.exitCode != 0) return const [];
    final dataDir = (result.stdout as String).trim();
    if (dataDir.isEmpty) return const [];
    return [
      File('$dataDir/Library/Caches/pleya-verify/instance.json'),
      File('$dataDir/tmp/pleya-verify/instance.json'),
    ];
  }

  /// [_instanceFiles] once the app was launched; empty only with a port override.
  Future<List<File>> _announcementFiles(String udid) async {
    if (portOverride != null) return const [];
    // Re-resolve after launch: the container exists by now even if it did
    // not before install.
    final files = await _instanceFiles(udid);
    if (files.isEmpty) {
      throw InstanceDiscoveryException(
        'could not resolve the data container for $verifyBundleId on $udid — '
        'no way to read which port the app bound, and assuming the base port is how a run ends up '
        'driving a leftover instance',
      );
    }
    return files;
  }

  Future<VerifyInstance> _resolveInstance({
    required List<File> candidates,
    required DateTime launchedAt,
    required Duration timeout,
  }) async {
    final override = portOverride;
    if (override != null) {
      return VerifyInstance(port: override, protocolVersion: 1, token: tokenOverride, source: 'portOverride');
    }
    return awaitInstance(candidates: candidates, notBefore: launchedAt, timeout: timeout);
  }

  @override
  Future<void> terminate() async {
    final udid = _resolvedUdid;
    if (udid == null) return;
    _log('terminating $verifyBundleId on $udid');
    await _run('xcrun', ['simctl', 'terminate', udid, verifyBundleId]);
    _client?.close();
    _client = null;
    _instance = null;
  }

  @override
  Future<Map<String, Object?>> uiTree() => _requireClient().uiTree();

  @override
  Future<Map<String, Object?>> focus() => _requireClient().focus();

  @override
  Future<Map<String, Object?>> viewport() => _requireClient().viewport();

  @override
  Future<Map<String, Object?>> route() => _requireClient().route();

  @override
  Future<List<Map<String, Object?>>> screensSnapshot() async {
    final result = await _requireClient().screens();
    return (result['screens'] as List).cast<Map<String, Object?>>();
  }

  @override
  Future<List<Map<String, Object?>>> eventsSince(int since) async {
    final result = await _requireClient().events(since: since);
    return (result['events'] as List).cast<Map<String, Object?>>();
  }

  @override
  Future<List<Map<String, Object?>>> focusLogSince(int since) async {
    final result = await _requireClient().focusLog(since: since);
    return (result['entries'] as List).cast<Map<String, Object?>>();
  }

  @override
  Future<List<Map<String, Object?>>> logsSince(int since) async {
    final result = await _requireClient().logs(since: since);
    return (result['entries'] as List).cast<Map<String, Object?>>();
  }

  @override
  Future<Uint8List> screenshot() async {
    final udid = await _resolveDevice();
    final tempFile = File(
      '${Directory.systemTemp.path}/pleya-verify-ios-sim-screenshot-${DateTime.now().microsecondsSinceEpoch}.png',
    );
    // The [C5] authoritative capture: CoreSimulator's own compositor, not
    // Flutter's `/v1/screenshot` (diagnostic-only).
    final result = await _run('xcrun', ['simctl', 'io', udid, 'screenshot', tempFile.path]);
    if (result.exitCode != 0 || !tempFile.existsSync()) {
      throw StateError('simctl io screenshot failed (exit ${result.exitCode}): ${result.stderr}');
    }
    final bytes = tempFile.readAsBytesSync();
    tempFile.deleteSync();
    assertNotBlankScreenshot(
      bytes,
      context: 'simctl io screenshot',
      hint: 'Check that the simulator is booted and has actually rendered a frame.',
    );
    return bytes;
  }

  @override
  Future<void> press(String key, {Duration? hold}) async {
    if (hold != null) {
      throw UnsupportedError(
        'press hold: /v1/input/key synthesizes one indivisible key press with no down/up split, so this target '
        'cannot express a long press — only the tvOS driver (idb HID) can. The scenario validator rejects '
        'holdMs outside a tvOS target before a run gets this far.',
      );
    }
    await _requireClient().inputKey(key);
  }

  @override
  Future<void> typeText(String text) async {
    await _requireClient().inputText(text);
  }

  @override
  Future<void> tap(double x, double y, {Duration? hold}) async {
    await _requireClient().inputPointer(x, y, holdMs: hold?.inMilliseconds);
  }

  @override
  Future<void> drag(double startX, double startY, double endX, double endY, {required Duration duration}) async {
    await _requireClient().inputDrag(startX, startY, endX, endY, durationMs: duration.inMilliseconds);
  }

  @override
  Future<void> configureView({double? width, double? height, String? orientation}) async {
    if (width != null || height != null) {
      throw UnsupportedError('iOS configure_view uses simulator device classes, not arbitrary width/height');
    }
    if (orientation == null) throw ArgumentError('iOS configure_view needs orientation');
    if (!const {'portrait', 'landscapeLeft', 'landscapeRight'}.contains(orientation)) {
      throw ArgumentError('unsupported iOS orientation: $orientation');
    }
    if (viewportHasOrientation(await viewport(), orientation)) return;

    // simctl has no orientation command, and the Simulator shortcut takes the
    // keyboard and a window on the host. The app asks iOS itself instead; the
    // measured viewport below stays the only evidence that it happened.
    final result = await _requireClient().configureOrientation(orientation);
    if (result['ok'] != true) throw StateError('orientation request failed: $result');

    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      if (viewportHasOrientation(await viewport(), orientation)) return;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    throw StateError('Simulator did not render $orientation after rotation; viewport: ${await viewport()}.');
  }

  VerifyClient _requireClient() {
    final c = _client;
    if (c == null) throw StateError('driver not launched — call launch() first');
    return c;
  }

  /// An already-booted iOS simulator wins (that is what a developer sees on
  /// screen), else the newest available iPhone runtime — resolved once and
  /// cached, mirroring `scripts/tvos_sim.sh`'s `resolve_device()`. Overrides:
  /// [deviceUdidOverride] constructor param, then `PLEYA_VERIFY_IOS_UDID`.
  Future<String> _resolveDevice() async {
    final cached = _resolvedUdid;
    if (cached != null) return cached;

    final override = deviceUdidOverride ?? Platform.environment['PLEYA_VERIFY_IOS_UDID'];
    if (override != null && override.isNotEmpty) {
      await _rememberDeviceMetadata(override);
      _resolvedUdid = override;
      return override;
    }

    final result = await _run('xcrun', ['simctl', 'list', 'devices', 'available', '--json']);
    if (result.exitCode != 0) {
      throw StateError('xcrun simctl list devices failed (exit ${result.exitCode}): ${result.stderr}');
    }
    final decoded = jsonDecode(result.stdout as String) as Map<String, Object?>;
    final devicesByRuntime = decoded['devices'] as Map<String, Object?>;

    final udid = pickIosSimulator(devicesByRuntime);
    _rememberDeviceMetadataFrom(devicesByRuntime, udid);
    _resolvedUdid = udid;
    return udid;
  }

  Future<void> _rememberDeviceMetadata(String udid) async {
    // Device metadata only labels the evidence; hosts without simctl (Linux CI) still run.
    final ProcessResult result;
    try {
      result = await _run('xcrun', ['simctl', 'list', 'devices', 'available', '--json']);
    } on ProcessException {
      return;
    }
    if (result.exitCode != 0) return;
    final decoded = jsonDecode(result.stdout as String) as Map<String, Object?>;
    _rememberDeviceMetadataFrom(decoded['devices'] as Map<String, Object?>, udid);
  }

  void _rememberDeviceMetadataFrom(Map<String, Object?> devicesByRuntime, String udid) {
    for (final entry in devicesByRuntime.entries) {
      if (!entry.key.contains('iOS')) continue;
      for (final raw in entry.value as List) {
        final device = raw as Map<String, Object?>;
        if (device['udid'] == udid) {
          _resolvedDeviceName = device['name'] as String?;
          _resolvedRuntime = entry.key;
          return;
        }
      }
    }
  }

  Future<void> _boot(String udid) => bootSimulator(udid: udid, run: _run, log: _log);

  Future<ProcessResult> _run(
    String executable,
    List<String> args, {
    String? workingDirectory,
    Duration timeout = defaultProcessTimeout,
  }) => timedSimctl(
    executable,
    args,
    _log,
    () => runProcess(executable, args, workingDirectory: workingDirectory, timeout: timeout),
  );

  Future<String?> _gitCommit() async {
    final result = await _run('git', ['rev-parse', 'HEAD'], workingDirectory: repoRoot.path);
    if (result.exitCode != 0) return null;
    return (result.stdout as String).trim();
  }
}

/// An orientation is evidence only when the app's measured viewport has the
/// expected aspect ratio. The simulator may acknowledge a rotation request
/// without changing the scene, especially for iPad multitasking windows.
bool viewportHasOrientation(Map<String, Object?> viewport, String requested) {
  final width = (viewport['width'] as num?)?.toDouble();
  final height = (viewport['height'] as num?)?.toDouble();
  if (width == null || height == null || width <= 0 || height <= 0) return false;
  return requested == 'portrait' ? height > width : width > height;
}

/// Which iPhone simulator a run uses when no UDID is given, from the
/// `devices` map of `xcrun simctl list devices available --json`.
///
/// One booted iPhone is used; none booted falls back to an available one.
/// More than one booted used to mean "whichever came last in the list", so
/// another session's simulator could be picked, and on 27 September 2026 a run
/// on such a machine hung after the build. That case is refused instead.
String pickIosSimulator(Map<String, Object?> devicesByRuntime) {
  final booted = <({String name, String udid})>[];
  String? fallback;
  for (final entry in devicesByRuntime.entries) {
    if (!entry.key.contains('iOS')) continue;
    for (final raw in entry.value as List) {
      final device = raw as Map<String, Object?>;
      final name = device['name'] as String;
      if (!name.startsWith('iPhone')) continue;
      final udid = device['udid'] as String;
      if (device['state'] == 'Booted') booted.add((name: name, udid: udid));
      fallback = udid;
    }
  }
  if (booted.length > 1) {
    throw StateError(
      'more than one iPhone simulator is booted (${booted.map((d) => '${d.name} ${d.udid}').join(', ')}); '
      'set PLEYA_VERIFY_IOS_UDID to the one this run should use',
    );
  }
  final udid = booted.isEmpty ? fallback : booted.single.udid;
  if (udid == null) throw StateError('no iOS simulator found (xcrun simctl list devices available)');
  return udid;
}
