import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/services/trackers/simkl/simkl_auth_service.dart';
import 'package:pleya/services/trackers/simkl/simkl_client.dart';
import 'package:pleya/services/trackers/tracker_session.dart';
import 'package:pleya/services/trackers/tracker_user_agent.dart';
import 'package:pleya/services/trakt/trakt_auth_service.dart';
import 'package:pleya/services/trakt/trakt_client.dart';
import 'package:pleya/services/trakt/trakt_constants.dart';

void main() {
  tearDown(() => TrackerUserAgent.setAppVersion(''));

  test('app name and version, and nothing that is not a version number', () {
    expect(TrackerUserAgent.value, 'Pleya');
    TrackerUserAgent.setAppVersion('2.8.1');
    expect(TrackerUserAgent.value, 'Pleya/2.8.1');
    for (final odd in ['', '2.8.1 (mail@example.com)', '2.8.1\r\nX-Other: 1', 'alice']) {
      TrackerUserAgent.setAppVersion(odd);
      expect(TrackerUserAgent.value, 'Pleya', reason: odd);
    }
  });

  test('every Trakt and Simkl request carries it, signed in or not', () async {
    TrackerUserAgent.setAppVersion('2.8.1');
    final agents = <String, String?>{};
    final mock = MockClient((request) async {
      agents['${request.method} ${request.url.host}${request.url.path}'] = request.headers['User-Agent'];
      final body = request.url.path.endsWith('/code') || request.url.path.endsWith('/pin')
          ? {
              'device_code': 'dc',
              'user_code': 'UC',
              'verification_url': 'https://example.com/',
              'expires_in': 600,
              'interval': 5,
            }
          : <String, Object?>{};
      return http.Response(json.encode(body), 200);
    });
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final session = TrackerSession(
      accessToken: 'at',
      refreshToken: 'rt',
      expiresAt: now + 86400,
      createdAt: now,
      username: 'alice',
    );

    final traktAuth = TraktAuthService(httpClient: mock);
    await traktAuth.probe(await traktAuth.createDeviceCode());
    final trakt = TraktClient(session, onSessionInvalidated: () {}, httpClient: mock);
    await trakt.getTrending('movies');
    await trakt.addRatings(const {});
    await trakt.revoke();
    final simklAuth = SimklAuthService(httpClient: mock);
    await simklAuth.probe(await simklAuth.createDeviceCode());
    final simkl = SimklClient(session, onSessionInvalidated: () {}, httpClient: mock);
    await simkl.getUserSettings();
    await simkl.addToHistory(const {});

    expect(agents, hasLength(9));
    expect(agents.values.toSet(), {'Pleya/2.8.1'}, reason: '$agents');
    // The public reads (comments, title facts) use the same headers.
    expect(TraktConstants.headers(clientId: 'cid')['User-Agent'], 'Pleya/2.8.1');
  });
}
