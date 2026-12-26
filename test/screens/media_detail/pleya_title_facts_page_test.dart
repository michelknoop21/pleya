/// The detail page of a title on a Pleya Server, with and without the title
/// facts of C-08 wave 2: the logo, the audience score and the studio stand where
/// the page already draws them for Plex and Jellyfin, and a server that does not
/// send them leaves the page as it was.
library;

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/external_rating.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_file_info.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/navigation/main_screen_scope.dart';
import 'package:pleya/navigation/tv/tv_nested_surface.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/media_detail/mobile/detail_score_row.dart';
import 'package:pleya/screens/media_detail/mobile/mobile_poster_hero.dart';
import 'package:pleya/screens/media_detail/tv/tv_detail_hero_widgets.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/jellyfin_api_cache.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/layout_constants.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/media_rating_badge.dart';
import 'package:provider/provider.dart';

import '../../pleya_server/pleya_fake_server.dart';
import '../../test_helpers/notice_layer.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/profile_navigation.dart';

/// The page's server: what the real client read, and where its artwork is.
class _PageClient implements MediaServerClient {
  _PageClient(this.real, this.film);

  final PleyaServerClient real;
  final MediaItem film;

  @override
  ServerId get serverId => real.serverId;
  @override
  String? get serverName => real.serverName;
  @override
  MediaBackend get backend => MediaBackend.pleyaServer;
  @override
  ServerCapabilities get capabilities => real.capabilities;
  @override
  String thumbnailUrl(String? path, {int? width, int? height}) => real.thumbnailUrl(path, width: width, height: height);
  @override
  Future<MediaItem?> fetchItem(String id) async => film;
  @override
  Future<({MediaItem? item, MediaItem? onDeckEpisode})> fetchItemWithOnDeck(String id) async =>
      (item: film, onDeckEpisode: null);
  @override
  Future<List<MediaItem>> fetchExtras(String id) async => const [];
  @override
  Future<List<MediaHub>> fetchRelatedHubs(String id, {int count = 10}) async => const [];
  @override
  Future<MediaFileInfo?> getFileInfo(MediaItem item) async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const Map<String, Object?> _facts = {
  'audience_rating': {'value': 7.6, 'votes': 812, 'source': 'tmdb'},
  'tagline': 'Een zin onder de titel.',
  'studios': ['Durian', 'Blender Foundation'],
  'countries': ['NL'],
};

/// The film as the real client reads it off a server that sends [facts].
Future<_PageClient> _filmOn({Map<String, Object?> facts = const {}, String? logoId}) async {
  final server = PleyaFakeServer()..addLibrary(id: 'lib', title: 'Films', kind: 'movies');
  server.addItem(
      id: 'sintel',
      kind: 'movie',
      title: 'Sintel',
      libraryId: 'lib',
      year: 2010,
      durationMs: 888000,
      contentRating: '12',
      genres: ['Fantasy'],
    )
    ..['summary'] = 'Een meisje zoekt haar draak.'
    ..addAll(facts)
    ..['artwork'] = {'poster_id': 'poster', 'backdrop_id': 'backdrop', 'logo_id': ?logoId};
  final client = server.client();
  addTearDown(client.close);
  await client.refreshCapabilities();
  return _PageClient(client, (await client.fetchItem('sintel'))!);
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

  Future<void> pumpPage(WidgetTester tester, _PageClient client, {required bool tv, Size? size}) async {
    TvDetectionService.debugSetAppleTVOverride(tv);
    final surface = size ?? (tv ? const Size(1038, 584) : const Size(402, 874));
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
    addTearDown(() async {
      downloads.dispose();
      downloadManager.dispose();
      servers.dispose();
      await db.close();
    });

    final screen = MediaDetailScreen(metadata: client.film);
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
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
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 300));
  }

  const scores = [(ExternalRatingSource.tmdb, '76%')];
  List<(ExternalRatingSource, String)> named(List<ExternalRating> ratings) => [
    for (final r in ratings) (r.source, r.label),
  ];

  testWidgets('phone: the logo replaces the text title, the score and the studio get their place', (tester) async {
    await pumpPage(tester, await _filmOn(facts: _facts, logoId: 'logo'), tv: false);

    final hero = tester.widget<MobilePosterHero>(find.byType(MobilePosterHero));
    expect(hero.logoUrl, contains('/pleya/v1/artwork/logo'));
    expect(named(tester.widget<DetailScoreRow>(find.byType(DetailScoreRow)).ratings), scores);
    expect(find.text('76%'), findsOneWidget);
    expect(find.textContaining('Studio: Durian', findRichText: true), findsOneWidget);
  });

  testWidgets('phone: an older server keeps the text title and no score or studio', (tester) async {
    await pumpPage(tester, await _filmOn(), tv: false);

    expect(tester.widget<MobilePosterHero>(find.byType(MobilePosterHero)).logoUrl, isNull);
    expect(find.descendant(of: find.byType(MobilePosterHero), matching: find.text('Sintel')), findsOneWidget);
    expect(tester.widget<DetailScoreRow>(find.byType(DetailScoreRow)).ratings, isEmpty);
    expect(find.textContaining('Studio', findRichText: true), findsNothing);
  });

  testWidgets('tv: the logo and the score stand in the hero', (tester) async {
    await pumpPage(tester, await _filmOn(facts: _facts, logoId: 'logo'), tv: true);

    expect(named(tester.widget<TvDetailScoreRow>(find.byType(TvDetailScoreRow)).ratings), scores);
    expect(
      find.byWidgetPredicate((w) => w is CachedNetworkImage && w.imageUrl.contains('/pleya/v1/artwork/logo')),
      findsOneWidget,
    );
  });

  testWidgets('tv: an older server keeps the text title and no score', (tester) async {
    await pumpPage(tester, await _filmOn(), tv: true);

    expect(find.text('Sintel'), findsOneWidget);
    expect(find.byType(TvDetailScoreRow), findsNothing);
    expect(find.byType(MediaRatingBadge), findsNothing);
  });

  testWidgets('tv: a score from an unknown catalogue is the bare number, no source mark', (tester) async {
    const facts = {
      'audience_rating': {'value': 7.6, 'votes': 812, 'source': 'letterboxd'},
    };
    await pumpPage(tester, await _filmOn(facts: facts), tv: true);

    expect(find.byType(TvDetailScoreRow), findsNothing);
    final badge = tester.widget<MediaRatingBadge>(find.byType(MediaRatingBadge));
    expect((badge.value, badge.imageUri), (7.6, null));
  });
}
