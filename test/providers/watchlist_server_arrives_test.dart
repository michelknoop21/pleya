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
import 'package:pleya/services/watchlist/watchlist_repository.dart';
import 'package:pleya/services/watchlist/watchlist_snapshot_store.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:provider/provider.dart';

import '../test_helpers/notice_layer.dart';
import '../test_helpers/prefs.dart';
import '../test_helpers/profile_navigation.dart';

/// The app starts, server A answers slowly, and server B connects meanwhile.
/// Asked through what really asks: the Home row and the kijklijst on TV, which
/// both remember what they asked for.
class _Server implements MediaServerClient {
  _Server(this.id, {this.holds = false});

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
  MediaBackend get backend => MediaBackend.plex;
  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async {
    lookups++;
    await hold?.future;
    if (fails) throw StateError('gone halfway');
    return [
      if (holds)
        MediaItem(id: 'on-$id', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Mist', serverId: id),
    ];
  }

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

  setUp(() async {
    profileId = 'p1';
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
              backend: MediaBackend.plex,
              client: manager.getClient(ServerId(id)),
              online: manager.isServerOnline(ServerId(id)),
            ),
        ],
        cache: PlexApiCache.instance,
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
}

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
