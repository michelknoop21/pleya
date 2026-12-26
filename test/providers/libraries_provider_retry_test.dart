import 'dart:async';

import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/models/plex/plex_config.dart';
import 'package:pleya/navigation/main_screen_scope.dart';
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
import 'package:pleya/services/pleya_server_client.dart';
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

    test('Pleya Server behind a proxy that answers 200 with a page', () async {
      final server = PleyaFakeServer()..addLibrary(id: 'films', title: 'Films', kind: 'movies');
      var portal = true;
      final client = PleyaServerClient.create(
        server.connection(),
        httpClientFactory: () => MockClient(
          (request) async => portal && request.url.path.endsWith('/libraries')
              ? http.Response('<html>Log in</html>', 200, headers: {'content-type': 'text/html'})
              : server.handle(request),
        ),
      );
      await client.refreshCapabilities();
      // A live access token, so only the list request is at stake.
      await expectLater(client.fetchLibraries(), throwsA(isA<Exception>()));
      manager.debugRegisterClientForTesting(client);

      fakeAsync((async) {
        load(async);
        expect(provider.loadState, LibrariesLoadState.error);
        expect(provider.loadedServerIds, isEmpty);
        portal = false;
        async.elapse(const Duration(minutes: 3));
        expect(titles(), ['Films']);

        // The page comes back: the list on screen stays.
        portal = true;
        load(async);
        expect(titles(), ['Films']);
        provider.clear();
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

    test('nothing fires after clear', () {
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      fakeAsync((async) {
        load(async);
        provider.clear();
        async.elapse(const Duration(hours: 1));
        expect(a.calls, 1);
        expect(provider.loadState, LibrariesLoadState.initial);
      });
    });

    test('a fetch that fails after clear is not asked again', () {
      fakeAsync((async) {
        // In this zone, so that completing it runs inside the fake clock.
        final gate = Completer<void>();
        final a = _FakeClient('A', ['Films A'])
          ..down = true
          ..gate = gate.future;
        manager.debugRegisterClientForTesting(a);
        load(async);
        provider.clear();
        gate.complete();
        async.elapse(const Duration(hours: 1));
        expect(a.calls, 1);
        expect(provider.loadState, LibrariesLoadState.initial);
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

  group('an answer that comes in after clear', () {
    test('does not bring the old list back, and the new load does not wait for it', () {
      fakeAsync((async) {
        // In this zone, so that completing it runs inside the fake clock.
        final gate = Completer<void>();
        final a = _FakeClient('A', ['Old'])..gate = gate.future;
        manager.debugRegisterClientForTesting(a);
        load(async);
        provider.clear();
        a
          ..down = true
          ..gate = null;
        load(async);
        expect(a.calls, 2);
        expect(provider.loadState, LibrariesLoadState.error);

        a.down = false;
        gate.complete();
        async.elapse(const Duration(seconds: 1));
        expect(titles(), isEmpty);
        expect(provider.loadState, LibrariesLoadState.error);
        provider.clear();
      });
    });

    for (final failing in [false, true]) {
      test('from a server that connected later is dropped as well${failing ? ', and not asked again' : ''}', () {
        fakeAsync((async) {
          // In this zone, so that completing it runs inside the fake clock.
          final gate = Completer<void>();
          final a = _FakeClient('A', ['Films A']);
          final b = _FakeClient('B', ['Series B'])
            ..down = failing
            ..gate = gate.future;
          manager.debugRegisterClientForTesting(a);
          load(async);
          manager.debugRegisterClientForTesting(b);
          provider.syncToOnlineServers({'A', 'B'});
          async.elapse(const Duration(seconds: 1));
          expect(b.calls, 1);
          provider.clear();
          gate.complete();
          async.elapse(const Duration(hours: 1));
          expect(b.calls, 1);
          expect(titles(), isEmpty);
          expect(provider.loadState, LibrariesLoadState.initial);
        });
      });
    }
  });

  group('a server that lost its access', () {
    MediaServerHttpException status(int code) =>
        MediaServerHttpException(type: MediaServerHttpErrorType.unknown, statusCode: code);
    final refusals = <(String, Object)>[
      ('401', status(401)),
      ('403', status(403)),
      ('a refused sign-in', const MediaServerAuthException('revoked', statusCode: 401)),
    ];
    final outages = <(String, Object)>[
      ('404', status(404)),
      ('500', status(500)),
      ('429', status(429)),
      ('a throttled sign-in', const MediaServerAuthException('slow down', statusCode: 429)),
      ('no answer', http.ClientException('connection refused')),
    ];

    for (final (name, error) in refusals) {
      test('$name: its names go, those of the other server stay', () {
        final a = _FakeClient('A', ['Films A']);
        final b = _FakeClient('B', ['Series B']);
        manager
          ..debugRegisterClientForTesting(a)
          ..debugRegisterClientForTesting(b);
        fakeAsync((async) {
          load(async);
          b.error = error;
          load(async);
          expect(titles(), ['Films A']);
          expect(provider.hasLoaded, isTrue);
          provider.clear();
        });
      });

      test('$name: the only server leaves an error, not an empty profile', () {
        final a = _FakeClient('A', ['Films A']);
        manager.debugRegisterClientForTesting(a);
        fakeAsync((async) {
          load(async);
          a.error = error;
          load(async);
          expect(titles(), isEmpty);
          expect(provider.loadState, LibrariesLoadState.error);
          expect(provider.errorMessage, isNotNull);
          provider.clear();
        });
      });
    }

    for (final (name, error) in outages) {
      test('$name says nothing about access: the names stay', () {
        final a = _FakeClient('A', ['Films A']);
        manager.debugRegisterClientForTesting(a);
        fakeAsync((async) {
          load(async);
          a.error = error;
          load(async);
          expect(titles(), ['Films A']);
          provider.clear();
        });
      });
    }

    test('found out by the retry: the names go then', () {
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
        b.error = status(403);
        async.elapse(LibrariesProvider.failedFetchRetryDelays.first);
        expect(titles(), ['Films A']);
        provider.clear();
      });
    });

    test('found out by the retry, the only server: an error', () {
      final a = _FakeClient('A', ['Films A']);
      manager.debugRegisterClientForTesting(a);
      fakeAsync((async) {
        load(async);
        a.down = true;
        load(async);
        expect(titles(), ['Films A']);
        a.error = status(403);
        async.elapse(LibrariesProvider.failedFetchRetryDelays.first);
        expect(titles(), isEmpty);
        expect(provider.loadState, LibrariesLoadState.error);
        provider.clear();
      });
    });
  });

  group('a failed load is not an empty profile', () {
    test('trying again while the server went offline keeps the error', () {
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      fakeAsync((async) {
        load(async);
        manager.updateServerStatus(ServerId('A'), false);
        load(async);
        expect(provider.loadState, LibrariesLoadState.error);
        expect(provider.errorMessage, isNotNull);
      });
    });

    test('a server that misses a round keeps its place in the list', () {
      final a = _FakeClient('A', ['Films A']);
      final b = _FakeClient('B', ['Series B']);
      manager
        ..debugRegisterClientForTesting(a)
        ..debugRegisterClientForTesting(b);
      fakeAsync((async) {
        load(async);
        a.down = true;
        load(async);
        expect(titles(), ['Films A', 'Series B']);
        a.down = false;
        async.elapse(const Duration(minutes: 3));
        expect(a.calls, 3);
        expect(titles(), ['Films A', 'Series B']);
      });
    });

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

  late HiddenLibrariesProvider hidden;

  Future<void> pumpScreen(WidgetTester tester, Widget screen, {VoidCallback? focusSidebar}) async {
    final multiServer = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(multiServer.dispose);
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
          child: InputModeTracker(
            child: MaterialApp(
              theme: monoTheme(dark: true),
              home: focusSidebar == null
                  ? screen
                  : MainScreenFocusScope(
                      focusSidebar: focusSidebar,
                      focusContent: () {},
                      isSidebarFocused: false,
                      sideNavigationWidth: 0,
                      child: screen,
                    ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    provider.clear();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  for (final (name, screen, retryButton) in <(String, Widget, bool)>[
    ('phone picker', MobileLibrariesScreen(onBack: () {}, onLibrarySelected: (_) {}), true),
    ('shared screen', const LibrariesScreen(), true),
    ('TV', const TvLibrariesScreen(), false),
  ]) {
    testWidgets('$name: says the load failed, then shows the libraries by itself', (tester) async {
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      await pumpScreen(tester, screen);
      expect(find.text(t.libraries.noLibrariesFound), findsNothing);
      expect(find.text(provider.errorMessage!), findsOneWidget);

      a.down = false;
      await tester.pump(LibrariesProvider.failedFetchRetryDelays.first);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.textContaining('Films A'), findsWidgets);
      await close(tester);
    });

    testWidgets('$name: trying again shows a load and never an empty profile', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
      addTearDown(() => LocaleSettings.setLocale(AppLocale.en));
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      await pumpScreen(tester, screen);
      expect(find.text('Retry'), findsNothing);
      final button = find.text(retryButton ? 'Opnieuw proberen' : t.libraries.refreshAllLibraries);
      expect(button, findsOneWidget);

      final gate = Completer<void>();
      a.gate = gate.future;
      if (retryButton) {
        await tester.tap(button);
      } else {
        // The TV button listens to the remote alone.
        (tester.state(find.byType(TvLibrariesScreen)) as dynamic).focusActiveTabIfReady();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      }
      await tester.pump();
      expect(a.calls, 2);
      expect(find.text(t.libraries.noLibrariesFound), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text(provider.errorMessage!), findsOneWidget);
      expect(button, findsOneWidget);
      await close(tester);
    });
  }

  group('shared screen with a keyboard', () {
    String? focused() => FocusManager.instance.primaryFocus?.debugLabel;

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    /// The remote on the refresh button of the action bar, the failed load below.
    Future<_FakeClient> onActionBar(WidgetTester tester, {VoidCallback? focusSidebar}) async {
      final a = _FakeClient('A', ['Films A'])..down = true;
      manager.debugRegisterClientForTesting(a);
      await pumpScreen(tester, const LibrariesScreen(), focusSidebar: focusSidebar);
      await press(tester, LogicalKeyboardKey.tab);
      for (var i = 0; i < 4 && focused() != 'ActionBar[0]'; i++) {
        await press(tester, LogicalKeyboardKey.tab);
      }
      expect(focused(), 'ActionBar[0]');
      return a;
    }

    testWidgets('down reaches the retry button, up goes back', (tester) async {
      await onActionBar(tester);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focused(), 'libraries_retry');
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(focused(), 'ActionBar[0]');
      await close(tester);
    });

    testWidgets('left goes to the sidebar from both', (tester) async {
      var sidebar = 0;
      await onActionBar(tester, focusSidebar: () => sidebar++);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(sidebar, 1);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(sidebar, 2);
      await close(tester);
    });

    testWidgets('coming in from the sidebar lands on the retry button', (tester) async {
      await onActionBar(tester);
      (tester.state(find.byType(LibrariesScreen)) as dynamic).focusActiveTabIfReady();
      await tester.pump();
      expect(focused(), 'libraries_retry');
      await close(tester);
    });

    testWidgets('a retry that fails again gives the button its focus back', (tester) async {
      final a = await onActionBar(tester);
      await press(tester, LogicalKeyboardKey.arrowDown);
      final gate = Completer<void>();
      a.gate = gate.future;
      await press(tester, LogicalKeyboardKey.enter);
      await tester.pump();
      expect(a.calls, 2);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      gate.complete();
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      expect(focused(), 'libraries_retry');
      await close(tester);
    });

    testWidgets('the refresh button asks for the libraries', (tester) async {
      final a = await onActionBar(tester);
      a.down = false;
      await press(tester, LogicalKeyboardKey.enter);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(a.calls, 2);
      expect(find.textContaining('Films A'), findsWidgets);
      await close(tester);
    });
  });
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
  Object? error;
  Future<void>? gate;
  int calls = 0;

  @override
  Future<List<MediaLibrary>> fetchLibraries() async {
    calls++;
    final answer = [
      for (final title in titles)
        MediaLibrary(id: title, backend: MediaBackend.plex, title: title, kind: MediaKind.movie, serverId: serverId),
    ];
    if (gate case final gate?) {
      final failing = down;
      await gate;
      if (failing) throw http.ClientException('connection refused');
      return answer;
    }
    if (error case final error?) throw error;
    if (down) throw http.ClientException('connection refused');
    return answer;
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
