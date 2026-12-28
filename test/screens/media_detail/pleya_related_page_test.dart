/// The page of a film on a Pleya Server that offers people and related titles
/// (C-08): the rows and the person page the other servers already had, nothing
/// where the server does not offer them, and no title of a hidden library.
library;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:http/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/navigation/main_screen_scope.dart';
import 'package:pleya/navigation/tv/tv_nested_surface.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/actor_media_screen.dart';
import 'package:pleya/screens/media_detail/tv/tv_detail_page.dart';
import 'package:pleya/screens/media_detail/tv/tv_detail_hero_widgets.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/jellyfin_api_cache.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/recommendations/candidate_pool.dart';
import 'package:pleya/services/recommendations/library_visibility.dart';
import 'package:pleya/services/recommendations/recommendation_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/layout_constants.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/focusable_media_card.dart';
import 'package:pleya/widgets/hub_section.dart';
import 'package:provider/provider.dart';

import '../../pleya_server/pleya_fake_server.dart';
import '../../test_helpers/notice_layer.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/profile_navigation.dart';

/// Only the filter, from the real pool; the rest needs a taste to build on.
class _Recommendations implements RecommendationService {
  _Recommendations(Future<Set<String>> Function() hiddenKeys) : _pool = CandidatePool(hiddenLibraryKeys: hiddenKeys);
  final CandidatePool _pool;

  @override
  Future<ProfileLibraryFilter> libraryFilter(List<MediaServerClient> clients) => _pool.libraryFilter(clients);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// "Mist" with one actor the server has a number for, who is also in "Haven",
/// the series "Wad" and "Zolder". The last is in the library that gets hidden.
PleyaFakeServer _server({bool offered = true}) {
  final fake = PleyaFakeServer()
    ..filtersCapability = true
    ..relatedItemsCapability = offered
    ..personItemsCapability = offered
    ..addLibrary(id: 'films', title: 'Films', kind: 'movies')
    ..addLibrary(id: 'series', title: 'Series', kind: 'shows')
    ..addLibrary(id: 'kast', title: 'Kast', kind: 'movies');
  for (final (title, library) in [('Mist', 'films'), ('Haven', 'films'), ('Wad', 'series'), ('Zolder', 'kast')]) {
    fake.addItem(
      id: title.toLowerCase(),
      kind: library == 'series' ? 'show' : 'movie',
      title: title,
      libraryId: library,
      year: 2020,
      durationMs: 5400000,
    )['people'] = [
      {
        'name': 'Noor Zand',
        'role': 'actor',
        'character': 'Schipper',
        'external_ids': {'tmdb': 71},
      },
      {'name': 'Bo Nummerloos', 'role': 'actor', 'character': 'Stuurman'},
    ];
  }
  fake.relatedIds['mist'] = ['haven', 'zolder'];
  return fake;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    resetNotices();
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
  });

  tearDown(() {
    resetNotices();
    TvDetectionService.debugSetAppleTVOverride(null);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  late HiddenLibrariesProvider hidden;

  Future<PleyaFakeServer> pumpPage(
    WidgetTester tester, {
    required bool tv,
    bool offered = true,
    Set<String> hides = const {},
    bool slow = false,
    PleyaFakeServer? fixture,
    PleyaServerClient? clientOverride,
    String itemId = 'mist',
  }) async {
    final fake = fixture ?? _server(offered: offered);
    final PleyaServerClient client = clientOverride ?? fake.client();
    addTearDown(client.close);
    await client.refreshCapabilities();
    final film = (await client.fetchItem(itemId))!;
    TvDetectionService.debugSetAppleTVOverride(tv);
    final surface = tv ? const Size(1038, 584) : const Size(402, 874);
    final ratio = tv ? 1.0 : 3.0;
    tester.view.physicalSize = surface * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    await SettingsService.getInstance();

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    JellyfinApiCache.initialize(db);
    final downloadManager = DownloadManagerService(
      database: db,
      storageService: DownloadStorageService.instance,
      clientResolver: (serverId, {clientScopeId}) => null,
    )..recoveryFuture = Future<void>.value();
    final downloads = DownloadProvider.forTesting(downloadManager: downloadManager, database: db);
    await downloads.ensureInitialized();
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
    final servers = MultiServerProvider(manager, DataAggregationService(manager));
    hidden = HiddenLibrariesProvider();
    for (final key in hides) {
      await hidden.hideLibrary(key);
    }
    addTearDown(() async {
      hidden.dispose();
      downloads.dispose();
      downloadManager.dispose();
      servers.dispose();
      await db.close();
    });

    if (slow) fake.queueLatency(const Duration(milliseconds: 300), count: 40);
    final screen = MediaDetailScreen(metadata: film);
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
            ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
            Provider<RecommendationService>(create: (_) => _Recommendations(hidden.loadedHiddenLibraryKeys)),
            ChangeNotifierProvider<DownloadProvider>.value(value: downloads),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            builder: withNoticeLayer(),
            theme: monoTheme(dark: true),
            home: withProfileNavigationScope(
              child: !tv
                  ? screen
                  : InputModeTracker(
                      child: MainScreenFocusScope(
                        focusSidebar: () {},
                        focusContent: () {},
                        isSidebarFocused: false,
                        sideNavigationWidth: 0,
                        child: TvDisplayMetrics(
                          size: surface,
                          child: TvNestedRouteScope(dismiss: ([_]) {}, markResult: (_) {}, child: screen),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    return fake;
  }

  /// The titles of the "more like this" row, or null without one.
  List<String>? related(WidgetTester tester) {
    final rows = tester.widgetList<HubSection>(find.byType(HubSection, skipOffstage: false));
    return rows.isEmpty ? null : [for (final item in rows.single.hub.items) item.title!];
  }

  Future<List<String>> personPage(WidgetTester tester) async {
    final name = find.text('Noor Zand');
    await tester.ensureVisible(name);
    await settle(tester);
    await tester.tap(name);
    await settle(tester);
    expect(find.byType(ActorMediaScreen), findsOneWidget);
    return [
      for (final card in tester.widgetList<FocusableMediaCard>(
        find.descendant(of: find.byType(ActorMediaScreen), matching: find.byType(FocusableMediaCard)),
      ))
        (card.item as MediaItem).title!,
    ];
  }

  /// The sections of the TV page with anything in them, walked past.
  Future<Map<String, List<String>>> tvRows(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await settle(tester);
    }
    return {
      for (final section in tester.widget<TvDetailPage>(find.byType(TvDetailPage)).sections)
        if (section.itemIds.isNotEmpty && (section.id.startsWith('person:') || section.id.startsWith('hub:')))
          section.title: section.itemIds,
    };
  }

  testWidgets('tv: slow resume lookup does not hide metadata or select an incorrect episode', (tester) async {
    final fake = PleyaFakeServer(watchState: true)
      ..addLibrary(id: 'series', title: 'Series', kind: 'shows')
      ..addItem(id: 'show', kind: 'show', title: 'Example', libraryId: 'series')
      ..addItem(id: 'season', kind: 'season', title: 'Season 1', parentId: 'show', index: 1)
      ..addItem(id: 'e1', kind: 'episode', title: 'Episode 1', parentId: 'season', index: 1, durationMs: 3000000)
      ..addItem(
        id: 'e2',
        kind: 'episode',
        title: 'Episode 2',
        parentId: 'season',
        index: 2,
        durationMs: 3000000,
        userState: const {
          'position_ms': 1500000,
          'watched': false,
          'play_count': 0,
          'updated_at': '2026-12-28T20:00:00Z',
        },
      );
    final gate = Completer<void>();
    bool delayed = false;
    final client = PleyaServerClient.create(
      fake.connection(),
      httpClientFactory: () => MockClient((request) async {
        if (!delayed && request.url.path.endsWith('/items/show/children')) {
          delayed = true;
          await gate.future;
        }
        return fake.handle(request);
      }),
    );
    await pumpPage(tester, tv: true, fixture: fake, clientOverride: client, itemId: 'show');
    expect(delayed, isTrue);
    expect(find.byType(TvDetailPage), findsOneWidget);
    expect(tester.widget<TvDetailPlayPill>(find.byType(TvDetailPlayPill)).label, isNot(contains('E1')));
    gate.complete();
    await settle(tester);
    final pill = tester.widget<TvDetailPlayPill>(find.byType(TvDetailPlayPill));
    expect(pill.label, contains('S1 E2'));
    expect(pill.progress, closeTo(0.5, 0.001));
  });

  testWidgets('tv: a waiting season play is cancelled after selecting another season', (tester) async {
    final fake = PleyaFakeServer(watchState: true)
      ..addLibrary(id: 'series', title: 'Series', kind: 'shows')
      ..addItem(id: 'show', kind: 'show', title: 'Example', libraryId: 'series')
      ..addItem(id: 's1', kind: 'season', title: 'Season 1', parentId: 'show', index: 1)
      ..addItem(id: 's2', kind: 'season', title: 'Season 2', parentId: 'show', index: 2)
      ..addItem(id: 'e1', kind: 'episode', title: 'Episode 1', parentId: 's1', index: 1, durationMs: 3000000)
      ..addItem(id: 'e2', kind: 'episode', title: 'Episode 1', parentId: 's2', index: 1, durationMs: 3000000);
    final gate = Completer<void>();
    bool delayed = false;
    final client = PleyaServerClient.create(
      fake.connection(),
      httpClientFactory: () => MockClient((request) async {
        if (!delayed && request.url.path.endsWith('/items/show/children')) {
          delayed = true;
          await gate.future;
        }
        return fake.handle(request);
      }),
    );
    final played = <String>[];
    MediaDetailScreen.debugOnPlayEpisode = (episode) => played.add(episode.id);
    addTearDown(() => MediaDetailScreen.debugOnPlayEpisode = null);
    await pumpPage(tester, tv: true, fixture: fake, clientOverride: client, itemId: 'show');
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await settle(tester);
    }

    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.arrowDown);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'play_button');
    await press(LogicalKeyboardKey.enter);
    expect(played, isEmpty);
    await press(LogicalKeyboardKey.arrowUp);
    await press(LogicalKeyboardKey.arrowUp);
    await press(LogicalKeyboardKey.arrowRight);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'season_tab_1');
    gate.complete();
    await settle(tester);
    expect(played, isEmpty);
  });

  testWidgets('tv: a fresh client resumes the episode persisted by a previous viewing', (tester) async {
    final fake = PleyaFakeServer(watchState: true, watchStateOwnership: true)
      ..addLibrary(id: 'series', title: 'Series', kind: 'shows')
      ..addItem(id: 'show', kind: 'show', title: 'Example', libraryId: 'series')
      ..addItem(id: 'season', kind: 'season', title: 'Season 1', parentId: 'show', index: 1);
    for (var episode = 1; episode <= 7; episode++) {
      fake.addItem(
        id: 'e$episode',
        kind: 'episode',
        title: 'Episode $episode',
        parentId: 'season',
        index: episode,
        durationMs: 3000000,
      );
    }
    // No resume state is seeded: it must be written through the watch API.
    final first = fake.client();
    await first.refreshCapabilities();
    const duration = Duration(minutes: 50);
    const offset = Duration(minutes: 12);
    await first.reportPlaybackStarted(itemId: 'e6', position: Duration.zero, duration: duration);
    await first.reportPlaybackProgress(itemId: 'e6', position: offset, duration: duration);
    await first.reportPlaybackProgress(itemId: 'e6', position: offset, duration: duration, isPaused: true);
    await first.reportPlaybackStopped(itemId: 'e6', position: offset, duration: duration);
    expect(fake.watchStates['e6']?['position_ms'], offset.inMilliseconds);
    first.close();

    final played = <MediaItem>[];
    MediaDetailScreen.debugOnPlayEpisode = played.add;
    addTearDown(() => MediaDetailScreen.debugOnPlayEpisode = null);
    await pumpPage(tester, tv: true, fixture: fake, itemId: 'show');
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await settle(tester);
    }

    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.arrowDown);
    // Browse the row at an earlier episode. The main CTA remains E6.
    expect(tester.widget<TvDetailPlayPill>(find.byType(TvDetailPlayPill)).label, 'Resume · S1 E6 · 38 min left');
    expect(tester.widget<TvDetailPlayPill>(find.byType(TvDetailPlayPill)).progress, closeTo(0.24, 0.001));
    await press(LogicalKeyboardKey.arrowDown);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'play_button');
    await press(LogicalKeyboardKey.enter);
    expect(played, hasLength(1));
    expect(played.single.id, 'e6');
    expect(played.single.viewOffsetMs, offset.inMilliseconds);
  });

  testWidgets('phone: the related row, and the page of an actor', (tester) async {
    await pumpPage(tester, tv: false);
    expect(related(tester), ['Haven', 'Zolder']);
    expect(await personPage(tester), ['Haven', 'Mist', 'Wad', 'Zolder']);
    expect(find.text(t.unifiedCatalog.titleCount(count: 4)), findsOneWidget);
  });

  testWidgets('phone: an actor without a number opens nothing', (tester) async {
    final fake = await pumpPage(tester, tv: false);
    await tester.ensureVisible(find.text('Bo Nummerloos'));
    await settle(tester);
    await tester.tap(find.text('Bo Nummerloos'), warnIfMissed: false);
    await settle(tester);
    expect(find.byType(ActorMediaScreen), findsNothing);
    expect(fake.requests.where((path) => path.contains('/people/')), isEmpty);
  });

  testWidgets('phone: a hidden library is in neither', (tester) async {
    await pumpPage(tester, tv: false, hides: {'srv-1:kast'});
    expect(related(tester), ['Haven']);
    expect(await personPage(tester), ['Haven', 'Mist', 'Wad']);
    expect(find.text(t.unifiedCatalog.titleCount(count: 3)), findsOneWidget);
  });

  testWidgets('phone: an older server has no row and no page, and is not asked', (tester) async {
    final fake = await pumpPage(tester, tv: false, offered: false);
    expect(related(tester), isNull);
    await tester.ensureVisible(find.text('Noor Zand'));
    await settle(tester);
    await tester.tap(find.text('Noor Zand'), warnIfMissed: false);
    await settle(tester);
    expect(find.byType(ActorMediaScreen), findsNothing);
    expect(fake.requests.where((path) => path.contains('/people/') || path.contains('/related')), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tv: the rows of the actor and of related titles', (tester) async {
    await pumpPage(tester, tv: true);
    expect(await tvRows(tester), {
      t.discover.moreWithActor(name: 'Noor Zand'): ['haven', 'wad', 'zolder'],
      t.discover.moreLikeThis: ['haven', 'zolder'],
    });
  });

  testWidgets('tv: a hidden library is in neither', (tester) async {
    await pumpPage(tester, tv: true, hides: {'srv-1:kast'});
    expect(await tvRows(tester), {
      t.discover.moreWithActor(name: 'Noor Zand'): ['haven', 'wad'],
      t.discover.moreLikeThis: ['haven'],
    });
  });

  testWidgets('tv: an older server has neither row, and is not asked', (tester) async {
    final fake = await pumpPage(tester, tv: true, offered: false);
    expect(await tvRows(tester), isEmpty);
    expect(fake.requests.where((path) => path.contains('/people/') || path.contains('/related')), isEmpty);
    expect(tester.takeException(), isNull);
  });

  /// How often the rows' own two lists were asked for.
  int asked(PleyaFakeServer fake) =>
      fake.requests.where((path) => path.contains('/people/') || path.contains('/related')).length;

  /// The card under the remote, as `section(item)`.
  String? underRemote() {
    final label = FocusManager.instance.primaryFocus?.debugLabel ?? '';
    return label.startsWith('TvDetailCard_') ? label.substring('TvDetailCard_'.length) : null;
  }

  double pageOffset(WidgetTester tester) => tester
      .state<ScrollableState>(find.descendant(of: find.byType(TvDetailPage), matching: find.byType(Scrollable)).first)
      .position
      .pixels;

  group('a library hidden while the page is up', () {
    testWidgets('phone: leaves the related row, and comes back with it', (tester) async {
      await pumpPage(tester, tv: false);
      final row = tester.state(find.byType(HubSection, skipOffstage: false));
      await hidden.hideLibrary('srv-1:kast');
      await settle(tester);
      expect(related(tester), ['Haven']);
      await hidden.unhideLibrary('srv-1:kast');
      await settle(tester);
      expect(related(tester), ['Haven', 'Zolder']);
      expect(tester.state(find.byType(HubSection, skipOffstage: false)), same(row), reason: 'the row keeps its place');
    });

    testWidgets('tv: leaves both rows, and the remote stays where it was', (tester) async {
      await pumpPage(tester, tv: true);
      final before = await tvRows(tester);
      expect(before.values, everyElement(contains('zolder')));
      final card = underRemote();
      final offset = pageOffset(tester);
      expect(card, endsWith('(haven)'));
      await hidden.hideLibrary('srv-1:kast');
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        expect(underRemote(), card);
        expect(pageOffset(tester), offset);
      }
      expect(await tvRows(tester), {
        t.discover.moreWithActor(name: 'Noor Zand'): ['haven', 'wad'],
        t.discover.moreLikeThis: ['haven'],
      });
    });

    testWidgets('tv: the card under the remote goes, the one next to it takes over', (tester) async {
      await pumpPage(tester, tv: true);
      await tvRows(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await settle(tester);
      final row = underRemote()!.replaceFirst('(zolder)', '');
      expect(underRemote(), '$row(zolder)');
      final offset = pageOffset(tester);
      await hidden.hideLibrary('srv-1:kast');
      await settle(tester);
      expect(underRemote(), '$row(haven)');
      expect(pageOffset(tester), offset);
    });

    testWidgets('tv: the whole row under the remote goes, the remote is still on the page', (tester) async {
      await pumpPage(tester, tv: true);
      await tvRows(tester);
      await hidden.hideLibrary('srv-1:films');
      await hidden.hideLibrary('srv-1:kast');
      await settle(tester);
      expect(underRemote(), isNull);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'play_button');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await settle(tester);
      expect(underRemote(), isNotNull);
    });

    testWidgets('tv: a route on top keeps the remote, and the page has it again afterwards', (tester) async {
      await pumpPage(tester, tv: true);
      await tvRows(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
      final button = FocusNode(debugLabel: 'on top');
      addTearDown(button.dispose);
      navigator
          .push(
            MaterialPageRoute<void>(
              builder: (_) => Focus(focusNode: button, autofocus: true, child: const SizedBox()),
            ),
          )
          .ignore();
      await settle(tester);
      expect(button.hasPrimaryFocus, isTrue);
      await hidden.hideLibrary('srv-1:films');
      await hidden.hideLibrary('srv-1:kast');
      await settle(tester);
      expect(button.hasPrimaryFocus, isTrue);
      navigator.pop();
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await settle(tester);
      expect(underRemote(), isNotNull);
    });

    for (final tv in [false, true]) {
      testWidgets('${tv ? 'tv' : 'phone'}: nothing is asked again when nothing changes here', (tester) async {
        final fake = await pumpPage(tester, tv: tv, hides: {'srv-1:kast'});
        if (tv) await tvRows(tester);
        final before = fake.requests.length;
        await hidden.refresh();
        await hidden.hideLibrary('srv-2:kast');
        await settle(tester);
        expect(fake.requests, hasLength(before));
      });
    }

    testWidgets('tv: each row is asked for once more, no oftener', (tester) async {
      final fake = await pumpPage(tester, tv: true);
      await tvRows(tester);
      final before = asked(fake);
      await hidden.hideLibrary('srv-2:kast');
      await hidden.hideLibrary('srv-1:kast');
      await settle(tester);
      expect(before, 2);
      expect(asked(fake), 4);
    });

    testWidgets('phone: no answer, then nothing stays that may be hidden', (tester) async {
      final fake = await pumpPage(tester, tv: false);
      fake.queueFailure(pathPrefix: '/items/mist/related', status: 503);
      await hidden.hideLibrary('srv-1:kast');
      await settle(tester);
      expect(related(tester) ?? const [], isNot(contains('Zolder')));
    });

    for (final (tv, list) in [(false, '/related'), (true, '/related'), (true, '/people/')]) {
      testWidgets('${tv ? 'tv' : 'phone'}: hidden while $list is on its way', (tester) async {
        final fake = await pumpPage(tester, tv: tv, slow: true);
        for (var i = 0; i < 40 && !fake.requests.any((path) => path.contains(list)); i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(fake.requests.last, contains(list));
        await hidden.hideLibrary('srv-1:kast');
        for (var i = 0; i < 80; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        if (!tv) return expect(related(tester), ['Haven']);
        expect(await tvRows(tester), {
          t.discover.moreWithActor(name: 'Noor Zand'): ['haven', 'wad'],
          t.discover.moreLikeThis: ['haven'],
        });
      });
    }

    for (final first in [true, false]) {
      testWidgets('phone: an answer to an older choice is dropped, ${first ? 'first' : 'later'} load', (tester) async {
        final fake = await pumpPage(tester, tv: false, hides: {if (first) 'srv-1:kast'}, slow: first);
        if (!first) {
          fake.queueLatency(const Duration(milliseconds: 300), count: 40);
          await hidden.hideLibrary('srv-1:kast');
        }
        // Until the titles of the answer are being placed under that choice.
        bool placing() => !RegExp(r'/related|/libraries$|/items/mist$').hasMatch(fake.requests.last.split('?').first);
        final from = fake.requests.length;
        for (var i = 0; i < 80 && (fake.requests.length == from || !placing()); i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(placing(), isTrue, reason: fake.requests.last);
        fake.queueLatency(Duration.zero, count: 0);
        await hidden.unhideLibrary('srv-1:kast');
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(related(tester), ['Haven', 'Zolder']);
      });
    }
  });
}
