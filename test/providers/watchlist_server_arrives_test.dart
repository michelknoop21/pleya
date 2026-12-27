import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/watchlist_entry.dart';
import 'package:pleya/media/watchlist_filter.dart';
import 'package:pleya/media/watchlist_scope.dart';
import 'package:pleya/media/watchlist_source.dart';
import 'package:pleya/navigation/main_screen_scope.dart';
import 'package:pleya/providers/home_extra_rows_provider.dart';
import 'package:pleya/providers/home_layout_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/watchlist_provider.dart';
import 'package:pleya/screens/tv/tv_watchlist_view.dart';
import 'package:pleya/screens/watchlist_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/unified_catalog/home_projection_service.dart';
import 'package:pleya/services/watchlist/watchlist_availability_resolver.dart';
import 'package:pleya/services/watchlist/watchlist_repository.dart';
import 'package:pleya/services/watchlist/watchlist_snapshot_store.dart';
import 'package:pleya/services/watchlist/watchlist_visibility.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/focusable_filter_chip.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/tv/tv_watchlist_card.dart';
import 'package:pleya/widgets/watchlist_card.dart';
import 'package:provider/provider.dart';

import '../test_helpers/notice_layer.dart';
import '../test_helpers/prefs.dart';
import '../test_helpers/profile_navigation.dart';

/// The app starts, server A answers slowly, and server B connects meanwhile.
/// Asked through what really asks: the Home row and the kijklijst on TV, which
/// both remember what they asked for.
class _Server implements MediaServerClient {
  _Server(this.id, {this.holds = false, this.backend = MediaBackend.plex});

  final String id;
  final bool holds;
  bool fails = false;
  int lookups = 0;
  Completer<void>? hold;

  @override
  ServerId get serverId => ServerId(id);
  @override
  String? get serverName => id;
  @override
  final MediaBackend backend;
  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async {
    lookups++;
    await hold?.future;
    if (fails) throw StateError('gone halfway');
    return [
      if (holds)
        MediaItem(
          id: 'on-$id',
          backend: backend,
          kind: MediaKind.movie,
          title: 'Mist',
          serverId: id,
          // A Pleya Server counts on its catalogue number only.
          raw: backend == MediaBackend.pleyaServer
              ? {
                  'pleyaExternalIds': {'tmdb': identity.externalIds.tmdb},
                  'pleyaExternalIdsSource': 'applied',
                }
              : null,
        ),
    ];
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Answers nothing, and has the other server drop out and return meanwhile.
class _Flapping extends _Server {
  _Flapping(super.id, this.onAsked);
  final void Function() onAsked;

  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) {
    if (lookups < 20) onAsked();
    return super.findAllByIdentity(identity);
  }
}

class _FailingResolver implements WatchlistAvailabilityResolver {
  int asked = 0;

  @override
  Future<WatchlistMatchResult> resolve(WatchlistEntry entry) async {
    // Asked without end, it stops answering, so that a test ends.
    if (++asked > 5) await Completer<void>().future;
    throw StateError('the storage does not answer');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _scope = WatchlistScopeId(profileId: 'p1', backend: MediaBackend.plex, accountId: 'a', userId: 'u');

class _Source implements WatchlistSource {
  _Source(this.count);
  final int count;

  @override
  WatchlistScopeId get scope => _scope;

  @override
  Future<List<WatchlistEntry>> fetch() async => [
    for (var i = 0; i < count; i++)
      WatchlistEntry(
        key: 'plex:$i',
        kind: MediaKind.movie,
        item: MediaItem(id: '$i', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Mist $i'),
        guid: 'plex://movie/$i',
        externalIds: ExternalIds(tmdb: 100 + i),
        memberships: [WatchlistMembership(scope: _scope, remoteKey: '$i', sourcePosition: i)],
      ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late MultiServerManager manager;
  late MultiServerProvider servers;
  late WatchlistProvider watchlist;
  late _Server a;
  late _Server b;
  var profileId = 'p1';
  WatchlistVisibility? visibility;

  setUp(() async {
    profileId = 'p1';
    visibility = null;
    resetNotices();
    resetSharedPreferencesForTest();
    await SettingsService.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    manager = MultiServerManager();
    servers = MultiServerProvider(manager, DataAggregationService(manager));
    watchlist = WatchlistProvider(snapshots: WatchlistSnapshotStore(cache: PlexApiCache.instance));
    a = _Server('a');
    b = _Server('b', holds: true);
  });

  tearDown(() async {
    watchlist.dispose();
    servers.dispose();
    await db.close();
  });

  /// The wiring of the session screen: it follows every notification.
  void attach() {
    watchlist
      ..isServerOnline = servers.isServerOnline
      ..attach(
        profileId: profileId,
        resolvePlexAuth: () async =>
            (token: 't', profileId: profileId, accountId: 'a', userId: 'u', isUserScoped: true),
        clientIdentifier: () async => 'device',
        clientsById: () => manager.onlineClients,
        serversFor: () => [
          for (final id in manager.serverIds)
            (
              serverId: ServerId(id),
              backend: manager.getClient(ServerId(id))!.backend,
              client: manager.getClient(ServerId(id)),
              online: manager.isServerOnline(ServerId(id)),
            ),
        ],
        cache: PlexApiCache.instance,
        visibility: visibility,
      );
  }

  Future<void> wait() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  Future<void> bind({int titles = 1}) async {
    manager.debugRegisterClientForTesting(a);
    attach();
    await wait();
    watchlist.repository = WatchlistRepository(sources: [_Source(titles)]);
    await watchlist.load();
    servers.addListener(attach);
  }

  void set(_Server server, {required bool online}) {
    manager.debugRegisterClientForTesting(server, online: online);
    servers.notifyListeners();
  }

  test('Home shows a title of a server that connects while the first is still answering', () async {
    final layout = HomeLayoutProvider();
    await layout.ensureInitialized();
    a.hold = Completer<void>();
    await bind();
    final home = HomeExtraRowsProvider(
      layout: layout,
      multiServer: servers,
      watchlist: watchlist,
      watchlistTitle: 'Kijklijst',
      liveTvTitle: 'Nu op tv',
      watchlistProjection: HomeProjectionService(fetchExternalIds: (_, _) async => const ExternalIds()),
    );
    addTearDown(home.dispose);
    await wait();
    expect(a.lookups, 1);

    set(b, online: true);
    await wait();
    a.hold!.complete();
    await wait();
    expect(home.visibleRows(), hasLength(1));
    expect(b.lookups, 1);
  });

  testWidgets('and so does the kijklijst on TV', (tester) async {
    TvDetectionService.debugSetAppleTVOverride(true);
    addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
    a.hold = Completer<void>();
    await tester.runAsync(bind);
    await tester.pumpWidget(_screen(watchlist, servers));
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await settle();
    expect(find.byType(TvWatchlistView), findsOneWidget);
    expect(a.lookups, 1);

    set(b, online: true);
    await settle();
    a.hold!.complete();
    await settle();
    expect(watchlist.entries.single.lastKnownMatch?.serverId, 'b');
    expect(b.lookups, 1);
  });

  test('one added meanwhile that is not reachable leaves the miss incomplete, so it is asked later', () async {
    a.hold = Completer<void>();
    await bind();
    final looking = watchlist.resolveAvailability(watchlist.entries.single);
    await wait();
    set(b, online: false);
    await wait();
    a.hold!.complete();
    await looking;
    expect(watchlist.entries.single.availability, WatchlistAvailability.notFound);
    expect(watchlist.entries.single.coverageComplete, isFalse);

    set(b, online: true);
    await wait();
    await watchlist.resolveAvailability(watchlist.entries.single);
    expect(watchlist.entries.single.lastKnownMatch?.serverId, 'b');
  });

  test('a lookup of the previous profile is not asked again on the servers of the next', () async {
    a.hold = Completer<void>();
    await bind();
    final looking = watchlist.resolveAvailability(watchlist.entries.single);
    await wait();
    profileId = 'p2';
    set(b, online: true);
    await wait();
    watchlist.repository = WatchlistRepository(sources: [_Source(1)]);
    await watchlist.load();
    a.hold!.complete();
    await looking;
    expect(a.lookups, 1);
    expect(b.lookups, 0);
    expect(watchlist.entries.single.availability, WatchlistAvailability.unknown);
  });

  test('an answer from before the libraries changed does not count', () async {
    var hidden = <String>{};
    visibility = WatchlistVisibility(hiddenKeys: () async => hidden, service: servers.aggregationService);
    a = _Server('a', holds: true)..hold = Completer<void>();
    await bind();
    final looking = watchlist.resolveAvailability(watchlist.entries.single);
    await wait();
    watchlist.applyHidden(hidden = {'a:1'});
    await wait();
    a.hold!.complete();
    await looking;
    expect(watchlist.entries.single.availability, WatchlistAvailability.unknown);
    expect(watchlist.entries.single.lastKnownMatch, isNull);
  });

  test('a server that drops out and returns on every question gives one extra round', () async {
    b = _Server('b')..fails = true;
    a = _Flapping('a', () {
      set(b, online: false);
      set(b, online: true);
    });
    await bind();
    await watchlist.resolveAvailability(watchlist.entries.single).timeout(const Duration(seconds: 5));
    expect(a.lookups, 2);
    expect(watchlist.entries.single.availability, WatchlistAvailability.notFound);
    expect(watchlist.entries.single.coverageComplete, isFalse);
  });

  group('with the filter on Available', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> openAvailable(WidgetTester tester, {required bool tv, int titles = 1}) async {
      TvDetectionService.debugSetAppleTVOverride(tv);
      addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
      tester.view.physicalSize = tv ? const Size(1280, 720) : const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => bind(titles: titles));
      await tester.pumpWidget(_screen(watchlist, servers));
      await settle(tester);
      if (tv) {
        tester
            .widget<TvWatchlistView>(find.byType(TvWatchlistView))
            .onSelectionChanged(const WatchlistFilterSelection(availableOnly: true));
      } else {
        await tester.tap(find.byType(FocusableFilterChip).first);
        await settle(tester);
        await tester.tap(find.text(t.watchlist.rail.availability));
        await tester.pump();
        await tester.tap(find.text(t.watchlist.filterAvailable));
        await tester.pump();
        await tester.tap(find.text(t.unifiedCatalog.filters.apply));
      }
      await settle(tester);
    }

    void remove(_Server server) {
      manager.removeServer(server.serverId);
      servers.notifyListeners();
    }

    for (final tv in [false, true]) {
      final where = tv ? 'TV' : 'a phone';
      for (final backend in [MediaBackend.plex, MediaBackend.jellyfin, MediaBackend.pleyaServer]) {
        testWidgets('a title stays on $where when its server goes and a ${backend.id} server has it too', (
          tester,
        ) async {
          a = _Server('a', holds: true);
          b = _Server('b', holds: true, backend: backend);
          manager
            ..debugRegisterClientForTesting(a)
            ..debugRegisterClientForTesting(b);
          await openAvailable(tester, tv: tv);
          expect(_shownOn(tester), ['a']);

          remove(a);
          await settle(tester);
          expect(_shownOn(tester), ['b']);
        });
      }

      testWidgets('a title goes from $where when only a local folder is left', (tester) async {
        a = _Server('a', holds: true);
        b = _Server('b', holds: true, backend: MediaBackend.local);
        manager
          ..debugRegisterClientForTesting(a)
          ..debugRegisterClientForTesting(b);
        await openAvailable(tester, tv: tv);

        remove(a);
        await settle(tester);
        expect(_shownOn(tester), isEmpty);
        expect(b.lookups, 0);
        expect(watchlist.entries.single.availability, WatchlistAvailability.notFound);
      });

      testWidgets('a title comes on $where with the server that has it', (tester) async {
        await openAvailable(tester, tv: tv);
        expect(_shownOn(tester), isEmpty);

        set(b, online: true);
        await settle(tester);
        expect(_shownOn(tester), ['b']);
      });

      testWidgets('titles stay on $where after the list is loaded again', (tester) async {
        a = _Server('a', holds: true);
        await openAvailable(tester, tv: tv, titles: 2);
        await tester.runAsync(watchlist.load);
        await settle(tester);
        expect(_shownOn(tester), ['a', 'a']);
      });
    }

    testWidgets('a lookup that fails is not tried without end', (tester) async {
      a = _Server('a', holds: true);
      await openAvailable(tester, tv: false);
      final failing = _FailingResolver();
      watchlist.resolver = failing;
      await tester.runAsync(watchlist.load);
      await settle(tester);
      expect(failing.asked, 1);
    });
  });
}

/// Everything on screen, whichever presentation draws it.
List<String?> _shownOn(WidgetTester tester) => [
  for (final card in tester.widgetList<WatchlistCard>(find.byType(WatchlistCard))) card.entry.lastKnownMatch?.serverId,
  for (final card in tester.widgetList<TvWatchlistCard>(find.byType(TvWatchlistCard)))
    card.entry.lastKnownMatch?.serverId,
];

Widget _screen(WatchlistProvider watchlist, MultiServerProvider servers) => TranslationProvider(
  child: MultiProvider(
    providers: [
      ChangeNotifierProvider<WatchlistProvider>.value(value: watchlist),
      ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
    ],
    child: MaterialApp(
      theme: monoTheme(dark: true),
      builder: withNoticeLayer((context, child) => withProfileNavigationScope(child: child!)),
      home: OverlaySheetHost(
        child: MainScreenFocusScope(
          focusSidebar: () {},
          focusContent: () {},
          isSidebarFocused: false,
          sideNavigationWidth: 0,
          foregroundLeft: 0,
          foregroundWidth: 1280,
          viewportWidth: 1280,
          child: const WatchlistScreen(),
        ),
      ),
    ),
  ),
);
