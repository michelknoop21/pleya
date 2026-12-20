import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/pleya_server_session.dart';

import 'pleya_fake_server.dart';

/// One token chain has one holder, across rebinds.
///
/// The server in these tests is as strict as the real one outside its grace
/// window: a refresh token it has already rotated revokes the sign-in. Before
/// this change every rebind built a new session from the database copy, so
/// the replaced client and the new one both held the chain and the second to
/// rotate lost the sign-in for both (logs 4uksm and es123, 20 December 2026).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  PleyaServerConnection stored(String refreshToken, {DateTime? signedInAt}) => PleyaServerConnection(
    id: 'pleyaServer.srv-1.michel',
    baseUrl: 'https://nas.example.org',
    serverId: 'srv-1',
    serverName: 'Zolder',
    userName: 'michel',
    refreshToken: refreshToken,
    createdAt: DateTime.utc(2026, 8, 19),
    lastAuthenticatedAt: signedInAt,
  );

  late MultiServerManager manager;
  late String current;
  late List<String> presented;
  late List<PleyaServerConnection> saved;
  late bool revoked;
  late bool failSave;

  setUp(() {
    manager = MultiServerManager();
    current = 'rt-1';
    presented = [];
    saved = [];
    revoked = false;
    failSave = false;
    manager.onPleyaServerConnectionUpdated = (connection) {
      if (failSave) throw Exception('disk full');
      saved.add(connection);
    };
    manager.pleyaConnectionUpdateIfExists = manager.onPleyaServerConnectionUpdated;
    final fake = PleyaFakeServer();
    manager.debugPleyaServerHttpClientFactory = () => MockClient((request) async {
      if (request.url.path.endsWith('/info')) return fake.handle(request);
      if (request.url.path.endsWith('/auth/refresh')) {
        final token = (jsonDecode(request.body) as Map<String, dynamic>)['refresh_token'] as String;
        presented.add(token);
        if (revoked || token != current) {
          revoked = true;
          return http.Response(
            jsonEncode({
              'error': {'code': 'auth.refresh_token_reused', 'message': 'seen before', 'retryable': false},
            }),
            401,
            headers: {'content-type': 'application/json'},
          );
        }
        current = 'rt-${presented.length + 1}';
        return http.Response(
          jsonEncode({
            'access_token': 'at-${presented.length}',
            'refresh_token': current,
            'token_type': 'bearer',
            'expires_in_ms': 900000,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('', 204);
    });
  });

  tearDown(() => manager.dispose());

  PleyaServerClient bound() => manager.getClient(ServerId('srv-1'))! as PleyaServerClient;

  test('a rebind from the stale database copy presents the live token, not the spent one', () async {
    expect(await manager.addPleyaServerConnection(stored('rt-1')), isTrue);
    expect(presented, ['rt-1']);

    // The binder read its copy before the rotation above was written.
    expect(await manager.addPleyaServerConnection(stored('rt-1')), isTrue);
    bound().tokenSession.invalidateAccessToken();
    await bound().tokenSession.accessToken();

    expect(presented, ['rt-1', 'rt-2']);
    expect(revoked, isFalse);
  });

  test('a replaced client and its replacement rotate one chain between them', () async {
    await manager.addPleyaServerConnection(stored('rt-1'));
    final replaced = bound();
    await manager.addPleyaServerConnection(stored('rt-1'));
    final replacement = bound();
    expect(identical(replaced, replacement), isFalse);
    expect(identical(replaced.tokenSession, replacement.tokenSession), isTrue);

    // Something still holds the old client and asks it for a token.
    replaced.tokenSession.invalidateAccessToken();
    await replaced.tokenSession.accessToken();
    replacement.tokenSession.invalidateAccessToken();
    await replacement.tokenSession.accessToken();

    expect(presented, ['rt-1', 'rt-2', 'rt-3']);
    expect(revoked, isFalse);
    expect(saved.last.refreshToken, current);
  });

  test('a fresh sign-in on the same connection replaces the token the session holds', () async {
    await manager.addPleyaServerConnection(stored('rt-1', signedInAt: DateTime.utc(2026, 12, 1)));
    // The user signed in again: the server opened a new chain.
    current = 'rt-new';
    await manager.addPleyaServerConnection(
      stored('rt-new', signedInAt: DateTime.now().add(const Duration(minutes: 1))),
    );

    expect(presented.last, 'rt-new');
    expect(revoked, isFalse);
  });

  test('a rotated token that could not be saved is not put to use', () async {
    failSave = true;
    expect(await manager.addPleyaServerConnection(stored('rt-1')), isFalse);
    await expectLater(bound().tokenSession.accessToken(), throwsA(isA<Exception>()));

    expect(presented, ['rt-1'], reason: 'a failing disk must not rotate the chain again');

    // The disk is back: the session writes the token it kept and carries on.
    failSave = false;
    await bound().tokenSession.accessToken();
    expect(presented, ['rt-1']);
    expect(saved.last.refreshToken, current);
    expect(revoked, isFalse);
  });

  test('a one-off request after the profile went inactive spends the chain where the session left it', () async {
    await manager.addPleyaServerConnection(stored('rt-1'));
    final parked = bound().tokenSession;
    manager.disconnectAll();
    parked.invalidateAccessToken();

    // The caller still carries the copy it read before the rotation.
    await manager.withPleyaServerClient(stored('rt-1'), (client) => client.tokenSession.accessToken());
    expect(presented, ['rt-1', 'rt-2']);

    // The next bind carries on from there, not from the copy it was given.
    await manager.addPleyaServerConnection(stored('rt-1'));
    bound().tokenSession.invalidateAccessToken();
    await bound().tokenSession.accessToken();
    expect(presented, ['rt-1', 'rt-2', 'rt-3']);
    expect(revoked, isFalse);
  });

  test('removing the connection ends its session: a held client cannot rotate afterwards', () async {
    await manager.addPleyaServerConnection(stored('rt-1'));
    final held = bound();
    manager.removePleyaServerSource(stored('rt-1'));

    held.tokenSession.invalidateAccessToken();
    await expectLater(held.tokenSession.accessToken(), throwsA(isA<MediaServerHttpException>()));
    expect(presented, ['rt-1']);
  });

  test('signing out ends every session: a held client cannot rotate or write afterwards', () async {
    await manager.addPleyaServerConnection(stored('rt-1'));
    final held = bound();
    // The call the sign-out makes (account_ui_actions.dart).
    MultiServerProvider(manager, DataAggregationService(manager)).clearAllConnections();
    final writes = saved.length;

    held.tokenSession.invalidateAccessToken();
    await expectLater(held.tokenSession.accessToken(), throwsA(isA<MediaServerHttpException>()));
    expect(presented, ['rt-1']);
    expect(saved.length, writes);
  });

  test('a bound session writes only to a row that is still there', () async {
    final upserts = <PleyaServerConnection>[];
    final updates = <PleyaServerConnection>[];
    manager.onPleyaServerConnectionUpdated = upserts.add;
    manager.pleyaConnectionUpdateIfExists = updates.add;

    await manager.addPleyaServerConnection(stored('rt-1'));

    expect(updates.single.refreshToken, current);
    expect(upserts, isEmpty, reason: 'an upsert could bring back a row the user removed');
  });

  test('a one-off request next to a parked session runs on that session, whatever copy the caller holds', () async {
    await manager.addPleyaServerConnection(stored('rt-1'));
    final parked = bound().tokenSession;
    manager.disconnectAll();

    late PleyaServerSession used;
    await manager.withPleyaServerClient(stored('rt-1'), (client) async => used = client.tokenSession);

    expect(identical(used, parked), isTrue);
    expect(parked.isClosed, isFalse, reason: 'closing the one-off client must leave the session open');
  });

  test('a one-off request that carries a newer sign-in hands it to the parked session', () async {
    await manager.addPleyaServerConnection(stored('rt-1', signedInAt: DateTime.utc(2026, 12, 1)));
    manager.disconnectAll();
    // The user signed in again while this profile was not active.
    current = 'rt-new';

    await manager.withPleyaServerClient(
      stored('rt-new', signedInAt: DateTime.now().add(const Duration(minutes: 1))),
      (client) => client.tokenSession.accessToken(),
    );

    expect(presented.last, 'rt-new');
    expect(revoked, isFalse);
  });
}
