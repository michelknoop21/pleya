import 'dart:convert';
import 'dart:io';

import 'package:pleya_verify_runner/src/driver/bounded_process.dart';
import 'package:pleya_verify_runner/src/driver/instance_discovery.dart';
import 'package:pleya_verify_runner/src/driver/ios_simulator_driver.dart';
import 'package:test/test.dart';

const udid = '9BCEBB3C-0C28-41F3-AB47-A863C2F4A483';
const head = 'b2297f8214830453102585d542a757511d291ccc';

/// The external tools as the driver calls them, with a booted simulator whose
/// app is an HTTP server on the loopback of this machine.
class FakeTools {
  FakeTools(this.root);

  final Directory root;
  final calls = <String>[];
  String commit = head;
  int flutterExit = 1;

  /// What the app does when `simctl launch` runs.
  void Function() onLaunch = () {};

  Directory get data => Directory('${root.path}/data');

  Future<ProcessResult> run(
    String executable,
    List<String> args, {
    String? workingDirectory,
    Duration timeout = defaultProcessTimeout,
  }) async {
    final call = executable == 'xcrun' ? 'simctl ${args[1]}' : executable;
    calls.add(call);
    switch (call) {
      case 'git':
        return ProcessResult(1, 0, '$commit\n', '');
      case 'plutil':
        return ProcessResult(1, 0, 'nl.michelknoop.pleya.verify\n', '');
      case 'flutter':
        return ProcessResult(1, flutterExit, '', '');
      case 'simctl list':
        return args.contains('--json')
            ? ProcessResult(1, 0, jsonEncode({'devices': <String, Object?>{}}), '')
            : ProcessResult(1, 0, '    iPhone 16e ($udid) (Booted)\n', '');
      case 'simctl get_app_container':
        return ProcessResult(1, 0, '${data.path}\n', '');
      case 'simctl launch':
        onLaunch();
    }
    return ProcessResult(1, 0, '', '');
  }
}

void main() {
  late Directory root;
  late FakeTools tools;

  IosSimulatorDriver driver({bool reuseBuild = false}) =>
      IosSimulatorDriver(repoRoot: root, deviceUdidOverride: udid, runProcess: tools.run, reuseBuild: reuseBuild);

  setUp(() {
    root = Directory.systemTemp.createTempSync('ios-driver-test');
    tools = FakeTools(root);
  });
  tearDown(() => root.deleteSync(recursive: true));

  group('reusing a build', () {
    /// An isolated app on disk, built from [commit]; null is one that was never finished.
    void earlierBuild(String? commit) {
      Directory('${root.path}/.build/pleya-verify/ios-app/Runner.app').createSync(recursive: true);
      if (commit != null) File('${root.path}/.build/pleya-verify/ios-app/build-commit').writeAsStringSync(commit);
    }

    test('an app of this commit is used without building', () async {
      earlierBuild(head);
      await driver(reuseBuild: true).build();
      expect(tools.calls, isNot(contains('flutter')));
    });

    test('an app of another commit, or one that was not finished, is built again', () async {
      for (final commit in ['efda03e5a', null]) {
        earlierBuild(commit);
        tools.calls.clear();
        await expectLater(driver(reuseBuild: true).build(), throwsStateError);
        expect(tools.calls, contains('flutter'), reason: 'built from $commit');
      }
    });

    test('after a build that failed the old app is not reused either', () async {
      earlierBuild(head);
      await expectLater(driver().build(), throwsStateError);
      tools.calls.clear();
      await expectLater(driver(reuseBuild: true).build(), throwsStateError);
      expect(tools.calls, contains('flutter'));
    });

    test('without the request it always builds', () async {
      earlierBuild(head);
      await expectLater(driver().build(), throwsStateError);
      expect(tools.calls, contains('flutter'));
    });
  });

  group('launch', () {
    late HttpServer app;
    late String token;
    late DateTime bootedAt;

    void announce(int pid, String newToken) {
      token = newToken;
      File('${tools.data.path}/Library/Caches/pleya-verify/instance.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(jsonEncode({'port': app.port, 'protocolVersion': 1, 'pid': pid, 'token': newToken}));
    }

    setUp(() async {
      Directory('${root.path}/.build/pleya-verify/ios-app/Runner.app').createSync(recursive: true);
      bootedAt = DateTime.now().add(const Duration(minutes: 1));
      app = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      app.listen((request) {
        request.response.statusCode = request.headers.value('authorization') == 'Bearer $token' ? 200 : 401;
        request.response.write(jsonEncode({'port': app.port, 'bootedAt': bootedAt.toIso8601String()}));
        request.response.close();
      });
    });
    tearDown(() => app.close(force: true));

    test('looks at the start queue before the launch, and binds to the app', () async {
      tools.onLaunch = () => announce(1, 'token-1');
      final d = driver();
      await d.launch(timeout: const Duration(seconds: 5));
      expect(tools.calls.indexOf('ps'), allOf(greaterThan(-1), lessThan(tools.calls.indexOf('simctl launch'))));
      expect(d.instance?.pid, 1);
      expect(d.launchNotices, isEmpty);
    });

    test('an app that booted before this launch is refused', () async {
      bootedAt = DateTime.now().subtract(const Duration(minutes: 1));
      tools.onLaunch = () => announce(1, 'token-1');
      await expectLater(
        driver().launch(timeout: const Duration(seconds: 5)),
        throwsA(isA<InstanceDiscoveryException>()),
      );
    });

    test('an app that starts again while starting is driven with its new token, and the report says so', () async {
      tools.onLaunch = () {
        announce(1, 'token-1');
        token = 'nobody answers this one';
        Future<void>.delayed(const Duration(milliseconds: 500), () => announce(2, 'token-2'));
      };
      final d = driver();
      await d.launch(timeout: const Duration(seconds: 10));
      expect(d.instance?.pid, 2);
      expect((await d.client!.health())['port'], app.port);
      expect(d.launchNotices.single, contains('pid 1, then 2'));
    });
  });
}
