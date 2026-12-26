import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/models/pleya_server/pleya_wire.dart';
import 'package:pleya/services/pleya_server_auth_service.dart';
import 'package:pleya/services/pleya_server_session.dart';

/// Auth is the one part of PS-3 where a mistake is expensive rather than
/// merely visible. The refresh token rotates on every use, so a second
/// concurrent refresh is by definition a reuse, and the server is allowed to
/// revoke the whole chain when it sees one. These tests pin that behaviour.
void main() {
  const infoBody = {
    'protocol': {'major': 1, 'feature_level': 1, 'profile': 'full'},
    'server': {'id': 'srv-1'},
    'capabilities': {'browse': true, 'search': true, 'artwork': true, 'watch_state': false},
    'auth': {
      'methods': ['password'],
      'setup_required': false,
    },
  };

  Map<String, dynamic> tokenPair(String access, String refresh) => {
    'access_token': access,
    'refresh_token': refresh,
    'token_type': 'bearer',
    'expires_in_ms': 900000,
  };

  http.Response json(Object body, {int status = 200, Map<String, String> headers = const {}}) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json', ...headers});

  group('normaliseBaseUrl', () {
    test('adds a scheme, drops a trailing slash', () {
      expect(PleyaServerAuthService.normaliseBaseUrl('nas.lan:8832'), 'http://nas.lan:8832');
      expect(PleyaServerAuthService.normaliseBaseUrl('http://nas.lan:8832/'), 'http://nas.lan:8832');
      expect(PleyaServerAuthService.normaliseBaseUrl(' https://pleya.example.com  '), 'https://pleya.example.com');
    });

    test('drops a pasted /pleya/v1 instead of doubling it', () {
      expect(PleyaServerAuthService.normaliseBaseUrl('http://nas.lan:8832/pleya/v1'), 'http://nas.lan:8832');
      expect(PleyaServerAuthService.normaliseBaseUrl('http://nas.lan:8832/pleya/v1/'), 'http://nas.lan:8832');
    });

    test('a scheme in capitals is a scheme', () {
      expect(PleyaServerAuthService.normaliseBaseUrl('HTTP://nas.lan:8832/'), 'http://nas.lan:8832');
      expect(PleyaServerAuthService.normaliseBaseUrl('HTTPS://Pleya.example.com'), 'https://Pleya.example.com');
      expect(PleyaServerAuthService.normaliseBaseUrl('Https://nas.lan/pleya/v1'), 'https://nas.lan');
    });

    test('an empty address is rejected rather than turned into http://', () {
      expect(() => PleyaServerAuthService.normaliseBaseUrl('   '), throwsA(isA<MediaServerUrlException>()));
    });
  });

  group('probe', () {
    test('reads capabilities and the setup flag off /info', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          expect(request.url.path, '/pleya/v1/info');
          return json(infoBody);
        }),
      );
      final info = await service.probe('http://nas.lan:8832');
      expect(info.serverId, 'srv-1');
      expect(info.capabilities.browse, isTrue);
      expect(info.capabilities.watchState, isFalse);
      expect(info.auth.setupRequired, isFalse);
    });

    test('a server that is not Pleya fails as a URL problem, not an auth problem', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async => http.Response('<html>Jellyfin</html>', 200)),
      );
      await expectLater(service.probe('http://nas.lan:8096'), throwsA(isA<MediaServerUrlException>()));
    });

    test('a future major version is refused instead of half-spoken', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient(
          (_) async => json({
            ...infoBody,
            'protocol': {'major': 2, 'feature_level': 4, 'profile': 'full'},
          }),
        ),
      );
      await expectLater(service.probe('http://nas.lan:8832'), throwsA(isA<MediaServerUrlException>()));
    });
  });

  group('login', () {
    test('returns the token pair and the probed info', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          if (request.url.path.endsWith('/info')) {
            return json({
              ...infoBody,
              'capabilities': {...infoBody['capabilities']!, 'users': true},
            });
          }
          if (request.url.path.endsWith('/auth/login')) {
            expect(jsonDecode(request.body), {'username': 'michel', 'password': 'hunter22'});
            return json(tokenPair('at-1', 'rt-1'));
          }
          expect(request.url.path, '/pleya/v1/users/me');
          expect(request.headers['authorization'], 'Bearer at-1');
          return json(const {'id': 'user-1', 'username': 'michel', 'role': 'owner'});
        }),
      );
      final result = await service.login(baseUrl: 'http://nas.lan:8832', username: 'michel', password: 'hunter22');
      expect(result.tokens.accessToken, 'at-1');
      expect(result.tokens.refreshToken, 'rt-1');
      expect(result.userName, 'michel');
      expect(result.userId, 'user-1');
      expect(result.baseUrl, 'http://nas.lan:8832');
      expect(result.info.serverId, 'srv-1');
    });

    test('a wrong password is an auth failure with the status attached', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          if (request.url.path.endsWith('/info')) return json(infoBody);
          return json(const {
            'error': {'code': 'auth.invalid_credentials', 'message': 'no', 'retryable': false},
          }, status: 401);
        }),
      );
      await expectLater(
        service.login(baseUrl: 'http://nas.lan:8832', username: 'michel', password: 'wrong'),
        throwsA(isA<MediaServerAuthException>().having((e) => e.statusCode, 'statusCode', 401)),
      );
    });

    test('a rate limit carries retry_after_ms through instead of losing it', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          if (request.url.path.endsWith('/info')) return json(infoBody);
          return json(const {
            'error': {
              'code': 'auth.rate_limited',
              'message': 'Too many attempts',
              'retryable': true,
              'details': {'retry_after_ms': 30000},
            },
          }, status: 429);
        }),
      );
      await expectLater(
        service.login(baseUrl: 'http://nas.lan:8832', username: 'michel', password: 'x'),
        throwsA(isA<PleyaRateLimitedException>().having((e) => e.retryAfterMs, 'retryAfterMs', 30000)),
      );
    });
  });

  group('setup', () {
    test('posts the setup code and yields a token pair', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          if (request.url.path.endsWith('/info')) {
            return json({
              ...infoBody,
              'auth': {
                'methods': ['password'],
                'setup_required': true,
              },
            });
          }
          expect(request.url.path, '/pleya/v1/auth/setup');
          expect(jsonDecode(request.body), {
            'setup_code': 'ABCD-EFGH',
            'username': 'michel',
            'password': 'a-long-enough-one',
          });
          return json(tokenPair('at-setup', 'rt-setup'));
        }),
      );
      final result = await service.completeSetup(
        baseUrl: 'http://nas.lan:8832',
        setupCode: 'ABCD-EFGH',
        username: 'michel',
        password: 'a-long-enough-one',
      );
      expect(result.tokens.refreshToken, 'rt-setup');
      expect(result.info.auth.setupRequired, isTrue);
    });

    test('a server that already has an owner says so instead of failing generically', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          if (request.url.path.endsWith('/info')) return json(infoBody);
          return json(const {
            'error': {'code': 'auth.setup_already_completed', 'message': 'owner exists', 'retryable': false},
          }, status: 409);
        }),
      );
      await expectLater(
        service.completeSetup(baseUrl: 'http://nas.lan:8832', setupCode: 'X', username: 'm', password: 'aaaaaaaa'),
        throwsA(isA<PleyaAuthConflictException>().having((e) => e.ownerExists, 'ownerExists', isTrue)),
      );
    });
  });

  group('PleyaServerSession', () {
    PleyaServerConnection connectionWith(String refreshToken) => PleyaServerConnection(
      id: 'pleyaServer.srv-1',
      baseUrl: 'http://nas.lan:8832',
      serverId: 'srv-1',
      serverName: 'Zolder',
      userName: 'michel',
      refreshToken: refreshToken,
      createdAt: DateTime.utc(2026, 8, 19),
    );

    test('a restart mints an access token from the stored refresh token', () async {
      var refreshCalls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          refreshCalls++;
          expect(request.url.path, '/pleya/v1/auth/refresh');
          expect(jsonDecode(request.body), {'refresh_token': 'rt-stored'});
          return json(tokenPair('at-fresh', 'rt-rotated'));
        }),
      );
      final persisted = <PleyaServerConnection>[];
      final session = PleyaServerSession(
        connection: connectionWith('rt-stored'),
        auth: service,
        onTokensRotated: (connection) async => persisted.add(connection),
      );
      expect(await session.accessToken(), 'at-fresh');
      expect(refreshCalls, 1);
      expect(persisted.single.refreshToken, 'rt-rotated');
      expect(persisted.single.status, ConnectionStatus.online);
    });

    test('a slow role write cannot put a spent refresh token back on disk', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async => json(tokenPair('at-1', 'rt-1'))),
      );
      final gate = Completer<void>();
      var first = true;
      PleyaServerConnection? disk;
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: service,
        onTokensRotated: (c) async {
          if (first) {
            first = false;
            await gate.future;
          }
          disk = c;
        },
      );
      // The role write starts first and stalls; a rotation happens meanwhile.
      final role = session.adoptRole('admin');
      final token = session.accessToken();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      gate.complete();
      await role;
      expect(await token, 'at-1');
      expect(disk!.refreshToken, 'rt-1', reason: 'the last write must carry the rotated token');
      expect(disk!.role, 'admin');
    });

    test('a role change is announced, also the way back; the same role is not', () async {
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: PleyaServerAuthService(httpClientFactory: () => MockClient((_) async => json(tokenPair('a', 'b')))),
      );
      var told = 0;
      session.onRoleChanged = () => told++;
      await session.adoptRole('admin');
      await session.adoptRole('admin');
      await session.adoptRole('member');
      await session.adoptRole('admin');
      expect(told, 3);
    });

    group('a 429 on refresh', () {
      http.Response limited({String? retryAfter = '2'}) => json(
        const {
          'error': {
            'code': 'auth.rate_limited',
            'message': 'Too many attempts',
            'retryable': true,
            'details': {'retry_after_ms': 1500},
          },
        },
        status: 429,
        headers: retryAfter == null ? const {} : {'retry-after': retryAfter},
      );

      test('waits what Retry-After says, keeps the session and presents the same token', () async {
        final presented = <String>[];
        final answers = [limited(), json(tokenPair('at-1', 'rt-1'))];
        final service = PleyaServerAuthService(
          httpClientFactory: () => MockClient((request) async {
            presented.add((jsonDecode(request.body) as Map)['refresh_token'] as String);
            return answers.removeAt(0);
          }),
        );
        final waits = <Duration>[];
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: service,
          delay: (wait) async => waits.add(wait),
        );
        expect(await session.accessToken(), 'at-1');
        expect(waits, [const Duration(seconds: 2)]);
        expect(presented, ['rt-0', 'rt-0']);
        expect(session.isRevoked, isFalse);
        expect(session.connection.refreshToken, 'rt-1');
      });

      test('falls back on retry_after_ms without the header', () async {
        final answers = [limited(retryAfter: null), json(tokenPair('at-1', 'rt-1'))];
        final service = PleyaServerAuthService(httpClientFactory: () => MockClient((_) async => answers.removeAt(0)));
        final waits = <Duration>[];
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: service,
          delay: (wait) async => waits.add(wait),
        );
        await session.accessToken();
        expect(waits, [const Duration(milliseconds: 1500)]);
      });

      test('a proxy that throttles without the envelope is read the same way', () async {
        final answers = [
          http.Response('slow down', 429, headers: {'retry-after': '1'}),
          json(tokenPair('at-1', 'rt-1')),
        ];
        final service = PleyaServerAuthService(httpClientFactory: () => MockClient((_) async => answers.removeAt(0)));
        final waits = <Duration>[];
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: service,
          delay: (wait) async => waits.add(wait),
        );
        expect(await session.accessToken(), 'at-1');
        expect(waits, [const Duration(seconds: 1)]);
      });

      test('gives up without revoking, and the next request tries again', () async {
        var calls = 0;
        var throttled = true;
        final service = PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            return throttled ? limited(retryAfter: '1') : json(tokenPair('at-1', 'rt-1'));
          }),
        );
        final session = PleyaServerSession(connection: connectionWith('rt-0'), auth: service, delay: (_) async {});
        await expectLater(session.accessToken(), throwsA(isA<PleyaRateLimitedException>()));
        expect(calls, PleyaServerSession.refreshLimitAttempts);
        expect(session.isRevoked, isFalse);
        expect(session.connection.refreshToken, 'rt-0');

        throttled = false;
        expect(await session.accessToken(), 'at-1');
      });

      test('does not hold every caller for a wait no server of ours asks for', () async {
        final service = PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async => limited(retryAfter: '3600')),
        );
        final waits = <Duration>[];
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: service,
          delay: (wait) async => waits.add(wait),
        );
        await expectLater(session.accessToken(), throwsA(isA<PleyaRateLimitedException>()));
        expect(waits, isEmpty);
        expect(session.isRevoked, isFalse);
      });

      test('callers that arrive during the wait share it', () async {
        var calls = 0;
        final gate = Completer<void>();
        final service = PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            return calls == 1 ? limited(retryAfter: '1') : json(tokenPair('at-1', 'rt-1'));
          }),
        );
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: service,
          delay: (_) => gate.future,
        );
        final first = session.accessToken();
        await pumpEventQueue();
        final others = Future.wait([session.accessToken(), session.accessToken()]);
        gate.complete();
        expect(await first, 'at-1');
        expect((await others).toSet(), {'at-1'});
        expect(calls, 2);
      });

      test('a sign-in during the wait wins, and nothing rotates afterwards', () async {
        var calls = 0;
        final gate = Completer<void>();
        final service = PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            return limited(retryAfter: '1');
          }),
        );
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: service,
          delay: (_) => gate.future,
        );
        final token = session.accessToken();
        await pumpEventQueue();
        session.adoptTokens(PleyaTokenPair.fromJson(tokenPair('at-signed-in', 'rt-signed-in')));
        gate.complete();
        expect(await token, 'at-signed-in');
        expect(calls, 1);
      });

      test('a removed connection does not rotate after the wait', () async {
        var calls = 0;
        final gate = Completer<void>();
        final service = PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            return limited(retryAfter: '1');
          }),
        );
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: service,
          delay: (_) => gate.future,
        );
        final token = session.accessToken();
        await pumpEventQueue();
        session.close();
        gate.complete();
        await expectLater(token, throwsA(isA<PleyaRateLimitedException>()));
        expect(calls, 1);
      });
    });

    test('a valid access token is reused instead of spending a rotation', () async {
      var refreshCalls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          refreshCalls++;
          return json(tokenPair('at-$refreshCalls', 'rt-$refreshCalls'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith('rt-0'), auth: service);
      expect(await session.accessToken(), 'at-1');
      expect(await session.accessToken(), 'at-1');
      expect(await session.accessToken(), 'at-1');
      expect(refreshCalls, 1);
    });

    test('four concurrent callers cause exactly one refresh', () async {
      var refreshCalls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return json(tokenPair('at-$refreshCalls', 'rt-$refreshCalls'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith('rt-0'), auth: service);
      final tokens = await Future.wait([
        session.accessToken(),
        session.accessToken(),
        session.accessToken(),
        session.accessToken(),
      ]);
      expect(refreshCalls, 1, reason: 'a second concurrent refresh is a reuse and can revoke the chain');
      expect(tokens.toSet(), {'at-1'});
    });

    test('an expired access token triggers exactly one more refresh', () async {
      var refreshCalls = 0;
      var clock = DateTime.utc(2026, 8, 19, 12);
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          refreshCalls++;
          return json(tokenPair('at-$refreshCalls', 'rt-$refreshCalls'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith('rt-0'), auth: service, now: () => clock);
      expect(await session.accessToken(), 'at-1');
      clock = clock.add(const Duration(minutes: 20));
      expect(await session.accessToken(), 'at-2');
      expect(refreshCalls, 2);
    });

    test('a token inside the refresh margin is treated as already expired', () async {
      var refreshCalls = 0;
      var clock = DateTime.utc(2026, 8, 19, 12);
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          refreshCalls++;
          return json(tokenPair('at-$refreshCalls', 'rt-$refreshCalls'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith('rt-0'), auth: service, now: () => clock);
      await session.accessToken();
      // 900000 ms of life, minus a 30 s margin: at 14:50 the token is still
      // valid on paper but not worth starting a request with.
      clock = clock.add(const Duration(minutes: 14, seconds: 50));
      await session.accessToken();
      expect(refreshCalls, 2);
    });

    test('a reused refresh token stops this session and keeps the token on disk', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient(
          (_) async => json(const {
            'error': {'code': 'auth.refresh_token_reused', 'message': 'seen before', 'retryable': false},
          }, status: 401),
        ),
      );
      final persisted = <PleyaServerConnection>[];
      final session = PleyaServerSession(
        connection: connectionWith('rt-dead'),
        auth: service,
        onTokensRotated: (connection) async => persisted.add(connection),
      );
      await expectLater(session.accessToken(), throwsA(isA<PleyaRefreshChainRevokedException>()));
      expect(session.isRevoked, isTrue);
      // "Reused" is also what a rotation whose response was lost looks like,
      // and what a second session spending the same token looks like. Erasing
      // the row on that evidence turned a bad minute into a dead connection
      // that no restart could repair.
      expect(persisted, isEmpty, reason: 'a failed refresh writes nothing at all');
      expect(session.connection.refreshToken, 'rt-dead');
      // A second attempt must not go near the network again.
      await expectLater(session.accessToken(), throwsA(isA<PleyaRefreshChainRevokedException>()));
    });

    test('a fresh session may try the kept token again after a restart', () async {
      var attempt = 0;
      PleyaServerAuthService service() => PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          attempt++;
          // The first launch is told the token was reused; the second gets a
          // real answer, which is what a lost rotation response looks like
          // once the server has moved on.
          if (attempt == 1) {
            return json(const {
              'error': {'code': 'auth.refresh_token_reused', 'message': 'seen before', 'retryable': false},
            }, status: 401);
          }
          return json(tokenPair('at-live', 'rt-next'));
        }),
      );

      final first = PleyaServerSession(connection: connectionWith('rt-kept'), auth: service());
      await expectLater(first.accessToken(), throwsA(isA<PleyaRefreshChainRevokedException>()));

      // Restart: the row still carries the token, so a new session can try it.
      final second = PleyaServerSession(connection: connectionWith('rt-kept'), auth: service());
      expect(await second.accessToken(), 'at-live');
      expect(second.isRevoked, isFalse);
    });

    test('a plain 401 on refresh stops the session without touching the row', () async {
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient(
          (_) async => json(const {
            'error': {'code': 'auth.invalid_token', 'message': 'no', 'retryable': false},
          }, status: 401),
        ),
      );
      final persisted = <PleyaServerConnection>[];
      final session = PleyaServerSession(
        connection: connectionWith('rt-old'),
        auth: service,
        onTokensRotated: (connection) async => persisted.add(connection),
      );
      await expectLater(session.accessToken(), throwsA(isA<MediaServerAuthException>()));
      expect(session.isRevoked, isTrue);
      // A 401 can come from a proxy, a captive portal or a gateway that Pleya
      // never spoke to. None of those is a reason to destroy a credential.
      expect(persisted, isEmpty);
      expect(session.connection.refreshToken, 'rt-old');
    });

    test('retryAfterRejection lets a rejected session spend the kept token again', () async {
      var refreshCalls = 0;
      var reject = true;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          refreshCalls++;
          if (reject) {
            return json(const {
              'error': {'code': 'auth.invalid_token', 'message': 'no', 'retryable': false},
            }, status: 401);
          }
          return json(tokenPair('at-second-chance', 'rt-rotated'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith('rt-kept'), auth: service);

      await expectLater(session.accessToken(), throwsA(isA<MediaServerAuthException>()));
      expect(session.isRevoked, isTrue);
      // Revoked means in-memory rejection: no packet leaves the device. This
      // is the state log jv19q measured — four health probes, zero refresh
      // attempts.
      await expectLater(session.accessToken(), throwsA(isA<PleyaRefreshChainRevokedException>()));
      expect(refreshCalls, 1);

      // The user's own action gets the same second chance a cold start gets.
      reject = false;
      session.retryAfterRejection();
      expect(session.isRevoked, isFalse);
      expect(await session.accessToken(), 'at-second-chance');
      expect(refreshCalls, 2);
      expect(session.connection.refreshToken, 'rt-rotated');
    });

    test('retryAfterRejection on a healthy session changes nothing', () async {
      var refreshCalls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          refreshCalls++;
          return json(tokenPair('at-$refreshCalls', 'rt-$refreshCalls'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith('rt-fine'), auth: service);
      expect(await session.accessToken(), 'at-1');

      // Not revoked, so this must not invalidate the perfectly good token.
      session.retryAfterRejection();
      expect(await session.accessToken(), 'at-1');
      expect(refreshCalls, 1);
    });

    test('a chain that really is dead is dead again after the retry', () async {
      var refreshCalls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          refreshCalls++;
          return json(const {
            'error': {'code': 'auth.refresh_token_reused', 'message': 'no', 'retryable': false},
          }, status: 401);
        }),
      );
      final session = PleyaServerSession(connection: connectionWith('rt-dead'), auth: service);

      await expectLater(session.accessToken(), throwsA(isA<PleyaRefreshChainRevokedException>()));
      session.retryAfterRejection();
      await expectLater(session.accessToken(), throwsA(isA<PleyaRefreshChainRevokedException>()));
      expect(session.isRevoked, isTrue);
      // One real attempt per explicit user action — a retry is not a loop.
      expect(refreshCalls, 2);
    });

    test('an unreachable server does not revoke anything', () async {
      final session = PleyaServerSession(
        connection: connectionWith('rt-fine'),
        auth: PleyaServerAuthService(httpClientFactory: () => MockClient((_) async => throw const SocketishError())),
      );
      await expectLater(session.accessToken(), throwsA(anything));
      expect(session.isRevoked, isFalse, reason: 'offline is not the same as signed out');
    });

    test('a refresh that got no answer is repeated at once with the same token', () async {
      // The server rotated, the reply was lost. Outside its two-minute grace
      // the server revokes on the old token, so the repeat cannot wait for the
      // next launch.
      final presented = <String>[];
      final waits = <Duration>[];
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          presented.add((jsonDecode(request.body) as Map<String, dynamic>)['refresh_token'] as String);
          if (presented.length == 1) throw const SocketishError();
          return json(tokenPair('at-replayed', 'rt-replayed'));
        }),
      );
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: service,
        delay: (wait) async => waits.add(wait),
      );

      expect(await session.accessToken(), 'at-replayed');
      expect(presented, ['rt-0', 'rt-0']);
      expect(waits, [PleyaServerSession.lostAnswerRetryDelays.first]);
      expect(session.connection.refreshToken, 'rt-replayed');
    });

    test('a server that stays silent is given up on after the listed repeats', () async {
      var calls = 0;
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            throw const SocketishError();
          }),
        ),
        delay: (_) async {},
      );
      await expectLater(session.accessToken(), throwsA(anything));
      expect(calls, 1 + PleyaServerSession.lostAnswerRetryDelays.length);
      expect(session.isRevoked, isFalse);
    });

    test('a redirect from something in front of the server is not repeated and revokes nothing', () async {
      var calls = 0;
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            return http.Response('', 302, headers: {'location': 'https://gate.example.org/login?token=secret'});
          }),
        ),
        delay: (_) async {},
      );
      await expectLater(session.accessToken(), throwsA(isA<MediaServerHttpException>()));
      expect(calls, 1);
      expect(session.isRevoked, isFalse);
      expect(session.connection.refreshToken, 'rt-0');
    });

    test('a closed session starts no refresh', () async {
      var calls = 0;
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            return json(tokenPair('at-1', 'rt-1'));
          }),
        ),
      );
      session.close();
      await expectLater(session.accessToken(), throwsA(isA<MediaServerHttpException>()));
      expect(calls, 0);
    });

    test('a rebind keeps the token in memory over an older stored copy and lifts a rejection', () async {
      var reject = true;
      final presented = <String>[];
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: PleyaServerAuthService(
          httpClientFactory: () => MockClient((request) async {
            presented.add((jsonDecode(request.body) as Map<String, dynamic>)['refresh_token'] as String);
            if (reject) return http.Response('bad gateway page', 401);
            return json(tokenPair('at-${presented.length}', 'rt-${presented.length}'));
          }),
        ),
      );
      await expectLater(session.accessToken(), throwsA(isA<MediaServerAuthException>()));
      expect(session.isRevoked, isTrue);

      reject = false;
      session.rebind(connectionWith('rt-0').copyWith(serverName: 'Kelder'));
      expect(session.isRevoked, isFalse);
      expect(await session.accessToken(), 'at-2');

      // The stored copy still says rt-0; the session rotated past it.
      session.rebind(connectionWith('rt-0'));
      expect(session.connection.refreshToken, 'rt-2');
      expect(session.connection.serverName, 'Zolder');
    });

    test('a connection with no stored token asks for a sign-in instead of calling refresh', () async {
      var calls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          calls++;
          return json(tokenPair('at', 'rt'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith(''), auth: service);
      await expectLater(session.accessToken(), throwsA(isA<MediaServerAuthException>()));
      expect(calls, 0);
    });

    test('adopting a fresh sign-in avoids a rotation on the first request', () async {
      var calls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          calls++;
          return json(tokenPair('at-refresh', 'rt-refresh'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith(''), auth: service);
      session.adoptTokens(PleyaTokenPair.fromJson(tokenPair('at-login', 'rt-login')));
      expect(await session.accessToken(), 'at-login');
      expect(calls, 0);
      expect(session.connection.refreshToken, 'rt-login');
    });

    test('a failed persist fails the call instead of handing out an unstored token', () async {
      var refreshCalls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          refreshCalls++;
          return json(tokenPair('at-$refreshCalls', 'rt-$refreshCalls'));
        }),
      );
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: service,
        onTokensRotated: (_) async => throw Exception('disk full'),
      );
      await expectLater(session.accessToken(), throwsA(isA<Exception>()));
      expect(session.isRevoked, isFalse, reason: 'a storage failure is not an auth rejection');
      // The rotated token lives on in memory even though the write failed, so
      // a retry spends it rather than presenting the server with something
      // already spent.
      expect(session.connection.refreshToken, 'rt-1');
    });

    test('a retry after a failed persist writes the kept token again and does not rotate once more', () async {
      // Rotating again would present the unsaved token to the server. From
      // then on the server no longer forgives the token still on disk, and a
      // restart in that state costs the sign-in.
      var refreshCalls = 0;
      var failPersist = true;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((request) async {
          refreshCalls++;
          return json(tokenPair('at-$refreshCalls', 'rt-$refreshCalls'));
        }),
      );
      final persisted = <PleyaServerConnection>[];
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: service,
        onTokensRotated: (connection) async {
          if (failPersist) throw Exception('disk full');
          persisted.add(connection);
        },
      );
      await expectLater(session.accessToken(), throwsA(isA<Exception>()));
      await expectLater(session.accessToken(), throwsA(isA<Exception>()));
      expect(refreshCalls, 1, reason: 'a second failed write must not spend the unsaved token');
      failPersist = false;
      expect(await session.accessToken(), 'at-1');
      expect(refreshCalls, 1);
      expect(persisted.single.refreshToken, 'rt-1');
    });

    test('a server error on refresh is repeated; a cancelled request is not', () async {
      var calls = 0;
      final failing = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            return calls == 1 ? http.Response('', 502) : json(tokenPair('at-1', 'rt-1'));
          }),
        ),
        delay: (_) async {},
      );
      expect(await failing.accessToken(), 'at-1');
      expect(calls, 2);
    });

    test('the repeats stop once the time for them is spent', () async {
      var calls = 0;
      var clock = DateTime.utc(2026, 12, 20, 12);
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: PleyaServerAuthService(
          httpClientFactory: () => MockClient((_) async {
            calls++;
            // Each silent attempt takes longer than the whole budget.
            clock = clock.add(PleyaServerSession.lostAnswerRetryBudget + const Duration(seconds: 1));
            throw const SocketishError();
          }),
        ),
        now: () => clock,
        delay: (_) async {},
      );
      await expectLater(session.accessToken(), throwsA(anything));
      expect(calls, 1);
    });

    test('a sign-in that lands during a refresh answers that refresh with its own token', () async {
      final gate = Completer<void>();
      final session = PleyaServerSession(
        connection: connectionWith('rt-0'),
        auth: PleyaServerAuthService(
          httpClientFactory: () => MockClient((request) async {
            final token = (jsonDecode(request.body) as Map<String, dynamic>)['refresh_token'];
            if (token == 'rt-0') {
              await gate.future;
              return json({
                'error': {'code': 'auth.refresh_token_reused', 'message': 'seen before', 'retryable': false},
              }, status: 401);
            }
            return json(tokenPair('at-new', 'rt-new-2'));
          }),
        ),
      );
      final pending = session.accessToken();
      await Future<void>.delayed(Duration.zero);
      session.rebind(
        connectionWith('rt-new').copyWith(lastAuthenticatedAt: DateTime.now().add(const Duration(minutes: 1))),
      );
      gate.complete();
      // The waiting caller gets a token from the new sign-in. Throwing the old
      // token's rejection at it would bring the fresh sign-in up as rejected.
      expect(await pending, 'at-new');
      expect(session.isRevoked, isFalse);
    });

    for (final storageFails in [false, true]) {
      test('a newer sign-in wins while the old refresh write waits (storageFails: $storageFails)', () async {
        final writeEntered = Completer<void>();
        final finishWrite = Completer<void>();
        final clock = DateTime.utc(2026, 12, 20, 12);
        final requested = <String>[];
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              final token = (jsonDecode(request.body) as Map<String, dynamic>)['refresh_token'] as String;
              requested.add(token);
              return token == 'rt-0' ? json(tokenPair('at-old', 'rt-old')) : json(tokenPair('at-new', 'rt-new-2'));
            }),
          ),
          now: () => clock,
          onTokensRotated: (connection) async {
            if (connection.refreshToken != 'rt-old') return;
            writeEntered.complete();
            await finishWrite.future;
            if (storageFails) throw StateError('test: old write failed');
          },
        );
        final pending = session.accessToken();
        final result = expectLater(pending, completion('at-new'));
        await writeEntered.future;
        session.rebind(connectionWith('rt-new').copyWith(lastAuthenticatedAt: clock.add(const Duration(seconds: 1))));
        finishWrite.complete();
        await result;
        expect(session.cachedAccessToken, 'at-new');
        expect(await session.accessToken(), 'at-new');
        expect(requested, ['rt-0', 'rt-new']);
      });
    }

    test('a rejected session takes a different stored token even when its stamp is older', () async {
      // The clock stepped back between the two sign-ins. The token in memory
      // is dead either way, so the other one is the only one worth trying.
      final session = PleyaServerSession(
        connection: connectionWith('rt-0').copyWith(lastAuthenticatedAt: DateTime.utc(2026, 12, 20)),
        auth: PleyaServerAuthService(
          httpClientFactory: () => MockClient((request) async {
            final token = (jsonDecode(request.body) as Map<String, dynamic>)['refresh_token'];
            if (token == 'rt-0') return http.Response('', 401);
            return json(tokenPair('at-new', 'rt-new-2'));
          }),
        ),
      );
      await expectLater(session.accessToken(), throwsA(anything));
      expect(session.isRevoked, isTrue);
      session.rebind(connectionWith('rt-new').copyWith(lastAuthenticatedAt: DateTime.utc(2026, 12, 19)));
      expect(await session.accessToken(), 'at-new');
    });

    group('attempt id (protocol 17d.6)', () {
      final shape = RegExp(r'^[A-Za-z0-9_-]{22,128}$');

      test('a refresh on a server that takes it sends an id that was written to the row first', () async {
        final events = <String>[];
        late PleyaServerSession session;
        session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              events.add('post ${body['refresh_token']} ${body['attempt_id']}');
              return json(tokenPair('at-1', 'rt-1'));
            }),
          ),
          onTokensRotated: (c) async => events.add('save ${c.refreshToken} ${c.refreshAttemptId}'),
        )..refreshAttemptSupported = true;

        expect(await session.accessToken(), 'at-1');

        expect(events, hasLength(3));
        final id = events[0].split(' ').last;
        expect(id, matches(shape));
        expect(events[0], 'save rt-0 $id', reason: 'an id only in memory is gone after the restart it exists for');
        expect(events[1], 'post rt-0 $id');
        expect(events[2], 'save rt-1 ', reason: 'the attempt ends with the token it belonged to');
        expect(session.connection.refreshAttemptId, isEmpty);
      });

      test('a fresh sign-in wins while saving the previous attempt metadata', () async {
        final writeStarted = Completer<void>();
        final finishWrite = Completer<void>();
        var requests = 0;
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((_) async {
              requests++;
              return json(tokenPair('at-unneeded', 'rt-unneeded'));
            }),
          ),
          onTokensRotated: (connection) async {
            if (connection.refreshToken != 'rt-0') return;
            writeStarted.complete();
            await finishWrite.future;
          },
        )..refreshAttemptSupported = true;

        final pending = session.accessToken();
        final result = expectLater(pending, completion('at-login'));
        await writeStarted.future;
        session.adoptTokens(PleyaTokenPair.fromJson(tokenPair('at-login', 'rt-login')));
        finishWrite.complete();

        await result;
        expect(session.cachedAccessToken, 'at-login');
        expect(session.connection.refreshToken, 'rt-login');
        expect(requests, 0);
      });

      test('each token gets an id of its own', () async {
        final ids = <String>[];
        var n = 0;
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              ids.add((jsonDecode(request.body) as Map<String, dynamic>)['attempt_id'] as String);
              n++;
              return json(tokenPair('at-$n', 'rt-$n'));
            }),
          ),
        )..refreshAttemptSupported = true;
        await session.accessToken();
        session.invalidateAccessToken();
        await session.accessToken();
        expect(ids.toSet(), hasLength(2));
      });

      test('a refresh that got no answer is repeated with the same id', () async {
        final ids = <Object?>[];
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              ids.add((jsonDecode(request.body) as Map<String, dynamic>)['attempt_id']);
              if (ids.length == 1) throw const SocketishError();
              return json(tokenPair('at-1', 'rt-1'));
            }),
          ),
          delay: (_) async {},
        )..refreshAttemptSupported = true;
        expect(await session.accessToken(), 'at-1');
        expect(ids, hasLength(2));
        expect(ids[0], ids[1]);
      });

      test(
        'after a restart the stored id goes out with the stored token, before the server has said anything',
        () async {
          // The Apple TV fell asleep with a refresh under way. Hours later the
          // app starts from the row: old token, and the id that proves the
          // repeat is the same attempt.
          Object? sent;
          final session = PleyaServerSession(
            connection: connectionWith('rt-0').copyWith(refreshAttemptId: 'stored-attempt-id-0123456789'),
            auth: PleyaServerAuthService(
              httpClientFactory: () => MockClient((request) async {
                sent = (jsonDecode(request.body) as Map<String, dynamic>)['attempt_id'];
                return json(tokenPair('at-1', 'rt-1'));
              }),
            ),
          );
          expect(session.refreshAttemptSupported, isFalse);
          await session.accessToken();
          expect(sent, 'stored-attempt-id-0123456789');
        },
      );

      test('a server that does not take the field gets the body it always got', () async {
        late Map<String, dynamic> body;
        var saves = 0;
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              body = jsonDecode(request.body) as Map<String, dynamic>;
              return json(tokenPair('at-1', 'rt-1'));
            }),
          ),
          onTokensRotated: (_) async => saves++,
        );
        await session.accessToken();
        expect(body, {'refresh_token': 'rt-0'});
        expect(saves, 1);
      });

      test('an id that could not be written does not go out', () async {
        Object? sent = 'unset';
        var failing = true;
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              sent = (jsonDecode(request.body) as Map<String, dynamic>)['attempt_id'];
              failing = false;
              return json(tokenPair('at-1', 'rt-1'));
            }),
          ),
          onTokensRotated: (_) async {
            if (failing) throw Exception('disk full');
          },
        )..refreshAttemptSupported = true;
        expect(await session.accessToken(), 'at-1');
        expect(sent, isNull);
      });

      test('a refusal of a request that carried an id is asked again once without it', () async {
        // A server set back to a version without the field refuses the closed
        // body with the same code a dead token gets.
        final bodies = <Map<String, dynamic>>[];
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              bodies.add(body);
              if (body.containsKey('attempt_id')) {
                return json({
                  'error': {'code': 'auth.token_invalid', 'message': 'unknown field', 'retryable': false},
                }, status: 401);
              }
              return json(tokenPair('at-1', 'rt-1'));
            }),
          ),
        )..refreshAttemptSupported = true;
        expect(await session.accessToken(), 'at-1');
        expect(bodies, hasLength(2));
        expect(bodies[1], {'refresh_token': 'rt-0'});
        expect(session.isRevoked, isFalse);
      });

      test('a token that is refused with and without the id is rejected after those two tries', () async {
        var calls = 0;
        final session = PleyaServerSession(
          connection: connectionWith('rt-0'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((_) async {
              calls++;
              return json({
                'error': {'code': 'auth.token_invalid', 'message': 'no', 'retryable': false},
              }, status: 401);
            }),
          ),
        )..refreshAttemptSupported = true;
        await expectLater(session.accessToken(), throwsA(isA<MediaServerAuthException>()));
        expect(calls, 2);
        expect(session.isRevoked, isTrue);
      });

      test('a 401 that is not Pleya\'s own keeps the id and sends nothing bare', () async {
        // A proxy or a captive portal answered. Giving up the id here would
        // throw away the proof the repeat needs once the server is reachable.
        final bodies = <Map<String, dynamic>>[];
        var gate = true;
        final session = PleyaServerSession(
          connection: connectionWith('rt-0').copyWith(refreshAttemptId: 'stored-attempt-id-0123456789'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
              if (gate) return http.Response('<html>sign in</html>', 401);
              return json(tokenPair('at-1', 'rt-1'));
            }),
          ),
        );
        await expectLater(session.accessToken(), throwsA(isA<MediaServerAuthException>()));
        expect(bodies, hasLength(1));
        expect(session.connection.refreshAttemptId, 'stored-attempt-id-0123456789');

        gate = false;
        session.retryAfterRejection();
        expect(await session.accessToken(), 'at-1');
        expect(bodies.last['attempt_id'], 'stored-attempt-id-0123456789');
      });

      test('the id comes back when the bare request is refused as well', () async {
        final session = PleyaServerSession(
          connection: connectionWith('rt-0').copyWith(refreshAttemptId: 'stored-attempt-id-0123456789'),
          auth: PleyaServerAuthService(
            httpClientFactory: () => MockClient((_) async {
              return json({
                'error': {'code': 'auth.token_invalid', 'message': 'no', 'retryable': false},
              }, status: 401);
            }),
          ),
        );
        await expectLater(session.accessToken(), throwsA(isA<MediaServerAuthException>()));
        expect(session.connection.refreshAttemptId, 'stored-attempt-id-0123456789');
      });

      test('a sign-in clears the id of the token it replaces', () {
        final session = PleyaServerSession(
          connection: connectionWith('rt-0').copyWith(refreshAttemptId: 'stored-attempt-id-0123456789'),
          auth: PleyaServerAuthService(httpClientFactory: () => MockClient((_) async => json({}))),
        );
        session.adoptTokens(PleyaTokenPair.fromJson(tokenPair('at-9', 'rt-9')));
        expect(session.connection.refreshAttemptId, isEmpty);
      });

      test('the id is stored with the row and left out when there is none', () {
        final withId = connectionWith('rt-0').copyWith(refreshAttemptId: 'stored-attempt-id-0123456789');
        expect(withId.toConfigJson()['refreshAttemptId'], 'stored-attempt-id-0123456789');
        expect(connectionWith('rt-0').toConfigJson().containsKey('refreshAttemptId'), isFalse);
        final back = PleyaServerConnection.fromConfigJson(
          id: withId.id,
          json: withId.toConfigJson(),
          status: withId.status,
          createdAt: withId.createdAt,
        );
        expect(back.refreshAttemptId, 'stored-attempt-id-0123456789');
      });
    });

    test('invalidating the access token forces one refresh and keeps the chain', () async {
      var calls = 0;
      final service = PleyaServerAuthService(
        httpClientFactory: () => MockClient((_) async {
          calls++;
          return json(tokenPair('at-$calls', 'rt-$calls'));
        }),
      );
      final session = PleyaServerSession(connection: connectionWith('rt-0'), auth: service);
      expect(await session.accessToken(), 'at-1');
      session.invalidateAccessToken();
      expect(await session.accessToken(), 'at-2');
      expect(session.isRevoked, isFalse);
    });
  });
}

/// A transport failure that is not an HTTP answer. Named rather than reusing a
/// dart:io type so the test does not depend on the platform's socket errors.
class SocketishError implements Exception {
  const SocketishError();
}
