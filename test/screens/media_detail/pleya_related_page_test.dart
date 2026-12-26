/// The page of a film on a Pleya Server that offers people and related titles
/// (C-08): the rows and the person page the other servers already had, nothing
/// where the server does not offer them, and no title of a hidden library.
library;

import 'package:drift/native.dart';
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

  Future<PleyaFakeServer> pumpPage(
    WidgetTester tester, {
    required bool tv,
    bool offered = true,
    Set<String> hides = const {},
  }) async {
    final fake = _server(offered: offered);
    final PleyaServerClient client = fake.client();
    addTearDown(client.close);
    await client.refreshCapabilities();
    final film = (await client.fetchItem('mist'))!;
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
    final hidden = HiddenLibrariesProvider();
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
}
