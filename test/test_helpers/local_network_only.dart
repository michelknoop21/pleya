import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/udp_broadcast_sockets.dart';

/// Keeps a test on this machine: only a loopback address is connected to, and
/// anything else is refused before a name is even looked up.
///
/// `test/flutter_test_config.dart` puts this under every test. A test that needs
/// a real [HttpClient] past the 400 of flutter_test, for a server it runs itself
/// on 127.0.0.1, sets it again: `HttpOverrides.global = LocalNetworkOnly()`.
///
/// Not covered: `WebSocket.connect` without a client of its own (Dart keeps one
/// that flutter_test made before this runs), a bare `Socket` and other programs
/// a test starts. Those need a server on 127.0.0.1 by themselves.
class LocalNetworkOnly extends HttpOverrides {
  /// What was refused since the last [takeRefused].
  static final List<String> _refused = [];

  static List<String> takeRefused() {
    final refused = [..._refused];
    _refused.clear();
    return refused;
  }

  /// Fails when something was refused since the last look.
  static void expectStayedHome() =>
      expect(takeRefused(), isEmpty, reason: 'A test may not reach the network. Use a fake client or a local server');

  static void install() {
    HttpOverrides.global = LocalNetworkOnly();
    UdpBroadcastSockets.loopbackOnlyForTest = true;
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = (url, _, _) async {
      if (!isLoopback(url.host)) {
        if (!isNowhere(url.host)) _refused.add('${url.host}:${url.port}');
        throw SocketException(refusal(url.host), port: url.port);
      }
      return url.isScheme('https') || url.isScheme('wss')
          ? await SecureSocket.startConnect(url.host, url.port, context: context)
          : await Socket.startConnect(url.host, url.port);
    };

  static String refusal(String host) =>
      'Tests stay on this machine: $host was not contacted. Use a fake client, or a server on 127.0.0.1';

  static bool isLoopback(String host) => host == 'localhost' || (InternetAddress.tryParse(host)?.isLoopback ?? false);

  /// The addresses set aside for examples (RFC 5737). A test uses one for a host
  /// that is not there: refused like any other, and no mistake.
  static bool isNowhere(String host) =>
      InternetAddress.tryParse(host)?.type == InternetAddressType.IPv4 &&
      const ['192.0.2.', '198.51.100.', '203.0.113.'].any(host.startsWith);
}
