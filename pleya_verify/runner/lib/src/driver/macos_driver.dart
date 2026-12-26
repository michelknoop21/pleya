import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../transport/verify_client.dart';
import 'instance_discovery.dart';
import 'screenshot_probe.dart';
import 'verification_driver.dart';
import 'app_stall_diagnosis.dart';
import 'bounded_process.dart';

/// Drives a local macOS build of Pleya.
///
/// **Isolation, not sandboxing.** A plain `flutter build macos` binary
/// shares the developer's real `~/Library/Application Support/
/// nl.michelknoop.pleya` — confirmed by hand: even overriding `$HOME` for
/// the child process did not redirect `path_provider`'s directory
/// resolution away from it, and a manual launch made real calls to the
/// developer's real Plex/Jellyfin servers within seconds. [build] instead
/// copies the compiled `.app`, rewrites `CFBundleIdentifier` to
/// [verifyBundleId] (default `nl.michelknoop.pleya.verify`, never the real
/// `nl.michelknoop.pleya`), and re-signs ad hoc — proven by hand to give
/// the copy its own, empty `~/Library/Application Support/<verifyBundleId>`
/// with zero real network calls in its log. The source Xcode project is
/// never touched; this all happens on a build-output copy.
class MacosDriver implements VerificationDriver, AppStallDiagnosing {
  final Directory repoRoot;
  final String verifyBundleId;

  /// Escape hatch only: skips [launch]'s port discovery and talks to this
  /// port directly. Leave it null — the app picks its own port (walking
  /// `47317..47326` when the base is taken) and announces it, and assuming
  /// the base port is exactly how a run ends up driving a leftover
  /// instance. See `instance_discovery.dart`.
  final int? portOverride;

  /// Paired with [portOverride] — see `instance_discovery.dart`'s auth note.
  /// `/v1/*` now requires a bearer token unconditionally, so bypassing
  /// discovery via [portOverride] with no token would just trade "wrong
  /// instance" for "every request 401s". Leave both null for the normal
  /// path, which reads the real per-launch token out of `instance.json`.
  final String? tokenOverride;
  final void Function(String line)? onDriverLog;

  Process? _process;
  final List<String> _driverLog = [];
  VerifyClient? _client;
  VerifyInstance? _instance;

  MacosDriver({
    required this.repoRoot,
    this.verifyBundleId = 'nl.michelknoop.pleya.verify',
    this.portOverride,
    this.tokenOverride,
    this.onDriverLog,
  });

  /// The instance [launch] actually bound to — null before a successful
  /// launch. `run_scenario.dart` records it in the evidence manifest so a
  /// bundle says which app instance produced it.
  @override
  VerifyInstance? get instance => _instance;

  @override
  String get target => 'macos';

  @override
  Map<String, Object?> get deviceDescriptor => {
    'name': Platform.localHostname,
    'id': Platform.localHostname,
    'class': 'desktop',
  };

  @override
  VerifyClient? get client => _client;

  @override
  String get inputRoute => 'transport';

  Directory get _sourceAppDir => Directory('${repoRoot.path}/build/macos/Build/Products/Debug/Pleya.app');

  /// The isolated, re-signed copy this driver actually launches — kept
  /// outside any per-run evidence bundle so repeated runs reuse one build
  /// instead of copying+re-signing a multi-hundred-MB `.app` every time.
  Directory get isolatedAppDir => Directory('${repoRoot.path}/.build/pleya-verify/macos-app/Pleya.app');

  Directory get _isolatedAppSupportDir => Directory('$_homeLibrary/Application Support/$verifyBundleId');
  Directory get _isolatedCachesDir => Directory('$_homeLibrary/Caches/$verifyBundleId');
  File get _isolatedPrefsFile => File('$_homeLibrary/Preferences/$verifyBundleId.plist');

  String get _homeLibrary => '${Platform.environment['HOME']}/Library';

  void _log(String line) {
    _driverLog.add(line);
    onDriverLog?.call(line);
  }

  @override
  List<String> get driverLog => List.unmodifiable(_driverLog);

  @override
  Future<String> diagnoseAppStall() async {
    final pid = _instance?.pid ?? _process?.pid;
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

    final ready = checks.values.every((v) => v == true || v is! bool);
    return DriverDoctorReport(ready: ready, checks: checks);
  }

  @override
  Future<void> build() async {
    // Buildmappen naar de externe SSD (no-op zonder SSD of op CI).
    final linkScript = File('${repoRoot.absolute.path}/scripts/link_build_dirs.sh');
    if (linkScript.existsSync()) await _run('bash', [linkScript.path]);
    _log('flutter build macos --debug --dart-define=PLEYA_VERIFY=true');
    final gitCommit = await _gitCommit();
    final result = await _run(
      'flutter',
      [
        'build',
        'macos',
        '--debug',
        '--dart-define=PLEYA_VERIFY=true',
        if (gitCommit != null) '--dart-define=GIT_COMMIT=$gitCommit',
      ],
      workingDirectory: repoRoot.path,
      timeout: buildProcessTimeout,
    );
    _log(result.stdout.toString());
    if (result.exitCode != 0) {
      _log(result.stderr.toString());
      throw StateError('flutter build macos failed (exit ${result.exitCode})');
    }
    if (!_sourceAppDir.existsSync()) {
      throw StateError('flutter build macos reported success but ${_sourceAppDir.path} does not exist');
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

    final infoPlist = File('${isolatedAppDir.path}/Contents/Info.plist');
    final rewrite = await _run('plutil', ['-replace', 'CFBundleIdentifier', '-string', verifyBundleId, infoPlist.path]);
    if (rewrite.exitCode != 0) {
      throw StateError(
        'rewriting CFBundleIdentifier failed (exit ${rewrite.exitCode}): ${rewrite.stderr} — '
        'without it this driver would launch under the real bundle id and share the developer\'s app state',
      );
    }
    await _assertBundleId(infoPlist, expected: verifyBundleId);

    _log('codesign --force --deep --sign - ${isolatedAppDir.path}');
    final sign = await _run('codesign', ['--force', '--deep', '--sign', '-', isolatedAppDir.path]);
    if (sign.exitCode != 0) {
      throw StateError('codesign failed on the isolated app copy (exit ${sign.exitCode}): ${sign.stderr}');
    }
  }

  /// Reads the identifier back out of the plist and compares it. A zero exit
  /// from `plutil -replace` says the command ran, not that the bundle now
  /// carries the isolated identity — and that identity is the entire
  /// isolation guarantee (see this class's doc, and the tvOS driver's
  /// entitlement note). Cheap enough to assert every build.
  Future<void> _assertBundleId(File plist, {required String expected}) async {
    final read = await _run('plutil', ['-extract', 'CFBundleIdentifier', 'raw', plist.path]);
    final actual = (read.stdout as String).trim();
    if (read.exitCode != 0 || actual != expected) {
      throw StateError(
        '${plist.path} reports CFBundleIdentifier "$actual" after the rewrite, expected "$expected" — '
        'refusing to launch, an app under the real bundle id shares the developer\'s real app state',
      );
    }
  }

  @override
  Future<void> installFresh() async {
    for (final dir in [_isolatedAppSupportDir, _isolatedCachesDir]) {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
    if (_isolatedPrefsFile.existsSync()) _isolatedPrefsFile.deleteSync();
    _log('installFresh: cleared $verifyBundleId app state');
  }

  /// Where `AutomationServer` publishes its port, most-likely path first.
  ///
  /// `path_provider`'s `getTemporaryDirectory()` does not resolve to
  /// `NSTemporaryDirectory()` on Apple platforms despite the name: it maps
  /// to `NSCachesDirectory`, so the file lands in
  /// `~/Library/Caches/<bundle id>/pleya-verify/` for this non-sandboxed
  /// build (`macos/Runner/DebugProfile.entitlements`, what [build] compiles
  /// against, declares no `com.apple.security.app-sandbox`). Established by
  /// running it, not assumed. `$TMPDIR` stays a second candidate so a
  /// `path_provider` change degrades into "still works" rather than "every
  /// scenario fails to launch"; [launch] falls back to the app's own boot
  /// log line if neither appears.
  List<File> get _instanceFiles => [
    File('$_homeLibrary/Caches/$verifyBundleId/pleya-verify/instance.json'),
    File('${Platform.environment['TMPDIR'] ?? Directory.systemTemp.path}/pleya-verify/instance.json'),
  ];

  @override
  Future<void> launch({Duration timeout = const Duration(seconds: 20)}) async {
    final binary = File('${isolatedAppDir.path}/Contents/MacOS/Pleya');
    if (!binary.existsSync()) {
      throw StateError('${binary.path} does not exist — call build() first');
    }

    // A second of slack absorbs filesystem mtime granularity and any host/
    // guest clock skew. It does not weaken the leftover-instance check:
    // a process from an earlier run is minutes old, not sub-second.
    final launchedAt = DateTime.now().subtract(const Duration(seconds: 1));
    clearInstanceFile(_instanceFiles);

    _log('launching ${binary.path}');
    final process = await Process.start(binary.path, const [], mode: ProcessStartMode.normal);
    _process = process;
    process.stdout.transform(const SystemEncoding().decoder).listen(_log);
    process.stderr.transform(const SystemEncoding().decoder).listen(_log);

    final instance = await _resolveInstance(launchedAt: launchedAt, timeout: timeout);
    _instance = instance;
    _log('resolved instance: $instance');
    _client = VerifyClient(baseUri: Uri.parse('http://127.0.0.1:${instance.port}'), token: instance.token);

    final deadline = DateTime.now().add(timeout);
    Object? lastError;
    while (DateTime.now().isBefore(deadline)) {
      try {
        final health = await _client!.health();
        assertHealthIdentity(health, instance: instance, notBefore: launchedAt);
        _log('health check succeeded on port ${instance.port}');
        return;
      } on InstanceDiscoveryException {
        // An identity mismatch is never transient — retrying would just
        // keep talking to the wrong app.
        rethrow;
      } catch (e) {
        lastError = e;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    throw StateError('app did not respond on /v1/health within $timeout (last error: $lastError)');
  }

  /// [portOverride] wins; otherwise the app's `instance.json`; otherwise its
  /// `[PleyaVerify] listening on …` boot line, already captured in
  /// [driverLog]. Never a hardcoded base port — that assumption is exactly
  /// how a run ends up driving a leftover instance.
  Future<VerifyInstance> _resolveInstance({required DateTime launchedAt, required Duration timeout}) async {
    final override = portOverride;
    if (override != null) {
      return VerifyInstance(port: override, protocolVersion: 1, token: tokenOverride, source: 'portOverride');
    }
    try {
      return await awaitInstance(candidates: _instanceFiles, notBefore: launchedAt, timeout: timeout);
    } on InstanceDiscoveryException catch (e) {
      final fromLog = parseListeningPort(_driverLog);
      if (fromLog != null) {
        _log('instance.json unavailable ($e) — using the app boot log line instead');
        return fromLog;
      }
      rethrow;
    }
  }

  @override
  Future<void> terminate() async {
    final process = _process;
    if (process == null) return;
    _log('terminating pid ${process.pid}');
    process.kill(ProcessSignal.sigterm);
    final exited = await process.exitCode.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return process.exitCode;
      },
    );
    _log('process exited with code $exited');
    _client?.close();
    _client = null;
    _instance = null;
    _process = null;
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

  /// Source and cache location for the window-geometry/activation helper.
  ///
  /// `System Events` was the first attempt and does not work here: it reads
  /// windows through the Accessibility API, so without that permission the
  /// process is found but `window 1` is an invalid index — the same answer
  /// it gives for an app that genuinely has no window. `CGWindowList` needs
  /// no such permission, so `tool/macos_window_bounds.swift` asks the window
  /// server directly and activates through AppKit without Accessibility
  /// permission. Compiling it costs a few seconds, hence the cache.
  File get _windowBoundsSource => File('${repoRoot.path}/pleya_verify/runner/tool/macos_window_bounds.swift');

  File get _windowBoundsBinary => File('${repoRoot.path}/.build/pleya-verify/bin/macos_window_bounds');

  File get _windowScreenshotSource => File('${repoRoot.path}/pleya_verify/runner/tool/macos_window_screenshot.swift');

  File get _windowScreenshotBinary => File('${repoRoot.path}/.build/pleya-verify/bin/macos_window_screenshot');

  Future<File?> _ensureWindowScreenshotBinary() async {
    final binary = _windowScreenshotBinary;
    final source = _windowScreenshotSource;
    if (!source.existsSync()) return null;
    if (binary.existsSync() && binary.lastModifiedSync().isAfter(source.lastModifiedSync())) return binary;
    binary.parent.createSync(recursive: true);
    _log('compiling ${source.path}');
    final result = await _run('swiftc', ['-O', '-parse-as-library', source.path, '-o', binary.path]);
    if (result.exitCode != 0) {
      _log('screenshot helper compilation failed: ${result.stderr}');
      return null;
    }
    return binary;
  }

  Future<File?> _ensureWindowBoundsBinary() async {
    final binary = _windowBoundsBinary;
    final source = _windowBoundsSource;
    if (!source.existsSync()) return null;
    if (binary.existsSync() && binary.lastModifiedSync().isAfter(source.lastModifiedSync())) {
      return binary;
    }
    binary.parent.createSync(recursive: true);
    _log('compiling ${source.path}');
    final result = await _run('swiftc', ['-O', source.path, '-o', binary.path]);
    if (result.exitCode != 0) {
      _log('swiftc failed: ${result.stderr}');
      return null;
    }
    return binary;
  }

  /// The app window's screen rect, addressed by the pid this driver
  /// launched — the one identifier it knows for certain, because it started
  /// the process itself. Matching on a process *name* is a guess about how
  /// the binary presents itself to the window server, and a first attempt
  /// doing that found nothing at all.
  ///
  /// Null when the window cannot be located — never a guess, because every
  /// caller turns this answer into evidence.
  Future<({int windowId, int x, int y, int width, int height})?> _windowRect() async {
    final pid = _process?.pid;
    if (pid == null) return null;
    final binary = await _ensureWindowBoundsBinary();
    if (binary == null) return null;

    final result = await _run(binary.path, ['$pid']);
    if (result.exitCode != 0) {
      _log('window lookup failed: ${result.stderr}');
      return null;
    }
    final numbers = (result.stdout as String).trim().split(',').map(int.tryParse).toList();
    if (numbers.length < 5 || numbers.any((n) => n == null)) return null;
    return (windowId: numbers[0]!, x: numbers[1]!, y: numbers[2]!, width: numbers[3]!, height: numbers[4]!);
  }

  @override
  Future<Uint8List> screenshot() async {
    final tempFile = File(
      '${Directory.systemTemp.path}/pleya-verify-macos-screenshot-${DateTime.now().microsecondsSinceEpoch}.png',
    );

    await _activateForScreenshot();
    await Future<void>.delayed(const Duration(milliseconds: 400));

    final rect = await _windowRect();
    if (rect == null) {
      throw StateError(
        'could not locate the Pleya window through the window server, so there is nothing safe to capture. '
        'Falling back to the whole display is not an option: it would put whatever else is on screen into '
        'the evidence bundle, and it would prove nothing about the app.',
      );
    }

    _log('capturing window ${rect.windowId} at ${rect.x},${rect.y} ${rect.width}x${rect.height}');

    // The [C5] authoritative capture: the real macOS compositor, not
    // Flutter's own RepaintBoundary (`/v1/screenshot`, diagnostic-only).
    //
    // Scoped to the window, not the display, and deliberately so. A plain
    // `screencapture -x` grabs the entire screen, so the evidence shows
    // whatever happened to be frontmost — in one real run, the developer's
    // browser with their work documents in it — while the run still reported
    // PASS, because the geometry assertions read the transport and never look
    // at the image. A bundle has to contain a picture of the app and nothing
    // else, both to be evidence and to stay private.
    final helper = await _ensureWindowScreenshotBinary();
    final pid = _process?.pid;
    if (helper == null || pid == null) throw StateError('macOS window screenshot helper is unavailable');
    final result = await _run(helper.path, ['$pid', tempFile.path]);
    if (result.exitCode != 0 || !tempFile.existsSync()) {
      throw StateError('ScreenCaptureKit failed (exit ${result.exitCode}): ${result.stderr}');
    }
    final bytes = tempFile.readAsBytesSync();
    tempFile.deleteSync();
    assertNotBlankScreenshot(
      bytes,
      context: 'ScreenCaptureKit capture of Pleya window ${rect.windowId} (${rect.width}x${rect.height})',
      hint:
          'Check that the display is awake and unlocked, and that this process has Screen Recording '
          'permission (System Settings > Privacy & Security > Screen Recording).',
    );
    return bytes;
  }

  Future<void> _activateForScreenshot() async {
    final process = await Process.start('osascript', ['-e', 'tell application id "$verifyBundleId" to activate']);
    final exitCode = await process.exitCode.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        process.kill();
        return -1;
      },
    );
    if (exitCode != 0) {
      _log('direct app activation failed or timed out (exit $exitCode)');
    }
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
    if (orientation != null) throw UnsupportedError('macOS configure_view does not accept orientation');
    if (width == null || height == null) throw ArgumentError('macOS configure_view needs width and height');
    final result = await _requireClient().configureWindow(width, height);
    if (result['ok'] != true) throw StateError('window resize failed: $result');
  }

  VerifyClient _requireClient() {
    final c = _client;
    if (c == null) throw StateError('driver not launched — call launch() first');
    return c;
  }

  Future<ProcessResult> _run(
    String executable,
    List<String> args, {
    String? workingDirectory,
    Duration timeout = defaultProcessTimeout,
  }) => runBounded(executable, args, workingDirectory: workingDirectory, timeout: timeout);

  Future<String?> _gitCommit() async {
    final result = await _run('git', ['rev-parse', 'HEAD'], workingDirectory: repoRoot.path);
    if (result.exitCode != 0) return null;
    return (result.stdout as String).trim();
  }
}
