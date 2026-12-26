import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya_verify_runner/src/driver/instance_discovery.dart';
import 'package:pleya_verify_runner/src/transport/verify_client.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('pleya-verify-discovery-test');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  File writeInstance(Map<String, Object?> json, {DateTime? modified}) {
    final file = File('${tempDir.path}/instance.json')..writeAsStringSync(jsonEncode(json));
    if (modified != null) file.setLastModifiedSync(modified);
    return file;
  }

  group('awaitInstance', () {
    test('reads the port the app announced, not the base port', () async {
      final file = writeInstance({'port': 47321, 'protocolVersion': 1, 'pid': 999});

      final instance = await awaitInstance(
        candidates: [file],
        notBefore: DateTime.now().subtract(const Duration(minutes: 1)),
      );

      expect(instance.port, 47321);
      expect(instance.pid, 999);
      expect(instance.source, file.path);
    });

    test('rejects an announcement older than this launch instead of using it', () async {
      // The stale-file case: clearInstanceFile could not remove it and the
      // app never rewrote it. Silently trusting it is how a run drives a
      // leftover instance and reports PASS on the wrong app.
      final file = writeInstance({
        'port': 47317,
        'protocolVersion': 1,
      }, modified: DateTime.now().subtract(const Duration(hours: 2)));

      await expectLater(
        awaitInstance(candidates: [file], notBefore: DateTime.now(), timeout: const Duration(milliseconds: 400)),
        throwsA(
          isA<InstanceDiscoveryException>().having(
            (e) => e.message,
            'message',
            allOf(contains('from before this launch'), contains('PLEYA_VERIFY=true')),
          ),
        ),
      );
    });

    test('picks up an announcement that appears after the wait starts', () async {
      final file = File('${tempDir.path}/instance.json');
      final notBefore = DateTime.now().subtract(const Duration(seconds: 1));

      final pending = awaitInstance(candidates: [file], notBefore: notBefore, timeout: const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      file.writeAsStringSync(jsonEncode({'port': 47318, 'protocolVersion': 1}));

      expect((await pending).port, 47318);
    });

    test('falls through to a later candidate when the first path is not the one the app used', () async {
      // Exactly the case a real iOS run hit: `getTemporaryDirectory()` maps
      // to NSCachesDirectory, so the file landed under Library/Caches while
      // the driver watched tmp/ and the launch failed. Probing an ordered
      // list keeps a path_provider change from breaking every scenario.
      final wrong = File('${tempDir.path}/tmp/pleya-verify/instance.json');
      final actual = File('${tempDir.path}/Library/Caches/pleya-verify/instance.json')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(jsonEncode({'port': 47322, 'protocolVersion': 1}));

      final instance = await awaitInstance(
        candidates: [wrong, actual],
        notBefore: DateTime.now().subtract(const Duration(minutes: 1)),
        timeout: const Duration(seconds: 2),
      );

      expect(instance.port, 47322);
      expect(instance.source, actual.path);
    });

    test('the timeout message names every path it watched', () async {
      final a = File('${tempDir.path}/a.json');
      final b = File('${tempDir.path}/b.json');

      await expectLater(
        awaitInstance(candidates: [a, b], notBefore: DateTime.now(), timeout: const Duration(milliseconds: 300)),
        throwsA(
          isA<InstanceDiscoveryException>().having(
            (e) => e.message,
            'message',
            allOf(contains(a.path), contains(b.path)),
          ),
        ),
      );
    });

    test('a missing file times out with the path in the message — never a base-port fallback', () async {
      final file = File('${tempDir.path}/nope.json');

      await expectLater(
        awaitInstance(candidates: [file], notBefore: DateTime.now(), timeout: const Duration(milliseconds: 300)),
        throwsA(isA<InstanceDiscoveryException>().having((e) => e.message, 'message', contains(file.path))),
      );
    });
  });

  group('clearInstanceFile', () {
    test('removes an existing announcement and tolerates a missing one', () {
      final file = writeInstance({'port': 47317, 'protocolVersion': 1});
      clearInstanceFile([file]);
      expect(file.existsSync(), isFalse);

      clearInstanceFile([File('${tempDir.path}/never-existed.json')]);
    });
  });

  group('assertHealthIdentity', () {
    const instance = VerifyInstance(port: 47318, protocolVersion: 1, source: 'test');
    final launchedAt = DateTime.utc(2026, 8, 29, 12);

    test('accepts an app on the announced port that booted for this launch', () {
      expect(
        () => assertHealthIdentity(
          {'port': 47318, 'bootedAt': launchedAt.add(const Duration(seconds: 2)).toIso8601String()},
          instance: instance,
          notBefore: launchedAt,
        ),
        returnsNormally,
      );
    });

    test('refuses an app answering on a different port', () {
      expect(
        () => assertHealthIdentity(
          {'port': 47317, 'bootedAt': launchedAt.add(const Duration(seconds: 2)).toIso8601String()},
          instance: instance,
          notBefore: launchedAt,
        ),
        throwsA(isA<InstanceDiscoveryException>().having((e) => e.message, 'message', contains('refusing to drive'))),
      );
    });

    test('refuses an app that booted before this launch — a leftover from an earlier run', () {
      expect(
        () => assertHealthIdentity(
          {'port': 47318, 'bootedAt': launchedAt.subtract(const Duration(hours: 1)).toIso8601String()},
          instance: instance,
          notBefore: launchedAt,
        ),
        throwsA(isA<InstanceDiscoveryException>().having((e) => e.message, 'message', contains('leftover instance'))),
      );
    });

    test('refuses a health body with no usable bootedAt rather than assuming the best', () {
      expect(
        () => assertHealthIdentity({'port': 47318}, instance: instance, notBefore: launchedAt),
        throwsA(isA<InstanceDiscoveryException>().having((e) => e.message, 'message', contains('bootedAt'))),
      );
    });
  });

  group('parseListeningPort', () {
    test('takes the last boot line, so a multi-launch driver log yields the current instance', () {
      final instance = parseListeningPort([
        'launching /path/Pleya.app',
        '[PleyaVerify] listening on 127.0.0.1:47317',
        'terminating pid 1',
        '[PleyaVerify] listening on 127.0.0.1:47320',
      ]);

      expect(instance?.port, 47320);
      expect(instance?.source, 'driver log');
    });

    test('returns null when the app never logged a boot line', () {
      expect(parseListeningPort(['flutter build macos', 'Built build/macos/…']), isNull);
    });
  });

  group('awaitHealthyInstance', () {
    /// One launch with an app behind port 47317 that wants the token [wanted].
    Future<VerifyInstance> launch(File file, {required String wanted, bool up = true}) => awaitHealthyInstance(
      announced: (timeout) => awaitInstance(candidates: [file], notBefore: DateTime(2020), timeout: timeout),
      connect: (instance) => VerifyClient(
        baseUri: Uri.parse('http://127.0.0.1:${instance.port}'),
        token: instance.token,
        httpClient: MockClient((request) async {
          if (!up) throw const SocketException('Connection refused');
          if (!request.headers.values.any((v) => v.contains(wanted))) return http.Response('', 401);
          return http.Response(jsonEncode({'port': 47317, 'bootedAt': DateTime.now().toIso8601String()}), 200);
        }),
      ),
      notBefore: DateTime(2020),
      timeout: const Duration(milliseconds: 1500),
      pollInterval: const Duration(milliseconds: 20),
    );
    Map<String, Object?> announcement(int pid, String token) => {
      'port': 47317,
      'protocolVersion': 1,
      'pid': pid,
      'token': token,
    };

    test('the app of the retry replaces the announcement of the launch that was killed', () async {
      final file = writeInstance(announcement(1, 'first-token'));
      final pending = launch(file, wanted: 'second-token');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      writeInstance(announcement(2, 'second-token'));

      final instance = await pending;
      expect(instance.pid, 2);
      expect(instance.token, 'second-token');
    });

    test('an app that answers with a token nobody announced stays red', () async {
      final file = writeInstance(announcement(1, 'first-token'));
      await expectLater(
        launch(file, wanted: 'other-token'),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('401'))),
      );
    });

    /// One launch where the app behind the announced port tells [health] about itself.
    Future<VerifyInstance> launchAnswering(File file, Map<String, Object?> Function() health) => awaitHealthyInstance(
      announced: (timeout) => awaitInstance(candidates: [file], notBefore: DateTime(2020), timeout: timeout),
      connect: (instance) => VerifyClient(
        baseUri: Uri.parse('http://127.0.0.1:${instance.port}'),
        httpClient: MockClient((_) async => http.Response(jsonEncode(health()), 200)),
      ),
      notBefore: DateTime(2020),
      timeout: const Duration(milliseconds: 1500),
      pollInterval: const Duration(milliseconds: 20),
    );

    test('an app that booted before this launch, or on another port, stops the launch at once', () async {
      final file = writeInstance(announcement(1, 'first-token'));
      for (final health in [
        {'port': 47317, 'bootedAt': DateTime(2019).toIso8601String()},
        {'port': 47318, 'bootedAt': DateTime.now().toIso8601String()},
      ]) {
        var asked = 0;
        await expectLater(
          launchAnswering(file, () {
            asked++;
            return health;
          }),
          throwsA(isA<InstanceDiscoveryException>()),
        );
        expect(asked, 1, reason: '$health');
      }
    });

    test('a second announcement is not enough: the new app has to answer too', () async {
      final file = writeInstance(announcement(1, 'first-token'));
      final pending = launch(file, wanted: 'never', up: false);
      final red = expectLater(pending, throwsA(isA<StateError>()));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      writeInstance(announcement(2, 'second-token'));
      await red;
    });

    test('an app that is not there stays red', () async {
      final file = writeInstance(announcement(1, 'first-token'));
      await expectLater(launch(file, wanted: 'first-token', up: false), throwsA(isA<StateError>()));
    });
  });
}
