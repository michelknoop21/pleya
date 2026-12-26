import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/models/trackers/device_code.dart';
import 'package:pleya/services/trackers/device_code_auth_service.dart';
import 'package:pleya/services/trakt/trakt_auth_service.dart';
import 'package:pleya/services/trakt/trakt_constants.dart';
import 'package:pleya/utils/app_logger.dart';

const _code = DeviceCode(
  deviceCode: 'dc',
  userCode: 'UC',
  verificationUrl: 'https://trakt.tv/activate',
  expiresIn: 600,
  interval: 5,
);

TraktAuthService _service(Future<http.Response> Function(http.Request) handler) =>
    TraktAuthService(httpClient: MockClient(handler));

void main() {
  test('uses the OAuth host for all account flows and the API host for data', () {
    final urls = <String, String>{
      '/oauth/device/code': TraktConstants.deviceCodeUrl,
      '/oauth/device/token': TraktConstants.deviceTokenUrl,
      '/oauth/token': TraktConstants.tokenUrl,
      '/oauth/revoke': TraktConstants.revokeUrl,
    };
    for (final entry in urls.entries) {
      expect(entry.value, 'https://auth.trakt.tv${entry.key}');
    }
    expect(TraktConstants.apiBase, 'https://api.trakt.tv');
  });

  test('the device flow runs on auth.trakt.tv and shows the address Trakt answers with', () async {
    final asked = <String>[];
    final service = _service((request) async {
      asked.add('${request.url.scheme}://${request.url.host}${request.url.path}');
      expect(request.followRedirects, isFalse);
      if (!request.url.path.endsWith('/code')) return http.Response('', 400);
      return http.Response(
        json.encode({
          'device_code': 'dc',
          'user_code': 'UC',
          'verification_url': 'https://auth.trakt.tv/activate',
          'expires_in': 600,
          'interval': 5,
        }),
        200,
      );
    });

    final code = await service.createDeviceCode();
    await service.probe(code);

    expect(asked, ['https://auth.trakt.tv/oauth/device/code', 'https://auth.trakt.tv/oauth/device/token']);
    expect(code.verificationUrl, 'https://auth.trakt.tv/activate');
    service.dispose();
  });

  test('a device-code answer that breaks off does not end up in the error', () async {
    final service = _service((_) async => http.Response('{"device_code":"SECRET","user_code":"UC","verif', 200));
    await expectLater(
      service.createDeviceCode(),
      throwsA(isA<FormatException>().having((e) => '$e', 'text', isNot(contains('SECRET')))),
    );
    service.dispose();
  });

  test('the activation address is https on trakt.tv, or the fixed one', () async {
    const fixed = 'https://auth.trakt.tv/activate';
    for (final (answered, shown) in <(Object?, String)>[
      ('https://trakt.tv/activate', 'https://trakt.tv/activate'),
      ('https://auth.trakt.tv/activate', fixed),
      ('http://trakt.tv/activate', fixed),
      ('http://evil.example/x?', fixed),
      ('https://evil.example/activate', fixed),
      ('https://eviltrakt.tv/activate', fixed),
      ('https://trakt.tv.evil.example/activate', fixed),
      ('https://trakt.tv@evil.example/activate', fixed),
      ('https://[', fixed),
      (null, fixed),
    ]) {
      final service = _service(
        (_) async => http.Response(
          json.encode({
            'device_code': 'dc',
            'user_code': 'UC',
            'verification_url': answered,
            'expires_in': 600,
            'interval': 5,
          }),
          200,
        ),
      );
      final code = await service.createDeviceCode();
      expect(code.verificationUrl, shown, reason: '$answered');
      expect(code.verificationUrlComplete, '$shown/UC');
      service.dispose();
    }
  });

  test('a refused or odd answer is reported by status and error code, never by body', () async {
    MemoryLogOutput.clearLogs();
    for (final status in [400, 401, 201]) {
      final service = _service(
        (_) async => http.Response('{"error":"invalid_client","access_token":"SECRET"}', status),
      );
      try {
        await service.probe(_code);
      } on DeviceCodeAuthFlowException catch (e) {
        expect('$e', allOf(contains('invalid_client'), isNot(contains('SECRET'))));
      }
      service.dispose();
    }
    final lines = MemoryLogOutput.getLogs().map((l) => '${l.message} ${l.error}').join('\n');
    expect(lines, allOf(contains('invalid_client'), isNot(contains('SECRET'))));
  });

  group('TraktAuthService.probe', () {
    test('sends the device code and client id, never a client_secret key', () async {
      late Map<String, dynamic> sent;
      final service = _service((request) async {
        expect(request.url.path, '/oauth/device/token');
        sent = json.decode(request.body) as Map<String, dynamic>;
        return http.Response('{}', 400);
      });

      await service.probe(_code);

      expect(sent.containsKey('client_secret'), isFalse);
      expect(sent['code'], 'dc');
      expect(sent.containsKey('client_id'), isTrue);
      service.dispose();
    });

    test('maps the documented statuses', () async {
      final expected = <int, Type>{
        200: DevicePollSuccess,
        400: DevicePollPending,
        404: DevicePollExpired,
        410: DevicePollExpired,
        409: DevicePollDenied,
        418: DevicePollDenied,
        429: DevicePollSlowDown,
        500: DevicePollPending,
      };
      for (final entry in expected.entries) {
        final service = _service((request) async => http.Response(entry.key == 200 ? '{}' : 'x', entry.key));
        expect((await service.probe(_code)).runtimeType, entry.value, reason: 'HTTP ${entry.key}');
        service.dispose();
      }
    });

    test('a refused client id is a hard failure, not a silent pending', () async {
      for (final status in [401, 422]) {
        final service = _service((request) async => http.Response('refused', status));
        await expectLater(service.probe(_code), throwsA(isA<DeviceCodeAuthFlowException>()), reason: 'HTTP $status');
        service.dispose();
      }
    });
  });

  test('isConfigured needs a client id and nothing else', () {
    expect(TraktConstants.configuredFor('abc'), isTrue);
    expect(TraktConstants.configuredFor(''), isFalse);
  });
}
