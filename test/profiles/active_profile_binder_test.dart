import 'dart:async';
import 'package:pleya/media/ids.dart';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/providers/discover_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/offline_mode_provider.dart';
import 'package:pleya/services/discover_snapshot.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/profile_leave_cleanup.dart';
import 'package:pleya/services/system_shelf_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/models/plex/plex_home_user.dart';
import 'package:pleya/profiles/active_profile_binder.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/media_server_timeouts.dart';

import '../test_helpers/prefs.dart';

/// Poll [condition] until it holds, failing after [timeout]. Used to observe
/// the binder's unawaited background reconcile settling.
Future<void> pumpUntil(Future<bool> Function() condition, {Duration timeout = const Duration(seconds: 2)}) async {
  final deadline = DateTime.now().add(timeout);
  while (!await condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('condition not met within $timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late AppDatabase db;
  late _GatedConnectionRegistry connections;
  late ProfileConnectionRegistry profileConnections;
  late ProfileRegistry profiles;
  late PlexHomeService plexHome;
  late ActiveProfileProvider activeProfile;
  late MultiServerManager manager;
  late MultiServerProvider multiServerProvider;
  late ActiveProfileBinder binder;
  late StorageService storage;
  late bool shouldDeferInitialBind;
  late List<PlexHomeUser> fetchedHomeUsers;

  setUp(() async {
    resetSharedPreferencesForTest();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    connections = _GatedConnectionRegistry(db);
    profileConnections = ProfileConnectionRegistry(db);
    profiles = ProfileRegistry(db);
    storage = await StorageService.getInstance();
    fetchedHomeUsers = const [];
    plexHome = PlexHomeService(
      connections: connections,
      profileConnections: profileConnections,
      storage: storage,
      plexHomeUserFetcher: (_) async => fetchedHomeUsers,
    );
    activeProfile = ActiveProfileProvider(
      registry: profiles,
      plexHome: plexHome,
      connections: connections,
      storage: storage,
    );
    manager = MultiServerManager();
    multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
    shouldDeferInitialBind = false;
    binder = ActiveProfileBinder(
      activeProfile: activeProfile,
      connections: connections,
      profileConnections: profileConnections,
      serverManager: manager,
      multiServerProvider: multiServerProvider,
      pinPrompt: (_, {String? errorMessage}) async => null,
      shouldDeferInitialBind: (_) async => shouldDeferInitialBind,
    );
  });

  tearDown(() async {
    binder.dispose();
    multiServerProvider.dispose();
    await activeProfile.resetForTesting();
    activeProfile.dispose();
    await plexHome.dispose();
    await db.close();
  });

  Future<Profile> createActiveLocalProfile(String id) async {
    final profile = Profile.local(id: id, displayName: 'Owner', createdAt: DateTime(2026, 1, 1));
    await profiles.upsert(profile);
    await storage.setActiveProfileId(profile.id);
    await activeProfile.initialize();
    return profile;
  }

  test('credential mismatch remains expected for reconnect but cannot read offline cache', () async {
    final profile = Profile.pleyaServer(
      id: 'ps-child',
      displayName: 'Child',
      pleyaConnectionId: 'pleyaServer.child',
      pleyaUsername: 'child',
      createdAt: DateTime(2026, 1, 1),
    );
    final other = PleyaServerConnection(
      id: 'pleyaServer.owner',
      baseUrl: 'http://fixture.invalid',
      serverId: 'srv-1',
      serverName: 'Fixture',
      userName: 'owner',
      refreshToken: 'fixture',
      createdAt: DateTime(2026, 1, 1),
    );
    await profiles.upsert(profile);
    await connections.upsert(other);
    await profileConnections.upsert(
      ProfileConnection(profileId: profile.id, connectionId: other.id, userIdentifier: 'owner'),
    );
    await storage.setActiveProfileId(profile.id);
    await activeProfile.initialize();
    await binder.rebindActive();
    expect(multiServerProvider.expectedServerIds, contains('srv-1'));
    expect(multiServerProvider.cacheDeniedServerIds, contains('srv-1'));
    expect(manager.getClient(ServerId('srv-1')), isNull);
  });

  test('local profile with no connections binds successfully with empty visibility', () async {
    final profile = Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1));
    await profiles.upsert(profile);
    await storage.setActiveProfileId(profile.id);
    await activeProfile.initialize();

    await binder.rebindActive();

    expect(activeProfile.lastBindingSucceeded, isTrue);
    expect(binder.debugLastBoundProfileId, profile.id);
    expect(multiServerProvider.serverIds, isEmpty);
  });

  test('started binder does not loop forever after empty local bind', () async {
    final profile = Profile.local(id: 'local-empty', displayName: 'Empty', createdAt: DateTime(2026, 1, 1));
    await profiles.upsert(profile);
    await storage.setActiveProfileId(profile.id);
    await activeProfile.initialize();

    var notifications = 0;
    activeProfile.addListener(() => notifications++);
    binder.start();

    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(activeProfile.isBinding, isFalse);
    expect(activeProfile.lastBindingSucceeded, isTrue);
    expect(binder.debugLastBoundProfileId, profile.id);
    expect(notifications, lessThan(8));
  });

  test('start() marks binding synchronously so first-frame readers see it', () async {
    await createActiveLocalProfile('local-sync-start');

    binder.start();

    // Read with no await in between — mirrors DiscoverScreen's no-servers
    // gate running during the first build right after a fresh login.
    expect(activeProfile.isBinding, isTrue);

    final succeeded = await activeProfile.awaitBindingSettle();
    expect(succeeded, isTrue);
    expect(activeProfile.isBinding, isFalse);
    expect(binder.debugLastBoundProfileId, 'local-sync-start');
  });

  test('disposing before the initial rebind microtask clears the binding flag', () async {
    await createActiveLocalProfile('local-dispose-early');

    binder.start();
    expect(activeProfile.isBinding, isTrue);
    binder.dispose();

    // Let the scheduled microtask observe the disposal.
    await Future<void>.delayed(Duration.zero);
    expect(activeProfile.isBinding, isFalse);
  });

  test('initial bind can be deferred until profile selection', () async {
    final profile = await createActiveLocalProfile('local-deferred');
    shouldDeferInitialBind = true;

    await binder.rebindActive();

    expect(activeProfile.lastBindingSucceeded, isTrue);
    expect(activeProfile.isBinding, isFalse);
    expect(binder.debugLastBoundProfileId, isNull);
    expect(binder.consumeUserInitiatedActivation(profile.id), isFalse);
    expect(multiServerProvider.serverIds, isEmpty);
  });

  test('user initiated activation bypasses initial bind defer', () async {
    final profile = await createActiveLocalProfile('local-user-initiated');
    shouldDeferInitialBind = true;
    binder.markUserInitiatedActivation(profile.id);

    await binder.rebindActive();

    expect(activeProfile.lastBindingSucceeded, isTrue);
    expect(binder.debugLastBoundProfileId, profile.id);
    expect(binder.consumeUserInitiatedActivation(profile.id), isFalse);
  });

  test('tracks expected Plex server ids when bind cannot create a live client', () async {
    binder.dispose();
    multiServerProvider.dispose();

    final failingManager = _FailingPlexMultiServerManager();
    manager = failingManager;
    multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
    binder = ActiveProfileBinder(
      activeProfile: activeProfile,
      connections: connections,
      profileConnections: profileConnections,
      serverManager: manager,
      multiServerProvider: multiServerProvider,
      pinPrompt: (_, {String? errorMessage}) async => null,
      shouldDeferInitialBind: (_) async => false,
      plexAuth: PlexAuthService.forTesting(
        http: MediaServerHttpClient(
          client: MockClient(
            (_) async => http.Response(jsonEncode([_serverJson()]), 200, headers: {'content-type': 'application/json'}),
          ),
        ),
      ),
    );

    final profile = await createActiveLocalProfile('local-plex-offline');
    final account = PlexAccountConnection(
      id: 'plex.account',
      accountToken: 'account-token',
      clientIdentifier: 'client-id',
      accountLabel: 'Owner',
      servers: [_server(accessToken: 'account-server-token')],
      createdAt: DateTime(2026, 1, 1),
    );
    await connections.upsert(account);
    await profileConnections.upsert(
      ProfileConnection(
        profileId: profile.id,
        connectionId: account.id,
        userToken: 'home-user-token',
        userIdentifier: 'home-user-uuid',
        tokenAcquiredAt: DateTime(2026, 1, 1),
      ),
    );

    await binder.rebindActive();

    expect(activeProfile.lastBindingSucceeded, isFalse);
    // Two connect passes: the optimistic cached-metadata pass binds nothing,
    // so the bind falls back to the freshly fetched resource list.
    expect(failingManager.refreshCalls, 2);
    expect(multiServerProvider.serverIds, isEmpty);
    expect(multiServerProvider.expectedServerIds, ['srv-1']);
  });

  test('binds Plex and Jellyfin join rows in parallel', () async {
    binder.dispose();
    multiServerProvider.dispose();

    final mixedManager = _BlockingMixedMultiServerManager();
    manager = mixedManager;
    multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
    binder = ActiveProfileBinder(
      activeProfile: activeProfile,
      connections: connections,
      profileConnections: profileConnections,
      serverManager: manager,
      multiServerProvider: multiServerProvider,
      pinPrompt: (_, {String? errorMessage}) async => null,
      shouldDeferInitialBind: (_) async => false,
      plexAuth: PlexAuthService.forTesting(
        http: MediaServerHttpClient(
          client: MockClient(
            (_) async => http.Response(jsonEncode([_serverJson()]), 200, headers: {'content-type': 'application/json'}),
          ),
        ),
      ),
    );

    final profile = await createActiveLocalProfile('local-mixed');
    final plexAccount = PlexAccountConnection(
      id: 'plex.account',
      accountToken: 'account-token',
      clientIdentifier: 'client-id',
      accountLabel: 'Owner',
      servers: [_server(accessToken: 'account-server-token')],
      createdAt: DateTime(2026, 1, 1),
    );
    final jellyfin = _jellyfinConnection();
    await connections.upsert(plexAccount);
    await connections.upsert(jellyfin);
    await profileConnections.upsert(
      ProfileConnection(
        profileId: profile.id,
        connectionId: plexAccount.id,
        userToken: 'home-user-token',
        userIdentifier: 'home-user-uuid',
        tokenAcquiredAt: DateTime(2026, 1, 1),
      ),
    );
    await profileConnections.upsert(
      ProfileConnection(
        profileId: profile.id,
        connectionId: jellyfin.id,
        userIdentifier: jellyfin.userId,
        tokenAcquiredAt: DateTime(2026, 1, 1),
      ),
    );

    final bind = binder.rebindActive();
    await mixedManager.plexStarted.future;
    await Future<void>.delayed(Duration.zero);

    expect(mixedManager.jellyfinStarted.isCompleted, isTrue);
    expect(activeProfile.isBinding, isTrue);

    mixedManager.releasePlex.complete();
    await bind;

    expect(activeProfile.lastBindingSucceeded, isTrue);
    expect(multiServerProvider.onlineServerIds, ['jf-machine']);
    expect(multiServerProvider.expectedServerIds.toSet(), {'srv-1', 'jf-machine'});
  });

  test('a local folder and a share are known as such before they have a client', () async {
    final profile = await createActiveLocalProfile('local-sources');
    final jellyfin = _jellyfinConnection();
    final sources = <Connection>[
      jellyfin,
      LocalFolderConnection(id: 'folder', directoryUri: 'file:///x', displayName: 'X', createdAt: DateTime(2026)),
      PleyaShareConnection(
        id: 'share',
        hostName: 'Host',
        pairId: 'pair',
        pairSecret: 'fixture',
        lastKnownIps: const [],
        port: 1,
        createdAt: DateTime(2026),
      ),
    ];
    for (final source in sources) {
      await connections.upsert(source);
      await profileConnections.upsert(
        ProfileConnection(
          profileId: profile.id,
          connectionId: source.id,
          userIdentifier: 'u',
          tokenAcquiredAt: DateTime(2026),
        ),
      );
    }
    Set<String>? known;
    multiServerProvider.addListener(() {
      if (multiServerProvider.expectedServerIds.isNotEmpty) known ??= multiServerProvider.localSourceIds;
    });

    await binder.rebindActive();
    expect(known, {'folder', 'share'});
    expect(multiServerProvider.expectedServerIds, contains(jellyfin.serverMachineId));
  });

  group('a switch that does not bind', () {
    late _RegisteringJellyfinManager recording;
    late Profile first;
    late Profile second;

    Future<Profile> profileWith(String id, String machine, {String user = 'user'}) async {
      final profile = Profile.local(id: id, displayName: id, createdAt: DateTime(2026, 1, 1));
      await profiles.upsert(profile);
      final connection = JellyfinConnection(
        id: '$machine/$user',
        baseUrl: 'https://$machine.example',
        serverName: machine,
        serverMachineId: machine,
        userId: user,
        userName: 'User',
        accessToken: 'token',
        deviceId: 'device',
        createdAt: DateTime(2026, 1, 1),
      );
      await connections.upsert(connection);
      await profileConnections.upsert(
        ProfileConnection(
          profileId: id,
          connectionId: connection.id,
          userToken: connection.accessToken,
          userIdentifier: connection.userId,
        ),
      );
      return profile;
    }

    bool shows(String machine) => manager.serverIds.contains(machine) && manager.isServerVisible(ServerId(machine));

    setUp(() async {
      binder.dispose();
      multiServerProvider.dispose();
      recording = _RegisteringJellyfinManager();
      manager = recording;
      multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      binder = ActiveProfileBinder(
        activeProfile: activeProfile,
        connections: connections,
        profileConnections: profileConnections,
        serverManager: manager,
        multiServerProvider: multiServerProvider,
        pinPrompt: (_, {String? errorMessage}) async => null,
        shouldDeferInitialBind: (_) async => false,
      );
      first = await profileWith('first', 'jf-first');
      second = await profileWith('second', 'jf-second');
      await storage.setActiveProfileId(first.id);
      await activeProfile.initialize();
      binder.start();
      await activeProfile.awaitBindingSettle();
      expect(shows('jf-first'), isTrue, reason: 'the first profile sees its server');
    });

    test('an error while binding leaves nothing of the previous profile', () async {
      connections.failNextList = true;
      expect(await activeProfile.activate(second), isTrue);
      await activeProfile.awaitBindingSettle();

      expect(activeProfile.activeId, second.id);
      expect(activeProfile.lastBindingSucceeded, isFalse);
      expect(shows('jf-first'), isFalse);
      expect(manager.serverIds, isEmpty);
    });

    test('an error while binding the same profile again keeps its servers', () async {
      for (var i = 0; i < 2; i++) {
        connections.failNextList = true;
        await binder.rebindActive();

        expect(activeProfile.lastBindingSucceeded, isFalse);
        expect(shows('jf-first'), isTrue, reason: 'attempt $i');
      }
    });

    test('nobody active after a failed bind leaves no servers', () async {
      connections.failNextList = true;
      await binder.rebindActive();
      expect(shows('jf-first'), isTrue);

      await activeProfile.clearActiveProfile();
      await activeProfile.awaitBindingSettle();
      expect(manager.serverIds, isEmpty);
    });

    // The profile session opens Home at once, while the switch is still binding.
    group('Home', () {
      const channel = MethodChannel('com.pleya/system_shelf');
      final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      late HiddenLibrariesProvider hidden;
      late LibrariesProvider libraries;
      late ProfileLeaveCleanup cleanup;
      final homes = <DiscoverProvider>[];

      /// Every title a Home showed, and what the launcher shelf holds now.
      final shown = <String>{};
      var shelf = <String>{};

      Set<String> titles(DiscoverProvider home) => {
        for (final item in [...home.onDeck, ...home.latestMovies, for (final hub in home.hubs) ...hub.items])
          item.title ?? '',
      };

      DiscoverProvider openHome(Profile profile) {
        final home = DiscoverProvider(
          multiServerProvider,
          hidden,
          libraries,
          isProfileBinding: () => activeProfile.isBinding,
          snapshots: DiscoverSnapshotStore(profile.id),
          isCurrentProfile: () => activeProfile.activeId == profile.id,
        );
        home.addListener(() => shown.addAll(titles(home)));
        homes.add(home);
        return home;
      }

      Future<Set<String>> saved(Profile profile) async {
        final snapshot = await DiscoverSnapshotStore(profile.id).load();
        return {
          for (final item in [
            ...?snapshot?.onDeck,
            ...?snapshot?.latestMovies,
            for (final hub in snapshot?.hubs ?? const <MediaHub>[]) ...hub.items,
          ])
            item.title ?? '',
        };
      }

      /// Switches to the second profile the way the app does: its Home loads
      /// while binding, a server status comes in, and Home loads once more
      /// when the bind is over.
      Future<DiscoverProvider> switchToSecond({required Completer<void> hold}) async {
        recording.hold = hold;
        final switching = activeProfile.activate(second);
        homes.removeLast().dispose();
        final home = openHome(second);
        await switching;
        final early = home.load();
        await pumpEventQueue();
        recording.emitStatus();
        await pumpEventQueue();
        await home.load();
        await early;
        await pumpEventQueue();
        expect(activeProfile.isBinding, isTrue);
        expect(shown, isEmpty, reason: 'nothing while binding');
        expect(shelf, isEmpty);
        hold.complete();
        await activeProfile.awaitBindingSettle();
        await home.load();
        await pumpEventQueue();
        return home;
      }

      setUp(() async {
        PlexApiCache.initialize(db);
        SystemShelfService.debugForceTopShelf = true;
        messenger.setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'sync':
              final items = (call.arguments as Map)['items'] as List;
              shelf = {for (final item in items) '${(item as Map)['title']}'};
            case 'clear':
              shelf = {};
            case 'imageDirectory':
              return null;
          }
          return true;
        });
        hidden = HiddenLibrariesProvider();
        libraries = LibrariesProvider();
        cleanup = ProfileLeaveCleanup(activeProfile);
        final home = openHome(first);
        await home.load();
        await pumpEventQueue();
        expect(titles(home), {'Film of jf-first/user'});
        expect(shelf, {'Film of jf-first/user'});
        shown.clear();
      });

      tearDown(() async {
        await pumpEventQueue();
        for (final home in homes) {
          home.dispose();
        }
        homes.clear();
        shown.clear();
        shelf = {};
        cleanup.dispose();
        hidden.dispose();
        libraries.dispose();
        SystemShelfService.debugForceTopShelf = false;
        messenger.setMockMethodCallHandler(channel, null);
      });

      test('a switch that works shows only titles of the new profile', () async {
        final network = OfflineModeProvider(manager, multiServerProvider: multiServerProvider);
        addTearDown(network.dispose);
        var offline = false;
        multiServerProvider.addListener(() => offline |= network.isOffline);
        final home = await switchToSecond(hold: Completer<void>());
        expect(offline, isFalse, reason: 'the app must not turn to its offline screens during a switch');
        expect(titles(home), {'Film of jf-second/user'});
        expect(shown, {'Film of jf-second/user'});
        expect(shelf, {'Film of jf-second/user'});
        expect(await saved(second), {'Film of jf-second/user'});
      });

      test('a switch that fails shows no titles of the previous profile', () async {
        recording.refused.add('jf-second');
        await switchToSecond(hold: Completer<void>());
        expect(activeProfile.lastBindingSucceeded, isFalse);
        expect(shown, isEmpty);
        expect(shelf, isEmpty);
        expect(await saved(second), isEmpty);
      });

      test('nor when both profiles have their own account on one server', () async {
        second = await profileWith('third', 'jf-first', user: 'other');
        await switchToSecond(hold: Completer<void>());
        expect(shown, {'Film of jf-first/other'});
        expect(shelf, {'Film of jf-first/other'});
        expect(await saved(second), {'Film of jf-first/other'});
      });

      test('a Home that closes while it updates the shelf leaves the shelf alone', () async {
        final home = homes.removeLast();
        shelf = {};
        home.setTopShelfHero(home.onDeck);
        home.dispose();
        await pumpEventQueue();
        expect(shelf, isEmpty);
      });

      test('binding the same profile again and a short outage leave Home alone', () async {
        final home = homes.single;
        final servers = <bool>[];
        void watch() => servers.add(shows('jf-first') && multiServerProvider.expectedServerIds.contains('jf-first'));
        multiServerProvider.addListener(watch);
        final hold = recording.hold = Completer<void>();
        final again = binder.rebindActive();
        await pumpEventQueue();
        recording.emitStatus();
        await home.load();
        expect(titles(home), {'Film of jf-first/user'});
        // What plays goes on: its server is there throughout.
        expect(manager.getClient(ServerId('jf-first')), isNotNull);
        hold.complete();
        await again;
        multiServerProvider.removeListener(watch);
        expect(servers, everyElement(isTrue));

        manager.updateServerStatus(ServerId('jf-first'), false);
        await pumpEventQueue();
        await home.refreshIfStale(maxAge: Duration.zero);
        expect(titles(home), {'Film of jf-first/user'});
        expect(shelf, {'Film of jf-first/user'});
        expect(shows('jf-first'), isTrue);
      });
    });

    // Home of the new profile opens at once, long before that bind is over.
    test('a profile chosen while the first binds again never sees the first', () async {
      final hold = recording.hold = Completer<void>();
      final again = binder.rebindActive();
      await pumpEventQueue();
      expect(multiServerProvider.serverIds, {'jf-first'});

      expect(await activeProfile.activate(second), isTrue);
      expect(activeProfile.isBinding, isTrue);
      expect(multiServerProvider.serverIds, isEmpty);
      hold.complete();
      await again;
      await activeProfile.awaitBindingSettle();
      expect(multiServerProvider.serverIds, {'jf-second'});
    });

    test('a third profile chosen while the second binds never sees the second', () async {
      final third = await profileWith('third', 'jf-third');
      final seen = <String>{};
      void watch() => seen.addAll([if (activeProfile.activeId == third.id) ...multiServerProvider.serverIds]);
      final hold = recording.hold = Completer<void>();
      expect(await activeProfile.activate(second), isTrue);
      multiServerProvider.addListener(watch);
      expect(await activeProfile.activate(third), isTrue);
      hold.complete();
      await activeProfile.awaitBindingSettle();
      await pumpEventQueue();
      multiServerProvider.removeListener(watch);
      expect(seen, {'jf-third'});
      expect(shows('jf-third'), isTrue);
    });

    test('going back to the previous profile binds it again', () async {
      recording.refused.add('jf-second');
      expect(await activeProfile.activate(second), isTrue);
      await activeProfile.awaitBindingSettle();
      expect(activeProfile.lastBindingSucceeded, isFalse);
      expect(shows('jf-first'), isFalse);

      expect(await activeProfile.activate(first), isTrue);
      await activeProfile.awaitBindingSettle();
      expect(activeProfile.lastBindingSucceeded, isTrue);
      expect(shows('jf-first'), isTrue);
    });
  });

  group('server authority of join rows', () {
    Future<_RecordingJellyfinManager> bindLocalJellyfin({required bool borrowed}) async {
      binder.dispose();
      multiServerProvider.dispose();
      final recording = _RecordingJellyfinManager();
      manager = recording;
      multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      binder = ActiveProfileBinder(
        activeProfile: activeProfile,
        connections: connections,
        profileConnections: profileConnections,
        serverManager: manager,
        multiServerProvider: multiServerProvider,
        pinPrompt: (_, {String? errorMessage}) async => null,
        shouldDeferInitialBind: (_) async => false,
      );
      final profile = await createActiveLocalProfile('local-jf');
      final jellyfin = _jellyfinConnection();
      await connections.upsert(jellyfin);
      await profileConnections.upsert(
        ProfileConnection(
          profileId: profile.id,
          connectionId: jellyfin.id,
          userToken: jellyfin.accessToken,
          userIdentifier: jellyfin.userId,
          borrowed: borrowed,
        ),
      );
      await binder.rebindActive();
      return recording;
    }

    test('borrowed Jellyfin row is restricted before its client connects', () async {
      final recording = await bindLocalJellyfin(borrowed: true);
      expect(recording.restrictedServerIdsAtConnect, {'jf-machine'});
      expect(recording.restrictedServerIds, {'jf-machine'});
      // Playback identity unchanged: the borrower still binds with the row's
      // connection and token.
      expect(recording.connected.single.accessToken, 'token');
    });

    test('borrowed Pleya Server row is restricted before its client connects', () async {
      binder.dispose();
      multiServerProvider.dispose();
      final recording = _RecordingJellyfinManager();
      manager = recording;
      multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      binder = ActiveProfileBinder(
        activeProfile: activeProfile,
        connections: connections,
        profileConnections: profileConnections,
        serverManager: manager,
        multiServerProvider: multiServerProvider,
        pinPrompt: (_, {String? errorMessage}) async => null,
        shouldDeferInitialBind: (_) async => false,
      );
      final profile = await createActiveLocalProfile('local-pleya');
      final pleya = PleyaServerConnection(
        id: 'pleyaServer.srv-9',
        baseUrl: 'http://nas.lan:8832',
        serverId: 'srv-9',
        serverName: 'Zolder',
        userName: 'owner',
        refreshToken: 'rt',
        role: 'owner',
        createdAt: DateTime(2026, 1, 1),
      );
      await connections.upsert(pleya);
      await profileConnections.upsert(
        ProfileConnection(profileId: profile.id, connectionId: pleya.id, userIdentifier: 'u-borrower', borrowed: true),
      );
      await binder.rebindActive();
      expect(recording.restrictedServerIdsAtConnect, {'srv-9'});
      expect(recording.restrictedServerIds, {'srv-9'});
    });

    test('a Pleya Server that does not answer at bind stays registered and comes back', () async {
      binder.dispose();
      multiServerProvider.dispose();
      var down = true;
      http.Response json(Object body) =>
          http.Response(jsonEncode(body), 200, headers: const {'content-type': 'application/json'});
      // Short and many: the probes start during the bind, and a loaded runner
      // must not use them all up before the server is allowed to answer.
      MultiServerManager.offlineAddRetryDelays = List.filled(40, const Duration(milliseconds: 50));
      addTearDown(
        () => MultiServerManager.offlineAddRetryDelays = const [
          Duration(seconds: 10),
          Duration(seconds: 30),
          Duration(seconds: 90),
        ],
      );
      manager = _RecoversDuringBindManager()
        ..debugPleyaServerHttpClientFactory = () => MockClient((request) async {
          // The shape of log s5jok: `/info` got no answer during a busy start.
          if (down) throw http.ClientException('no answer', request.url);
          if (request.url.path.endsWith('/info')) {
            return json(const {
              'protocol': {'major': 1, 'feature_level': 1, 'profile': 'full'},
              'server': {'id': 'srv-9'},
              'capabilities': {'browse': true, 'search': true, 'artwork': true, 'watch_state': true},
              'auth': {
                'methods': ['password'],
                'setup_required': false,
              },
            });
          }
          if (request.url.path.endsWith('/auth/refresh')) {
            return json(const {
              'access_token': 'at',
              'refresh_token': 'rt-2',
              'token_type': 'bearer',
              'expires_in_ms': 900000,
            });
          }
          return json(const {
            'id': 'srv-9',
            'name': 'Zolder',
            'version': '0.2.0',
            'started_at': '2026-08-18T19:25:33Z',
          });
        });
      multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      binder = ActiveProfileBinder(
        activeProfile: activeProfile,
        connections: connections,
        profileConnections: profileConnections,
        serverManager: manager,
        multiServerProvider: multiServerProvider,
        pinPrompt: (_, {String? errorMessage}) async => null,
        shouldDeferInitialBind: (_) async => false,
      );
      final profile = await createActiveLocalProfile('local-pleya-offline');
      final pleya = PleyaServerConnection(
        id: 'pleyaServer.srv-9',
        baseUrl: 'http://nas.lan:8832',
        serverId: 'srv-9',
        serverName: 'Zolder',
        userName: 'owner',
        refreshToken: 'rt',
        role: 'owner',
        createdAt: DateTime(2026, 1, 1),
      );
      await connections.upsert(pleya);
      await profileConnections.upsert(
        ProfileConnection(profileId: profile.id, connectionId: pleya.id, userIdentifier: 'u-owner'),
      );

      await binder.rebindActive();

      // Removed here, nothing ever probed it again and the whole session ran
      // without the server.
      expect(manager.serverIds, contains('srv-9'));
      expect(manager.offlineServerIds, contains('srv-9'));
      expect(multiServerProvider.serverIds, isNot(contains('srv-9')), reason: 'hidden while it is away');

      // Second half: the server answers while the bind is still running.
      // Nothing promotes a server after the bind has set the visible set, so
      // the bind itself has to include it.
      manager.removeServer(ServerId('srv-9'));
      (manager as _RecoversDuringBindManager).recoverDuringBind = () async {
        down = false;
        await pumpUntil(() async => manager.onlineServerIds.contains('srv-9'));
      };
      down = true;
      await binder.rebindActive();
      expect(multiServerProvider.serverIds, contains('srv-9'), reason: 'online before the bind ended, so visible');
      (manager as _RecoversDuringBindManager).recoverDuringBind = null;
      manager.removeServer(ServerId('srv-9'));
      down = true;
      await binder.rebindActive();
      expect(multiServerProvider.serverIds, isNot(contains('srv-9')));

      // No resume, no network change and no button: the probe that follows a
      // failed add finds it by itself.
      down = false;
      await pumpUntil(() async => manager.onlineServerIds.contains('srv-9'));
      await pumpUntil(() async => multiServerProvider.onlineServerIds.contains('srv-9'));
    });

    test('own Jellyfin row keeps its server role', () async {
      final recording = await bindLocalJellyfin(borrowed: false);
      expect(recording.restrictedServerIdsAtConnect, isEmpty);
      expect(recording.restrictedServerIds, isEmpty);
    });

    test('switching from a borrowed row back to the owner profile restores owner rights', () async {
      final recording = await bindLocalJellyfin(borrowed: true);
      expect(recording.restrictedServerIds, {'jf-machine'});

      final owner = Profile.local(id: 'owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1));
      await profiles.upsert(owner);
      final jellyfin = _jellyfinConnection();
      await profileConnections.upsert(
        ProfileConnection(
          profileId: owner.id,
          connectionId: jellyfin.id,
          userToken: jellyfin.accessToken,
          userIdentifier: jellyfin.userId,
        ),
      );
      expect(await activeProfile.activate(owner), isTrue);
      await binder.rebindActive();

      // Restrictions must not pile up across switches.
      expect(recording.restrictedServerIds, isEmpty);
    });

    test('a joined Plex account is restricted before its first connect', () async {
      binder.dispose();
      multiServerProvider.dispose();
      final capturing = _CapturingMultiServerManager();
      manager = capturing;
      multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      binder = ActiveProfileBinder(
        activeProfile: activeProfile,
        connections: connections,
        profileConnections: profileConnections,
        serverManager: manager,
        multiServerProvider: multiServerProvider,
        pinPrompt: (_, {String? errorMessage}) async => null,
        shouldDeferInitialBind: (_) async => false,
        plexAuth: PlexAuthService.forTesting(
          http: MediaServerHttpClient(
            client: MockClient(
              (_) async =>
                  http.Response(jsonEncode([_serverJson()]), 200, headers: {'content-type': 'application/json'}),
            ),
          ),
        ),
      );
      final profile = await createActiveLocalProfile('local-joined-plex');
      final plexAccount = PlexAccountConnection(
        id: 'plex.account',
        accountToken: 'account-token',
        clientIdentifier: 'client-id',
        accountLabel: 'Owner',
        servers: [_server(accessToken: 'account-server-token')],
        createdAt: DateTime(2026, 1, 1),
      );
      await connections.upsert(plexAccount);
      await profileConnections.upsert(
        ProfileConnection(
          profileId: profile.id,
          connectionId: plexAccount.id,
          userToken: 'cached-token',
          userIdentifier: 'home-user-uuid',
          tokenAcquiredAt: DateTime(2026, 1, 1),
        ),
      );

      await binder.rebindActive().timeout(const Duration(seconds: 2));

      expect(capturing.refreshCalls, greaterThanOrEqualTo(1));
      expect(capturing.restrictedPlexAccountsAtFirstRefresh, {'client-id'});
      expect(capturing.restrictedPlexAccounts, {'client-id'});
      // Borrowed, so for watching only: no recordings to manage.
      expect(capturing.borrowedPlexConnections, {'plex.account'});
    });
  });

  // SRC1: a joined/borrowed Plex connection binds through _bindLocalPlexConnection,
  // which has the same optimistic-then-fallback shape as _bindPlexHome and the
  // same gap: the fallback must carry retryRecentFailures, or a server whose
  // cached token only just went stale never gets a real try with the fresh one.
  test(
    'joined Plex connection: when the cached token fails for every server, the fresh-fetch fallback is not blocked by the failure memory',
    () async {
      binder.dispose();
      multiServerProvider.dispose();

      final capturingManager = _CapturingMultiServerManager(failFirstNCalls: 1);
      manager = capturingManager;
      multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      binder = ActiveProfileBinder(
        activeProfile: activeProfile,
        connections: connections,
        profileConnections: profileConnections,
        serverManager: manager,
        multiServerProvider: multiServerProvider,
        pinPrompt: (_, {String? errorMessage}) async => null,
        shouldDeferInitialBind: (_) async => false,
        plexAuth: PlexAuthService.forTesting(
          http: MediaServerHttpClient(
            client: MockClient(
              (_) async =>
                  http.Response(jsonEncode([_serverJson()]), 200, headers: {'content-type': 'application/json'}),
            ),
          ),
        ),
      );

      final profile = await createActiveLocalProfile('local-borrowed');
      final plexAccount = PlexAccountConnection(
        id: 'plex.account',
        accountToken: 'account-token',
        clientIdentifier: 'client-id',
        accountLabel: 'Friend',
        servers: [_server(accessToken: 'account-server-token')],
        createdAt: DateTime(2026, 1, 1),
      );
      await connections.upsert(plexAccount);
      await profileConnections.upsert(
        ProfileConnection(
          profileId: profile.id,
          connectionId: plexAccount.id,
          userToken: 'cached-token',
          userIdentifier: 'home-user-uuid',
          tokenAcquiredAt: DateTime(2026, 1, 1),
        ),
      );

      await binder.rebindActive().timeout(const Duration(seconds: 2));

      expect(activeProfile.lastBindingSucceeded, isTrue);
      // Call 1: the optimistic pass, with the cached token, for nothing.
      // Call 2: _bindLocalPlexConnection's own fallback, with the servers the
      // live /resources fetch just returned.
      expect(capturingManager.refreshCalls, 2);
      expect(capturingManager.retryRecentFailuresCalls, [false, true]);
    },
  );

  group('Plex Home token cache policy', () {
    test('cold start uses cached token instead of forcing PIN revalidation', () {
      expect(shouldUsePlexHomeTokenCache(preVerified: false, hasBoundOnce: false), isTrue);
    });

    test('preverified activation uses cache once regardless of setting', () {
      expect(shouldUsePlexHomeTokenCache(preVerified: true, hasBoundOnce: false), isTrue);
    });

    test('user-initiated switches bypass cache after first bind', () {
      expect(shouldUsePlexHomeTokenCache(preVerified: false, hasBoundOnce: true), isFalse);
    });

    test('preverified activation flag is consumed once per profile', () {
      expect(binder.consumePlexHomePreVerified('plex-home-x'), isFalse);
      binder.markPlexHomePreVerified('plex-home-x');
      expect(binder.consumePlexHomePreVerified('plex-home-x'), isTrue);
      expect(binder.consumePlexHomePreVerified('plex-home-x'), isFalse);
    });

    test('preverified activation flag isolates entries per profile id', () {
      binder.markPlexHomePreVerified('plex-home-a');
      binder.markPlexHomePreVerified('plex-home-b');
      expect(binder.consumePlexHomePreVerified('plex-home-b'), isTrue);
      expect(binder.consumePlexHomePreVerified('plex-home-a'), isTrue);
    });
  });

  group('Plex Home server refresh fallback', () {
    Future<({String profileId, _CapturingMultiServerManager manager})> preparePlexHomeBind({
      required bool protected,
      required http.Client httpClient,
      int failFirstNCalls = 0,
      bool admin = true,
    }) async {
      binder.dispose();
      multiServerProvider.dispose();

      final capturingManager = _CapturingMultiServerManager(failFirstNCalls: failFirstNCalls);
      manager = capturingManager;
      multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      binder = ActiveProfileBinder(
        activeProfile: activeProfile,
        connections: connections,
        profileConnections: profileConnections,
        serverManager: manager,
        multiServerProvider: multiServerProvider,
        pinPrompt: (_, {String? errorMessage}) async => null,
        shouldDeferInitialBind: (_) async => false,
        plexAuth: PlexAuthService.forTesting(http: MediaServerHttpClient(client: httpClient)),
      );

      final account = PlexAccountConnection(
        id: 'plex.account',
        accountToken: 'account-token',
        clientIdentifier: 'client-id',
        accountLabel: 'Owner',
        servers: [_server(accessToken: 'account-server-token')],
        createdAt: DateTime(2026, 1, 1),
      );
      await connections.upsert(account);

      final homeUser = PlexHomeUser(
        id: 1,
        uuid: 'home-user-uuid',
        title: 'Home User',
        thumb: '',
        hasPassword: protected,
        restricted: false,
        updatedAt: null,
        admin: admin,
        guest: false,
        protected: protected,
      );
      fetchedHomeUsers = [homeUser];
      final profileId = plexHomeProfileId(accountConnectionId: account.id, homeUserUuid: homeUser.uuid);
      await storage.savePlexHomeUsersCache(account.id, [homeUser.toJson()]);
      await profileConnections.upsert(
        ProfileConnection(
          profileId: profileId,
          connectionId: account.id,
          userToken: 'home-user-token',
          userIdentifier: homeUser.uuid,
          tokenAcquiredAt: DateTime(2026, 1, 1),
        ),
      );
      await storage.setActiveProfileId(profileId);
      await activeProfile.initialize();
      return (profileId: profileId, manager: capturingManager);
    }

    test('non-admin Home member holds the parent account without owner rights from before the first connect', () async {
      final prepared = await preparePlexHomeBind(
        protected: false,
        admin: false,
        httpClient: MockClient((request) async {
          throw http.ClientException('DNS failed', request.url);
        }),
      );

      await binder.rebindActive();

      expect(prepared.manager.refreshCalls, 1);
      expect(prepared.manager.restrictedPlexAccountsAtFirstRefresh, {'client-id'});
      expect(prepared.manager.restrictedPlexAccounts, {'client-id'});
      // His own account, not a borrowed one: his recordings stay his.
      expect(prepared.manager.borrowedPlexConnections, isEmpty);
    });

    test('a Home profile with a second Plex account joined: only that connection counts as borrowed', () async {
      final prepared = await preparePlexHomeBind(
        protected: false,
        httpClient: MockClient((request) async {
          throw http.ClientException('DNS failed', request.url);
        }),
      );
      // Same client identifier as the own account: it belongs to the
      // installation, not to the account.
      await connections.upsert(
        PlexAccountConnection(
          id: 'plex.lender',
          accountToken: 'lender-token',
          clientIdentifier: 'client-id',
          accountLabel: 'Lender',
          servers: const [],
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      await profileConnections.upsert(
        ProfileConnection(
          profileId: prepared.profileId,
          connectionId: 'plex.lender',
          userToken: 'lender-user-token',
          userIdentifier: 'lender-user',
          tokenAcquiredAt: DateTime(2026, 1, 1),
        ),
      );

      await binder.rebindActive();

      expect(prepared.manager.borrowedPlexConnections, {'plex.lender'});
    });

    test('a Home member promoted to admin regains owner rights without a rebind', () async {
      final prepared = await preparePlexHomeBind(
        protected: false,
        admin: false,
        httpClient: MockClient((request) async {
          throw http.ClientException('DNS failed', request.url);
        }),
      );
      // start() runs the initial bind (cached token, succeeds) and attaches
      // the listener that sees the Home refresh below.
      binder.start();
      await Future<void>.delayed(Duration.zero);
      await activeProfile.awaitBindingSettle();
      expect(activeProfile.lastBindingSucceeded, isTrue);
      expect(prepared.manager.restrictedPlexAccounts, {'client-id'});
      var rebinds = 0;
      var wasBinding = activeProfile.isBinding;
      void countRebinds() {
        if (activeProfile.isBinding && !wasBinding) rebinds++;
        wasBinding = activeProfile.isBinding;
      }

      activeProfile.addListener(countRebinds);
      addTearDown(() => activeProfile.removeListener(countRebinds));

      fetchedHomeUsers = [
        PlexHomeUser.fromJson({...fetchedHomeUsers.single.toJson(), 'admin': true}),
      ];
      await plexHome.refresh((await connections.getPlexAccount('plex.account'))!);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(activeProfile.active!.plexAdmin, isTrue);
      expect(rebinds, 0, reason: 'a role change must not need a rebind');
      expect(prepared.manager.restrictedPlexAccounts, isEmpty);
    });

    /// Starts bound as Home admin, then demotes the member while the role
    /// refresh is held at its first registry read. Returns once that stale
    /// refresh (restricted, computed from the demoted snapshot) is waiting.
    Future<({_CapturingMultiServerManager manager, Completer<void> release})> holdStaleDemotion() async {
      final prepared = await preparePlexHomeBind(
        protected: false,
        httpClient: MockClient((request) async {
          throw http.ClientException('DNS failed', request.url);
        }),
      );
      binder.start();
      await Future<void>.delayed(Duration.zero);
      await activeProfile.awaitBindingSettle();
      expect(prepared.manager.restrictedPlexAccounts, isEmpty);

      final account = (await connections.getPlexAccount('plex.account'))!;
      final release = connections.holdNextGetPlexAccount();
      fetchedHomeUsers = [
        PlexHomeUser.fromJson({...fetchedHomeUsers.single.toJson(), 'admin': false}),
      ];
      await plexHome.refresh(account);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(connections.held, isTrue, reason: 'the demotion refresh must be waiting on the registry');

      fetchedHomeUsers = [
        PlexHomeUser.fromJson({...fetchedHomeUsers.single.toJson(), 'admin': true}),
      ];
      await plexHome.refresh(account);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return (manager: prepared.manager, release: release);
    }

    test('a role refresh that raced a rebind is dropped', () async {
      final held = await holdStaleDemotion();
      await binder.rebindActive();
      expect(held.manager.restrictedPlexAccounts, isEmpty);

      held.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(held.manager.restrictedPlexAccounts, isEmpty, reason: 'the stale demotion must not overwrite the rebind');
    });

    test('an older role refresh does not overwrite a newer one', () async {
      final held = await holdStaleDemotion();
      expect(held.manager.restrictedPlexAccounts, isEmpty);

      held.release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(held.manager.restrictedPlexAccounts, isEmpty, reason: 'the promotion came later and wins');
    });

    test('Home admin keeps owner rights on the parent account', () async {
      final prepared = await preparePlexHomeBind(
        protected: false,
        httpClient: MockClient((request) async {
          throw http.ClientException('DNS failed', request.url);
        }),
      );

      await binder.rebindActive();

      expect(prepared.manager.refreshCalls, 1);
      expect(prepared.manager.restrictedPlexAccounts, isEmpty);
    });

    test('uses cached server metadata with the active user token after transient resources failure', () async {
      final prepared = await preparePlexHomeBind(
        protected: false,
        httpClient: MockClient((request) async {
          throw http.ClientException('DNS failed', request.url);
        }),
      );

      await binder.rebindActive();

      expect(activeProfile.lastBindingSucceeded, isTrue);
      expect(binder.debugLastBoundProfileId, prepared.profileId);
      expect(prepared.manager.refreshCalls, 1);
      expect(prepared.manager.lastConnection?.servers.single.accessToken, 'home-user-token');
      expect(prepared.manager.lastConnection?.servers.single.clientIdentifier, 'srv-1');
    });

    test('binds from cache when plex.tv rejects the token, then flags re-auth from the reconcile', () async {
      final prepared = await preparePlexHomeBind(
        protected: true,
        httpClient: MockClient((request) async {
          return http.Response('{"errors":[]}', 401, headers: {'content-type': 'application/json'});
        }),
      );

      await binder.rebindActive();

      // The optimistic cached bind settles first — content stays available
      // (mirrors the cold-start cache policy: the cached token was valid
      // when minted; the splash must not block on plex.tv's verdict).
      expect(activeProfile.lastBindingSucceeded, isTrue);
      expect(prepared.manager.refreshCalls, 1);
      expect(prepared.manager.lastConnection?.servers.single.accessToken, 'home-user-token');

      // The background reconcile sees the 401: wipes the cached token and
      // flags the account for re-auth — no silent /switch re-mint that
      // could pop a PIN prompt from a background task.
      await pumpUntil(() async {
        final pc = await profileConnections.get(prepared.profileId, 'plex.account');
        return pc?.userToken == null;
      });
      await pumpUntil(() async => manager.authErrorServerIds.contains('srv-1'));
      // No second connect pass was attempted with the rejected token.
      expect(prepared.manager.refreshCalls, 1);
    });

    test('optimistic cached bind settles without waiting for the resource refresh, then reconciles', () async {
      final fetchGate = Completer<void>();
      final prepared = await preparePlexHomeBind(
        protected: false,
        httpClient: MockClient((request) async {
          await fetchGate.future;
          return http.Response(jsonEncode([_serverJson()]), 200, headers: {'content-type': 'application/json'});
        }),
      );

      // Settles while plex.tv still hasn't answered.
      await binder.rebindActive().timeout(const Duration(seconds: 2));

      expect(activeProfile.lastBindingSucceeded, isTrue);
      expect(binder.debugLastBoundProfileId, prepared.profileId);
      expect(prepared.manager.refreshCalls, 1);
      expect(prepared.manager.lastConnection?.servers.single.accessToken, 'home-user-token');
      // The optimistic pass has no fresher data than what it's using right
      // now, so it must not bypass the unreachable-failure memory.
      expect(prepared.manager.retryRecentFailuresCalls, [false]);

      fetchGate.complete();

      // Same membership → the reconcile rotates in the freshly fetched
      // per-server tokens in place.
      await pumpUntil(() async => prepared.manager.refreshCalls == 2);
      expect(prepared.manager.lastConnection?.servers.single.accessToken, 'server-token');
      // SRC1: this call carries a server the optimistic pass may have left
      // offline on a stale or wrongly-scoped cached token. If it honoured the
      // unreachable-failure memory the way a plain retry would, a server the
      // optimistic pass failed to reach would stay unreachable for 30 seconds
      // even though this call has the token that actually works, which is
      // the reported symptom (a joined server present and online, but never
      // appearing in the unified catalog's per-server filter).
      expect(prepared.manager.retryRecentFailuresCalls, [false, true]);

      // And the refreshed metadata was persisted onto the stored account row.
      final account = await connections.getPlexAccount('plex.account');
      expect(account?.servers.single.accessToken, 'server-token');
    });

    // SRC1: the reconcile pass above is only ever scheduled once the
    // optimistic pass has bound *something* (see _bindOptimisticallyFromCache's
    // own early return on an empty result). When the cached token is stale
    // for every server, the optimistic pass binds nothing at all, and the
    // synchronous fallback right there in _bindPlexHome, not the background
    // reconcile, is what has to retry with the live fetch's data.
    test(
      'when the cached token fails for every server, the same-pass fresh-fetch fallback is not blocked by the failure memory',
      () async {
        final prepared = await preparePlexHomeBind(
          protected: false,
          httpClient: MockClient(
            (request) async =>
                http.Response(jsonEncode([_serverJson()]), 200, headers: {'content-type': 'application/json'}),
          ),
          // The optimistic pass (call 1) fails for every server. The real
          // manager would set _unreachableSince here.
          failFirstNCalls: 1,
        );

        await binder.rebindActive().timeout(const Duration(seconds: 2));

        expect(activeProfile.lastBindingSucceeded, isTrue);
        expect(binder.debugLastBoundProfileId, prepared.profileId);
        // Call 1: the optimistic pass, with the cached token, for nothing.
        // Call 2: _bindPlexHome's own fallback, with the servers the live
        // /resources fetch just returned.
        expect(prepared.manager.refreshCalls, 2);
        // The optimistic pass has nothing fresher than what it's already
        // using, so it must not bypass the failure memory.
        // The fallback carries data the optimistic pass never had. Without
        // the bypass it is rejected on sight by the memory the optimistic
        // pass's failure just set moments earlier, and the profile ends up
        // with zero bound servers even though the live fetch just proved
        // them reachable, which is the reported symptom, on the very first
        // activation instead of a background reconcile.
        expect(prepared.manager.retryRecentFailuresCalls, [false, true]);

        // No reconcile is scheduled here (the optimistic pass bound nothing),
        // so a third call would mean this test stopped exercising the
        // fallback path it's named for.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(prepared.manager.refreshCalls, 2);
      },
    );

    test('membership change in the background refresh triggers a full rebind', () async {
      final fetchGate = Completer<void>();
      final prepared = await preparePlexHomeBind(
        protected: false,
        httpClient: MockClient((request) async {
          await fetchGate.future;
          return http.Response(
            jsonEncode([_serverJson(clientIdentifier: 'srv-2')]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await binder.rebindActive().timeout(const Duration(seconds: 2));
      expect(prepared.manager.refreshCalls, 1);
      expect(prepared.manager.lastConnection?.servers.single.clientIdentifier, 'srv-1');

      fetchGate.complete();

      // Fresh membership {srv-2} ≠ cached {srv-1}: the reconcile persists the
      // new resource list and triggers a full rebind, which reuses the
      // just-validated cached token (pre-verified — no /switch round-trip)
      // and binds the new membership.
      await pumpUntil(() async => prepared.manager.lastConnection?.servers.single.clientIdentifier == 'srv-2');
      final account = await connections.getPlexAccount('plex.account');
      expect(account?.servers.single.clientIdentifier, 'srv-2');
      expect(binder.debugLastBoundProfileId, prepared.profileId);

      // The rebind's own reconcile sees identical membership and converges
      // with one final in-place token pass — no rebind loop.
      await pumpUntil(() async => prepared.manager.refreshCalls >= 3);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(prepared.manager.refreshCalls, 3);
    });
  });
}

PlexServer _server({required String accessToken}) {
  return PlexServer(
    name: 'Home Server',
    clientIdentifier: 'srv-1',
    accessToken: accessToken,
    connections: [
      PlexConnection(
        protocol: 'https',
        address: '192.168.1.3',
        port: 32400,
        uri: 'https://192-168-1-3.machine.plex.direct:32400',
        local: true,
        relay: false,
        ipv6: false,
      ),
    ],
    owned: true,
    presence: true,
  );
}

Map<String, dynamic> _serverJson({String clientIdentifier = 'srv-1'}) => {
  'name': 'Home Server',
  'clientIdentifier': clientIdentifier,
  'accessToken': 'server-token',
  'owned': true,
  'provides': 'server',
  'connections': [
    {
      'protocol': 'https',
      'address': '192.168.1.3',
      'port': 32400,
      'uri': 'https://192-168-1-3.machine.plex.direct:32400',
      'local': true,
      'relay': false,
      'IPv6': false,
    },
  ],
};

JellyfinConnection _jellyfinConnection() {
  return JellyfinConnection(
    id: 'jf-machine/user-a',
    baseUrl: 'https://jellyfin.example',
    serverName: 'Jellyfin',
    serverMachineId: 'jf-machine',
    userId: 'user-a',
    userName: 'User A',
    accessToken: 'token',
    deviceId: 'device',
    createdAt: DateTime(2026, 1, 1),
  );
}

/// Records authority restrictions so tests can check them at connect time.
mixin _RecordsRestrictions on MultiServerManager {
  Set<String> restrictedPlexAccounts = const {};
  Set<String> borrowedPlexConnections = const {};
  Set<String> restrictedServerIds = const {};

  @override
  void setServerAuthorityRestrictions({
    Set<String> plexAccountClientIds = const {},
    Set<String> borrowedPlexConnectionIds = const {},
    Set<String> serverIds = const {},
    bool keepExisting = false,
  }) {
    super.setServerAuthorityRestrictions(
      plexAccountClientIds: plexAccountClientIds,
      borrowedPlexConnectionIds: borrowedPlexConnectionIds,
      serverIds: serverIds,
      keepExisting: keepExisting,
    );
    restrictedPlexAccounts = {if (keepExisting) ...restrictedPlexAccounts, ...plexAccountClientIds};
    borrowedPlexConnections = {if (keepExisting) ...borrowedPlexConnections, ...borrowedPlexConnectionIds};
    restrictedServerIds = {if (keepExisting) ...restrictedServerIds, ...serverIds};
  }
}

/// A Pleya Server that fails its add and answers before the bind is over.
class _RecoversDuringBindManager extends MultiServerManager {
  Future<void> Function()? recoverDuringBind;

  @override
  Future<bool> addPleyaServerConnection(PleyaServerConnection connection) async {
    final added = await super.addPleyaServerConnection(connection);
    if (!added) await recoverDuringBind?.call();
    return added;
  }
}

class _RecordingJellyfinManager extends MultiServerManager with _RecordsRestrictions {
  final connected = <JellyfinConnection>[];
  Set<String>? restrictedServerIdsAtConnect;
  @override
  Future<bool> addPleyaServerConnection(PleyaServerConnection connection) async {
    restrictedServerIdsAtConnect ??= restrictedServerIds;
    updateServerStatus(ServerId(connection.serverId), true);
    return true;
  }

  @override
  Future<bool> addJellyfinConnection(JellyfinConnection connection) async {
    restrictedServerIdsAtConnect ??= restrictedServerIds;
    connected.add(connection);
    updateServerStatus(ServerId(connection.serverMachineId), true);
    return true;
  }
}

/// Keeps a client per machine, so a removal shows.
class _RegisteringJellyfinManager extends MultiServerManager {
  /// Machines that do not answer.
  final refused = <String>{};

  /// Holds back every connection made until it completes.
  Completer<void>? hold;

  /// A status report, as a health check of any server gives.
  void emitStatus() {
    for (final id in onlineServerIds) {
      updateServerStatus(ServerId(id), false);
      updateServerStatus(ServerId(id), true);
    }
  }

  @override
  Future<bool> addJellyfinConnection(JellyfinConnection connection) async {
    await hold?.future;
    if (refused.contains(connection.serverMachineId)) return false;
    debugRegisterJellyfinClientForTesting(
      JellyfinClient.forTesting(
        connection: connection,
        httpClient: MockClient((request) => _answer(connection, request)),
      ),
    );
    return true;
  }

  /// One film, half watched, named after whose server and account this is.
  Future<http.Response> _answer(JellyfinConnection connection, http.Request request) async {
    final film = {
      'Id': 'film',
      'Type': 'Movie',
      'Name': 'Film of ${connection.id}',
      'RunTimeTicks': 72000000000,
      'UserData': {'PlaybackPositionTicks': 36000000000, 'Played': false, 'LastPlayedDate': '2026-01-01T00:00:00Z'},
    };
    final path = request.url.path;
    final items = path.endsWith('/Views') || path.endsWith('/NextUp') || path.contains('LiveTv') ? const [] : [film];
    final Object body = path.endsWith('/Latest') ? items : {'Items': items, 'TotalRecordCount': items.length};
    return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
  }
}

/// Can hold the next [getPlexAccount] call until the test releases it, to
/// order a role refresh against a later refresh or rebind.
class _GatedConnectionRegistry extends ConnectionRegistry {
  _GatedConnectionRegistry(super.db);

  Completer<void>? _gate;
  bool held = false;

  /// Makes the next [list] fail, like a read that goes wrong during a bind.
  bool failNextList = false;

  @override
  Future<List<Connection>> list() async {
    if (failNextList) {
      failNextList = false;
      throw StateError('connections unavailable');
    }
    return super.list();
  }

  Completer<void> holdNextGetPlexAccount() => _gate = Completer<void>();

  @override
  Future<PlexAccountConnection?> getPlexAccount(String id) async {
    final gate = _gate;
    if (gate != null) {
      _gate = null;
      held = true;
      await gate.future;
    }
    return super.getPlexAccount(id);
  }
}

class _CapturingMultiServerManager extends MultiServerManager with _RecordsRestrictions {
  _CapturingMultiServerManager({this.failFirstNCalls = 0});

  Set<String>? restrictedPlexAccountsAtFirstRefresh;

  /// SRC1: every server fails to connect on the first [failFirstNCalls]
  /// calls, then succeeds on every call after. Simulates the real
  /// `_unreachableSince` failure an optimistic pass leaves behind, so a test
  /// can check whether the *next* call carries different-enough data to be
  /// worth retrying instead of being rejected on sight.
  final int failFirstNCalls;

  int refreshCalls = 0;
  PlexAccountConnection? lastConnection;

  /// One entry per [refreshTokensForProfile] call, in order, so a test can
  /// tell the optimistic pass's call from the reconcile's without relying on
  /// timing.
  final List<bool> retryRecentFailuresCalls = [];

  @override
  Future<Set<String>> refreshTokensForProfile(
    PlexAccountConnection connection, {
    Duration timeout = MediaServerTimeouts.perServerConnect,
    bool retryRecentFailures = false,
  }) async {
    refreshCalls++;
    restrictedPlexAccountsAtFirstRefresh ??= restrictedPlexAccounts;
    lastConnection = connection;
    retryRecentFailuresCalls.add(retryRecentFailures);
    if (refreshCalls <= failFirstNCalls) return const {};
    return connection.servers.map((server) => server.clientIdentifier).toSet();
  }
}

class _FailingPlexMultiServerManager extends MultiServerManager {
  int refreshCalls = 0;

  @override
  Future<Set<String>> refreshTokensForProfile(
    PlexAccountConnection connection, {
    Duration timeout = MediaServerTimeouts.perServerConnect,
    bool retryRecentFailures = false,
  }) async {
    refreshCalls++;
    for (final server in connection.servers) {
      updateServerStatus(ServerId(server.clientIdentifier), false);
    }
    return const {};
  }
}

class _BlockingMixedMultiServerManager extends MultiServerManager {
  final plexStarted = Completer<void>();
  final releasePlex = Completer<void>();
  final jellyfinStarted = Completer<void>();

  @override
  Future<Set<String>> refreshTokensForProfile(
    PlexAccountConnection connection, {
    Duration timeout = MediaServerTimeouts.perServerConnect,
    bool retryRecentFailures = false,
  }) async {
    if (!plexStarted.isCompleted) plexStarted.complete();
    await releasePlex.future;
    for (final server in connection.servers) {
      updateServerStatus(ServerId(server.clientIdentifier), false);
    }
    return const {};
  }

  @override
  Future<bool> addJellyfinConnection(JellyfinConnection connection) async {
    if (!jellyfinStarted.isCompleted) jellyfinStarted.complete();
    updateServerStatus(ServerId(connection.serverMachineId), true);
    return true;
  }
}
