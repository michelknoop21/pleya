import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/services/trackers/tracker_exceptions.dart';
import 'package:pleya/services/trackers/tracker_session.dart';
import 'package:pleya/services/trakt/trakt_client.dart';
import 'package:pleya/utils/app_logger.dart';

int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

TrackerSession _session({
  String accessToken = 'access-old',
  String refreshToken = 'refresh-old',
  int? expiresAt,
  String? username = 'alice',
}) {
  final now = _now();
  return TrackerSession(
    accessToken: accessToken,
    refreshToken: refreshToken,
    expiresAt: expiresAt ?? now - 60,
    scope: 'public',
    createdAt: now - 3600,
    username: username,
  );
}

class _ClosableClient extends http.BaseClient {
  _ClosableClient(Future<http.Response> Function(http.Request) handler) : _inner = MockClient(handler);

  final MockClient _inner;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _inner.send(request);

  @override
  void close() => closed = true;
}

String _tokenBody({String accessToken = 'access-new', String refreshToken = 'refresh-new'}) {
  return json.encode({
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'expires_in': 86400,
    'scope': 'public',
    'created_at': _now(),
  });
}

void main() {
  group('TraktClient refresh', () {
    test('publishes refreshed tokens before retrying the API request', () async {
      final updates = <TrackerSession>[];
      final requests = <http.Request>[];
      final client = TraktClient(
        _session(),
        onSessionInvalidated: () => fail('refresh should not invalidate the session'),
        onSessionUpdated: updates.add,
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/oauth/token') {
            expect(json.decode(request.body), containsPair('refresh_token', 'refresh-old'));
            return http.Response(_tokenBody(), 200);
          }
          if (request.url.path == '/users/settings') {
            expect(request.headers['Authorization'], 'Bearer access-new');
            return http.Response(
              json.encode({
                'user': {'username': 'alice'},
              }),
              200,
            );
          }
          fail('Unexpected request: ${request.method} ${request.url}');
        }),
      );

      await client.getUserSettings();

      expect(requests.map((r) => r.url.path), ['/oauth/token', '/users/settings']);
      expect(updates, hasLength(1));
      expect(updates.single.accessToken, 'access-new');
      expect(updates.single.refreshToken, 'refresh-new');
      expect(updates.single.username, 'alice');
      expect(client.session.accessToken, 'access-new');

      client.dispose();
    });

    test('uses a newer broadcast session when another client refreshed first', () async {
      final releaseRefreshResponse = Completer<void>();
      var invalidated = 0;
      late final TraktClient client;
      client = TraktClient(
        _session(),
        onSessionInvalidated: () => invalidated++,
        onSessionUpdated: (_) {},
        httpClient: MockClient((request) async {
          expect(request.url.path, '/oauth/token');
          expect(json.decode(request.body), containsPair('refresh_token', 'refresh-old'));
          await releaseRefreshResponse.future;
          return http.Response(json.encode({'error': 'invalid_grant'}), 400);
        }),
      );

      final refresh = client.refresh();
      client.updateSession(_session(accessToken: 'access-new', refreshToken: 'refresh-new', expiresAt: _now() + 86400));
      releaseRefreshResponse.complete();

      final session = await refresh;

      expect(session.accessToken, 'access-new');
      expect(session.refreshToken, 'refresh-new');
      expect(invalidated, 0);

      client.dispose();
    });

    test('coalesces simultaneous refreshes for the same refresh token across clients', () async {
      final releaseRefreshResponse = Completer<void>();
      final updates = <String>[];
      var refreshPosts = 0;
      Future<http.Response> handleRequest(http.Request request) async {
        expect(request.url.path, '/oauth/token');
        refreshPosts++;
        await releaseRefreshResponse.future;
        return http.Response(_tokenBody(), 200);
      }

      final first = TraktClient(
        _session(),
        onSessionInvalidated: () => fail('first client should not invalidate'),
        onSessionUpdated: (session) => updates.add('first:${session.refreshToken}'),
        httpClient: MockClient(handleRequest),
      );
      final second = TraktClient(
        _session(),
        onSessionInvalidated: () => fail('second client should not invalidate'),
        onSessionUpdated: (session) => updates.add('second:${session.refreshToken}'),
        httpClient: MockClient(handleRequest),
      );

      final firstRefresh = first.refresh();
      final secondRefresh = second.refresh();
      await Future<void>.delayed(Duration.zero);
      releaseRefreshResponse.complete();

      final sessions = await Future.wait([firstRefresh, secondRefresh]);

      expect(refreshPosts, 1);
      expect(sessions.map((s) => s.refreshToken), ['refresh-new', 'refresh-new']);
      expect(updates, ['first:refresh-new', 'second:refresh-new']);

      first.dispose();
      second.dispose();
    });

    test('keeps the session connected after retryable refresh failures', () async {
      var invalidated = 0;
      final client = TraktClient(
        _session(),
        onSessionInvalidated: () => invalidated++,
        onSessionUpdated: (_) {},
        httpClient: MockClient((request) async => http.Response('temporary outage', 500)),
      );

      await expectLater(client.refresh(), throwsA(isA<TrackerAuthException>()));

      expect(invalidated, 0);
      expect(client.session.refreshToken, 'refresh-old');

      client.dispose();
    });

    test('invalidates the session after permanent refresh failures', () async {
      var invalidated = 0;
      final client = TraktClient(
        _session(),
        onSessionInvalidated: () => invalidated++,
        onSessionUpdated: (_) => fail('failed refresh should not publish a session'),
        httpClient: MockClient((request) async => http.Response(json.encode({'error': 'invalid_grant'}), 400)),
      );

      await expectLater(client.refresh(), throwsA(isA<TrackerAuthException>()));

      expect(invalidated, 1);
      expect(client.session.refreshToken, 'refresh-old');

      client.dispose();
    });

    test('coalesced waiters invalidate after permanent refresh failures', () async {
      final releaseRefreshResponse = Completer<void>();
      var ownerInvalidated = 0;
      var waiterInvalidated = 0;
      var refreshPosts = 0;

      Future<http.Response> handleRequest(http.Request request) async {
        expect(request.url.path, '/oauth/token');
        refreshPosts++;
        await releaseRefreshResponse.future;
        return http.Response(json.encode({'error': 'invalid_grant'}), 400);
      }

      final owner = TraktClient(
        _session(),
        onSessionInvalidated: () => ownerInvalidated++,
        onSessionUpdated: (_) => fail('failed refresh should not publish owner session'),
        httpClient: MockClient(handleRequest),
      );
      final waiter = TraktClient(
        _session(),
        onSessionInvalidated: () => waiterInvalidated++,
        onSessionUpdated: (_) => fail('failed refresh should not publish waiter session'),
        httpClient: MockClient(handleRequest),
      );

      final ownerRefresh = owner.refresh();
      final waiterRefresh = waiter.refresh();
      final ownerExpectation = expectLater(ownerRefresh, throwsA(isA<TrackerAuthException>()));
      final waiterExpectation = expectLater(waiterRefresh, throwsA(isA<TrackerAuthException>()));
      await Future<void>.delayed(Duration.zero);
      releaseRefreshResponse.complete();

      await ownerExpectation;
      await waiterExpectation;

      expect(refreshPosts, 2, reason: 'one per address, not one per client');
      expect(ownerInvalidated, 1);
      expect(waiterInvalidated, 1);

      owner.dispose();
      waiter.dispose();
    });
  });

  setUp(TraktClient.debugResetRefreshPause);

  group('TraktClient OAuth addresses', () {
    const invalidGrant = '{"error":"invalid_grant","error_description":"session not found"}';

    /// Answers per host; the hosts asked are collected in [asked].
    (TraktClient, List<String>, List<TrackerSession>, int Function()) build(
      Map<String, FutureOr<http.Response> Function(http.Request)> hosts,
    ) {
      final asked = <String>[];
      final updates = <TrackerSession>[];
      var invalidated = 0;
      final client = TraktClient(
        _session(),
        onSessionInvalidated: () => invalidated++,
        onSessionUpdated: updates.add,
        httpClient: MockClient((request) async {
          expect(request.url.scheme, 'https');
          expect(request.followRedirects, isFalse, reason: 'a redirect may not carry a token to another host');
          asked.add('${request.url.host}${request.url.path}');
          return await hosts[request.url.host]!(request);
        }),
      );
      return (client, asked, updates, () => invalidated);
    }

    test('refresh and revoke go to auth.trakt.tv only', () async {
      final (client, asked, updates, _) = build({
        'auth.trakt.tv': (r) => http.Response(r.url.path == '/oauth/token' ? _tokenBody() : '', 200),
      });
      await client.refresh();
      await client.revoke();
      expect(asked, ['auth.trakt.tv/oauth/token', 'auth.trakt.tv/oauth/revoke']);
      expect(updates.single.refreshToken, 'refresh-new');
      client.dispose();
    });

    for (final refusal in [(400, invalidGrant), (400, '{"error":"invalid_request"}'), (403, 'blocked'), (404, '')]) {
      test('a token refused with ${refusal.$1} ${refusal.$2} keeps working through the old address', () async {
        final (client, asked, updates, invalidated) = build({
          'auth.trakt.tv': (_) => http.Response(refusal.$2, refusal.$1),
          'api.trakt.tv': (r) {
            expect(json.decode(r.body), containsPair('refresh_token', 'refresh-old'));
            return http.Response(_tokenBody(), 200);
          },
        });
        await client.refresh();
        expect(asked, ['auth.trakt.tv/oauth/token', 'api.trakt.tv/oauth/token']);
        expect(invalidated(), 0);
        expect(updates.single.refreshToken, 'refresh-new');
        client.dispose();
      });
    }

    for (final old in [
      (400, invalidGrant),
      (400, '{"error":"invalid_request"}'),
      (400, '{"error":"unsupported_grant_type"}'),
      (401, '{"error":"invalid_client"}'),
      for (final status in [301, 302, 307, 308, 403, 404, 405, 410, 421, 426, 451]) (status, ''),
    ]) {
      test('invalid_grant ends the session unless the old address succeeds (old: $old)', () async {
        final (client, asked, _, invalidated) = build({
          'auth.trakt.tv': (_) => http.Response(invalidGrant, 400),
          'api.trakt.tv': (_) => http.Response(old.$2, old.$1),
        });
        await expectLater(client.refresh(), throwsA(isA<TrackerAuthException>()));
        expect(asked, hasLength(2));
        expect(invalidated(), 1);
        client.dispose();
      });
    }

    for (final old in [408, 429, 500, 502, 503]) {
      test('a passing failure of the old address ($old) keeps the session', () async {
        final (client, _, _, invalidated) = build({
          'auth.trakt.tv': (_) => http.Response(invalidGrant, 400),
          'api.trakt.tv': (_) => http.Response('', old),
        });
        await expectLater(client.refresh(), throwsA(isA<TrackerAuthException>()));
        expect(invalidated(), 0);
        client.dispose();
      });
    }

    test('invalid_grant from the old address alone does not end the session', () async {
      final (client, _, _, invalidated) = build({
        'auth.trakt.tv': (_) => http.Response('blocked', 403),
        'api.trakt.tv': (_) => http.Response(invalidGrant, 400),
      });
      await expectLater(client.refresh(), throwsA(isA<TrackerAuthException>()));
      expect(invalidated(), 0);
      client.dispose();
    });

    for (final status in [500, 502, 429, 408, 307]) {
      test('a $status is not offered to a second address: the exchange may have happened', () async {
        final (client, asked, _, invalidated) = build({
          'auth.trakt.tv': (_) => http.Response('', status, headers: {'location': 'https://example.invalid/'}),
        });
        await expectLater(client.refresh(), throwsA(isA<TrackerAuthException>()));
        expect(asked, ['auth.trakt.tv/oauth/token']);
        expect(invalidated(), 0);
        client.dispose();
      });
    }

    test('a lost connection is not offered to a second address either', () async {
      final (client, asked, _, invalidated) = build({'auth.trakt.tv': (_) => throw http.ClientException('gone')});
      await expectLater(client.refresh(), throwsA(isA<http.ClientException>()));
      expect(asked, ['auth.trakt.tv/oauth/token']);
      expect(invalidated(), 0);
      client.dispose();
    });

    test('no answer of the old address keeps the session', () async {
      final (client, _, _, invalidated) = build({
        'auth.trakt.tv': (_) => http.Response(invalidGrant, 400),
        'api.trakt.tv': (_) => throw http.ClientException('gone'),
      });
      await expectLater(client.refresh(), throwsA(isA<http.ClientException>()));
      expect(invalidated(), 0);
      client.dispose();
    });

    for (final (name, fail) in <(String, FutureOr<http.Response> Function())>[
      ('a 503', () => http.Response('', 503)),
      ('a lost connection', () => throw http.ClientException('gone')),
    ]) {
      test('five calls while the old address gives $name cost one refresh, for both clients', () async {
        var posts = 0;
        var ended = 0;
        Future<http.Response> answer(http.Request r) async {
          if (r.url.path != '/oauth/token') return http.Response('', 401);
          posts++;
          return r.url.host == 'auth.trakt.tv' ? http.Response(invalidGrant, 400) : await fail();
        }

        final clients = [
          for (var i = 0; i < 2; i++)
            TraktClient(_session(), onSessionInvalidated: () => ended++, httpClient: MockClient(answer)),
        ];
        for (var i = 0; i < 5; i++) {
          await expectLater(clients[i % 2].getUserSettings(), throwsA(isA<Exception>()));
        }
        expect(ended, 0);
        expect(posts, 2, reason: 'one offer to each address');

        TraktClient.debugResetRefreshPause();
        await expectLater(clients.first.getUserSettings(), throwsA(isA<Exception>()));
        expect(posts, 4, reason: 'after the pause it is tried again');
        for (final client in clients) {
          client.dispose();
        }
      });
    }

    test('a session renewed during the call to the old address is not ended', () async {
      late final TraktClient client;
      final (built, _, _, invalidated) = build({
        'auth.trakt.tv': (_) => http.Response(invalidGrant, 400),
        'api.trakt.tv': (_) {
          client.updateSession(_session(accessToken: 'access-2', refreshToken: 'refresh-2'));
          return http.Response(invalidGrant, 400);
        },
      });
      client = built;
      expect((await client.refresh()).refreshToken, 'refresh-2');
      expect(invalidated(), 0);
      client.dispose();
    });

    test('a disposed client still hands over the pair of a refresh on the wire, and asks nothing else', () async {
      final gate = Completer<void>();
      final sent = Completer<void>();
      final updates = <TrackerSession>[];
      final asked = <String>[];
      final inner = _ClosableClient((r) async {
        asked.add(r.url.path);
        sent.complete();
        await gate.future;
        return http.Response(_tokenBody(), 200);
      });
      final client = TraktClient(
        _session(),
        onSessionInvalidated: () {},
        onSessionUpdated: updates.add,
        httpClient: inner,
      );
      final call = expectLater(client.getUserSettings(), throwsA(isA<http.ClientException>()));
      await sent.future;
      client.dispose();
      expect(inner.closed, isFalse);
      gate.complete();
      await call;
      expect(updates.single.refreshToken, 'refresh-new');
      expect(asked, ['/oauth/token']);
      expect(inner.closed, isTrue);
    });

    test('revoke tells whether Trakt confirmed it', () async {
      for (final (answer, confirmed) in <(http.Response Function(), bool)>[
        (() => http.Response('', 200), true),
        (() => http.Response('', 401), false),
        (() => http.Response('', 503), false),
        (() => throw http.ClientException('gone'), false),
      ]) {
        final (client, _, _, _) = build({'auth.trakt.tv': (_) => answer()});
        expect(await client.revoke(), confirmed);
        client.dispose();
      }
    });

    test('a session that was renewed meanwhile is not refreshed at the old address', () async {
      late final TraktClient client;
      final (built, asked, _, _) = build({
        'auth.trakt.tv': (_) {
          client.updateSession(_session(accessToken: 'access-2', refreshToken: 'refresh-2'));
          return http.Response(invalidGrant, 400);
        },
      });
      client = built;
      expect((await client.refresh()).refreshToken, 'refresh-2');
      expect(asked, ['auth.trakt.tv/oauth/token']);
      client.dispose();
    });

    test('no answer of a token route ends up in a log line or an error', () async {
      final (client, _, _, _) = build({
        'auth.trakt.tv': (_) => http.Response('{"error":"refresh-old x","refresh_token":"SECRET-1"}', 400),
        'api.trakt.tv': (_) => http.Response('{"access_token":"SECRET-2",', 200),
      });
      MemoryLogOutput.clearLogs();
      Object? error;
      try {
        await client.refresh();
      } catch (e) {
        error = e;
      }
      expect(error, isA<FormatException>());
      final lines = MemoryLogOutput.getLogs().map((l) => '${l.message} ${l.error}').join('\n');
      expect(lines, contains('HTTP 400'));
      for (final text in [lines, '$error']) {
        expect(text, isNot(contains('SECRET')));
        expect(text, isNot(contains('refresh-old')));
      }
      client.dispose();
    });
  });

  group('TraktClient without a client secret', () {
    test('refresh sends the measured shape and no client_secret key', () async {
      late Map<String, dynamic> sent;
      final client = TraktClient(
        _session(),
        onSessionInvalidated: () {},
        onSessionUpdated: (_) {},
        httpClient: MockClient((request) async {
          if (request.url.path == '/oauth/token') {
            sent = json.decode(request.body) as Map<String, dynamic>;
            return http.Response(_tokenBody(), 200);
          }
          return http.Response('{}', 200);
        }),
      );

      await client.refresh();

      expect(sent.containsKey('client_secret'), isFalse);
      expect(sent['grant_type'], 'refresh_token');
      expect(sent['refresh_token'], 'refresh-old');
      expect(sent['redirect_uri'], 'urn:ietf:wg:oauth:2.0:oob');
      expect(sent['client_id'], isA<String>());
      client.dispose();
    });

    test('revoke sends no client_secret key', () async {
      late Map<String, dynamic> sent;
      final client = TraktClient(
        _session(),
        onSessionInvalidated: () {},
        httpClient: MockClient((request) async {
          sent = json.decode(request.body) as Map<String, dynamic>;
          return http.Response('{}', 200);
        }),
      );

      await client.revoke();

      expect(sent.containsKey('client_secret'), isFalse);
      expect(sent['token'], 'access-old');
      client.dispose();
    });

    for (final refusal in [
      (400, json.encode({'error': 'invalid_client'})),
      (401, 'Unauthorized'),
      (403, '<html>blocked</html>'),
    ]) {
      test('a ${refusal.$1} without invalid_grant keeps the session', () async {
        var invalidated = 0;
        final client = TraktClient(
          _session(),
          onSessionInvalidated: () => invalidated++,
          onSessionUpdated: (_) {},
          httpClient: MockClient((request) async => http.Response(refusal.$2, refusal.$1)),
        );

        await expectLater(client.refresh(), throwsA(isA<TrackerAuthException>()));

        expect(invalidated, 0);
        expect(client.session.refreshToken, 'refresh-old');
        client.dispose();
      });
    }

    test('a 401 with invalid_grant still ends the session', () async {
      var invalidated = 0;
      final client = TraktClient(
        _session(),
        onSessionInvalidated: () => invalidated++,
        onSessionUpdated: (_) {},
        httpClient: MockClient((request) async => http.Response(json.encode({'error': 'invalid_grant'}), 401)),
      );

      await expectLater(client.refresh(), throwsA(isA<TrackerAuthException>()));

      expect(invalidated, 1);
      client.dispose();
    });
  });
}
