/// A-27, AN-9: Android learns from a small file on pleya.app that the download
/// page has a newer build. Nothing here reaches the network: a fake client, or
/// a server on the loopback address.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pleya/services/android_update_check.dart';
import 'package:pleya/services/update_service.dart';

import '../test_helpers/prefs.dart';

String _file({Object? code = 471, Object? name = '2.8.1', Object? published = '2026-12-28T14:03:09Z'}) => jsonEncode({
  'versionCode': code,
  'versionName': name,
  'published': published,
  'size': 288900000,
  'sha256': 'ab' * 32,
});

void main() {
  late List<http.BaseRequest> requests;

  void serve(String body, {int status = 200, Map<String, String> headers = const {}}) {
    AndroidUpdateCheck.debugClientFactory = () => MockClient((request) async {
      requests.add(request);
      return http.Response(body, status, headers: headers);
    });
  }

  setUp(() {
    resetSharedPreferencesForTest();
    requests = [];
    PackageInfo.setMockInitialValues(
      appName: 'Pleya',
      packageName: 'nl.michelknoop.pleya',
      version: '2.8.1',
      buildNumber: '470',
      buildSignature: '',
    );
    AndroidUpdateCheck.debugEnabledOverride = true;
    serve(_file());
  });

  tearDown(() {
    AndroidUpdateCheck.debugEnabledOverride = null;
    AndroidUpdateCheck.debugClientFactory = null;
  });

  group('which builds check', () {
    test('only Android, and only with the build flag', () {
      bool on({required bool android, required bool flag}) =>
          AndroidUpdateCheck.enabledFor(isAndroid: android, buildFlag: flag);
      expect(on(android: true, flag: true), isTrue);
      expect(on(android: true, flag: false), isFalse);
      expect(on(android: false, flag: true), isFalse);
      expect(on(android: false, flag: false), isFalse);
    });

    test('iOS, tvOS, macOS, Windows and Linux never ask for the file', () async {
      AndroidUpdateCheck.debugEnabledOverride = null;
      expect(UpdateService.isUpdateCheckEnabled, isFalse);
      expect(await UpdateService.checkForUpdates(), isNull);
      expect(await UpdateService.checkForUpdates(throwOnFailure: true), isNull);
      expect(await UpdateService.checkForUpdatesOnStartup(), isNull);
      expect(requests, isEmpty);
    });

    test('switched on, it never hands over to Sparkle', () {
      expect(UpdateService.isUpdateCheckEnabled, isTrue);
      expect(UpdateService.useNativeUpdater, isFalse);
    });
  });

  group('comparing', () {
    test('a higher version code under the same version name is an update', () async {
      final info = await UpdateService.checkForUpdatesOnStartup();
      expect(info?['hasUpdate'], isTrue);
      expect(info?['latestVersion'], '2.8.1 (471)');
      expect(info?['currentVersion'], '2.8.1 (470)');
      expect(DateTime.parse(info?['publishedAt'] as String), DateTime.utc(2026, 12, 28, 14, 3, 9));
    });

    test('the same or a lower code is not, whatever the name says', () async {
      serve(_file(code: 470, name: '9.0.0'));
      expect(await UpdateService.checkForUpdates(throwOnFailure: true), isNull);
      serve(_file(code: 469, name: '9.0.0'));
      expect(await UpdateService.checkForUpdates(throwOnFailure: true), isNull);
      serve(_file(code: 471, name: '1.0.0'));
      expect(await UpdateService.checkForUpdates(), isNotNull);
    });

    test('a skip covers that build at startup, not the next one', () async {
      await UpdateService.skipVersion('2.8.1 (471)');
      expect(await UpdateService.checkForUpdatesOnStartup(), isNull);
      expect(await UpdateService.checkForUpdates(), isNotNull, reason: 'asked for by hand');

      resetSharedPreferencesForTest();
      await UpdateService.skipVersion('2.8.1 (471)');
      serve(_file(code: 472));
      expect(await UpdateService.checkForUpdatesOnStartup(), isNotNull);
    });
  });

  test('the link is the install page, also when the file names another', () async {
    final data = jsonDecode(_file()) as Map<String, dynamic>;
    serve(jsonEncode({...data, 'url': 'https://example.com/x.apk', 'releaseUrl': 'https://example.com/x.apk'}));
    final info = await UpdateService.checkForUpdates();
    expect(info?['releaseUrl'], 'https://pleya.app/install');
    expect(info?['downloadAddress'], 'pleya.app/install');
    expect(info.toString(), isNot(contains('example.com')));
  });

  group('the request', () {
    test('goes to one fixed https address, without a query', () async {
      await UpdateService.checkForUpdates();
      final request = requests.single;
      expect('${request.url}', 'https://pleya.app/android-version.json');
      expect(request.method, 'GET');
      expect(request.headers, isEmpty);
      expect(request.followRedirects, isFalse);
    });

    test('puts nothing on the wire about the user, the device or a server', () async {
      final seen = <String, List<String>>{};
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) {
        request.headers.forEach((name, values) => seen[name] = values);
        request.response
          ..write(_file())
          ..close();
      });
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = AndroidUpdateCheck.createClient();
        await AndroidUpdateCheck.readBytes(client, Uri.parse('http://127.0.0.1:${server.port}/v'));
        client.close();
      }, _RealHttp());
      expect(seen.keys, everyElement(isIn(['host', 'user-agent', 'accept-encoding'])));
      expect(seen['user-agent'], ['Pleya']);
      expect(seen['accept-encoding'], ['gzip']);
    });

    test('a redirect is not followed', () async {
      var followed = false;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) {
        if (request.uri.path == '/elders') followed = true;
        request.response
          ..statusCode = request.uri.path == '/elders' ? 200 : 302
          ..headers.set('location', '/elders')
          ..write(_file())
          ..close();
      });
      await HttpOverrides.runWithHttpOverrides(() async {
        final client = AndroidUpdateCheck.createClient();
        await expectLater(
          AndroidUpdateCheck.readBytes(client, Uri.parse('http://127.0.0.1:${server.port}/v')),
          throwsFormatException,
        );
        client.close();
      }, _RealHttp());
      expect(followed, isFalse);
    });
  });

  group('no usable file means no notice and no error', () {
    final bodies = {
      'empty': '',
      'a web page': '<!doctype html><title>Pleya</title>',
      'cut off': _file().substring(0, 40),
      'a list': '[1]',
      'no code': _file(code: null),
      'code as text': _file(code: '471'),
      'a fractional code': _file(code: 471.5),
      'code zero': _file(code: 0),
      'a code Android refuses': _file(code: 2100000001),
      'no name': _file(name: null),
      'a name with other text': _file(name: '2.8.1 <b>hoi</b>'),
      'a very long name': _file(name: '2.${'8' * 400}'),
      'no date': _file(published: null),
      'a broken date': _file(published: 'gisteren'),
      'too large': _file() + ' ' * 5000,
    };
    for (final MapEntry(key: name, value: body) in bodies.entries) {
      test(name, () async {
        serve(body);
        expect(await UpdateService.checkForUpdatesOnStartup(), isNull);
        expect(await UpdateService.checkForUpdates(), isNull);
        await expectLater(UpdateService.checkForUpdates(throwOnFailure: true), throwsA(anything));
      });
    }

    for (final status in [204, 301, 302, 307, 404, 500]) {
      test('status $status', () async {
        serve(_file(), status: status, headers: {'location': 'https://example.com/'});
        expect(await UpdateService.checkForUpdatesOnStartup(), isNull);
        expect(requests, hasLength(1));
      });
    }

    test('no network', () async {
      AndroidUpdateCheck.debugClientFactory = () => MockClient((_) async => throw const SocketException('weg'));
      expect(await UpdateService.checkForUpdatesOnStartup(), isNull);
    });

    test('an endless body stops at the size limit', () async {
      var sent = 0;
      Stream<List<int>> endless() async* {
        while (true) {
          sent += 1024;
          yield List.filled(1024, 32);
        }
      }

      AndroidUpdateCheck.debugClientFactory = () =>
          MockClient.streaming((_, _) async => http.StreamedResponse(endless(), 200));
      expect(await UpdateService.checkForUpdatesOnStartup(), isNull);
      expect(sent, lessThan(10000));
    });

    testWidgets('a server that never answers is given up on', (tester) async {
      AndroidUpdateCheck.debugClientFactory = () => MockClient((_) => Completer<http.Response>().future);
      Object? error;
      unawaited(AndroidUpdateCheck.fetch().then<void>((_) {}, onError: (Object e) => error = e));
      await tester.pump(const Duration(seconds: 7));
      expect(error, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(error, isA<TimeoutException>());
    });

    test('a failed check does not use up the cooldown, a good one does', () async {
      serve('kapot');
      await UpdateService.checkForUpdatesOnStartup();
      expect(await UpdateService.shouldCheckForUpdates(), isTrue);
      serve(_file(code: 470));
      await UpdateService.checkForUpdatesOnStartup();
      expect(await UpdateService.shouldCheckForUpdates(), isFalse);
    });
  });
}

/// flutter_test answers every request with a 400; these two tests talk to a
/// server on the loopback address instead.
class _RealHttp extends HttpOverrides {}
