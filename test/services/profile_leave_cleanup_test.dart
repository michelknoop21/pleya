import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';
import 'package:pleya/services/profile_leave_cleanup.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/services/system_shelf_service.dart';

import '../test_helpers/prefs.dart';

/// What one profile leaves outside its own session. The launcher shelf is a
/// stand-in for the native side; the cache is the real one, read by a client.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.pleya/system_shelf');

  late AppDatabase db;
  late PlexHomeService plexHome;
  late ActiveProfileProvider active;
  late StorageService storage;
  late ProfileLeaveCleanup cleanup;
  late Profile first;
  late Profile second;

  /// Whose titles the system shows, or null for an empty shelf.
  String? shelf;
  Completer<void>? artwork;

  Future<void> settle() => pumpEventQueue();

  Future<void> start({String? lastActive}) async {
    if (lastActive != null) await storage.setActiveProfileId(lastActive);
    cleanup = ProfileLeaveCleanup(active);
    await active.initialize();
    await settle();
  }

  setUp(() async {
    resetSharedPreferencesForTest();
    SystemShelfService.debugForceTopShelf = true;
    shelf = 'first';
    artwork = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isSupported':
          return true;
        case 'imageDirectory':
          await artwork?.future;
          return null;
        case 'sync':
          shelf = 'synced';
          return true;
        case 'clear':
          shelf = null;
          return true;
      }
      return null;
    });

    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    final connections = ConnectionRegistry(db);
    final profiles = ProfileRegistry(db);
    storage = await StorageService.getInstance();
    plexHome = PlexHomeService(
      connections: connections,
      profileConnections: ProfileConnectionRegistry(db),
      storage: storage,
      plexHomeUserFetcher: (_) async => const [],
    );
    first = Profile.local(id: 'first', displayName: 'First', createdAt: DateTime(2026));
    second = Profile.local(id: 'second', displayName: 'Second', createdAt: DateTime(2026));
    await profiles.upsert(first);
    await profiles.upsert(second);
    active = ActiveProfileProvider(registry: profiles, plexHome: plexHome, connections: connections, storage: storage);
  });

  tearDown(() async {
    cleanup.dispose();
    await active.resetForTesting();
    active.dispose();
    await plexHome.dispose();
    await db.close();
    SystemShelfService.debugForceTopShelf = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  test('starting with the same profile keeps the shelf', () async {
    await start(lastActive: first.id);
    expect(active.activeId, first.id);
    expect(shelf, 'first');

    await active.activate(first);
    active.markBindingStarted();
    active.markBindingFinished(success: false);
    await settle();
    expect(shelf, 'first');
  });

  test('another profile empties the shelf, also when nothing loads for it', () async {
    await start(lastActive: first.id);
    await active.activate(second);
    await settle();
    expect(shelf, isNull);
  });

  test('no profile left empties the shelf', () async {
    await start(lastActive: first.id);
    await active.clearActiveProfile();
    await settle();
    expect(shelf, isNull);
  });

  test('starting without the profile of last time empties the shelf', () async {
    await start(lastActive: 'gone');
    expect(active.activeId, isNull);
    expect(shelf, isNull);
  });

  test('a sync that was still fetching artwork does not come back', () async {
    await start(lastActive: first.id);
    artwork = Completer<void>();
    final sync = SystemShelfService().syncFromContinueWatching(const [], (_) => throw StateError('no items'));
    await settle();
    await active.activate(second);
    await settle();
    expect(shelf, isNull);

    artwork!.complete();
    expect(await sync, isFalse);
    expect(shelf, isNull);

    // The next profile's own sync does arrive.
    artwork = null;
    expect(await SystemShelfService().syncFromContinueWatching(const [], (_) => throw StateError('x')), isTrue);
    expect(shelf, 'synced');
  });

  group('answers of a Plex server', () {
    final server = ServerId('plex-machine');

    /// The same server for the signed-in Home user, or one that fails.
    PlexClient clientFor({int? viewOffset}) {
      final client = PlexClient.forTesting(
        config: PlexConfig(
          baseUrl: 'https://plex.example',
          token: 'token',
          clientIdentifier: 'client-id',
          product: 'Pleya',
          version: '1',
        ),
        serverId: server,
        httpClient: MockClient(
          (_) async => viewOffset == null
              ? http.Response('', 502)
              : http.Response(
                  jsonEncode({
                    'MediaContainer': {
                      'Metadata': [
                        {'ratingKey': '42', 'type': 'movie', 'title': 'Fixture', 'viewOffset': viewOffset},
                      ],
                    },
                  }),
                  200,
                  headers: const {'content-type': 'application/json'},
                ),
        ),
      );
      addTearDown(client.close);
      return client;
    }

    test('are not given to the next profile', () async {
      await start(lastActive: first.id);
      expect((await clientFor(viewOffset: 9000).fetchItem('42'))?.viewOffsetMs, 9000);
      // The profile itself still has it while the server is away.
      expect((await clientFor().fetchItem('42'))?.viewOffsetMs, 9000);

      await active.activate(second);
      await settle();
      await expectLater(clientFor().fetchItem('42'), throwsA(anything));
    });

    test('that belong to a download stay', () async {
      await start(lastActive: first.id);
      await clientFor(viewOffset: 9000).fetchItem('42');
      await PlexApiCache.instance.pinForOffline(server, '42');

      await active.activate(second);
      await settle();
      expect((await clientFor().fetchItem('42'))?.id, '42');
    });
  });

  // The app itself is not built in a test; without this nothing would notice
  // that the clean-up is no longer started.
  test('the app starts it, without waiting for someone to read it', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(
      main,
      matches(RegExp(r'Provider<ProfileLeaveCleanup>\(\s*lazy: false,\s*create: \(context\) => ProfileLeaveCleanup\(')),
    );
  });
}
