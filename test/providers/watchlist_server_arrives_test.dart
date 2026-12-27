import 'dart:async';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:pleya/widgets/watchlist_item_sheet.dart';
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

/// Finds the titles in [found], and waits for [hold] first.
class _CountingResolver implements WatchlistAvailabilityResolver {
  _CountingResolver({this.hold, this.found = const {}});

  final Set<String> found;

  Completer<void>? hold;
  int asked = 0;

  @override
  Future<WatchlistMatchResult> resolve(WatchlistEntry entry) async {
    asked++;
    await hold?.future;
    return (
      match: found.contains(entry.key)
          ? MediaItem(id: 'on-a', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Mist', serverId: 'a')
          : null,
      coverageComplete: true,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
  Completer<void>? hold;

  @override
  WatchlistScopeId get scope => _scope;

  @override
  Future<List<WatchlistEntry>> fetch() async {
    await hold?.future;
    return [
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
  }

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
  late _Source source;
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
    watchlist.repository = WatchlistRepository(sources: [source = _Source(titles)]);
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

    Future<void> openAvailable(WidgetTester tester, {required bool tv, bool android = false, int titles = 1}) async {
      TvDetectionService.debugSetAppleTVOverride(tv && !android);
      TvDetectionService.debugSetTVOverride(tv);
      addTearDown(() {
        TvDetectionService.debugSetAppleTVOverride(null);
        TvDetectionService.debugSetTVOverride(null);
      });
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
      // Once for the stored list and once for the one that came.
      expect(failing.asked, lessThanOrEqualTo(2));
    });

    testWidgets('a lookup that failed is tried again once a server comes', (tester) async {
      a = _Server('a', holds: true);
      await openAvailable(tester, tv: false);
      final failing = _FailingResolver();
      watchlist.resolver = failing;
      await tester.runAsync(watchlist.load);
      await settle(tester);
      expect(_shownOn(tester), isEmpty);
      final before = failing.asked;
      set(b, online: true);
      await settle(tester);
      expect(failing.asked, before + 1);
    });

    String? focusedTitle(WidgetTester tester) => tester
        .widgetList<TvWatchlistCard>(find.byType(TvWatchlistCard))
        .where((card) => card.focusNode?.hasFocus ?? false)
        .map((card) => card.entry.key)
        .firstOrNull;

    for (final (titles, android) in [(1, false), (12, false), (12, true)]) {
      for (final loads in [false, true]) {
        final what = loads ? 'the list is loaded again' : 'the server goes';
        final where = android ? 'Android TV' : 'Apple TV';
        testWidgets('the remote stays on its title on $where, one of $titles, while $what', (tester) async {
          a = _Server('a', holds: true);
          b = _Server('b', holds: true);
          manager
            ..debugRegisterClientForTesting(a)
            ..debugRegisterClientForTesting(b);
          await openAvailable(tester, tv: true, android: android, titles: titles);
          tester.state<TvWatchlistViewState>(find.byType(TvWatchlistView)).focusContent();
          await tester.pump();
          for (var i = 0; i < 2 && titles > 1; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
            await tester.pump();
          }
          final before = focusedTitle(tester);
          expect(before, isNotNull);

          // Never gone in between, so nothing moves on screen either.
          var least = titles;
          void count() => least = min(least, _shownOn(tester).length);
          a.hold = b.hold = Completer<void>();
          if (loads) {
            await tester.runAsync(watchlist.load);
          } else {
            remove(a);
          }
          await settle(tester);
          count();
          expect(focusedTitle(tester), before);
          b.hold!.complete();
          for (var i = 0; i < 20; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
            await tester.pump();
            count();
          }
          await settle(tester);
          expect(least, titles);
          expect(_shownOn(tester), List.filled(titles, loads ? 'a' : 'b'));
          expect(focusedTitle(tester), before);
        });
      }
    }

    testWidgets('the remote goes to the first title that comes on an empty page', (tester) async {
      await openAvailable(tester, tv: true, titles: 3);
      tester.state<TvWatchlistViewState>(find.byType(TvWatchlistView)).focusContent();
      await tester.pump();
      expect(_shownOn(tester), isEmpty);
      set(b, online: true);
      await settle(tester);
      expect(_shownOn(tester), ['b', 'b', 'b']);
      expect(focusedTitle(tester), 'plex:0');
    });

    for (final (titles, android) in [(1, false), (12, false), (12, true)]) {
      final where = android ? 'Android TV' : 'Apple TV';
      testWidgets('the remote has a place on $where when the menu closes over a title that went, one of $titles', (
        tester,
      ) async {
        a = _Server('a', holds: true);
        await openAvailable(tester, tv: true, android: android, titles: titles);
        tester.state<TvWatchlistViewState>(find.byType(TvWatchlistView)).focusContent();
        await tester.pump();
        // The only card the remote was on: no earlier one to fall back to.
        final opened = focusedTitle(tester);
        expect(opened, 'plex:0');

        final hold = Completer<void>();
        watchlist.resolver = _CountingResolver(
          hold: hold,
          found: {
            for (var i = 0; i < titles; i++)
              if ('plex:$i' != opened) 'plex:$i',
          },
        );
        await tester.runAsync(watchlist.load);
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await settle(tester);
        expect(find.byType(WatchlistItemSheet), findsOneWidget);
        hold.complete();
        await settle(tester);
        expect(_shownOn(tester), hasLength(titles - 1));

        await tester.tap(find.text(t.common.cancel));
        await settle(tester);
        expect(find.byType(WatchlistItemSheet), findsNothing);
        if (titles > 1) {
          expect(focusedTitle(tester), isNotNull);
        } else {
          expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvWatchlistStateAction');
        }
      });
    }

    for (final tv in [false, true]) {
      final where = tv ? 'TV' : 'a phone';
      testWidgets('what the profile may no longer see is not kept on $where', (tester) async {
        var hidden = <String>{};
        visibility = WatchlistVisibility(hiddenKeys: () async => hidden, service: servers.aggregationService);
        a = _Server('a', holds: true);
        await openAvailable(tester, tv: tv);
        expect(_shownOn(tester), ['a']);

        final hold = Completer<void>();
        watchlist.resolver = _CountingResolver(hold: hold);
        await tester.runAsync(watchlist.load);
        await settle(tester);
        expect(_shownOn(tester), hasLength(1), reason: 'looked up again');
        hidden = {'a:1'};
        watchlist.applyHidden(hidden);
        await settle(tester);
        expect(_shownOn(tester), isEmpty);
        hold.complete();
        await settle(tester);
      });
    }

    group('asks no more than is needed', () {
      late _CountingResolver counting;

      /// The page with the filter on and nothing found, and then every title of
      /// a list that was loaded again waiting for the first answer.
      Future<void> askingAgain(WidgetTester tester) async {
        await openAvailable(tester, tv: true, titles: 60);
        expect(_shownOn(tester), isEmpty);
        watchlist.resolver = counting = _CountingResolver(hold: Completer<void>());
        await tester.runAsync(watchlist.load);
        await settle(tester);
        expect(counting.asked, 1);
      }

      Future<void> answer(WidgetTester tester) async {
        counting.hold!.complete();
        await settle(tester);
      }

      testWidgets('while the page stays', (tester) async {
        await askingAgain(tester);
        await answer(tester);
        expect(counting.asked, 60);
      });

      testWidgets('once the page is closed', (tester) async {
        await askingAgain(tester);
        await tester.pumpWidget(const SizedBox.shrink());
        await answer(tester);
        expect(counting.asked, 1);
      });

      testWidgets('while another destination is in front', (tester) async {
        await askingAgain(tester);
        await tester.pumpWidget(_screen(watchlist, servers, inFront: false));
        await answer(tester);
        expect(counting.asked, 1);
        await tester.pumpWidget(_screen(watchlist, servers));
        await settle(tester);
        expect(counting.asked, 60);
      });

      testWidgets('once the filter is off', (tester) async {
        await askingAgain(tester);
        tester.widget<TvWatchlistView>(find.byType(TvWatchlistView)).onSelectionChanged(WatchlistFilterSelection.none);
        await settle(tester);
        // The cards on screen ask for themselves.
        final cards = counting.asked;
        expect(cards, lessThan(30));
        await answer(tester);
        expect(counting.asked, cards);
      });

      testWidgets('while the list is still loading', (tester) async {
        await openAvailable(tester, tv: true, titles: 60);
        watchlist.resolver = counting = _CountingResolver();
        source.hold = Completer<void>();
        await tester.runAsync(() async => unawaited(watchlist.load()));
        await settle(tester);
        expect(watchlist.isLoading, isTrue);
        expect(counting.asked, 0);
        source.hold!.complete();
        await settle(tester);
        expect(counting.asked, 60);
      });
    });

    /// One title that was available and waits for its new answer.
    Future<void> waiting() async {
      a = _Server('a', holds: true);
      await bind();
      await watchlist.resolveAllUnknown();
      expect(watchlist.entries.single.availability, WatchlistAvailability.available);
      watchlist.resolver = _CountingResolver(hold: Completer<void>());
      await watchlist.load();
      expect(watchlist.isLookedUpAgain(watchlist.entries.single), isTrue);
    }

    test('another profile keeps no title of the one before', () async {
      await waiting();
      final before = watchlist.entries.single;
      profileId = 'p2';
      servers.notifyListeners();
      // At once, also for a title that is added before the list is loaded.
      expect(watchlist.isLookedUpAgain(before), isFalse);
      await wait();
      watchlist.repository = WatchlistRepository(sources: [_Source(1)]);
      await watchlist.load();
      expect(watchlist.isLookedUpAgain(watchlist.entries.single), isFalse);
    });

    test('a list loaded with other libraries hidden keeps no title', () async {
      var hidden = <String>{};
      visibility = WatchlistVisibility(hiddenKeys: () async => hidden, service: servers.aggregationService);
      await waiting();
      hidden = {'a:1'};
      await watchlist.load();
      expect(watchlist.isLookedUpAgain(watchlist.entries.single), isFalse);
    });

    test('a switch of profile ends the search of the one before', () async {
      a = _Server('a')..hold = Completer<void>();
      await bind(titles: 20);
      final searching = watchlist.resolveAllUnknown();
      await wait();
      expect(a.lookups, 1);
      manager.removeServer(a.serverId);
      manager.debugRegisterClientForTesting(b);
      profileId = 'p2';
      servers.notifyListeners();
      a.hold!.complete();
      await searching;
      await wait();
      expect(a.lookups, 1);
      expect(b.lookups, 0);
    });
  });
}

/// Everything on screen, whichever presentation draws it.
List<String?> _shownOn(WidgetTester tester) => [
  for (final card in tester.widgetList<WatchlistCard>(find.byType(WatchlistCard))) card.entry.lastKnownMatch?.serverId,
  for (final card in tester.widgetList<TvWatchlistCard>(find.byType(TvWatchlistCard)))
    card.entry.lastKnownMatch?.serverId,
];

Widget _screen(WatchlistProvider watchlist, MultiServerProvider servers, {bool inFront = true}) => TranslationProvider(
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
          child: TickerMode(enabled: inFront, child: const WatchlistScreen()),
        ),
      ),
    ),
  ),
);
