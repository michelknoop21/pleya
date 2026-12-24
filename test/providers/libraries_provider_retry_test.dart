import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/libraries/libraries_screen.dart';
import 'package:pleya/screens/libraries/mobile_libraries_screen.dart';
import 'package:pleya/screens/tv/sections/tv_libraries_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_client.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:provider/provider.dart';

import '../pleya_server/pleya_fake_server.dart';
import '../test_helpers/prefs.dart';

/// A first library load that fails while the server still counts as online.
///
/// Seen in CI run 51663286775: both `/libraries` calls timed out during a
/// stall at startup, both servers answered everything a few seconds later, and
/// the list stayed empty for the rest of the session. No server ever went
/// offline, so no status change came to ask again.
void main() {
  late MultiServerManager manager;
  late LibrariesProvider provider;

  setUp(() {
    resetSharedPreferencesForTest();
    manager = MultiServerManager();
    provider = LibrariesProvider()..initialize(DataAggregationService(manager));
  });

  tearDown(() {
    provider.dispose();
    manager.dispose();
  });

  List<String> titles() => provider.libraries.map((l) => l.title).toList();

  void load(FakeAsync async) {
    provider.loadLibraries();
    // Past a connect timeout, short of the first retry.
    async.elapse(const Duration(seconds: 1));
  }

  group('a first load that failed is asked again', () {
    test('Pleya Server', () async {
      final server = PleyaFakeServer()..addLibrary(id: 'films', title: 'Films', kind: 'movies');
      final client = server.client();
      await client.refreshCapabilities();
      // A live access token, as in the CI run: only the list request fails.
      await client.fetchLibraries();
      manager.debugRegisterClientForTesting(client);

      fakeAsync((async) {
        server.unreachable = true;
        load(async);
        expect(titles(), isEmpty);
        server.unreachable = false;
        async.elapse(const Duration(minutes: 3));
        expect(titles(), ['Films']);
      });
    });

    test('Jellyfin', () {
      var down = true;
      manager.debugRegisterClientForTesting(
        JellyfinClient.forTesting(
          connection: _jellyfin,
          httpClient: MockClient((_) async {
            if (down) throw http.ClientException('connection refused');
            return _json('{"Items":[{"Id":"m","Name":"Films","CollectionType":"movies","Type":"CollectionFolder"}]}');
          }),
        ),
      );

      fakeAsync((async) {
        load(async);
        expect(titles(), isEmpty);
        down = false;
        async.elapse(const Duration(minutes: 3));
        expect(titles(), ['Films']);
      });
    });

    test('Plex', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      PlexApiCache.initialize(db);
      var down = true;
      manager.debugRegisterClientForTesting(
        PlexClient.forTesting(
          config: PlexConfig(
            baseUrl: 'https://plex.example.com',
            token: 'token',
            clientIdentifier: 'client',
            product: 'Pleya',
            version: '1',
          ),
          serverId: ServerId('plex'),
          httpClient: MockClient((_) async {
            if (down) throw http.ClientException('connection refused');
            return _json('{"MediaContainer":{"Directory":[{"key":"1","title":"Films","type":"movie"}]}}');
          }),
        ),
      );

      fakeAsync((async) {
        load(async);
        expect(titles(), isEmpty);
        down = false;
        async.elapse(const Duration(minutes: 3));
        expect(titles(), ['Films']);
      });
    });

    test('one of two servers: only the one that failed', () {
      final a = _FakeClient('A', ['Films A']);
      final b = _FakeClient('B', ['Series B'])..down = true;
      manager
        ..debugRegisterClientForTesting(a)
        ..debugRegisterClientForTesting(b);

      fakeAsync((async) {
        load(async);
        expect(titles(), ['Films A']);
        b.down = false;
        async.elapse(const Duration(minutes: 3));
        expect(titles(), ['Films A', 'Series B']);
        expect(a.calls, 1, reason: 'the server that answered is not asked again');
        expect(b.calls, 2);
      });
    });
  });

  group('what a retry must not do', () {
    test('a healthy start asks each server once', () {
      final a = _FakeClient('A', ['Films A']);
      final b = _FakeClient('B', ['Series B']);
      manager
        ..debugRegisterClientForTesting(a)
        ..debugRegisterClientForTesting(b);
      fakeAsync((async) {
        load(async);
        async.elapse(const Duration(hours: 1));
        expect((a.calls, b.calls), (1, 1));
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('a server without libraries stays empty, is not an error and is not asked again', () {
      final empty = _FakeClient('E', const []);
      manager.debugRegisterClientForTesting(empty);
      fakeAsync((async) {
        load(async);
        async.elapse(const Duration(hours: 1));
        expect(empty.calls, 1);
        expect(provider.hasLoaded, isTrue);
        expect(provider.errorMessage, isNull);
      });
    });

    test('a server that keeps failing is asked a fixed number of times', () {
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      fakeAsync((async) {
        load(async);
        async.elapse(const Duration(hours: 1));
        expect(a.calls, 1 + LibrariesProvider.failedFetchRetryDelays.length);
        expect(async.pendingTimers, isEmpty);

        // The user's own refresh starts over.
        a.down = false;
        load(async);
        expect(titles(), ['Films A']);
      });
    });

    test('a server that went offline is left to its own reconnect', () {
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      fakeAsync((async) {
        load(async);
        manager.updateServerStatus(ServerId('A'), false);
        async.elapse(const Duration(hours: 1));
        expect(a.calls, 1);
        expect(provider.loadState, LibrariesLoadState.error);
      });
    });

    test('nothing fires after dispose', () {
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      fakeAsync((async) {
        final scoped = LibrariesProvider()..initialize(DataAggregationService(manager));
        scoped.loadLibraries();
        async.elapse(const Duration(seconds: 1));
        scoped.dispose();
        async.elapse(const Duration(hours: 1));
        expect(a.calls, 1);
      });
    });
  });

  group('a failed load is not an empty profile', () {
    test('no server answered: an error, not a loaded empty list', () {
      manager.debugRegisterClientForTesting(_FakeClient('A', ['Films A'])..down = true);
      fakeAsync((async) {
        load(async);
        expect(provider.loadState, LibrariesLoadState.error);
        expect(provider.errorMessage, isNotNull);
        provider.clear();
      });
    });

    test('a refresh that one server fails keeps the libraries it had', () {
      final a = _FakeClient('A', ['Films A']);
      final b = _FakeClient('B', ['Series B']);
      manager
        ..debugRegisterClientForTesting(a)
        ..debugRegisterClientForTesting(b);
      fakeAsync((async) {
        load(async);
        b.down = true;
        load(async);
        expect(titles(), ['Films A', 'Series B']);
        b.down = false;
        async.elapse(const Duration(minutes: 3));
        expect(titles(), ['Films A', 'Series B']);
      });
    });
  });

  for (final (name, screen) in <(String, Widget)>[
    ('phone picker', MobileLibrariesScreen(onBack: () {}, onLibrarySelected: (_) {})),
    ('shared screen', const LibrariesScreen()),
    ('TV', const TvLibrariesScreen()),
  ]) {
    testWidgets('$name: says the load failed, then shows the libraries by itself', (tester) async {
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      final multiServer = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(multiServer.dispose);
      late final HiddenLibrariesProvider hidden;
      await tester.runAsync(() async {
        await StorageService.getInstance();
        await SettingsService.getInstance();
        hidden = HiddenLibrariesProvider();
        await hidden.ensureInitialized();
      });
      addTearDown(hidden.dispose);
      await provider.loadLibraries();

      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<LibrariesProvider>.value(value: provider),
              ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
              ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
            ],
            child: MaterialApp(theme: monoTheme(dark: true), home: screen),
          ),
        ),
      );
      await tester.pump();
      expect(find.text(t.libraries.noLibrariesFound), findsNothing);
      expect(find.text(provider.errorMessage!), findsOneWidget);

      a.down = false;
      await tester.pump(LibrariesProvider.failedFetchRetryDelays.first);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.textContaining('Films A'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}

http.Response _json(String body) => http.Response(body, 200, headers: {'content-type': 'application/json'});

final _jellyfin = JellyfinConnection(
  id: 'jf/user',
  baseUrl: 'https://jf.example.com',
  serverName: 'Jellyfin',
  serverMachineId: 'jf',
  userId: 'user',
  userName: 'user',
  accessToken: 'token',
  deviceId: 'device',
  createdAt: DateTime.utc(2026),
);

class _FakeClient implements MediaServerClient {
  _FakeClient(String id, this.titles) : serverId = ServerId(id);

  @override
  final ServerId serverId;
  @override
  String get serverName => serverId.toString();

  final List<String> titles;
  bool down = false;
  int calls = 0;

  @override
  Future<List<MediaLibrary>> fetchLibraries() async {
    calls++;
    if (down) throw http.ClientException('connection refused');
    return [
      for (final title in titles)
        MediaLibrary(id: title, backend: MediaBackend.plex, title: title, kind: MediaKind.movie, serverId: serverId),
    ];
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
