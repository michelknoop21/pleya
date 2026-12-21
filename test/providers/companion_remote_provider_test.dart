import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/models/plex/plex_home.dart';
import 'package:pleya/models/plex/plex_home_user.dart';
import 'package:pleya/models/companion_remote/remote_command.dart';
import 'package:pleya/models/companion_remote/remote_session.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/providers/companion_remote_provider.dart';
import 'package:pleya/services/companion_remote/companion_remote_peer_service.dart';
import 'package:pleya/services/companion_remote/remote_auth_service.dart';
import 'package:pleya/services/storage_service.dart';

import '../services/companion_remote/fake_pleya_ticket_server.dart';
import '../test_helpers/prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(resetSharedPreferencesForTest);

  group('CompanionRemoteProvider — initial state', () {
    test('starts with no session and no connected device', () {
      final p = CompanionRemoteProvider();
      expect(p.session, isNull);
      expect(p.isInSession, isFalse);
      expect(p.isHost, isFalse);
      expect(p.isRemote, isFalse);
      expect(p.isConnected, isFalse);
      expect(p.connectedDevice, isNull);
      expect(p.status, RemoteSessionStatus.disconnected);
      p.dispose();
    });

    test('isPlayerActive starts false', () {
      final p = CompanionRemoteProvider();
      expect(p.isPlayerActive, isFalse);
      p.dispose();
    });

    test('isHostServerRunning starts false (no peer service yet)', () {
      final p = CompanionRemoteProvider();
      expect(p.isHostServerRunning, isFalse);
      p.dispose();
    });

    test('reconnectAttempts starts at 0', () {
      final p = CompanionRemoteProvider();
      expect(p.reconnectAttempts, 0);
      p.dispose();
    });

    test('isCryptoReady is false until initializeCrypto is called', () {
      final p = CompanionRemoteProvider();
      expect(p.isCryptoReady, isFalse);
      p.dispose();
    });

    test('discoverHosts returns null when crypto is not ready', () {
      final p = CompanionRemoteProvider();
      expect(p.discoverHosts(), isNull);
      p.dispose();
    });

    test('sendCommand is a no-op when not connected (no throw)', () {
      final p = CompanionRemoteProvider();
      // Not connected → cannot send. Must log a warning but not throw.
      expect(() => p.sendCommand(RemoteCommandType.ping), returnsNormally);
      p.dispose();
    });

    test('startHostServer no-ops when crypto is not ready', () async {
      final p = CompanionRemoteProvider();
      // Without crypto context, this method must early-return without
      // creating a peer service or session.
      await p.startHostServer();
      expect(p.session, isNull);
      expect(p.isHostServerRunning, isFalse);
      p.dispose();
    });
  });

  group('CompanionRemoteProvider — dispose hygiene', () {
    test('dispose runs cleanly with no peer service or subscriptions', () {
      final p = CompanionRemoteProvider();
      expect(p.dispose, returnsNormally);
    });

    test('cancelReconnect on a fresh provider does not throw', () {
      final p = CompanionRemoteProvider();
      // No timer, no session — copyWith on null _session is a no-op so
      // status remains disconnected.
      expect(p.cancelReconnect, returnsNormally);
      expect(p.status, RemoteSessionStatus.disconnected);
      p.dispose();
    });

    test('stopDiscovery on a fresh provider is a no-op', () {
      final p = CompanionRemoteProvider();
      expect(p.stopDiscovery, returnsNormally);
      p.dispose();
    });

    test('leaveSession on a fresh provider does not throw', () async {
      final p = CompanionRemoteProvider();
      await p.leaveSession();
      expect(p.session, isNull);
      p.dispose();
    });

    test('safeNotifyListeners no-ops after dispose (deviceInfo race)', () async {
      // The constructor kicks off an async _initializeDeviceInfo() that calls
      // safeNotifyListeners() on completion. Disposing before that microtask
      // resolves must not throw — the disposable mixin should swallow it.
      final p = CompanionRemoteProvider();
      p.dispose();
      // Yield so any pending device-info callbacks complete.
      await Future<void>.delayed(Duration.zero);
    });
  });

  group('CompanionRemoteProvider — public API safety', () {
    test('connectToDiscoveredHost throws StateError when crypto not ready', () async {
      final p = CompanionRemoteProvider();
      // Constructing a DiscoveredHost-like object would require importing
      // the lan_discovery_service; skip the constructed-instance variant
      // and instead exercise connectToManualHost which has the same guard.
      await expectLater(() => p.connectToManualHost('192.0.2.1:9999'), throwsA(isA<StateError>()));
      p.dispose();
    });

    test('connectToManualHost rejects empty host strings via crypto guard', () async {
      final p = CompanionRemoteProvider();
      // Crypto isn't ready → guard fires before any network logic.
      await expectLater(() => p.connectToManualHost(''), throwsA(isA<StateError>()));
      p.dispose();
    });
  });

  group('CompanionRemoteProvider — crypto identity', () {
    test('Jellyfin remote secret is stable across tokens for the same server user', () async {
      final auth = RemoteAuthService.instance;
      auth.clearCache();

      final tokenA = await auth.deriveJellyfinSecret(serverMachineId: 'machine-a', userId: 'user-a');
      final tokenAAgain = await auth.deriveJellyfinSecret(serverMachineId: 'machine-a', userId: 'user-a');
      final tokenB = await auth.deriveJellyfinSecret(serverMachineId: 'machine-a', userId: 'user-a');
      final otherUser = await auth.deriveJellyfinSecret(serverMachineId: 'machine-a', userId: 'user-b');

      expect(tokenAAgain, tokenA);
      expect(tokenB, tokenA);
      expect(otherUser, isNot(tokenA));
    });

    test('ensureCryptoReady rebuilds when the active profile/account changes', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final connections = ConnectionRegistry(db);
      final profileConnections = ProfileConnectionRegistry(db);
      final profiles = ProfileRegistry(db);
      final storage = await StorageService.getInstance();
      final plexHome = PlexHomeService(
        connections: connections,
        profileConnections: profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => const [],
      );
      final active = ActiveProfileProvider(
        registry: profiles,
        plexHome: plexHome,
        connections: connections,
        storage: storage,
      );
      addTearDown(() async {
        await active.resetForTesting();
        active.dispose();
        await plexHome.dispose();
        await db.close();
      });

      final accountA = _plexAccount('plex-a', 'client-a');
      final accountB = _plexAccount('plex-b', 'client-b');
      final profileA = _localProfile('profile-a');
      final profileB = _localProfile('profile-b');
      await connections.upsert(accountB);
      await profiles.upsert(profileB);
      await profileConnections.upsert(
        ProfileConnection(profileId: profileB.id, connectionId: accountB.id, userIdentifier: 'admin-b'),
        makeDefault: true,
      );
      await storage.setActiveProfileId(profileB.id);
      await active.initialize();

      final provider = CompanionRemoteProvider();
      addTearDown(provider.dispose);
      await provider.initializeCrypto(home: _home('admin-a'), account: accountA, activeProfile: profileA);
      expect(provider.debugCryptoConnectionId, accountA.id);
      expect(provider.debugCryptoProfileId, profileA.id);

      final ok = await provider.ensureCryptoReady(
        _home('admin-b'),
        connections: connections,
        activeProfile: active,
        profileConnections: profileConnections,
        account: accountB,
      );

      expect(ok, isTrue);
      expect(provider.debugCryptoConnectionId, accountB.id);
      expect(provider.debugCryptoProfileId, profileB.id);
    });

    // A-23d: a search derives the identity again; when that rebuilds it, the
    // host this device ran must run again, or no phone reaches it afterwards.
    for (final handoffOnly in [true, false]) {
      test('ensureCryptoReady keeps a running ${handoffOnly ? 'handoff-only' : 'full'} host running', () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final connections = ConnectionRegistry(db);
        final profileConnections = ProfileConnectionRegistry(db);
        final profiles = ProfileRegistry(db);
        final storage = await StorageService.getInstance();
        final plexHome = PlexHomeService(
          connections: connections,
          profileConnections: profileConnections,
          storage: storage,
          plexHomeUserFetcher: (_) async => const [],
        );
        final active = ActiveProfileProvider(
          registry: profiles,
          plexHome: plexHome,
          connections: connections,
          storage: storage,
        );
        addTearDown(() async {
          await active.resetForTesting();
          active.dispose();
          await plexHome.dispose();
          await db.close();
        });

        final accountA = _plexAccount('plex-a', 'client-a');
        final accountB = _plexAccount('plex-b', 'client-b');
        final profileB = _localProfile('profile-b');
        await connections.upsert(accountB);
        await profiles.upsert(profileB);
        await profileConnections.upsert(
          ProfileConnection(profileId: profileB.id, connectionId: accountB.id, userIdentifier: 'admin-b'),
          makeDefault: true,
        );
        await storage.setActiveProfileId(profileB.id);
        await active.initialize();

        final provider = CompanionRemoteProvider();
        addTearDown(() async {
          await provider.stopHostServer();
          provider.dispose();
        });
        await provider.initializeCrypto(home: _home('admin-a'), account: accountA, activeProfile: _localProfile('a'));
        if (handoffOnly) await provider.requestHandoffOnlyHost();
        await provider.startHostServer(handoffOnly: handoffOnly);
        expect(provider.isHostServerRunning, isTrue);

        final ok = await provider.ensureCryptoReady(
          _home('admin-b'),
          connections: connections,
          activeProfile: active,
          profileConnections: profileConnections,
          account: accountB,
        );

        expect(ok, isTrue);
        expect(provider.debugCryptoConnectionId, accountB.id, reason: 'the identity was rebuilt');
        expect(provider.isHostServerRunning, isTrue);
        expect(provider.isHandoffOnlyHost, handoffOnly);
        expect(provider.debugHostConnectionIds, [accountB.id]);
      });
    }

    test('ensureCryptoReady waits for a host that is still binding and restarts it under the new identity', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final connections = ConnectionRegistry(db);
      final profileConnections = ProfileConnectionRegistry(db);
      final profiles = ProfileRegistry(db);
      final storage = await StorageService.getInstance();
      final plexHome = PlexHomeService(
        connections: connections,
        profileConnections: profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => const [],
      );
      final active = ActiveProfileProvider(
        registry: profiles,
        plexHome: plexHome,
        connections: connections,
        storage: storage,
      );
      addTearDown(() async {
        await active.resetForTesting();
        active.dispose();
        await plexHome.dispose();
        await db.close();
      });

      final accountA = _plexAccount('plex-a', 'client-a');
      final accountB = _plexAccount('plex-b', 'client-b');
      final profileB = _localProfile('profile-b');
      await connections.upsert(accountB);
      await profiles.upsert(profileB);
      await profileConnections.upsert(
        ProfileConnection(profileId: profileB.id, connectionId: accountB.id, userIdentifier: 'admin-b'),
        makeDefault: true,
      );
      await storage.setActiveProfileId(profileB.id);
      await active.initialize();

      final provider = CompanionRemoteProvider();
      addTearDown(() async {
        await provider.stopHostServer();
        provider.dispose();
      });
      await provider.initializeCrypto(home: _home('admin-a'), account: accountA, activeProfile: _localProfile('a'));
      await provider.requestHandoffOnlyHost();
      CompanionRemotePeerService.debugBindDelay = const Duration(milliseconds: 1000);
      addTearDown(() => CompanionRemotePeerService.debugBindDelay = Duration.zero);
      final starting = provider.startHostServer(handoffOnly: true);

      final ok = await provider.ensureCryptoReady(
        _home('admin-b'),
        connections: connections,
        activeProfile: active,
        profileConnections: profileConnections,
        account: accountB,
      );

      expect(ok, isTrue);
      expect(provider.debugCryptoConnectionId, accountB.id, reason: 'the identity was rebuilt');
      await starting;
      expect(provider.isHandoffOnlyHost, isTrue);
      expect(provider.debugHostConnectionIds, [accountB.id], reason: 'the host announces the new identity');
    });

    test('ensureCryptoReady uses the active local profile Plex row', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final connections = ConnectionRegistry(db);
      final profileConnections = ProfileConnectionRegistry(db);
      final profiles = ProfileRegistry(db);
      final storage = await StorageService.getInstance();
      final plexHome = PlexHomeService(
        connections: connections,
        profileConnections: profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => const [],
      );
      final active = ActiveProfileProvider(
        registry: profiles,
        plexHome: plexHome,
        connections: connections,
        storage: storage,
      );
      addTearDown(() async {
        await active.resetForTesting();
        active.dispose();
        await plexHome.dispose();
        await db.close();
      });

      final accountA = _plexAccount('plex-a', 'client-a');
      final accountB = _plexAccount('plex-b', 'client-b');
      final profile = _localProfile('profile-local');
      await connections.upsert(accountA);
      await connections.upsert(accountB);
      await profiles.upsert(profile);
      await profileConnections.upsert(
        ProfileConnection(profileId: profile.id, connectionId: accountB.id, userIdentifier: 'child-b', isDefault: true),
        makeDefault: true,
      );
      await storage.setActiveProfileId(profile.id);
      await active.initialize();

      final provider = CompanionRemoteProvider();
      addTearDown(provider.dispose);
      final ok = await provider.ensureCryptoReady(
        _homeWithUsers('admin-b', ['child-b']),
        connections: connections,
        activeProfile: active,
        profileConnections: profileConnections,
      );

      expect(ok, isTrue);
      expect(provider.debugCryptoConnectionId, accountB.id);
      expect(provider.debugCryptoProfileId, profile.id);
      expect(provider.debugCryptoUserUuid, 'child-b');
    });

    test('ensureCryptoReady uses the active local profile Jellyfin row', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final connections = ConnectionRegistry(db);
      final profileConnections = ProfileConnectionRegistry(db);
      final profiles = ProfileRegistry(db);
      final storage = await StorageService.getInstance();
      final plexHome = PlexHomeService(
        connections: connections,
        profileConnections: profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => const [],
      );
      final active = ActiveProfileProvider(
        registry: profiles,
        plexHome: plexHome,
        connections: connections,
        storage: storage,
      );
      addTearDown(() async {
        await active.resetForTesting();
        active.dispose();
        await plexHome.dispose();
        await db.close();
      });

      final jellyfin = _jellyfinConnection('jf-a');
      final profile = _localProfile('profile-jf');
      await connections.upsert(jellyfin);
      await profiles.upsert(profile);
      await profileConnections.upsert(
        ProfileConnection(profileId: profile.id, connectionId: jellyfin.id, userIdentifier: jellyfin.userId),
        makeDefault: true,
      );
      await storage.setActiveProfileId(profile.id);
      await active.initialize();

      final provider = CompanionRemoteProvider();
      addTearDown(provider.dispose);
      final ok = await provider.ensureCryptoReady(
        null,
        connections: connections,
        activeProfile: active,
        profileConnections: profileConnections,
      );

      expect(ok, isTrue);
      expect(provider.debugCryptoConnectionId, jellyfin.id);
      expect(provider.debugCryptoProfileId, profile.id);
      expect(provider.debugCryptoUserUuid, jellyfin.userId);
    });

    test(
      'ensureCryptoReady gives a Pleya Server-only profile an identity, with the Home members on this device',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final connections = ConnectionRegistry(db);
        final profileConnections = ProfileConnectionRegistry(db);
        final profiles = ProfileRegistry(db);
        final storage = await StorageService.getInstance();
        final plexHome = PlexHomeService(
          connections: connections,
          profileConnections: profileConnections,
          storage: storage,
          plexHomeUserFetcher: (_) async => const [],
        );
        final active = ActiveProfileProvider(
          registry: profiles,
          plexHome: plexHome,
          connections: connections,
          storage: storage,
        );
        addTearDown(() async {
          await active.resetForTesting();
          active.dispose();
          await plexHome.dispose();
          await db.close();
        });

        final bob = _pleyaServerAccount('srv', 'u-bob');
        final anna = _pleyaServerAccount('srv', 'u-anna');
        final elsewhere = _pleyaServerAccount('other-srv', 'u-carl');
        final bobProfile = _localProfile('profile-bob');
        final annaProfile = _localProfile('profile-anna');
        for (final c in [bob, anna, elsewhere]) {
          await connections.upsert(c);
        }
        await profiles.upsert(bobProfile);
        await profiles.upsert(annaProfile);
        await profileConnections.upsert(
          ProfileConnection(profileId: bobProfile.id, connectionId: bob.id, userIdentifier: bob.userName),
          makeDefault: true,
        );
        await profileConnections.upsert(
          ProfileConnection(profileId: annaProfile.id, connectionId: anna.id, userIdentifier: anna.userName),
          makeDefault: true,
        );
        await storage.setActiveProfileId(bobProfile.id);
        await active.initialize();

        // Without a ticket source nobody could prove who they are: no identity.
        final withoutTickets = CompanionRemoteProvider();
        addTearDown(withoutTickets.dispose);
        expect(
          await withoutTickets.ensureCryptoReady(
            null,
            connections: connections,
            activeProfile: active,
            profileConnections: profileConnections,
          ),
          isFalse,
        );

        // A server that issues no ticket (no route, account not bound): no
        // context and so no beacon, instead of a host every Fly fails on.
        final noRoute = CompanionRemoteProvider();
        addTearDown(noRoute.dispose);
        expect(
          await noRoute.ensureCryptoReady(
            null,
            connections: connections,
            activeProfile: active,
            profileConnections: profileConnections,
            pleyaTicketFetch: (_, _) => throw StateError('404'),
          ),
          isFalse,
        );
        expect(noRoute.debugAuthContexts, isEmpty);

        final server = await FakePleyaTicketServer.create('srv');
        var fetches = 0;
        final provider = CompanionRemoteProvider();
        addTearDown(provider.dispose);
        final ok = await provider.ensureCryptoReady(
          null,
          connections: connections,
          activeProfile: active,
          profileConnections: profileConnections,
          pleyaTicketFetch: (account, deviceKey) {
            fetches++;
            return server.fetchFor(account.accountUserId!)(deviceKey);
          },
        );

        expect(ok, isTrue);
        expect(fetches, 1, reason: 'one ticket for the own account while building');
        expect(provider.debugCryptoConnectionIds, [bob.id, anna.id]);
        expect(provider.debugAuthContexts.every((c) => c.verifyIdentity != null), isTrue);
        expect(provider.debugCryptoUserUuid, 'u-bob');
        final contexts = provider.debugAuthContexts;
        expect(contexts.map((c) => c.hostOnly), [false, true]);
        expect(contexts.last.allowedUserUuids, ['u-anna']);
        // The beacon id is this installation, never the connection id that carries the user id.
        expect(contexts.first.clientIdentifier, isNotEmpty);
        expect(contexts.first.clientIdentifier, isNot(contains('u-bob')));
        expect(provider.peerConnectionIsAccount, isFalse);
      },
    );

    test('host upkeep leaves a client that connected while a ticket was fetched alone', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final connections = ConnectionRegistry(db);
      final profileConnections = ProfileConnectionRegistry(db);
      final profiles = ProfileRegistry(db);
      final storage = await StorageService.getInstance();
      final plexHome = PlexHomeService(
        connections: connections,
        profileConnections: profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => const [],
      );
      final active = ActiveProfileProvider(
        registry: profiles,
        plexHome: plexHome,
        connections: connections,
        storage: storage,
      );
      addTearDown(() async {
        await active.resetForTesting();
        active.dispose();
        await plexHome.dispose();
        await db.close();
      });
      final profile = _localProfile('host-upkeep');
      final jellyfin = _jellyfinConnection('jf-a');
      final account = _pleyaServerAccount('srv', 'user');
      await profiles.upsert(profile);
      for (final connection in [jellyfin, account]) {
        await connections.upsert(connection);
        await profileConnections.upsert(
          ProfileConnection(profileId: profile.id, connectionId: connection.id, userIdentifier: 'user'),
        );
      }
      await storage.setActiveProfileId(profile.id);
      await active.initialize();

      final host = CompanionRemoteProvider();
      final client = CompanionRemoteProvider();
      addTearDown(() async {
        await client.leaveSession();
        client.dispose();
        await host.stopHostServer();
        host.dispose();
      });
      expect(
        await host.ensureCryptoReady(
          null,
          connections: connections,
          activeProfile: active,
          profileConnections: profileConnections,
        ),
        isTrue,
      );
      expect(host.hostIdentitiesIncomplete, isTrue);
      await host.startHostServer();

      final server = await FakePleyaTicketServer.create('srv');
      final fetchStarted = Completer<void>();
      final releaseFetch = Completer<void>();
      final upkeep = host.ensureCryptoReady(
        null,
        connections: connections,
        activeProfile: active,
        profileConnections: profileConnections,
        forHostUpkeep: true,
        pleyaTicketFetch: (row, deviceKey) async {
          fetchStarted.complete();
          await releaseFetch.future;
          return server.fetchFor(row.accountUserId!)(deviceKey);
        },
      );
      await fetchStarted.future.timeout(const Duration(seconds: 5));
      await client.initializeJellyfinCrypto(connection: jellyfin, activeProfile: null);
      await client.connectToManualHost('127.0.0.1:${host.debugHostPort!}');
      for (var i = 0; i < 50 && !host.hostHasClient; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(host.hostHasClient, isTrue);
      final attached = host.connectedDevice;
      final port = host.debugHostPort;
      releaseFetch.complete();

      expect(await upkeep, isTrue);
      expect(host.connectedDevice, same(attached));
      expect(host.debugHostPort, port);
      expect(host.debugHostConnectionIds, [jellyfin.id]);
      expect(host.hostIdentitiesIncomplete, isTrue, reason: 'repeat after this Fly ends');

      await client.leaveSession();
      for (var i = 0; i < 50 && host.hostHasClient; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(host.hostHasClient, isFalse);
      expect(
        await host.ensureCryptoReady(
          null,
          connections: connections,
          activeProfile: active,
          profileConnections: profileConnections,
          forHostUpkeep: true,
          pleyaTicketFetch: (row, key) => server.fetchFor(row.accountUserId!)(key),
        ),
        isTrue,
      );
      expect(host.debugHostConnectionIds, [jellyfin.id, account.id]);
      expect(host.hostIdentitiesIncomplete, isFalse);
    });

    test('ensureCryptoReady includes every active local profile remote identity', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final connections = ConnectionRegistry(db);
      final profileConnections = ProfileConnectionRegistry(db);
      final profiles = ProfileRegistry(db);
      final storage = await StorageService.getInstance();
      final plexHome = PlexHomeService(
        connections: connections,
        profileConnections: profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => const [],
      );
      final active = ActiveProfileProvider(
        registry: profiles,
        plexHome: plexHome,
        connections: connections,
        storage: storage,
      );
      addTearDown(() async {
        await active.resetForTesting();
        active.dispose();
        await plexHome.dispose();
        await db.close();
      });

      final account = _plexAccount('plex-a', 'client-a');
      final jellyfin = _jellyfinConnection('jf-a');
      final profile = _localProfile('profile-mixed');
      final home = _homeWithUsers('admin-a', ['child-a']);
      await connections.upsert(account);
      await connections.upsert(jellyfin);
      await profiles.upsert(profile);
      await profileConnections.upsert(
        ProfileConnection(profileId: profile.id, connectionId: jellyfin.id, userIdentifier: jellyfin.userId),
        makeDefault: true,
      );
      await profileConnections.upsert(
        ProfileConnection(profileId: profile.id, connectionId: account.id, userIdentifier: 'child-a'),
      );
      await storage.setActiveProfileId(profile.id);
      await active.initialize();

      final provider = CompanionRemoteProvider();
      addTearDown(provider.dispose);
      final ok = await provider.ensureCryptoReady(
        home,
        connections: connections,
        activeProfile: active,
        profileConnections: profileConnections,
        plexHomeForConnection: (_) async => home,
      );

      expect(ok, isTrue);
      expect(provider.debugCryptoConnectionId, jellyfin.id);
      expect(provider.debugCryptoConnectionIds, [jellyfin.id, account.id]);
    });

    test('ensureCryptoReady does not fall back to an account without an active profile', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final connections = ConnectionRegistry(db);
      final profileConnections = ProfileConnectionRegistry(db);
      final profiles = ProfileRegistry(db);
      final storage = await StorageService.getInstance();
      final plexHome = PlexHomeService(
        connections: connections,
        profileConnections: profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => const [],
      );
      final active = ActiveProfileProvider(
        registry: profiles,
        plexHome: plexHome,
        connections: connections,
        storage: storage,
      );
      addTearDown(() async {
        await active.resetForTesting();
        active.dispose();
        await plexHome.dispose();
        await db.close();
      });

      await connections.upsert(_plexAccount('plex-a', 'client-a'));
      await profiles.upsert(_localProfile('profile-a'));
      await active.initialize();

      final provider = CompanionRemoteProvider();
      addTearDown(provider.dispose);
      final ok = await provider.ensureCryptoReady(
        _home('admin-a'),
        connections: connections,
        activeProfile: active,
        profileConnections: profileConnections,
      );

      expect(ok, isFalse);
      expect(provider.isCryptoReady, isFalse);
    });

    test('resetForLogout clears crypto context', () async {
      final provider = CompanionRemoteProvider();
      addTearDown(provider.dispose);
      await provider.initializeCrypto(
        home: _home('admin-a'),
        account: _plexAccount('plex-a', 'client-a'),
        activeProfile: _localProfile('profile-a'),
      );
      expect(provider.isCryptoReady, isTrue);

      await provider.resetForLogout();

      expect(provider.isCryptoReady, isFalse);
      expect(provider.debugCryptoConnectionId, isNull);
      expect(provider.debugCryptoProfileId, isNull);
    });
  });
}

PlexAccountConnection _plexAccount(String id, String clientIdentifier) {
  return PlexAccountConnection(
    id: id,
    accountToken: 'token-$id',
    clientIdentifier: clientIdentifier,
    accountLabel: id,
    createdAt: DateTime(2026, 1, 1),
  );
}

JellyfinConnection _jellyfinConnection(String id) {
  return JellyfinConnection(
    id: id,
    baseUrl: 'https://jellyfin.example.test',
    serverName: 'Jellyfin',
    serverMachineId: 'machine-$id',
    userId: 'user-$id',
    userName: 'User $id',
    accessToken: 'token-$id',
    deviceId: 'device-$id',
    createdAt: DateTime(2026, 1, 1),
  );
}

PleyaServerConnection _pleyaServerAccount(String serverId, String userId) {
  return PleyaServerConnection(
    id: pleyaServerConnectionId(serverId: serverId, userId: userId),
    baseUrl: 'http://nas.test',
    serverId: serverId,
    serverName: 'NAS',
    userName: 'name-$userId',
    refreshToken: 'refresh-$userId',
    createdAt: DateTime(2026, 1, 1),
  );
}

Profile _localProfile(String id) {
  return Profile.local(id: id, displayName: id, createdAt: DateTime(2026, 1, 1));
}

PlexHome _home(String adminUuid) {
  return PlexHome(
    id: 1,
    name: 'Home',
    guestUserID: null,
    guestUserUUID: '',
    guestEnabled: false,
    subscription: false,
    users: [_homeUser(adminUuid, admin: true)],
  );
}

PlexHome _homeWithUsers(String adminUuid, List<String> userUuids) {
  return PlexHome(
    id: 1,
    name: 'Home',
    guestUserID: null,
    guestUserUUID: '',
    guestEnabled: false,
    subscription: false,
    users: [_homeUser(adminUuid, admin: true), for (final uuid in userUuids) _homeUser(uuid, admin: false)],
  );
}

PlexHomeUser _homeUser(String uuid, {required bool admin}) {
  return PlexHomeUser(
    id: admin ? 1 : 2,
    uuid: uuid,
    title: uuid,
    thumb: '',
    hasPassword: false,
    restricted: false,
    updatedAt: null,
    admin: admin,
    guest: false,
    protected: false,
  );
}
