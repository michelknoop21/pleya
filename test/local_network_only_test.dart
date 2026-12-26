import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pleya/utils/udp_broadcast_sockets.dart';

import 'test_helpers/local_network_only.dart';

/// `test/flutter_test_config.dart` is what installs the guard here: nothing in
/// this file does.
void main() {
  test('every test runs behind the guard', () {
    expect(HttpOverrides.current, isA<LocalNetworkOnly>());
    expect(UdpBroadcastSockets.limitedBroadcastAddress.isLoopback, isTrue);
  });

  // Names and addresses that do not exist, so that a broken guard reaches no one.
  test('an address elsewhere is refused before its name is looked up, and says why', () async {
    for (final url in [
      'https://service.invalid/user',
      'http://server.invalid:8832/',
      'http://172.31.255.254:32400/',
      'http://[2001:db8::1]/',
    ]) {
      await expectLater(
        http.get(Uri.parse(url)),
        throwsA(
          isA<http.ClientException>().having((e) => e.message, 'message', contains('Tests stay on this machine')),
        ),
      );
    }
    expect(LocalNetworkOnly.takeRefused(), [
      'service.invalid:443',
      'server.invalid:8832',
      '172.31.255.254:32400',
      '2001:db8::1:80',
    ]);
  });

  test('a server on this machine answers, and an address set aside for examples is just not there', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final asked = <String>[];
    server.listen((request) {
      asked.add(request.uri.toString());
      request.response
        ..write('ok')
        ..close();
    });
    for (final host in ['127.0.0.1', 'localhost']) {
      expect((await http.get(Uri.parse('http://$host:${server.port}/'))).body, 'ok');
    }
    expect(asked, ['/', '/'], reason: 'asked directly, not through a proxy of the environment');
    await expectLater(http.get(Uri.parse('http://192.0.2.1/')), throwsA(isA<http.ClientException>()));
    expect(LocalNetworkOnly.takeRefused(), isEmpty);
  });

  test('an announcement to the network stays on this machine', () async {
    final listener = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(listener.close);
    final heard = Completer<InternetAddress>();
    listener.listen((_) {
      if (listener.receive() case final datagram? when !heard.isCompleted) heard.complete(datagram.address);
    });
    final sockets = await UdpBroadcastSockets.bind();
    addTearDown(sockets.close);
    sockets.send([1], UdpBroadcastSockets.limitedBroadcastAddress, listener.port);
    expect((await heard.future.timeout(const Duration(seconds: 5))).isLoopback, isTrue);
  });

  test('code that takes a refusal for a server that is away still fails its test', () async {
    expect(LocalNetworkOnly.expectStayedHome, returnsNormally);
    HttpOverrides.current!.createHttpClient(null).getUrl(Uri.parse('http://server.invalid/')).ignore();
    await pumpEventQueue();
    expect(LocalNetworkOnly.expectStayedHome, throwsA(isA<TestFailure>()));
    expect(LocalNetworkOnly.expectStayedHome, returnsNormally, reason: 'the next test starts clean');
    final source = File('test/flutter_test_config.dart').readAsStringSync();
    expect(source, contains('tearDown(LocalNetworkOnly.expectStayedHome);'));
    expect(source, contains('tearDownAll(LocalNetworkOnly.expectStayedHome);'));
  });

  test('no other test takes the guard away', () {
    // Run by hand against a real server, and skipped without its address.
    bool live(String path) =>
        path.contains('/live/') || path.endsWith('_live_test.dart') || path.endsWith('_live_nas_test.dart');
    const own = {
      'test/local_network_only_test.dart',
      'test/test_helpers/local_network_only.dart',
      // Sends every address to its own server on this machine.
      'test/providers/trakt_account_provider_test.dart',
    };
    for (final file in Directory('test').listSync(recursive: true).whereType<File>()) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart') || live(path) || own.contains(path)) continue;
      final source = file.readAsStringSync();
      expect(
        source,
        isNot(matches(RegExp(r'HttpOverrides\.global = null|extends HttpOverrides|loopbackOnlyForTest = false'))),
        reason: path,
      );
    }
  });
}
