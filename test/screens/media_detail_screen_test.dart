import 'dart:async';
import 'package:drift/native.dart';
import 'package:pleya/media/ids.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:pleya/automation/automation_ids.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/services/recommendations/personalized_rows_builder.dart';
import 'package:pleya/services/recommendations/recommendation_service.dart';
import 'package:pleya/widgets/hub_section.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_file_info.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_review.dart';
import 'package:pleya/media/media_role.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/focus/focusable_action_bar.dart';
import 'package:pleya/focus/focusable_wrapper.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/source_availability.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/media/unified/unified_watch_state.dart';
import 'package:pleya/screens/tv/tv_media_source_picker_route.dart';
import 'package:pleya/screens/tv/tv_unified_activation.dart';
import 'package:pleya/services/unified_catalog/source_preference_store.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/watchlist_entry.dart';
import 'package:pleya/media/watchlist_scope.dart';
import 'package:pleya/media/watchlist_source.dart';
import 'package:pleya/navigation/tv/tv_nested_surface.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/trackers_provider.dart';
import 'package:pleya/providers/trakt_account_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/providers/watchlist_provider.dart';
import 'package:pleya/providers/watchlist_store.dart';
import 'package:pleya/screens/media_detail/mobile/detail_activity_card.dart';
import 'package:pleya/screens/media_detail/mobile/detail_ambient_background.dart';
import 'package:pleya/screens/media_detail/mobile/detail_dark_style.dart';
import 'package:pleya/screens/media_detail/mobile/detail_seasons_rail.dart';
import 'package:pleya/screens/media_detail/mobile/mobile_poster_hero.dart';
import 'package:pleya/screens/media_detail/tv/tv_detail_page.dart';
import 'package:pleya/screens/media_detail/tv/tv_detail_tab_pill.dart';
import 'package:pleya/screens/media_detail/tv/tv_detail_layout.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/services/watchlist/watchlist_repository.dart';
import 'package:pleya/services/watchlist/watchlist_snapshot_store.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/jellyfin_api_cache.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/unified_catalog/mobile_media_source_picker_route.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/track_preference_store.dart';
import 'package:pleya/services/unified_catalog/unified_title_scope.dart';
import 'package:pleya/utils/media_navigation_helper.dart';
import 'package:pleya/utils/deletion_notifier.dart';
import 'package:pleya/utils/video_player_navigation.dart';
import 'package:pleya/screens/video_player_screen.dart';
import 'package:pleya/media/pleya_profile_language_preferences.dart';
import 'package:pleya/services/pleya_profile_language_preference_store.dart';
import 'package:pleya/services/offline_watch_sync_service.dart';
import 'package:pleya/services/pleya_share/pleya_share_device_name.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/widgets/collapsible_text.dart';
import 'package:pleya/widgets/media_context_menu.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/rating_bottom_sheet.dart';
import 'package:pleya/utils/layout_constants.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:pleya/widgets/episode_card.dart';
import 'package:pleya/widgets/media_progress_bar.dart';
import 'package:pleya/widgets/tv_browse_rail.dart';
import 'package:provider/provider.dart';

import '../test_helpers/prefs.dart';
import '../test_helpers/profile_navigation.dart';
import '../test_helpers/notice_layer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A notice keeps an auto-dismiss timer, and the test framework fails a test
  // that leaves one pending.
  tearDown(resetNotices);

  setUp(() {
    resetNotices();
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    TvDetectionService.debugSetAppleTVOverride(true);
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  tearDown(() {
    TvDetectionService.debugSetAppleTVOverride(null);
  });

  testWidgets('TV detail scales fallback title to fit logo bounds', (tester) async {
    await SettingsService.getInstance();
    tester.view.physicalSize = const Size(800, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const title = 'The Surprisingly Long Movie Title That Needs Two Whole Lines';
    final movie = MediaItem(
      id: 'movie_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: title,
      summary: 'A compact viewport should make the fallback title shrink before it can overlap the detail text.',
    );

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: withNoticeLayer(),
          theme: monoTheme(dark: true),
          home: withProfileNavigationScope(child: MediaDetailScreen(metadata: movie)),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();

    final titleText = tester.widget<Text>(find.text(title));
    final baseFontSize = 56 * TvLayoutConstants.scaleForSize(const Size(800, 480));
    expect(titleText.style?.fontSize, isNotNull);
    expect(titleText.style!.fontSize!, lessThan(baseFontSize));
  });

  testWidgets('TV detail reveals without waiting for directional input', (tester) async {
    await SettingsService.getInstance();

    final movie = MediaItem(
      id: 'movie_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: 'Idle Reveal Movie',
      summary: 'The detail foreground should appear without needing a D-pad frame.',
    );

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: withNoticeLayer(),
          theme: monoTheme(dark: true),
          home: withProfileNavigationScope(child: MediaDetailScreen(metadata: movie)),
        ),
      ),
    );

    final revealGate = find.byWidgetPredicate(
      (widget) => widget is AnimatedOpacity && widget.duration == const Duration(milliseconds: 160),
      description: 'TV detail reveal AnimatedOpacity',
    );
    expect(revealGate, findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(revealGate).opacity, 0);

    await tester.pump();

    expect(tester.widget<AnimatedOpacity>(revealGate).opacity, 1);
  });

  testWidgets('TV detail shows Rotten Tomatoes rating badge in metadata line', (tester) async {
    await SettingsService.getInstance();
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const movie = MediaItem.plex(
      id: 'movie_1',
      kind: MediaKind.movie,
      title: 'Rotten Tomatoes Movie',
      summary: 'The TV detail metadata line should use the rating source badge.',
      rating: 6.2,
      ratingImage: 'rottentomatoes://image.rating.ripe',
    );

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: withNoticeLayer(),
          theme: monoTheme(dark: true),
          home: withProfileNavigationScope(child: MediaDetailScreen(metadata: movie)),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('62%'), findsOneWidget);
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.textContaining('★ 6.2', findRichText: true), findsNothing);
  });

  testWidgets('TV detail falls back to Rotten Tomatoes audience rating in metadata line', (tester) async {
    await SettingsService.getInstance();
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const movie = MediaItem.plex(
      id: 'movie_1',
      kind: MediaKind.movie,
      title: 'Audience Rating Movie',
      summary: 'The TV detail metadata line should use the available audience source badge.',
      audienceRating: 8.7,
      audienceRatingImage: 'rottentomatoes://image.rating.upright',
    );

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: withNoticeLayer(),
          theme: monoTheme(dark: true),
          home: withProfileNavigationScope(child: MediaDetailScreen(metadata: movie)),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('87%'), findsOneWidget);
    expect(find.byType(SvgPicture), findsOneWidget);
  });

  testWidgets('TV detail defaults to first regular season when specials precede it', (tester) async {
    await SettingsService.getInstance();

    final show = MediaItem(
      id: 'show_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.show,
      title: 'The Show',
      serverId: 'server_1',
      serverName: 'Server',
    );
    final specials = MediaItem(
      id: 'season_0',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Specials',
      index: 0,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final season1 = MediaItem(
      id: 'season_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season 1',
      index: 1,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final specialEpisode = MediaItem(
      id: 'episode_special_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Special 1',
      index: 1,
      parentId: specials.id,
      parentIndex: specials.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final episode1 = MediaItem(
      id: 'episode_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode 1',
      index: 1,
      parentId: season1.id,
      parentIndex: season1.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );

    final descendantsCompleter = Completer<List<MediaItem>>();
    final client = _FakeMediaServerClient(
      show: show,
      childrenByParent: {
        show.id: [specials, season1],
        specials.id: [specialEpisode],
        season1.id: [episode1],
      },
      pendingPlayableDescendants: descendantsCompleter.future,
    );
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
    final provider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      TranslationProvider(
        child: ChangeNotifierProvider<MultiServerProvider>.value(
          value: provider,
          child: MaterialApp(
            builder: withNoticeLayer(),
            theme: monoTheme(dark: true),
            home: withProfileNavigationScope(
              child: SizedBox(width: 1280, height: 720, child: MediaDetailScreen(metadata: show)),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Both seasons are tabs, so "Specials" is visible; what matters is which
    // season the page loads for Play, and that stays Season 1.
    expect(_tvTab('Season 1'), findsOneWidget);
    expect(_tvTab('Specials'), findsOneWidget);
    expect(client.childrenPageCalls.first.parentId, season1.id);
  });

  testWidgets('TV detail summary uses light theme foreground color', (tester) async {
    await SettingsService.getInstance();
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const summary = 'Light theme detail text should stay readable.';
    final movie = MediaItem(
      id: 'movie_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: 'Readable Movie',
      summary: summary,
    );
    final theme = monoTheme(dark: false);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: withNoticeLayer(),
          theme: theme,
          home: withProfileNavigationScope(child: MediaDetailScreen(metadata: movie)),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final summaryText = tester.widget<Text>(find.text(summary));
    // This block sits on the fullscreen spotlight artwork, which does not flip
    // with the theme. Dimming that reads as "secondary" white-on-dark reads as
    // washed out when it is near-black over bright artwork, so light mode has
    // to keep noticeably more ink than dark's 0.78.
    final color = summaryText.style?.color;
    expect(color, isNotNull);
    expect(color!.r, theme.colorScheme.onSurface.r);
    expect(color.a, greaterThanOrEqualTo(0.9));
  });

  testWidgets('TV detail shows every season tab and prefetches adjacent first page', (tester) async {
    await SettingsService.getInstance();

    final show = MediaItem(
      id: 'show_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.show,
      title: 'The Show',
      serverId: 'server_1',
      serverName: 'Server',
    );
    final season1 = MediaItem(
      id: 'season_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season 1',
      index: 1,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final season2 = MediaItem(
      id: 'season_2',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season 2',
      index: 2,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final episode1 = MediaItem(
      id: 'episode_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode 1',
      index: 1,
      parentId: season1.id,
      parentIndex: season1.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final episode2 = MediaItem(
      id: 'episode_2',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode 2',
      index: 1,
      parentId: season2.id,
      parentIndex: season2.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );

    final client = _FakeMediaServerClient(
      show: show,
      childrenByParent: {
        show.id: [season1, season2],
        season1.id: [episode1],
        season2.id: [episode2],
      },
    );
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
    final provider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      TranslationProvider(
        child: ChangeNotifierProvider<MultiServerProvider>.value(
          value: provider,
          child: MaterialApp(
            builder: withNoticeLayer(),
            theme: monoTheme(dark: true),
            home: withProfileNavigationScope(
              child: SizedBox(width: 1280, height: 720, child: MediaDetailScreen(metadata: show)),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Every season tab is derived from the season list, so both appear
    // immediately. TV warms only the selected first page plus the adjacent first
    // page; it still does not walk the whole show or load page 2+.
    expect(_tvTab('Season 1'), findsOneWidget);
    expect(_tvTab('Season 2'), findsOneWidget);
    expect(client.childrenPageCalls.map((call) => call.parentId), containsAll([season1.id, season2.id]));
    expect(client.childrenPageCalls.every((call) => call.start == 0 && call.size == 200), isTrue);
  });

  testWidgets('TV detail keeps every season tab when a season episode load fails', (tester) async {
    await SettingsService.getInstance();

    final show = MediaItem(
      id: 'show_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.show,
      title: 'The Show',
      serverId: 'server_1',
      serverName: 'Server',
    );
    final season1 = MediaItem(
      id: 'season_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season 1',
      index: 1,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final season2 = MediaItem(
      id: 'season_2',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season 2',
      index: 2,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final episode1 = MediaItem(
      id: 'episode_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode 1',
      index: 1,
      parentId: season1.id,
      parentIndex: season1.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final episode2 = MediaItem(
      id: 'episode_2',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode 2',
      index: 1,
      parentId: season2.id,
      parentIndex: season2.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );

    final client = _FakeMediaServerClient(
      show: show,
      childrenByParent: {
        show.id: [season1, season2],
        season1.id: [episode1],
        season2.id: [episode2],
      },
      childrenPageErrors: {season1.id: Exception('season cache failed')},
    );
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
    final provider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      TranslationProvider(
        child: ChangeNotifierProvider<MultiServerProvider>.value(
          value: provider,
          child: MaterialApp(
            builder: withNoticeLayer(),
            theme: monoTheme(dark: true),
            home: withProfileNavigationScope(
              child: SizedBox(width: 1280, height: 720, child: MediaDetailScreen(metadata: show)),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(_tvTab('Season 1'), findsOneWidget);
    expect(_tvTab('Season 2'), findsOneWidget);
  });

  testWidgets('TV detail completes adjacent prefetch after focus moves to that season', (tester) async {
    await SettingsService.getInstance();

    final show = MediaItem(
      id: 'show_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.show,
      title: 'The Show',
      serverId: 'server_1',
      serverName: 'Server',
    );
    final season1 = MediaItem(
      id: 'season_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season 1',
      index: 1,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final season2 = MediaItem(
      id: 'season_2',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season 2',
      index: 2,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final episode1 = MediaItem(
      id: 'episode_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode 1',
      index: 1,
      parentId: season1.id,
      parentIndex: season1.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final episode2 = MediaItem(
      id: 'episode_2',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode 2',
      index: 1,
      parentId: season2.id,
      parentIndex: season2.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );
    final season2Completer = Completer<List<MediaItem>>();
    final client = _FakeMediaServerClient(
      show: show,
      childrenByParent: {
        show.id: [season1, season2],
        season1.id: [episode1],
      },
      childrenPageFutures: {season2.id: season2Completer.future},
    );
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
    final provider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      TranslationProvider(
        child: ChangeNotifierProvider<MultiServerProvider>.value(
          value: provider,
          child: MaterialApp(
            builder: withNoticeLayer(),
            theme: monoTheme(dark: true),
            home: withProfileNavigationScope(
              child: SizedBox(width: 1280, height: 720, child: MediaDetailScreen(metadata: show)),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Switching season is a RIGHT on the tabs, and there is only one row.
    FocusNode seasonChipFocusNode(int index) {
      for (final element in tester.allElements) {
        final widget = element.widget;
        if (widget is Focus && widget.focusNode?.debugLabel == 'season_tab_$index') return widget.focusNode!;
      }
      throw StateError('No season chip focus node at index $index');
    }

    seasonChipFocusNode(0).requestFocus();
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    List<String> shown() => tester.widget<TvDetailPage>(find.byType(TvDetailPage)).sections.single.itemIds;
    expect(shown(), isNot(contains(episode2.id)));

    season2Completer.complete([episode2]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(shown(), contains(episode2.id));
  });

  group('watch state freshness (phone layout)', () {
    MediaItem buildShow() => MediaItem(
      id: 'show_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.show,
      title: 'The Show',
      leafCount: 4,
      viewedLeafCount: 0,
      serverId: 'server_1',
      serverName: 'Server',
    );

    MediaItem buildSeason(MediaItem show, int index) => MediaItem(
      id: 'season_$index',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season $index',
      index: index,
      leafCount: 2,
      viewedLeafCount: 0,
      parentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );

    MediaItem buildEpisode(MediaItem show, MediaItem season, int index) => MediaItem(
      id: '${season.id}_episode_$index',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode S${season.index}E$index',
      index: index,
      durationMs: 30 * 60 * 1000,
      parentId: season.id,
      parentIndex: season.index,
      grandparentId: show.id,
      serverId: show.serverId,
      serverName: show.serverName,
    );

    Future<void> pumpPhoneDetail(
      WidgetTester tester,
      _FakeMediaServerClient client,
      MediaItem show, {
      String? initialSeasonId,
      int? initialSeasonIndex,
      String? initialEpisodeId,
      // PlatformDetector.isPhone's diagonal-size heuristic assumes a real
      // device's devicePixelRatio (it divides by devicePixelRatio * 160/2.54
      // to get the physical size); at the default devicePixelRatio 1 every
      // existing caller here uses, that heuristic reads any normal phone
      // viewport as a tablet and I6's northstar mobile branch never renders.
      // Tests that specifically need the northstar branch pass a realistic
      // phone size/ratio; every other caller keeps today's values unchanged.
      Size viewSize = const Size(1100, 2400),
      double devicePixelRatio = 1,
      bool isOffline = false,
      bool withWatchlist = false,
      bool withTrackers = false,
      List<NavigatorObserver> navigatorObservers = const [],
      // Routes pushed from the page need the scope above the navigator, the
      // way the app's profile navigator has it.
      bool scopeAboveNavigator = false,
      ThemeData? theme,
      UnifiedMediaRouteContext? unifiedRouteContext,
      UnifiedSourceChangeCallback? onChangeSource,
      List<MediaServerClient> otherClients = const [],
      Set<String>? hiddenLibraryKeys,
    }) async {
      TvDetectionService.debugSetAppleTVOverride(false);
      await SettingsService.getInstance();
      tester.view.physicalSize = viewSize;
      tester.view.devicePixelRatio = devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      JellyfinApiCache.initialize(db);
      final downloadManager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
      );
      downloadManager.recoveryFuture = Future<void>.value();
      final downloadProvider = DownloadProvider.forTesting(downloadManager: downloadManager, database: db);
      await downloadProvider.ensureInitialized();

      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      otherClients.forEach(manager.debugRegisterClientForTesting);
      for (final server in [client, ...otherClients]) {
        manager.debugMarkAdministeredForTesting(server.serverId);
      }
      final multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      final watchStateOverlay = WatchStateStore();
      final offlineWatchSync = OfflineWatchSyncService(database: db, serverManager: manager);
      final watchlistProvider = withWatchlist
          ? WatchlistProvider(
              snapshots: WatchlistSnapshotStore(cache: PlexApiCache.instance),
              repository: WatchlistRepository(sources: [_CountingWatchlistSource()]),
            )
          : null;
      final hiddenLibraries = HiddenLibrariesProvider();
      for (final key in hiddenLibraryKeys ?? const <String>{}) {
        await hiddenLibraries.hideLibrary(key);
      }
      final watchlistStore = WatchlistStore();
      if (watchlistProvider != null) await tester.runAsync(watchlistProvider.load);

      addTearDown(() async {
        watchStateOverlay.dispose();
        offlineWatchSync.dispose();
        watchlistProvider?.dispose();
        watchlistStore.dispose();
        hiddenLibraries.dispose();
        downloadProvider.dispose();
        downloadManager.dispose();
        multiServerProvider.dispose();
        await db.close();
      });

      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              if (hiddenLibraryKeys != null) ...[
                ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
                Provider<RecommendationService>(
                  create: (_) => RecommendationService(
                    profileId: 'p1',
                    database: db,
                    hiddenLibraryKeys: hiddenLibraries.loadedHiddenLibraryKeys,
                    titles: PersonalizedRowTitles(
                      topPicks: '',
                      becauseYouLike: (g) => g,
                      hiddenGems: '',
                      moreWithActor: (n) => n,
                      moreFromDirector: (n) => n,
                    ),
                  ),
                ),
              ],
              ChangeNotifierProvider<MultiServerProvider>.value(value: multiServerProvider),
              ChangeNotifierProvider<DownloadProvider>.value(value: downloadProvider),
              ChangeNotifierProvider<WatchStateStore>.value(value: watchStateOverlay),
              ChangeNotifierProvider<OfflineWatchSyncService>.value(value: offlineWatchSync),
              // What the rating sheet reads.
              if (withTrackers) ...[
                ChangeNotifierProvider<TraktAccountProvider>(
                  create: (_) => TraktAccountProvider(kidsProfileCheck: () async => false),
                ),
                ChangeNotifierProvider<TrackersProvider>(create: (_) => TrackersProvider()),
              ],
              if (watchlistProvider != null) ...[
                ChangeNotifierProvider<WatchlistProvider>.value(value: watchlistProvider),
                ChangeNotifierProvider<WatchlistStore>.value(value: watchlistStore),
              ],
            ],
            child: MaterialApp(
              builder: scopeAboveNavigator
                  ? (context, child) => withProfileNavigationScope(child: withNoticeLayer()(context, child))
                  : withNoticeLayer(),
              theme: theme ?? monoTheme(dark: true),
              navigatorObservers: navigatorObservers,
              home: withProfileNavigationScope(
                child: MediaDetailScreen(
                  metadata: show,
                  isOffline: isOffline,
                  initialSeasonId: initialSeasonId,
                  initialSeasonIndex: initialSeasonIndex,
                  initialEpisodeId: initialEpisodeId,
                  unifiedRouteContext: unifiedRouteContext,
                  onChangeSource: onChangeSource,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Finder episodeCardFor(String title) => find.ancestor(of: find.text(title), matching: find.byType(EpisodeCard));

    bool episodeRowWatched(WidgetTester tester, String title) {
      final card = episodeCardFor(title);
      expect(card, findsOneWidget, reason: 'episode row "$title" should be visible');
      return tester.any(find.descendant(of: card, matching: find.byIcon(Symbols.check_rounded)));
    }

    bool episodeRowHasProgress(WidgetTester tester, String title) {
      final card = episodeCardFor(title);
      expect(card, findsOneWidget, reason: 'episode row "$title" should be visible');
      return tester.any(find.descendant(of: card, matching: find.byType(MediaProgressBar)));
    }

    Future<void> emit(WidgetTester tester, void Function() send) async {
      send();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    group('an answer that is not a list', () {
      _StrangeListsClient clientFor(MediaItem show, {required int seasons, int episodes = 2}) {
        final rows = [for (var i = 1; i <= seasons; i++) buildSeason(show, i)];
        return _StrangeListsClient(
          show: show,
          childrenByParent: {
            show.id: rows,
            for (final season in rows) season.id: [for (var i = 1; i <= episodes; i++) buildEpisode(show, season, i)],
          },
        );
      }

      Future<void> retry(WidgetTester tester) async {
        final button = find.text(t.common.retry);
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      for (final (name, size, ratio) in [
        ('tablet', const Size(1100, 2400), 1.0),
        ('phone', const Size(1179, 2556), 3.0),
      ]) {
        testWidgets('$name: seasons say so, and are there after a retry', (tester) async {
          final show = buildShow();
          final client = clientFor(show, seasons: 2)..strangeSeasons = true;
          await pumpPhoneDetail(tester, client, show, viewSize: size, devicePixelRatio: ratio);
          expect(find.text(t.messages.seasonsLoadFailed, skipOffstage: false), findsOneWidget);
          expect(find.text(t.messages.noSeasonsFound, skipOffstage: false), findsNothing);

          client.strangeSeasons = false;
          await retry(tester);
          expect(find.text(t.messages.seasonsLoadFailed, skipOffstage: false), findsNothing);
        });
      }

      for (final seasons in [1, 2]) {
        testWidgets('episodes say so with $seasons seasons, and are there after a retry', (tester) async {
          final show = buildShow();
          final client = clientFor(show, seasons: seasons)..strangeFrom = 0;
          await pumpPhoneDetail(tester, client, show);
          expect(find.text(t.messages.episodesLoadFailed), findsOneWidget);
          expect(find.text(t.messages.noEpisodesFoundGeneral), findsNothing);

          client.strangeFrom = null;
          await retry(tester);
          expect(find.text(t.messages.episodesLoadFailed), findsNothing);
          expect(find.text('Episode S1E1'), findsOneWidget);
        });

        testWidgets('halfway, the episodes that are there stay with $seasons seasons', (tester) async {
          final show = buildShow();
          final client = clientFor(show, seasons: seasons, episodes: 250)..strangeFrom = 200;
          await pumpPhoneDetail(tester, client, show);
          final page = find.byType(CustomScrollView).first;
          for (var i = 0; i < 80 && find.text(t.messages.episodesLoadFailed).evaluate().isEmpty; i++) {
            await tester.drag(page, const Offset(0, -2000));
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.text(t.messages.episodesLoadFailed), findsOneWidget);
          expect(find.text('Episode S1E1', skipOffstage: false), findsOneWidget);
          expect(find.text('Episode S1E200', skipOffstage: false), findsOneWidget);

          client.strangeFrom = null;
          await retry(tester);
          expect(find.text(t.messages.episodesLoadFailed), findsNothing);
          expect(find.text('Episode S1E1', skipOffstage: false), findsOneWidget);
          expect(find.text('Episode S1E250', skipOffstage: false), findsOneWidget);
        });
      }
    });

    testWidgets('phone detail focuses requested season tab', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final season2 = buildSeason(show, 2);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1, season2],
          season1.id: [buildEpisode(show, season1, 1)],
          season2.id: [buildEpisode(show, season2, 1)],
        },
      );

      await pumpPhoneDetail(tester, client, show, initialSeasonId: season2.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Episode S2E1'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'season_tab_1');
    });

    testWidgets('phone detail focuses requested episode row', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final season2 = buildSeason(show, 2);
      final episode2 = buildEpisode(show, season2, 2);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1, season2],
          season1.id: [buildEpisode(show, season1, 1)],
          season2.id: [buildEpisode(show, season2, 1), episode2, buildEpisode(show, season2, 3)],
        },
      );

      await pumpPhoneDetail(
        tester,
        client,
        show,
        initialSeasonId: season2.id,
        initialSeasonIndex: season2.index,
        initialEpisodeId: episode2.id,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Episode S2E2'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'initial_episode');
    });

    testWidgets('phone detail keeps the first-episode role node when it is the target', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final season2 = buildSeason(show, 2);
      final episode1 = buildEpisode(show, season2, 1);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1, season2],
          season1.id: [buildEpisode(show, season1, 1)],
          season2.id: [episode1, buildEpisode(show, season2, 2), buildEpisode(show, season2, 3)],
        },
      );

      await pumpPhoneDetail(
        tester,
        client,
        show,
        initialSeasonId: season2.id,
        initialSeasonIndex: season2.index,
        initialEpisodeId: episode1.id,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // The first row keeps _firstEpisodeFocusNode (so season-tab DOWN keeps
      // working) and the initial focus lands on that node instead.
      expect(find.text('Episode S2E1'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'first_episode');
    });

    testWidgets('marking the show watched flips every visible episode row', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final season2 = buildSeason(show, 2);
      final episodes = [buildEpisode(show, season1, 1), buildEpisode(show, season1, 2)];
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1, season2],
          season1.id: episodes,
          season2.id: [buildEpisode(show, season2, 1), buildEpisode(show, season2, 2)],
        },
      );

      await pumpPhoneDetail(tester, client, show);
      expect(episodeRowWatched(tester, 'Episode S1E1'), isFalse);
      expect(episodeRowWatched(tester, 'Episode S1E2'), isFalse);

      await emit(tester, () => WatchStateNotifier().notifyWatched(item: show, isNowWatched: true));

      expect(episodeRowWatched(tester, 'Episode S1E1'), isTrue);
      expect(episodeRowWatched(tester, 'Episode S1E2'), isTrue);
    });

    testWidgets('a season marked episode by episode refetches once, after the last one', (tester) async {
      final show = buildShow();
      final season = buildSeason(show, 1);
      final episodes = [buildEpisode(show, season, 1), buildEpisode(show, season, 2)];
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season],
          season.id: episodes,
        },
      );
      await pumpPhoneDetail(tester, client, show);
      final before = client.onDeckCalls;

      for (final episode in episodes) {
        await emit(tester, () => WatchStateNotifier().notifyWatched(item: episode, moreToCome: true));
      }
      expect(episodeRowWatched(tester, 'Episode S1E2'), isTrue, reason: 'it does show at once');
      expect(client.onDeckCalls, before);

      await emit(tester, () => WatchStateNotifier().notifyWatched(item: episodes.last));
      expect(client.onDeckCalls, before + 1);
    });

    testWidgets('container mark overrides an older per-episode patch', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final episode1 = buildEpisode(show, season1, 1);
      final episode2 = buildEpisode(show, season1, 2);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1, buildSeason(show, 2)],
          season1.id: [episode1, episode2],
        },
      );

      await pumpPhoneDetail(tester, client, show);

      // Seed a session patch for one episode (e.g. user toggled it earlier).
      await emit(tester, () => WatchStateNotifier().notifyWatched(item: episode1, isNowWatched: false));
      expect(episodeRowWatched(tester, 'Episode S1E1'), isFalse);

      await emit(tester, () => WatchStateNotifier().notifyWatched(item: show, isNowWatched: true));

      expect(episodeRowWatched(tester, 'Episode S1E1'), isTrue);
      expect(episodeRowWatched(tester, 'Episode S1E2'), isTrue);
    });

    testWidgets('marking a season watched flips its episode rows', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final season2 = buildSeason(show, 2);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1, season2],
          season1.id: [buildEpisode(show, season1, 1), buildEpisode(show, season1, 2)],
          season2.id: [buildEpisode(show, season2, 1)],
        },
      );

      await pumpPhoneDetail(tester, client, show);

      await emit(tester, () => WatchStateNotifier().notifyWatched(item: season1, isNowWatched: true));

      expect(episodeRowWatched(tester, 'Episode S1E1'), isTrue);
      expect(episodeRowWatched(tester, 'Episode S1E2'), isTrue);
    });

    testWidgets('container mark clears progress, including after a season tab round-trip', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final season2 = buildSeason(show, 2);
      final episode1 = buildEpisode(show, season1, 1);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1, season2],
          season1.id: [episode1, buildEpisode(show, season1, 2)],
          season2.id: [buildEpisode(show, season2, 1)],
        },
      );

      await pumpPhoneDetail(tester, client, show);

      // Played partway earlier in the session.
      await emit(
        tester,
        () => WatchStateNotifier().notifyProgress(item: episode1, viewOffset: 600000, duration: 1800000),
      );
      expect(episodeRowHasProgress(tester, 'Episode S1E1'), isTrue);

      await emit(tester, () => WatchStateNotifier().notifyWatched(item: show, isNowWatched: true));
      expect(episodeRowHasProgress(tester, 'Episode S1E1'), isFalse);
      expect(episodeRowWatched(tester, 'Episode S1E1'), isTrue);

      // Round-trip through another season tab; the cached page restore must not
      // resurrect the dead progress offset.
      await tester.tap(find.text('Season 2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Season 1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(episodeRowHasProgress(tester, 'Episode S1E1'), isFalse);
      expect(episodeRowWatched(tester, 'Episode S1E1'), isTrue);
    });

    MediaDetailPlaybackRefresh refresherFor(WidgetTester tester) =>
        tester.state(find.byType(MediaDetailScreen)) as MediaDetailPlaybackRefresh;

    testWidgets('refreshAfterPlayback reveals a server-side episode without a season jump or spinner', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final season2 = buildSeason(show, 2);
      final episode10 = buildEpisode(show, season1, 10);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1, season2],
          season1.id: [for (var i = 1; i <= 10; i++) buildEpisode(show, season1, i)],
          season2.id: [buildEpisode(show, season2, 1)],
        },
      );

      await pumpPhoneDetail(tester, client, show);
      expect(find.text('Episode S1E10'), findsOneWidget);
      expect(find.text('Episode S1E11'), findsNothing);

      // Server gained an episode while the screen stayed mounted — the
      // scenario the player's own episode queue already saw fresh, but the
      // detail screen's pager never re-fetched.
      client.childrenByParent[season1.id] = [for (var i = 1; i <= 11; i++) buildEpisode(show, season1, i)];

      await refresherFor(tester).refreshAfterPlayback(playedItemId: episode10.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Episode S1E11'), findsOneWidget);
      // Still season 1 — a season jump would mean _loadFullMetadata/_loadSeasons
      // ran and rewrote _selectedSeasonIndex to the on-deck season.
      expect(find.text('Episode S1E1'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('revalidation grows the request past an exact page boundary (200 -> 201)', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1],
          season1.id: [for (var i = 1; i <= 200; i++) buildEpisode(show, season1, i)],
        },
      );

      await pumpPhoneDetail(tester, client, show);
      expect(find.text('Episode S1E200'), findsOneWidget);
      expect(find.text('Episode S1E201'), findsNothing);
      // Sanity: the initial load already asked for exactly one page (200);
      // hasMore was therefore false (200/200), which is what should trigger
      // growth below. max(pageSize, loaded) would ask for 200 again here and
      // miss the 201st episode entirely.
      expect(client.childrenPageCalls.where((c) => c.parentId == season1.id).last.size, 200);

      client.childrenByParent[season1.id] = [for (var i = 1; i <= 201; i++) buildEpisode(show, season1, i)];

      await refresherFor(tester).refreshAfterPlayback(playedItemId: 'season_1_episode_200');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Episode S1E201'), findsOneWidget);
      expect(client.childrenPageCalls.where((c) => c.parentId == season1.id).last.size, greaterThan(200));
    });

    testWidgets('refreshAfterPlayback makes exactly one season-page request and skips fetchItem when covered', (
      tester,
    ) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final episodes = [buildEpisode(show, season1, 1), buildEpisode(show, season1, 2), buildEpisode(show, season1, 3)];
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1],
          season1.id: episodes,
        },
      );

      await pumpPhoneDetail(tester, client, show);
      final pageCallsBefore = client.childrenPageCalls.where((c) => c.parentId == season1.id).length;

      await refresherFor(tester).refreshAfterPlayback(playedItemId: episodes[1].id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final pageCallsAfter = client.childrenPageCalls.where((c) => c.parentId == season1.id).length;
      expect(pageCallsAfter - pageCallsBefore, 1, reason: 'exactly one structural refresh, no duplicate');
      expect(client.fetchItemCalls, isEmpty, reason: 'the played episode was already in the revalidated page');
    });

    testWidgets('refreshAfterPlayback without a playedItemId (shuffle) still revalidates, never calls fetchItem', (
      tester,
    ) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final episodes = [buildEpisode(show, season1, 1), buildEpisode(show, season1, 2)];
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1],
          season1.id: episodes,
        },
      );

      await pumpPhoneDetail(tester, client, show);
      final pageCallsBefore = client.childrenPageCalls.where((c) => c.parentId == season1.id).length;

      await refresherFor(tester).refreshAfterPlayback();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final pageCallsAfter = client.childrenPageCalls.where((c) => c.parentId == season1.id).length;
      expect(pageCallsAfter - pageCallsBefore, 1);
      expect(client.fetchItemCalls, isEmpty);
    });

    testWidgets('two concurrent refreshAfterPlayback calls do not leave the list stuck loading', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final episodes = [buildEpisode(show, season1, 1), buildEpisode(show, season1, 2)];
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1],
          season1.id: episodes,
        },
      );

      await pumpPhoneDetail(tester, client, show);
      final refresher = refresherFor(tester);

      // Fired back-to-back, not awaited individually: the second call's
      // beginFirstPageLoad guard must see the first still in flight and skip,
      // rather than bumping the generation out from under it.
      final first = refresher.refreshAfterPlayback(playedItemId: episodes.first.id);
      final second = refresher.refreshAfterPlayback(playedItemId: episodes.first.id);
      await Future.wait([first, second]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Episode S1E1'), findsOneWidget);
      expect(find.text('Episode S1E2'), findsOneWidget);
    });

    testWidgets('app resume revalidates the visible episodes, with a cooldown against repeat probes', (tester) async {
      final show = buildShow();
      final season1 = buildSeason(show, 1);
      final client = _FakeMediaServerClient(
        show: show,
        childrenByParent: {
          show.id: [season1],
          season1.id: [buildEpisode(show, season1, 1)],
        },
      );

      await pumpPhoneDetail(tester, client, show);
      expect(find.text('Episode S1E2'), findsNothing);

      client.childrenByParent[season1.id] = [buildEpisode(show, season1, 1), buildEpisode(show, season1, 2)];

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.text('Episode S1E2'), findsNothing, reason: 'paused/inactive must not trigger a revalidation');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Episode S1E2'), findsOneWidget);

      // A second resume right after must be suppressed by the cooldown, not
      // fire another request.
      client.childrenByParent[season1.id] = [
        buildEpisode(show, season1, 1),
        buildEpisode(show, season1, 2),
        buildEpisode(show, season1, 3),
      ];
      final pageCallsBeforeSecondResume = client.childrenPageCalls.where((c) => c.parentId == season1.id).length;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Episode S1E3'), findsNothing);
      expect(client.childrenPageCalls.where((c) => c.parentId == season1.id).length, pageCallsBeforeSecondResume);
    });

    group('I6 northstar mobile layout (docs/unified-2026-closure.md §5 row 5)', () {
      // isPhone's diagonal check needs a realistic devicePixelRatio (see
      // pumpPhoneDetail's comment); this is an iPhone-class logical viewport
      // (390x844 at DPR 3), the actual condition media_detail_screen.dart's
      // _buildInner gates the new mobile view on.
      const phoneViewSize = Size(1170, 2532);
      const phoneDevicePixelRatio = 3.0;

      testWidgets('tapping the truncated synopsis reveals the full text', (tester) async {
        final longSummary =
            'Paul Atreides verenigt zich met Chani en de Fremen en zint op wraak op de samenzweerders '
            'die zijn familie vernietigden. Voor de keuze tussen de liefde van zijn leven en het lot van '
            'het universum moet hij een weg vinden om de duisternis te voorkomen die volgens zijn visioenen '
            'YXCV_FULL_SYNOPSIS_TAIL_MARKER staat te wachten als hij het pad van wraak volgt.';
        final movie = MediaItem(
          id: 'movie_full_synopsis',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Dune: Part Two',
          summary: longSummary,
          serverId: 'server_1',
          serverName: 'Server',
        );
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

        await pumpPhoneDetail(tester, client, movie, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        expect(find.byType(CollapsibleText), findsOneWidget, reason: 'the northstar mobile view must be showing');
        expect(
          find.textContaining('YXCV_FULL_SYNOPSIS_TAIL_MARKER'),
          findsNothing,
          reason: 'six lines at phone width should truncate before the tail marker',
        );

        await tester.tap(find.byType(CollapsibleText));
        await tester.pump();

        expect(find.textContaining('YXCV_FULL_SYNOPSIS_TAIL_MARKER'), findsOneWidget);
      });

      testWidgets('choosing an audio track stores it and does not start playback', (tester) async {
        final movie = MediaItem(
          id: 'movie_audio_choice',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Sintel',
          serverId: 'server_1',
          serverName: 'Server',
        );
        final client = _FakeMediaServerClient(
          show: movie,
          childrenByParent: const {},
          fileInfo: MediaFileInfo(
            audioTracks: [
              MediaAudioTrack(id: 1, languageCode: 'eng', codec: 'aac', channels: 2, selected: true),
              MediaAudioTrack(id: 2, languageCode: 'nld', codec: 'eac3', channels: 6, selected: false),
            ],
          ),
        );
        final routes = _RouteLog();
        TrackPreferenceStore.resetForTesting();
        TrackPreferenceStore.deviceNameProvider = () async => 'Test';
        addTearDown(() => TrackPreferenceStore.deviceNameProvider = pleyaShareDeviceName);

        await pumpPhoneDetail(
          tester,
          client,
          movie,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          navigatorObservers: [routes],
        );
        await tester.pump(const Duration(milliseconds: 100));

        final audioRow = find.text('English (AAC Stereo)');
        await tester.ensureVisible(audioRow);
        await tester.pumpAndSettle();
        final pushesBefore = routes.pushes;
        await tester.tap(audioRow);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dutch'));
        // The store writes through shared preferences, which only complete
        // on real async.
        await tester.pumpAndSettle();
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump();
        }

        expect(routes.pushes, pushesBefore, reason: 'a choice is remembered, the player is not opened');
        expect(find.text('Dutch (EAC3 5.1)'), findsOneWidget);
        final stored = await tester.runAsync(() => TrackPreferenceStore.read(movie));
        expect(stored?.audioLanguage, 'nld');
      });

      testWidgets('with remembering off, the picked track still reaches the player (I1)', (tester) async {
        final movie = MediaItem(
          id: 'movie_audio_remember_off',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Sintel',
          serverId: 'server_1',
          serverName: 'Server',
        );
        final client = _FakeMediaServerClient(
          show: movie,
          childrenByParent: const {},
          fileInfo: MediaFileInfo(
            audioTracks: [
              MediaAudioTrack(id: 1, languageCode: 'eng', codec: 'aac', channels: 2, selected: true),
              MediaAudioTrack(id: 2, languageCode: 'nld', codec: 'eac3', channels: 6, selected: false),
            ],
          ),
        );
        final player = _PlayerRouteSpy();
        TrackPreferenceStore.resetForTesting();
        TrackPreferenceStore.deviceNameProvider = () async => 'Test';
        addTearDown(() => TrackPreferenceStore.deviceNameProvider = pleyaShareDeviceName);
        await tester.runAsync(
          () => PleyaProfileLanguagePreferenceStore.write(
            const PleyaProfileLanguagePreferences(rememberPerSeries: false),
          ),
        );

        await pumpPhoneDetail(
          tester,
          client,
          movie,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          navigatorObservers: [player],
        );
        await tester.pump(const Duration(milliseconds: 100));

        final audioRow = find.text('English (AAC Stereo)');
        await tester.ensureVisible(audioRow);
        await tester.pumpAndSettle();
        await tester.tap(audioRow);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dutch'));
        await tester.pumpAndSettle();
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump();
        }
        expect(player.screens, isEmpty, reason: 'choosing never starts playback');
        final stored = await tester.runAsync(() => TrackPreferenceStore.read(movie));
        expect(stored?.audioLanguage, isNull, reason: 'the switch is off, so the store keeps nothing');

        final play = find.byKey(const Key('media-detail.play'));
        await tester.ensureVisible(play);
        await tester.pumpAndSettle();
        await tester.tap(play);
        for (var i = 0; i < 10 && player.screens.isEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump();
        }

        expect(player.screens, hasLength(1));
        final audio = player.screens.single.preferredAudioTrack;
        expect(audio?.id, '2');
        expect(audio?.language, 'nld');
        expect(player.screens.single.preferredSubtitleTrack, isNull, reason: 'no subtitle was picked');
      });

      testWidgets('a page whose server has no client settles instead of rebuilding every frame', (tester) async {
        final orphan = MediaItem(
          id: 'film_gone',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Sintel',
          serverId: 'server_gone',
          serverName: 'Gone',
        );
        final client = _FakeMediaServerClient(show: orphan, childrenByParent: const {});

        await pumpPhoneDetail(tester, client, orphan, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);
        await tester.pumpAndSettle();
        for (var i = 0; i < 20; i++) {
          await tester.pump();
        }

        expect(tester.binding.hasScheduledFrame, isFalse);
      });

      group('one title on two servers', () {
        MediaItem film(String server, {int? viewOffsetMs, int? lastViewedAt}) => MediaItem(
          id: 'film_$server',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Sintel',
          serverId: server,
          serverName: server,
          durationMs: 7200000,
          viewOffsetMs: viewOffsetMs,
          lastViewedAt: lastViewedAt,
        );

        MediaFileInfo tracks(String code) => MediaFileInfo(
          audioTracks: [MediaAudioTrack(id: 1, languageCode: code, codec: 'aac', channels: 2, selected: true)],
        );

        UnifiedMediaRouteContext routeTo(List<MediaItem> items, String chosen) {
          final sources = [
            for (final item in items)
              UnifiedMediaSource.fromItem(
                item,
                availability: SourceAvailability.online,
                externalIds: const ExternalIds(tmdb: 45745),
              ),
          ];
          final page = sources.first.sourceKey;
          final picked = sources.firstWhere((s) => s.item.serverId == chosen);
          return UnifiedMediaRouteContext(
            groupId: 'g1',
            identity: CanonicalMediaIdentity.movie(title: 'Sintel', year: 2010),
            sourceKey: picked.sourceKey,
            pageSourceKey: page,
            playItem: picked.sourceKey == page ? null : picked.item,
            titleSources: [picked, ...sources.where((s) => s != picked)],
            availableSourceKeys: [for (final s in sources) s.sourceKey],
            coverage: SourceCoverageState.complete(const {'server_1', 'server_2'}),
            intent: UnifiedActivationIntent.details,
          );
        }

        testWidgets('the table and the tracks come from the chosen server, the page from the main one', (tester) async {
          final main = film('server_1').copyWith(summary: 'MAIN_SOURCE_SYNOPSIS');
          final other = film('server_2').copyWith(summary: 'OTHER_SOURCE_SYNOPSIS');
          final client = _FakeMediaServerClient(show: main, childrenByParent: const {}, fileInfo: tracks('eng'));
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
            fileInfo: tracks('nld'),
          );

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          expect(find.textContaining('MAIN_SOURCE_SYNOPSIS'), findsOneWidget);
          expect(find.textContaining('OTHER_SOURCE_SYNOPSIS'), findsNothing);
          expect(find.text('Dutch (AAC Stereo)'), findsOneWidget);
          expect(find.text('English (AAC Stereo)'), findsNothing);
        });

        testWidgets('a change of source during a load does not land the old server\'s tracks', (tester) async {
          final slow = Completer<MediaFileInfo?>();
          final main = film('server_1');
          final other = film('server_2');
          final client = _FakeMediaServerClient(show: main, childrenByParent: const {}, fileInfoFuture: slow.future);
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
            fileInfo: tracks('nld'),
          );

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_1'),
            onChangeSource: (_, _, {pageFailed = false}) async => routeTo([main, other], 'server_2'),
          );
          await tester.pump(const Duration(milliseconds: 100));

          final row = find.byWidgetPredicate((w) => w is AutomationNode && w.id == AutomationIds.mediaDetailSource);
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          await tester.tap(row);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          slow.complete(tracks('eng'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(find.text('Dutch (AAC Stereo)'), findsOneWidget);
          expect(find.text('English (AAC Stereo)'), findsNothing);
        });

        testWidgets('Play starts the chosen source at the session\'s newest position', (tester) async {
          final main = film('server_1', viewOffsetMs: 2400000, lastViewedAt: 1000);
          final other = film('server_2');
          final client = _FakeMediaServerClient(show: main, childrenByParent: const {});
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
          );
          final player = _PlayerRouteSpy();

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            navigatorObservers: [player],
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          // Played further on this page: the group the route holds is older.
          WatchStateNotifier().notifyProgress(item: main, viewOffset: 3000000, duration: 7200000);
          await tester.pump();

          final play = find.byKey(const Key('media-detail.play'));
          await tester.ensureVisible(play);
          await tester.pumpAndSettle();
          await tester.tap(play);
          for (var i = 0; i < 10 && player.screens.isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump();
          }

          expect(player.screens.single.metadata.serverId, 'server_2');
          expect(player.screens.single.startPosition, const Duration(milliseconds: 3000000));
          expect(player.screens.single.unifiedTitle, isNotNull);
        });

        testWidgets('a track picked on the page reaches the player on the chosen server', (tester) async {
          TrackPreferenceStore.resetForTesting();
          TrackPreferenceStore.deviceNameProvider = () async => 'Test';
          addTearDown(() => TrackPreferenceStore.deviceNameProvider = pleyaShareDeviceName);
          final main = film('server_1');
          final other = film('server_2');
          final client = _FakeMediaServerClient(show: main, childrenByParent: const {});
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
            fileInfo: MediaFileInfo(
              audioTracks: [
                MediaAudioTrack(id: 1, languageCode: 'eng', codec: 'aac', channels: 2, selected: true),
                MediaAudioTrack(id: 2, languageCode: 'nld', codec: 'eac3', channels: 6, selected: false),
              ],
            ),
          );
          final player = _PlayerRouteSpy();

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            navigatorObservers: [player],
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          final audioRow = find.text('English (AAC Stereo)');
          await tester.ensureVisible(audioRow);
          await tester.pumpAndSettle();
          await tester.tap(audioRow);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Dutch'));
          await tester.pumpAndSettle();
          for (var i = 0; i < 5; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump();
          }

          final play = find.byKey(const Key('media-detail.play'));
          await tester.ensureVisible(play);
          await tester.pumpAndSettle();
          await tester.tap(play);
          for (var i = 0; i < 10 && player.screens.isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump();
          }

          expect(player.screens.single.metadata.serverId, 'server_2');
          expect(player.screens.single.preferredAudioTrack?.id, '2');
        });

        testWidgets('a series plays the episode on the chosen server, at the position of the page', (tester) async {
          MediaItem show(String server) => MediaItem(
            id: 'show_$server',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.show,
            title: 'Severance',
            serverId: server,
            serverName: server,
          );
          MediaItem episode(String server, {int? viewOffsetMs, int? lastViewedAt}) => MediaItem(
            id: 'ep_$server',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.episode,
            title: 'Hello, Ms. Cobel',
            grandparentId: 'show_$server',
            parentIndex: 1,
            index: 2,
            durationMs: 3000000,
            viewOffsetMs: viewOffsetMs,
            lastViewedAt: lastViewedAt,
            serverId: server,
          );
          final main = show('server_1');
          final other = show('server_2');
          final atPosition = episode('server_1', viewOffsetMs: 600000, lastViewedAt: 2000);
          final client = _FakeMediaServerClient(
            show: main,
            childrenByParent: const {},
            onDeck: atPosition,
            episodes: [atPosition],
          );
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
            episodes: [episode('server_2')],
          );
          final player = _PlayerRouteSpy();

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            navigatorObservers: [player],
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          final play = find.byKey(const Key('media-detail.play'));
          await tester.ensureVisible(play);
          await tester.pumpAndSettle();
          await tester.tap(play);
          for (var i = 0; i < 10 && player.screens.isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump();
          }

          expect(player.screens.single.metadata.globalKey, 'server_2:ep_server_2');
          expect(player.screens.single.startPosition, const Duration(milliseconds: 600000));
        });

        for (final fromStart in [false, true]) {
          testWidgets('a chosen server that stays silent is asked about five seconds after the press on '
              '${fromStart ? 'From the beginning' : 'Play'}', (tester) async {
            LocaleSettings.setLocaleSync(AppLocale.en);
            MediaItem show(String server) => MediaItem(
              id: 'show_$server',
              backend: MediaBackend.jellyfin,
              kind: MediaKind.show,
              title: 'Severance',
              serverId: server,
              serverName: server,
            );
            final atPosition = MediaItem(
              id: 'ep_server_1',
              backend: MediaBackend.jellyfin,
              kind: MediaKind.episode,
              title: 'Hello, Ms. Cobel',
              grandparentId: 'show_server_1',
              parentIndex: 1,
              index: 2,
              durationMs: 3000000,
              viewOffsetMs: 600000,
              lastViewedAt: 2000,
              serverId: 'server_1',
            );
            final silence = Completer<List<MediaItem>>();
            final player = _PlayerRouteSpy();
            await pumpPhoneDetail(
              tester,
              _FakeMediaServerClient(
                show: show('server_1'),
                childrenByParent: const {},
                onDeck: atPosition,
                episodes: [atPosition],
              ),
              show('server_1'),
              viewSize: phoneViewSize,
              devicePixelRatio: phoneDevicePixelRatio,
              navigatorObservers: [player],
              otherClients: [
                _FakeMediaServerClient(
                  id: 'server_2',
                  name: 'server_2',
                  show: show('server_2'),
                  childrenByParent: const {},
                  playableFuture: silence.future,
                ),
              ],
              unifiedRouteContext: routeTo([show('server_1'), show('server_2')], 'server_2'),
              onChangeSource: (_, _, {pageFailed = false}) async => null,
            );
            for (var i = 0; i < 5; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
              await tester.pump(const Duration(milliseconds: 20));
            }

            final button = find.byKey(Key(fromStart ? 'media-detail.play-from-start' : 'media-detail.play'));
            await tester.ensureVisible(button);
            await tester.pump(const Duration(milliseconds: 400));
            await tester.tap(button);
            await tester.pump(const Duration(milliseconds: 4900));
            expect(find.text(t.notices.serverSilentTitle), findsNothing);
            await tester.pump(const Duration(milliseconds: 200));
            await tester.pump(const Duration(milliseconds: 400));
            expect(find.text(t.notices.serverSilentTitle), findsOneWidget);
            expect(player.screens, isEmpty);

            await tester.tap(find.widgetWithText(FilledButton, t.notices.serverSilentPlayNow));
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
            expect(player.screens.single.metadata.globalKey, 'server_1:ep_server_1');
            expect(player.screens.single.metadata.viewOffsetMs, fromStart ? 0 : 600000);
            silence.complete(const []);
            await tester.pump(const Duration(seconds: 20));
            expect(player.screens, hasLength(1));
          });
        }

        testWidgets('a series page reached with one source continues where another server is (zvu4o)', (tester) async {
          const numbers = ExternalIds(tvdb: 4242);
          MediaItem show(String server) => MediaItem(
            id: 'show_$server',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.show,
            title: 'Voorbeeldserie',
            serverId: server,
            serverName: server,
          );
          MediaItem episode(String server, int number, {int? viewOffsetMs, int? viewCount, int? lastViewedAt}) =>
              MediaItem(
                id: 'ep${number}_$server',
                backend: MediaBackend.jellyfin,
                kind: MediaKind.episode,
                title: 'Episode $number',
                grandparentId: 'show_$server',
                parentIndex: 1,
                index: number,
                durationMs: 3000000,
                viewOffsetMs: viewOffsetMs,
                viewCount: viewCount,
                lastViewedAt: lastViewedAt,
                serverId: server,
              );
          final main = show('server_1');
          final mainEpisodes = [
            episode('server_1', 1, viewCount: 1),
            episode('server_1', 2, viewCount: 1),
            episode('server_1', 3),
            episode('server_1', 4),
            episode('server_1', 5),
          ];
          final client = _FakeMediaServerClient(
            show: main,
            childrenByParent: const {},
            onDeck: mainEpisodes[2],
            episodes: mainEpisodes,
            externalIds: const {'show_server_1': numbers},
          );
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: show('server_2'),
            childrenByParent: const {},
            episodes: [
              episode('server_2', 4, viewCount: 1, lastViewedAt: 1000),
              episode('server_2', 5, viewOffsetMs: 2160000, lastViewedAt: 2000),
            ],
            externalIds: const {'show_server_2': numbers},
            identityMatches: [show('server_2')],
          );
          final player = _PlayerRouteSpy();

          // No route: the Series tab, a library row.
          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            navigatorObservers: [player],
            otherClients: [second],
          );
          for (var i = 0; i < 5; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
            await tester.pump();
          }

          final play = find.byKey(const Key('media-detail.play'));
          await tester.ensureVisible(play);
          await tester.pumpAndSettle();
          await tester.tap(play);
          for (var i = 0; i < 10 && player.screens.isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump();
          }

          expect(
            player.screens.single.metadata.globalKey,
            'server_1:ep5_server_1',
            reason: 'the page keeps its source',
          );
          expect(player.screens.single.startPosition, const Duration(milliseconds: 2160000));
        });

        testWidgets('a series whose server names no next episode still moves on across its sources', (tester) async {
          MediaItem show(String server) => MediaItem(
            id: 'show_$server',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.show,
            title: 'Severance',
            serverId: server,
            serverName: server,
          );
          MediaItem episode(String server, int index, {int? viewCount}) => MediaItem(
            id: 'e${index}_$server',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.episode,
            title: 'Episode $index',
            parentId: 'season_$server',
            grandparentId: 'show_$server',
            parentIndex: 1,
            index: index,
            durationMs: 3000000,
            viewCount: viewCount,
            serverId: server,
          );
          final main = show('server_1');
          final other = show('server_2');
          final season = MediaItem(
            id: 'season_server_1',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.season,
            title: 'Season 1',
            index: 1,
            parentId: 'show_server_1',
            serverId: 'server_1',
          );
          final pageEpisodes = [episode('server_1', 1), episode('server_1', 2)];
          final client = _FakeMediaServerClient(
            show: main,
            childrenByParent: {
              'show_server_1': [season],
              'season_server_1': pageEpisodes,
            },
            episodes: pageEpisodes,
          );
          // Held open so the page's own fallback lands first, as it does when
          // the other server answers later than the page's season list.
          final otherList = Completer<List<MediaItem>>();
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
            playableFuture: otherList.future,
          );
          final player = _PlayerRouteSpy();

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            navigatorObservers: [player],
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          otherList.complete([episode('server_2', 1, viewCount: 1), episode('server_2', 2)]);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          final play = find.byKey(const Key('media-detail.play'));
          await tester.ensureVisible(play);
          await tester.pumpAndSettle();
          await tester.tap(play);
          for (var i = 0; i < 10 && player.screens.isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump();
          }

          expect(player.screens.single.metadata.globalKey, 'server_2:e2_server_2');
        });

        testWidgets('the watched button on the page reaches the other source too', (tester) async {
          final main = film('server_1');
          final other = film('server_2');
          final client = _FakeMediaServerClient(show: main, childrenByParent: const {});
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
          );

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          final watched = find.byKey(const Key('media-detail.action.watched'));
          await tester.ensureVisible(watched);
          await tester.pumpAndSettle();
          await tester.tap(watched);
          for (var i = 0; i < 10 && second.markedWatched.isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
            await tester.pump();
          }

          expect(client.markedWatched, ['film_server_1']);
          expect(second.markedWatched, ['film_server_2']);
        });

        testWidgets('the source row stands above the tracks and names how many sources there are (I2)', (tester) async {
          final main = film('server_1');
          final other = film('server_2');

          await pumpPhoneDetail(
            tester,
            _FakeMediaServerClient(show: main, childrenByParent: const {}, fileInfo: tracks('eng')),
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            otherClients: [
              _FakeMediaServerClient(id: 'server_2', name: 'server_2', show: other, childrenByParent: const {}),
            ],
            unifiedRouteContext: routeTo([main, other], 'server_1'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          double top(String text) => tester.getTopLeft(find.text(text)).dy;
          final source = find.text('server_1 · 2 sources');
          expect(source, findsOneWidget);
          expect(tester.getTopLeft(source).dy, lessThan(top(t.fileInfo.audio)));
          expect(top(t.fileInfo.audio), lessThan(top(t.discover.techSubtitles)));
          // The values share one left edge.
          expect(tester.getTopLeft(source).dx, tester.getTopLeft(find.text('English (AAC Stereo)')).dx);
        });

        testWidgets('one source: no source row (hoofdstuk 15)', (tester) async {
          final main = film('server_1');
          await pumpPhoneDetail(
            tester,
            _FakeMediaServerClient(show: main, childrenByParent: const {}, fileInfo: tracks('eng')),
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            unifiedRouteContext: routeTo([main], 'server_1'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          expect(find.text('English (AAC Stereo)'), findsOneWidget);
          expect(find.text(t.sourcePicker.source), findsNothing);
        });

        for (final (canDownload, matcher) in [(true, findsOneWidget), (false, findsNothing)]) {
          testWidgets('Download follows the chosen source: it ${canDownload ? 'can' : 'cannot'}', (tester) async {
            final main = film('server_1');
            final other = film('server_2');
            await pumpPhoneDetail(
              tester,
              _FakeMediaServerClient(show: main, childrenByParent: const {}),
              main,
              viewSize: phoneViewSize,
              devicePixelRatio: phoneDevicePixelRatio,
              otherClients: [
                _FakeMediaServerClient(
                  id: 'server_2',
                  name: 'server_2',
                  show: other,
                  childrenByParent: const {},
                  capabilities: ServerCapabilities(clientDownloads: canDownload),
                ),
              ],
              unifiedRouteContext: routeTo([main, other], 'server_2'),
              onChangeSource: (_, _, {pageFailed = false}) async => null,
            );

            expect(find.byKey(const Key('media-detail.action.download')), matcher);
          });
        }

        testWidgets('the button resumes at the chosen source, with its time left', (tester) async {
          final main = film('server_1');
          final other = film('server_2', viewOffsetMs: 2400000, lastViewedAt: 1000);
          await pumpPhoneDetail(
            tester,
            _FakeMediaServerClient(show: main, childrenByParent: const {}),
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            otherClients: [
              _FakeMediaServerClient(id: 'server_2', name: 'server_2', show: other, childrenByParent: const {}),
            ],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );

          final play = find.byKey(const Key('media-detail.play'));
          expect(find.descendant(of: play, matching: find.textContaining(t.common.resume)), findsOneWidget);
          expect(find.descendant(of: play, matching: find.textContaining('1h 20 min left')), findsOneWidget);
        });

        testWidgets('a chosen copy that is deleted stops being played and named', (tester) async {
          final main = film('server_1');
          final other = film('server_2');
          final client = _FakeMediaServerClient(show: main, childrenByParent: const {});
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
          );
          final player = _PlayerRouteSpy();

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            navigatorObservers: [player],
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('server_2 · 2 sources'), findsOneWidget);

          DeletionNotifier().notifyDeletedItem(item: other);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(find.textContaining('server_2'), findsNothing);
          expect(find.textContaining('sources'), findsNothing);

          final play = find.byKey(const Key('media-detail.play'));
          await tester.ensureVisible(play);
          await tester.pumpAndSettle();
          await tester.tap(play);
          for (var i = 0; i < 10 && player.screens.isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump();
          }

          expect(player.screens.single.metadata.serverId, 'server_1');
        });

        testWidgets('the menu on the page acts on the chosen source, never on the main one by accident', (
          tester,
        ) async {
          final main = film('server_1');
          final other = film('server_2');
          final client = _FakeMediaServerClient(show: main, childrenByParent: const {});
          final second = _FakeMediaServerClient(
            id: 'server_2',
            name: 'server_2',
            show: other,
            childrenByParent: const {},
          );

          await pumpPhoneDetail(
            tester,
            client,
            main,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            otherClients: [second],
            unifiedRouteContext: routeTo([main, other], 'server_2'),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          );
          await tester.pump(const Duration(milliseconds: 100));

          final menu = tester.widget<MediaContextMenu>(find.byType(MediaContextMenu).first);
          expect((menu.item as MediaItem).serverId, 'server_2');
        });
      });

      testWidgets('a Jellyfin item shows no activity card', (tester) async {
        final movie = MediaItem(
          id: 'movie_jellyfin_activity',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Dune: Part Two',
          serverId: 'server_1',
          serverName: 'Server',
        );
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

        await pumpPhoneDetail(tester, client, movie, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        expect(find.byType(MobilePosterHero), findsOneWidget, reason: 'the northstar mobile view must be showing');
        expect(find.byType(DetailActivityCard), findsOneWidget, reason: 'the card is wired into the mobile view');
        expect(
          find.descendant(of: find.byType(DetailActivityCard), matching: find.byType(Text)),
          findsNothing,
          reason: 'watchers are Plex-only, so a Jellyfin item has nothing to show',
        );
      });

      testWidgets('a series lists its seasons as a poster rail; a tap opens a new page (DEC-140)', (tester) async {
        final show = buildShow();
        final season1 = buildSeason(show, 1);
        final season2 = buildSeason(show, 2);
        final client = _FakeMediaServerClient(
          show: show,
          childrenByParent: {
            show.id: [season1, season2],
            season1.id: [buildEpisode(show, season1, 1)],
            season2.id: [buildEpisode(show, season2, 1)],
          },
        );
        final routes = _RouteLog();

        await pumpPhoneDetail(
          tester,
          client,
          show,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          navigatorObservers: [routes],
          scopeAboveNavigator: true,
        );

        expect(find.byType(DetailSeasonsRail), findsOneWidget);
        expect(find.byType(PopupMenuButton<int>), findsNothing, reason: 'the season pill is gone');
        expect(find.text('Episode S1E1'), findsNothing, reason: 'episodes live on the season page');

        final poster = find.byKey(const ValueKey('season-poster-season_2'));
        await tester.ensureVisible(poster);
        await tester.pump();
        final pushesBefore = routes.pushes;
        await tester.tap(poster);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(routes.pushes, pushesBefore + 1);
        // The iPhone opens the season itself, not the series at that season.
        final opened = tester.widgetList<MediaDetailScreen>(find.byType(MediaDetailScreen, skipOffstage: false)).last;
        expect(opened.metadata.id, 'season_2');
        expect(opened.initialSeasonIndex, isNull);
      });

      testWidgets('a season page shows its episodes without a season pill and plays the next one (DEC-140)', (
        tester,
      ) async {
        final show = buildShow();
        final season1 = buildSeason(show, 1);
        final watched = buildEpisode(show, season1, 1).copyWith(viewCount: 1);
        final next = buildEpisode(show, season1, 2);
        final client = _FakeMediaServerClient(
          show: season1,
          childrenByParent: {
            season1.id: [watched, next],
          },
        );

        await pumpPhoneDetail(
          tester,
          client,
          season1,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
        );

        expect(find.byType(MobilePosterHero), findsOneWidget);
        expect(find.byType(DetailSeasonsRail), findsNothing);
        expect(find.byType(PopupMenuButton<int>), findsNothing);
        expect(find.text('Episodes'), findsOneWidget);
        expect(find.text('Episode S1E1'), findsOneWidget);
        expect(find.text('Episode S1E2'), findsOneWidget);
        final play = find.byKey(const Key('media-detail.play'));
        expect(find.descendant(of: play, matching: find.textContaining('S1 E2')), findsOneWidget);
      });

      testWidgets('the button and the runtime read as on TV, in Dutch', (tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.en));
        final season = buildSeason(buildShow(), 1).copyWith(durationMs: 166 * 60000);
        final next = buildEpisode(buildShow(), season, 2).copyWith(durationMs: 166 * 60000, viewOffsetMs: 65 * 60000);
        await pumpPhoneDetail(
          tester,
          _FakeMediaServerClient(
            show: season,
            childrenByParent: {
              season.id: [next],
            },
          ),
          season,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
        );

        final play = find.byKey(const Key('media-detail.play'));
        expect(find.descendant(of: play, matching: find.textContaining('S1 A2')), findsOneWidget);
        expect(find.descendant(of: play, matching: find.textContaining('nog 1 u 41 min')), findsOneWidget);
        expect(find.text('2 u 46 min'), findsOneWidget);
        expect(find.text('A2'), findsOneWidget, reason: 'the row of the episode');
        expect(find.text('E2'), findsNothing);
        expect(find.textContaining('2u 46min'), findsNothing);
      });

      for (final (genres, line) in [
        (const ['Drama', 'Mystery'], findsNothing),
        (const ['Drama', 'Mystery', 'Thriller'], findsOneWidget),
      ]) {
        testWidgets('${genres.length} genres: the whole list only stands below when the meta line cuts it', (
          tester,
        ) async {
          final movie = MediaItem(
            id: 'movie_genres',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.movie,
            title: 'Saltwater',
            genres: genres,
            serverId: 'server_1',
            serverName: 'Server',
          );
          await pumpPhoneDetail(
            tester,
            _FakeMediaServerClient(show: movie, childrenByParent: const {}),
            movie,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
          );

          expect(find.text('Drama, Mystery'), findsOneWidget);
          expect(find.text(genres.join(' · ')), line);
        });
      }

      MediaItem buildMovie() => MediaItem(
        id: 'movie_header',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.movie,
        title: 'Dune: Part Two',
        serverId: 'server_1',
        serverName: 'Server',
      );

      /// The colour the capsule actually paints.
      Color? capsuleColour(WidgetTester tester, Finder button) =>
          tester.widgetList<Material>(find.descendant(of: button, matching: find.byType(Material))).last.color;

      testWidgets('a series gets the film header and its seasons rail, no tabs (DEC-131, DEC-140)', (tester) async {
        final show = buildShow();
        final season1 = buildSeason(show, 1);
        final client = _FakeMediaServerClient(
          show: show,
          childrenByParent: {
            show.id: [season1],
            season1.id: [buildEpisode(show, season1, 1)],
          },
        );

        await pumpPhoneDetail(tester, client, show, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        // No poster in this fixture: the hero shows the title as text, once (DEC-140).
        expect(find.text('The Show'), findsOneWidget);
        // On a series, downloading is per episode row, not in the action row.
        expect(find.byKey(const Key('media-detail.action.download')), findsNothing);
        // No tab strip: the action row and the seasons rail sit on the page.
        expect(find.byType(TabBar), findsNothing);
        expect(find.byKey(const Key('media-detail.action.more')), findsOneWidget);
        // One season is one poster (Review Focus 4).
        expect(find.byType(DetailSeasonsRail), findsOneWidget);
        expect(find.text('1 season'), findsOneWidget);
        expect(find.text('Season 1'), findsOneWidget);
        expect(find.byType(PopupMenuButton<int>), findsNothing);
      });

      testWidgets('the page opens on the poster hero over the ambient background, no 16:9 card (DEC-140)', (
        tester,
      ) async {
        final movie = MediaItem(
          id: 'movie_poster',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Dune: Part Two',
          thumbPath: 'https://x/poster.jpg',
          artPath: 'https://x/art.jpg',
          serverId: 'server_1',
          serverName: 'Server',
        );
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

        await pumpPhoneDetail(tester, client, movie, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        expect(find.byType(MobilePosterHero), findsOneWidget);
        expect(find.byType(DetailAmbientBackground), findsOneWidget);
        expect(find.byWidgetPredicate((w) => w is AspectRatio && w.aspectRatio == 16 / 9), findsNothing);
        // The hero runs behind the status bar.
        expect(tester.getRect(find.byType(MobilePosterHero)).top, 0);
      });

      // Plex's hero: textless square art from the top, the clear logo over its
      // bottom, and Play plus the whole action row still on an iPhone 17 Pro's
      // first screen (402x874).
      testWidgets('textless art with the clear logo keeps the actions on the first screen (402x874)', (tester) async {
        final movie = MediaItem(
          id: 'movie_logo',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Puss in Boots',
          year: 2011,
          thumbPath: 'https://x/poster.jpg',
          artPath: 'https://x/art.jpg',
          backgroundSquarePath: 'https://x/square.jpg',
          clearLogoPath: 'https://x/logo.png',
          serverId: 'server_1',
          serverName: 'Server',
        );
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

        await pumpPhoneDetail(tester, client, movie, viewSize: const Size(1206, 2622), devicePixelRatio: 3);

        final hero = find.byType(MobilePosterHero);
        expect(tester.widget<MobilePosterHero>(hero).artUrl, contains('square'));
        expect(find.byWidgetPredicate((w) => w is Image && w.semanticLabel == 'Puss in Boots'), findsOneWidget);
        expect(tester.getTopLeft(find.descendant(of: hero, matching: find.byType(ShaderMask))).dy, 0);
        for (final key in ['watched', 'download', 'more']) {
          final action = find.byKey(Key('media-detail.action.$key'));
          expect(action, findsOneWidget, reason: key);
          expect(tester.getRect(action).bottom, lessThanOrEqualTo(874), reason: '$key must be on the first screen');
        }
      });

      // Variant B (Plex look): the page is dark in every theme, so the meta
      // line is white; back and more keep their light circles with dark ink.
      for (final (name, theme) in [
        ('light', monoTheme(dark: false)),
        ('dark', monoTheme(dark: true)),
        ('oled', monoTheme(dark: true, oled: true)),
      ]) {
        testWidgets('$name theme: white meta line on the dark page, dark glyphs on light circles', (tester) async {
          final movie = MediaItem(
            id: 'movie_theme',
            backend: MediaBackend.jellyfin,
            kind: MediaKind.movie,
            title: 'Dune: Part Two',
            year: 2024,
            thumbPath: 'https://x/poster.jpg',
            artPath: 'https://x/art.jpg',
            serverId: 'server_1',
            serverName: 'Server',
          );
          final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

          await pumpPhoneDetail(
            tester,
            client,
            movie,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            theme: theme,
          );

          final glyph = monoTheme(dark: false).colorScheme.onSurface;
          expect(find.byType(MobilePosterHero), findsOneWidget);
          expect(tester.widget<Icon>(find.byIcon(Icons.arrow_back_rounded)).color, glyph);
          expect(tester.widget<Icon>(find.byIcon(Icons.more_horiz_rounded)).color, glyph);
          expect(tester.widget<Text>(find.text('2024')).style?.color, Colors.white);
        });
      }

      // The source row reads the page's dark theme, not the app's: on the
      // light app theme its name and value must stay light on the dark page.
      testWidgets('light theme: the source row keeps light ink on the dark page', (tester) async {
        final movie = MediaItem(
          id: 'movie_sources',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'Sintel',
          year: 2010,
          serverId: 'server_1',
          serverName: 'Server',
        );
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});
        const keys = ['server_1:movie_sources', 'attic:i2'];

        await pumpPhoneDetail(
          tester,
          client,
          movie,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          theme: monoTheme(dark: false),
          unifiedRouteContext: UnifiedMediaRouteContext(
            groupId: 'g1',
            identity: CanonicalMediaIdentity.movie(title: 'Sintel', year: 2010),
            sourceKey: keys.first,
            availableSourceKeys: keys,
            coverage: SourceCoverageState.complete(keys.toSet()),
            intent: UnifiedActivationIntent.details,
          ),
          onChangeSource: (_, _, {pageFailed = false}) async => null,
        );

        double contrast(Color a, Color b) {
          final (hi, lo) = a.computeLuminance() > b.computeLuminance() ? (a, b) : (b, a);
          return (hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05);
        }

        final page = kDetailPageGradient.first;
        for (final label in ['Server · 2 sources', t.sourcePicker.source]) {
          final color = tester.widget<Text>(find.text(label)).style!.color!;
          expect(contrast(color, page), greaterThan(4.5), reason: '"$label" must read on the dark page');
        }
      });

      testWidgets('a tap on the source row opens the source change', (tester) async {
        final movie = buildMovie();
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});
        final keys = ['${movie.serverId}:${movie.id}', 'server_2:${movie.id}'];
        BuildContext? changedFrom;

        await pumpPhoneDetail(
          tester,
          client,
          movie,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          unifiedRouteContext: UnifiedMediaRouteContext(
            groupId: 'g1',
            identity: CanonicalMediaIdentity.movie(title: 'Sintel', year: 2010),
            sourceKey: keys.first,
            availableSourceKeys: keys,
            coverage: SourceCoverageState.complete(keys.toSet()),
            intent: UnifiedActivationIntent.details,
          ),
          onChangeSource: (detailContext, _, {pageFailed = false}) async {
            changedFrom = detailContext;
            return null;
          },
        );

        final row = find.text('Server · 2 sources');
        await tester.ensureVisible(row);
        await tester.pump();
        await tester.tap(row);
        await tester.pump();

        expect(changedFrom, isNotNull);
        expect(OverlaySheetController.maybeOf(changedFrom!), isNotNull);
      });

      testWidgets('a film keeps its title and a white play button (D-01)', (tester) async {
        final movie = buildMovie();
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

        await pumpPhoneDetail(tester, client, movie, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        // No poster in this fixture: the hero shows the title as text, once (DEC-140).
        expect(find.text('Dune: Part Two'), findsOneWidget);
        expect(find.byType(TabBar), findsNothing);
        final tk = tokens(tester.element(find.text('Dune: Part Two').first));
        final play = find.descendant(
          of: find.byKey(const Key('media-detail.play')),
          matching: find.byType(FilledButton),
        );
        expect(capsuleColour(tester, play), tk.text);
        // No progress: no restart button.
        expect(find.byKey(const Key('media-detail.play-from-start')), findsNothing);
      });

      List<String> actionKeys(WidgetTester tester) => tester
          .widgetList<InkWell>(find.byType(InkWell))
          .map((w) => w.key)
          .whereType<ValueKey<String>>()
          .map((k) => k.value)
          .where((v) => v.startsWith('media-detail.action.'))
          .toList();

      testWidgets('a film shows five actions, without rate (I2)', (tester) async {
        final movie = buildMovie();
        final trailer = MediaItem(
          id: 'trailer_1',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.clip,
          title: 'Trailer',
          raw: const {'ExtraType': 'Trailer'},
        );
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {}, extras: [trailer]);

        await pumpPhoneDetail(
          tester,
          client,
          movie,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          withWatchlist: true,
        );

        expect(actionKeys(tester), [
          'media-detail.action.watchlist',
          'media-detail.action.trailer',
          'media-detail.action.watched',
          'media-detail.action.download',
          'media-detail.action.more',
        ]);
        // The trailer moved from the app bar into the row.
        expect(find.byTooltip(t.tooltips.playTrailer), findsNothing);
      });

      testWidgets('a film without a trailer leaves the trailer action out', (tester) async {
        final movie = buildMovie();
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

        await pumpPhoneDetail(
          tester,
          client,
          movie,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          withWatchlist: true,
        );

        expect(actionKeys(tester), [
          'media-detail.action.watchlist',
          'media-detail.action.watched',
          'media-detail.action.download',
          'media-detail.action.more',
        ]);
      });

      // Rate left the row (I2). A server that keeps no ratings of its own has
      // no rate row in the menu elsewhere; here the page's own sheet still
      // reaches the other sources and the trackers.
      for (final capabilities in [ServerCapabilities.jellyfin, const ServerCapabilities()]) {
        testWidgets('Rate is in Meer and opens the rating sheet (userRating: ${capabilities.userRating})', (
          tester,
        ) async {
          final movie = buildMovie();
          await pumpPhoneDetail(
            tester,
            _FakeMediaServerClient(show: movie, childrenByParent: const {}, capabilities: capabilities),
            movie,
            viewSize: phoneViewSize,
            devicePixelRatio: phoneDevicePixelRatio,
            withTrackers: true,
          );

          final more = find.byKey(const Key('media-detail.action.more'));
          await tester.ensureVisible(more);
          await tester.pump();
          await tester.tap(more);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(t.mediaMenu.rate));
          await tester.tap(find.text(t.mediaMenu.rate));
          await tester.pumpAndSettle();

          expect(find.byType(RatingBottomSheet), findsOneWidget);
        });
      }

      for (final (layout, size, ratio) in [
        ('phone', phoneViewSize, phoneDevicePixelRatio),
        ('wide', const Size(1100, 2400), 1.0),
      ]) {
        testWidgets('related rows and their full list leave out a library the profile hides ($layout)', (tester) async {
          MediaItem film(String id, String? library, {String? title}) => MediaItem(
            id: id,
            backend: MediaBackend.jellyfin,
            kind: MediaKind.movie,
            title: title ?? id,
            serverId: 'server_1',
            serverName: 'Server',
            libraryId: library,
          );
          final movie = film('movie_related', 'main', title: 'Dune: Part Two');
          MediaHub hub(String id, List<MediaItem> items, {bool more = false}) => MediaHub(
            id: id,
            title: id,
            type: 'movie',
            items: items,
            size: items.length,
            more: more,
            serverId: 'server_1',
          );
          final client = _FakeMediaServerClient(
            show: movie,
            childrenByParent: const {},
            libraries: [
              for (final id in ['main', 'kids'])
                MediaLibrary(
                  id: id,
                  backend: MediaBackend.jellyfin,
                  title: id,
                  kind: MediaKind.movie,
                  serverId: 'server_1',
                ),
            ],
            relatedHubs: [
              hub('mixed row', [film('ok', 'main'), film('hidden', 'kids'), film('placeless', null)], more: true),
              hub('hidden row', [film('hidden-2', 'kids')]),
            ],
            moreHubItems: [film('ok', 'main'), film('ok-more', 'main'), film('hidden-more', 'kids')],
          );
          await pumpPhoneDetail(
            tester,
            client,
            movie,
            viewSize: size,
            devicePixelRatio: ratio,
            hiddenLibraryKeys: {'server_1:kids'},
          );
          await tester.pump(const Duration(milliseconds: 100));

          final sections = tester.widgetList<HubSection>(find.byType(HubSection, skipOffstage: false)).toList();
          expect([for (final s in sections) s.hub.id], ['mixed row']);
          expect([for (final i in sections.single.hub.items) i.id], ['ok']);
          expect([for (final i in await sections.single.loadMoreItems!()) i.id], ['ok', 'ok-more']);
        });
      }

      testWidgets('related rows are untouched while this server hides nothing', (tester) async {
        final movie = buildMovie();
        final hub = MediaHub(
          id: 'row',
          title: 'row',
          type: 'movie',
          items: [movie.copyWith(id: 'x')],
          size: 1,
        );
        await pumpPhoneDetail(
          tester,
          _FakeMediaServerClient(show: movie, childrenByParent: const {}, relatedHubs: [hub]),
          movie,
          hiddenLibraryKeys: {'elsewhere:kids'},
        );
        await tester.pump(const Duration(milliseconds: 100));
        final section = tester.widget<HubSection>(find.byType(HubSection, skipOffstage: false));
        expect(section.hub.items.single.id, 'x');
        expect(section.loadMoreItems, isNull, reason: 'the page loads the full list in pages itself');
      });

      testWidgets('the related rows stand under the cast, above reviews and extras (I2)', (tester) async {
        final movie =
            MediaItem(
              id: 'movie_related',
              backend: MediaBackend.jellyfin,
              kind: MediaKind.movie,
              title: 'Dune: Part Two',
              serverId: 'server_1',
              serverName: 'Server',
              roles: const [MediaRole(tag: 'Roger Actor', role: 'Hero')],
            ).copyWith(
              reviews: const [MediaReview(author: 'Mike Clark', text: 'Just another retread.', source: 'USA Today')],
            );
        final client = _FakeMediaServerClient(
          show: movie,
          childrenByParent: const {},
          extras: [
            MediaItem(
              id: 'trailer_1',
              backend: MediaBackend.jellyfin,
              kind: MediaKind.clip,
              title: 'Trailer',
              raw: const {'ExtraType': 'Trailer'},
            ),
          ],
          relatedHubs: [
            MediaHub(
              id: 'h1',
              title: 'Dune Collection',
              type: 'movie',
              size: 1,
              items: [
                MediaItem(
                  id: 'dune_1',
                  backend: MediaBackend.jellyfin,
                  kind: MediaKind.movie,
                  title: 'Dune',
                  serverId: 'server_1',
                ),
              ],
            ),
          ],
        );
        await pumpPhoneDetail(tester, client, movie, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);
        await tester.pump(const Duration(milliseconds: 100));

        double top(String text) => tester.getTopLeft(find.text(text)).dy;
        expect(top(t.discover.cast), lessThan(top('Dune Collection')));
        expect(top('Dune Collection'), lessThan(top(t.discover.reviews)));
        expect(top(t.discover.reviews), lessThan(top(t.discover.extras)));

        // A keyboard walks the page in the order it shows.
        String? focused() => FocusManager.instance.primaryFocus?.debugLabel;
        tester
            .widget<Focus>(
              find.byWidgetPredicate((w) => w is Focus && (w.focusNode?.debugLabel ?? '').contains('cast')).first,
            )
            .focusNode!
            .requestFocus();
        await tester.pump();
        final cast = focused();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        final related = focused();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        final extras = focused();
        expect({cast, related, extras}, hasLength(3), reason: '$cast, $related, $extras');
        expect(extras, contains('extras'));
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(focused(), related);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(focused(), cast);
      });

      testWidgets('cast, reviews and extras follow the D-01 order', (tester) async {
        final movie =
            MediaItem(
              id: 'movie_header',
              backend: MediaBackend.jellyfin,
              kind: MediaKind.movie,
              title: 'Dune: Part Two',
              serverId: 'server_1',
              serverName: 'Server',
              roles: const [MediaRole(tag: 'Roger Actor', role: 'Hero')],
            ).copyWith(
              reviews: const [MediaReview(author: 'Mike Clark', text: 'Just another retread.', source: 'USA Today')],
            );
        final trailer = MediaItem(
          id: 'trailer_1',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.clip,
          title: 'Trailer',
          raw: const {'ExtraType': 'Trailer'},
        );
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {}, extras: [trailer]);

        await pumpPhoneDetail(tester, client, movie, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        double top(String text) => tester.getTopLeft(find.text(text)).dy;
        expect(top(t.discover.cast), lessThan(top(t.discover.reviews)));
        expect(top(t.discover.reviews), lessThan(top(t.discover.extras)));
        expect(find.text('Mike Clark'), findsOneWidget);
      });

      testWidgets('a series shows four actions, no download', (tester) async {
        final show = buildShow();
        final season1 = buildSeason(show, 1);
        final trailer = MediaItem(
          id: 'trailer_show',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.clip,
          title: 'Trailer',
          raw: const {'ExtraType': 'Trailer'},
        );
        final client = _FakeMediaServerClient(
          show: show,
          childrenByParent: {
            show.id: [season1],
            season1.id: [buildEpisode(show, season1, 1)],
          },
          extras: [trailer],
        );

        await pumpPhoneDetail(
          tester,
          client,
          show,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          withWatchlist: true,
        );

        expect(actionKeys(tester), [
          'media-detail.action.watchlist',
          'media-detail.action.trailer',
          'media-detail.action.watched',
          'media-detail.action.more',
        ]);
      });

      testWidgets('offline (Review Focus 5): no rate action, play stays', (tester) async {
        final movie = buildMovie();
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

        await pumpPhoneDetail(
          tester,
          client,
          movie,
          viewSize: phoneViewSize,
          devicePixelRatio: phoneDevicePixelRatio,
          withWatchlist: true,
          isOffline: true,
        );

        expect(find.byKey(const Key('media-detail.play')), findsOneWidget);
        expect(find.byKey(const Key('media-detail.action.rate')), findsNothing);
        expect(find.byKey(const Key('media-detail.action.watched')), findsOneWidget);
      });

      testWidgets('Meer opens the context menu with Share', (tester) async {
        final movie = buildMovie();
        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});

        await pumpPhoneDetail(tester, client, movie, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        final more = find.byKey(const Key('media-detail.action.more'));
        await tester.ensureVisible(more);
        await tester.pump();
        await tester.tap(more);
        await tester.pumpAndSettle();

        expect(find.text(t.common.share), findsOneWidget);
      });

      testWidgets('a series shows its description and the information around it on the page (DEC-131)', (tester) async {
        final show = MediaItem(
          id: 'show_info',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.show,
          title: 'The Show',
          year: 2022,
          childCount: 2,
          leafCount: 4,
          viewedLeafCount: 1,
          summary: 'Mark leidt een team dat hun werkherinneringen chirurgisch heeft laten scheiden.',
          genres: const ['Drama', 'Mysterie'],
          studio: 'Apple TV+',
          directors: const ['Ben Stiller'],
          roles: const [
            MediaRole(tag: 'Adam Scott', role: 'Mark'),
            MediaRole(tag: 'Britt Lower', role: 'Helly'),
          ],
          serverId: 'server_1',
          serverName: 'Server',
        );
        final season1 = buildSeason(show, 1);
        final client = _FakeMediaServerClient(
          show: show,
          childrenByParent: {
            show.id: [season1],
            season1.id: [buildEpisode(show, season1, 1)],
          },
        );

        await pumpPhoneDetail(tester, client, show, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        // Nothing sits behind a tab: description, genres (in the meta line), cast, director,
        // studio and the seasons chip are on the page as it opens.
        expect(find.byType(TabBar), findsNothing);
        expect(find.textContaining('werkherinneringen'), findsOneWidget);
        expect(find.text('Drama, Mysterie'), findsOneWidget);
        expect(find.text('Drama · Mysterie'), findsNothing);
        expect(find.textContaining('Adam Scott, Britt Lower'), findsOneWidget);
        expect(find.textContaining('Ben Stiller'), findsOneWidget);
        expect(find.textContaining('Apple TV+'), findsOneWidget);
        expect(find.text('2 seasons'), findsOneWidget);
        // Rating lives in Meer (I2), not in the row and not as a chip in the tags.
        expect(find.text('Rate'), findsNothing);
      });

      testWidgets('NL: the seasons rail reads 1 seizoen and no tab labels are left (DEC-131, DEC-140)', (tester) async {
        // nl is a deferred library (slang lazy loading): loading it for real
        // needs the real event loop, not testWidgets' fake-async zone.
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));

        final show = buildShow();
        final season1 = buildSeason(show, 1);
        final client = _FakeMediaServerClient(
          show: show,
          childrenByParent: {
            show.id: [season1],
            season1.id: [buildEpisode(show, season1, 1)],
          },
        );

        await pumpPhoneDetail(tester, client, show, viewSize: phoneViewSize, devicePixelRatio: phoneDevicePixelRatio);

        expect(find.byType(TabBar), findsNothing);
        expect(find.text('1 seizoen'), findsOneWidget);
        expect(find.text('Vergelijkbaar'), findsNothing);
        expect(find.text('Details'), findsNothing);
      });
    });
  });

  group('metadata loading is escapable', () {
    // The loading state used to be a PopScope(canPop: false) with an empty
    // callback around a Focus with no node and no focusable child — no back
    // key, no button, nothing. On a hanging network that stranded the user
    // until the (formerly 120s) receive timeout expired.
    testWidgets('a hanging metadata fetch still offers a way back', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final movie = MediaItem(
        id: 'movie_1',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.movie,
        title: 'Stuck Movie',
        serverId: 'server_1',
        serverName: 'Server',
      );
      final client = _HangingMetadataClient();
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      var popped = false;
      await tester.pumpWidget(
        TranslationProvider(
          child: ChangeNotifierProvider<MultiServerProvider>.value(
            value: provider,
            child: MaterialApp(
              builder: withNoticeLayer(),
              theme: monoTheme(dark: true),
              home: Navigator(
                onDidRemovePage: (_) => popped = true,
                pages: [
                  MaterialPage<void>(
                    child: withProfileNavigationScope(child: MediaDetailScreen(metadata: movie)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Still loading — and the escape hatch is present and focusable.
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      final cancel = find.text(t.common.cancel);
      expect(cancel, findsOneWidget);

      await tester.tap(cancel);
      await tester.pump();
      expect(popped, isTrue);

      // Let the abandoned request's timeout timer expire.
      await tester.pump(const Duration(seconds: 30));
    });
  });

  // F19/A14 (hoofdstuk 21.7): a detail load that genuinely fails — not
  // hangs — must offer "Andere bron kiezen" explicitly when the group has
  // another usable source, through the exact hoofdstuk 15 picker callback.
  group('F19/A14: detail load failure offers an alternative source', () {
    UnifiedMediaRouteContext routeContext({required List<String> sourceKeys, required String sourceKey}) =>
        UnifiedMediaRouteContext(
          groupId: 'g1',
          identity: CanonicalMediaIdentity.movie(title: 'Sintel', year: 2010),
          sourceKey: sourceKey,
          availableSourceKeys: sourceKeys,
          coverage: SourceCoverageState.complete(sourceKeys.toSet()),
          intent: UnifiedActivationIntent.details,
        );

    MediaItem sintel() => MediaItem(
      id: 'movie_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: 'Sintel',
      serverId: 'server_1',
      serverName: 'Server',
    );

    /// Wraps [child] the way `TvRootShell` wraps every pushed detail route in
    /// production: `InputModeTracker` + `OverlaySheetHost` above it. Without
    /// this, `showAdaptive` falls back to a plain `showModalBottomSheet`,
    /// which constrains this TV-styled panel to a width/height no real TV
    /// route would ever hand it.
    Widget harness(MultiServerProvider provider, Widget child) => TranslationProvider(
      child: ChangeNotifierProvider<MultiServerProvider>.value(
        value: provider,
        child: MaterialApp(
          builder: withNoticeLayer(),
          theme: monoTheme(dark: true),
          home: InputModeTracker(
            child: OverlaySheetHost(child: withProfileNavigationScope(child: child)),
          ),
        ),
      ),
    );

    testWidgets('a failed fetch with an alternative source shows the explicit offer', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final movie = sintel();
      final client = _ThrowingMetadataClient();
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      var chooseAnotherCalled = false;
      await tester.pumpWidget(
        harness(
          provider,
          MediaDetailScreen(
            metadata: movie,
            unifiedRouteContext: routeContext(
              sourceKeys: ['server_1:movie_1', 'server_2:movie_1'],
              sourceKey: 'server_1:movie_1',
            ),
            onChangeSource: (_, _, {pageFailed = false}) async {
              chooseAnotherCalled = true;
              return null;
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(find.text(t.sourcePicker.detailLoadFailedTitle), findsOneWidget);
      final chooseAnother = find.text(t.sourcePicker.chooseAnotherSource);
      expect(chooseAnother, findsOneWidget);

      await _activateByLabel(tester, t.sourcePicker.chooseAnotherSource);

      expect(chooseAnotherCalled, isTrue);
    });

    testWidgets('closing the offer leaves the page usable, not a dead end', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final movie = sintel();
      final client = _ThrowingMetadataClient();
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        harness(
          provider,
          MediaDetailScreen(
            metadata: movie,
            unifiedRouteContext: routeContext(
              sourceKeys: ['server_1:movie_1', 'server_2:movie_1'],
              sourceKey: 'server_1:movie_1',
            ),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      await _activateByLabel(tester, t.common.close);

      // No silent failover happened: the same (stale-fallback) metadata is
      // still what is on screen, not a swapped-in different source.
      expect(find.text('Sintel'), findsWidgets);
    });

    testWidgets('a failed fetch with no alternative source never opens the panel', (tester) async {
      // Hoofdstuk 21.7: "bestaande foutafhandeling" only, when there is
      // nothing to offer — this must not invent a picker that has nowhere
      // to send the user.
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final movie = sintel();
      final client = _ThrowingMetadataClient();
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      // No unifiedRouteContext, no onChangeSource — the plain, non-unified
      // entry point this screen has always had.
      await tester.pumpWidget(harness(provider, MediaDetailScreen(metadata: movie)));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text(t.sourcePicker.detailLoadFailedTitle), findsNothing);
    });

    testWidgets('a single-source route never opens the panel either', (tester) async {
      // onChangeSource is only ever non-null when hasAlternativeSources is
      // true (hoofdstuk 15's own gate), so this mirrors that: nothing to
      // switch to means nothing to offer, even with a route context present.
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final movie = sintel();
      final client = _ThrowingMetadataClient();
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        harness(
          provider,
          MediaDetailScreen(
            metadata: movie,
            unifiedRouteContext: routeContext(sourceKeys: ['server_1:movie_1'], sourceKey: 'server_1:movie_1'),
            // No onChangeSource passed — matches the production gate.
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text(t.sourcePicker.detailLoadFailedTitle), findsNothing);
    });

    testWidgets('a successful load never shows the failure panel', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final movie = sintel();
      final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        harness(
          provider,
          MediaDetailScreen(
            metadata: movie,
            unifiedRouteContext: routeContext(
              sourceKeys: ['server_1:movie_1', 'server_2:movie_1'],
              sourceKey: 'server_1:movie_1',
            ),
            onChangeSource: (_, _, {pageFailed = false}) async => null,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(find.text(t.sourcePicker.detailLoadFailedTitle), findsNothing);
    });
  });

  // D14 + the second half of F19/A14's seam: what actually happens when the
  // offer is taken. The tests above prove the offer appears and the callback
  // fires; nothing proved that taking it lands you on the other source.
  //
  // Driven through the real `activateUnifiedMediaGroup`, so `onChangeSource`
  // is the production closure (`_changeSourceFromDetail`) and not a stub.
  group('D14: switching source on an open series detail', () {
    MediaItem show(String serverId) => MediaItem(
      id: 'show_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.show,
      title: 'The Show',
      serverId: serverId,
      serverName: serverId,
    );

    MediaItem season(String serverId, int index) => MediaItem(
      id: 'season_$index',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.season,
      title: 'Season $index',
      index: index,
      leafCount: 1,
      parentId: 'show_1',
      serverId: serverId,
      serverName: serverId,
    );

    UnifiedMediaSource source(String serverId) =>
        UnifiedMediaSource.fromItem(show(serverId), availability: SourceAvailability.online);

    UnifiedMediaGroup group() {
      final sources = [source('server_1'), source('server_2')];
      return UnifiedMediaGroup(
        groupId: 'g1',
        identity: CanonicalMediaIdentity.show(title: 'The Show'),
        sources: sources,
        representativeSourceKey: sources.first.sourceKey,
        watchState: UnifiedWatchState(representativeSourceKey: sources.first.sourceKey),
      );
    }

    /// server_1 has one season, server_2 has two — so which source the page is
    /// reading from is visible on screen rather than inferred.
    _FakeMediaServerClient clientFor(String serverId, {required int seasons}) => _FakeMediaServerClient(
      id: serverId,
      name: serverId,
      show: show(serverId),
      childrenByParent: {
        'show_1': [for (var i = 1; i <= seasons; i++) season(serverId, i)],
      },
    );

    testWidgets('taking the offer keeps the page and moves only what Play starts', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(clientFor('server_1', seasons: 1))
        ..debugRegisterClientForTesting(clientFor('server_2', seasons: 2));
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      final observer = _RouteLog();
      final unified = group();

      await tester.pumpWidget(
        TranslationProvider(
          child: ChangeNotifierProvider<MultiServerProvider>.value(
            value: provider,
            child: MaterialApp(
              navigatorObservers: [observer],
              // The scope and the overlay host go *above* the navigator, not
              // inside `home`: the detail route is pushed on this navigator,
              // so anything it needs — `ProfileNavigationScope`, the sheet
              // host the picker opens into — has to be an ancestor of the
              // navigator rather than a sibling of the route it pushes.
              builder: withNoticeLayer(
                (context, child) => InputModeTracker(
                  child: OverlaySheetHost(child: withProfileNavigationScope(child: child!)),
                ),
              ),
              theme: monoTheme(dark: true),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FocusableWrapper(
                      semanticLabel: 'open',
                      onSelect: () => unawaited(
                        activateUnifiedMediaGroup(
                          context,
                          group: unified,
                          intent: UnifiedActivationIntent.details,
                          environment: buildUnifiedActivationEnvironment(
                            group: unified,
                            health: unifiedServerHealth(isOnline: (_) => true, authErrorServerIds: const {}),
                            catalogServerIds: const {'server_1', 'server_2'},
                            availabilityRevision: ValueNotifier<int>(0),
                          ),
                        ),
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Two online sources: the coordinator asks rather than guessing.
      await _activateByLabel(tester, 'open');
      await tester.pumpAndSettle();
      expect(find.text(t.sourcePicker.detailsTitle), findsOneWidget);

      await _activateByLabel(tester, 'server_1');
      await tester.pumpAndSettle();
      expect(
        find.text('server_1 · 2 sources'),
        findsOneWidget,
        reason: 'the page says which concrete source it is reading',
      );
      expect(find.text('Season 2'), findsNothing, reason: 'server_1 only has one season');

      final pushesBefore = observer.pushes;
      final popsBefore = observer.pops;

      // A remote reaches it from the action row: the row sends DOWN by hand.
      tester.widget<FocusableActionBar>(find.byType(FocusableActionBar)).onNavigateDown!();
      await tester.pump();
      expect(Focus.of(tester.element(find.text(t.sourcePicker.change))).hasPrimaryFocus, isTrue);

      // Hoofdstuk 15's always-visible "[ Wijzigen ]" chip.
      await _activateByLabel(tester, t.sourcePicker.change);
      await tester.pumpAndSettle();
      expect(find.text(t.sourcePicker.detailsTitle), findsOneWidget, reason: 'the same picker, in details mode');

      await _activateByLabel(tester, 'server_2');
      await tester.pumpAndSettle();

      expect(find.text('server_2 · 2 sources'), findsOneWidget, reason: 'the page says which source Play starts from');
      expect(find.text('Season 2'), findsNothing, reason: 'the seasons stay those of the main source');
      expect(observer.pops - popsBefore, 0, reason: 'one page: nothing was replaced');
      expect(observer.pushes - pushesBefore, 0);
      expect(
        Focus.of(tester.element(find.text(t.sourcePicker.change))).hasPrimaryFocus,
        isTrue,
        reason: 'focus comes back to the control that opened the picker',
      );

      await tester.runAsync(() async {
        expect(await SourcePreferenceStore.read(unified.identity), 'server_2:show_1');
      });
    });

    testWidgets('on a phone the same offer keeps the page and moves only what Play starts', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(false);
      await SettingsService.getInstance();
      // Wider than a phone: the test font makes the picker's button twice as wide.
      tester.view.physicalSize = const Size(1560, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      JellyfinApiCache.initialize(db);
      final downloadManager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
      );
      downloadManager.recoveryFuture = Future<void>.value();
      final downloads = DownloadProvider.forTesting(downloadManager: downloadManager, database: db);
      await downloads.ensureInitialized();
      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(clientFor('server_1', seasons: 1))
        ..debugRegisterClientForTesting(clientFor('server_2', seasons: 2));
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      final watchState = WatchStateStore();
      final offlineSync = OfflineWatchSyncService(database: db, serverManager: manager);
      addTearDown(() async {
        watchState.dispose();
        offlineSync.dispose();
        downloads.dispose();
        downloadManager.dispose();
        provider.dispose();
        await db.close();
      });

      final observer = _RouteLog();
      final unified = group();

      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
              ChangeNotifierProvider<DownloadProvider>.value(value: downloads),
              ChangeNotifierProvider<WatchStateStore>.value(value: watchState),
              ChangeNotifierProvider<OfflineWatchSyncService>.value(value: offlineSync),
            ],
            child: MaterialApp(
              navigatorObservers: [observer],
              builder: withNoticeLayer(
                (context, child) => OverlaySheetHost(child: withProfileNavigationScope(child: child!)),
              ),
              theme: monoTheme(dark: true),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () => unawaited(
                        openMobileMediaGroup(
                          context,
                          group: unified,
                          intent: UnifiedActivationIntent.details,
                          availabilityFor: (_) => SourceAvailability.online,
                        ),
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('server_1').last);
      await tester.pumpAndSettle();
      expect(find.text('server_1 · 2 sources'), findsOneWidget, reason: 'the row says which source the page reads');

      final pushesBefore = observer.pushes;
      final popsBefore = observer.pops;

      await tester.ensureVisible(find.text('server_1 · 2 sources'));
      await tester.tap(find.text('server_1 · 2 sources'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('server_2').last);
      await tester.pumpAndSettle();

      expect(find.text('server_2 · 2 sources'), findsOneWidget, reason: 'the row says which source Play starts from');
      expect(find.text('Season 2'), findsNothing, reason: 'the seasons stay those of the main source');
      expect(observer.pops - popsBefore, 0, reason: 'one page: nothing was replaced');
      expect(observer.pushes - pushesBefore, 0);
    });

    testWidgets('a first choice of another source already keeps the main page', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(clientFor('server_1', seasons: 1))
        ..debugRegisterClientForTesting(clientFor('server_2', seasons: 2));
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);
      // As a catalog page hands it over: nobody has checked these servers yet.
      final served = [UnifiedMediaSource.fromItem(show('server_1')), UnifiedMediaSource.fromItem(show('server_2'))];
      final unified = UnifiedMediaGroup(
        groupId: 'g1',
        identity: CanonicalMediaIdentity.show(title: 'The Show'),
        sources: served,
        representativeSourceKey: served.first.sourceKey,
        watchState: UnifiedWatchState(representativeSourceKey: served.first.sourceKey),
      );

      await tester.pumpWidget(
        TranslationProvider(
          child: ChangeNotifierProvider<MultiServerProvider>.value(
            value: provider,
            child: MaterialApp(
              builder: withNoticeLayer(
                (context, child) => InputModeTracker(
                  child: OverlaySheetHost(child: withProfileNavigationScope(child: child!)),
                ),
              ),
              theme: monoTheme(dark: true),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FocusableWrapper(
                      semanticLabel: 'open',
                      onSelect: () => unawaited(
                        activateUnifiedMediaGroup(
                          context,
                          group: unified,
                          intent: UnifiedActivationIntent.details,
                          environment: buildUnifiedActivationEnvironment(
                            group: unified,
                            health: unifiedServerHealth(isOnline: (_) => true, authErrorServerIds: const {}),
                            catalogServerIds: const {'server_1', 'server_2'},
                            availabilityRevision: ValueNotifier<int>(0),
                          ),
                        ),
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await _activateByLabel(tester, 'open');
      await tester.pumpAndSettle();
      await _activateByLabel(tester, 'server_2');
      await tester.pumpAndSettle();

      expect(find.text('server_2 · 2 sources'), findsOneWidget);
      expect(find.text('Season 2'), findsNothing, reason: 'the page is the main source, whichever one plays');
    });

    testWidgets('a switch after a play starts at the last position, not the one the group was built with', (
      tester,
    ) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      MediaItem film(String server, {int? viewOffsetMs}) => MediaItem(
        id: 'film',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.movie,
        title: 'Sintel',
        serverId: server,
        serverName: server,
        durationMs: 7200000,
        viewOffsetMs: viewOffsetMs,
        lastViewedAt: viewOffsetMs == null ? null : 1000,
      );
      final held = film('server_1', viewOffsetMs: 2400000);
      final sources = [
        UnifiedMediaSource.fromItem(held, availability: SourceAvailability.online),
        UnifiedMediaSource.fromItem(film('server_2'), availability: SourceAvailability.online),
      ];
      final unified = UnifiedMediaGroup(
        groupId: 'g1',
        identity: CanonicalMediaIdentity.movie(title: 'Sintel', year: 2010),
        sources: sources,
        representativeSourceKey: sources.first.sourceKey,
        watchState: selectRepresentativeWatchState({for (final s in sources) s.sourceKey: s.item}),
      );
      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(
          _FakeMediaServerClient(id: 'server_1', name: 'server_1', show: held, childrenByParent: const {}),
        )
        ..debugRegisterClientForTesting(
          _FakeMediaServerClient(id: 'server_2', name: 'server_2', show: film('server_2'), childrenByParent: const {}),
        );
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);
      final store = WatchStateStore();
      addTearDown(store.dispose);

      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<MultiServerProvider>.value(value: provider),
              ChangeNotifierProvider<WatchStateStore>.value(value: store),
            ],
            child: MaterialApp(
              builder: withNoticeLayer(
                (context, child) => InputModeTracker(
                  child: OverlaySheetHost(child: withProfileNavigationScope(child: child!)),
                ),
              ),
              theme: monoTheme(dark: true),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FocusableWrapper(
                      semanticLabel: 'open',
                      onSelect: () => unawaited(
                        activateUnifiedMediaGroup(
                          context,
                          group: unified,
                          intent: UnifiedActivationIntent.details,
                          environment: buildUnifiedActivationEnvironment(
                            group: unified,
                            health: unifiedServerHealth(isOnline: (_) => true, authErrorServerIds: const {}),
                            catalogServerIds: const {'server_1', 'server_2'},
                            availabilityRevision: ValueNotifier<int>(0),
                          ),
                        ),
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await _activateByLabel(tester, 'open');
      await tester.pumpAndSettle();
      WatchStateNotifier().notifyProgress(item: held, viewOffset: 2700000, duration: 7200000, isFinal: true);
      await tester.pumpAndSettle();
      await _activateByLabel(tester, 'server_1');
      await tester.pumpAndSettle();

      final initial = tester.widget<MediaDetailScreen>(find.byType(MediaDetailScreen));
      expect(initial.metadata.viewOffsetMs, 2700000);
      expect(initial.unifiedRouteContext?.titleSources.first.item.viewOffsetMs, 2700000);

      // What a play on this page reported on its way out.
      WatchStateNotifier().notifyProgress(item: held, viewOffset: 3000000, duration: 7200000, isFinal: true);
      await tester.pump();

      await _activateByLabel(tester, t.sourcePicker.change);
      await tester.pumpAndSettle();
      await _activateByLabel(tester, 'server_2');
      await tester.pumpAndSettle();

      final route = tester.widget<UnifiedTitleScope>(find.byType(UnifiedTitleScope)).title?.routeContext;
      expect(route?.sourceKey, 'server_2:film');
      expect(route?.carriedResume, const Duration(milliseconds: 3000000));
    });

    testWidgets('a deleted copy does not come back with the next switch', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(clientFor('server_1', seasons: 1))
        ..debugRegisterClientForTesting(clientFor('server_2', seasons: 1))
        ..debugRegisterClientForTesting(clientFor('server_3', seasons: 1));
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);
      final sources = [source('server_1'), source('server_2'), source('server_3')];
      final unified = UnifiedMediaGroup(
        groupId: 'g1',
        identity: CanonicalMediaIdentity.show(title: 'The Show'),
        sources: sources,
        representativeSourceKey: sources.first.sourceKey,
        watchState: UnifiedWatchState(representativeSourceKey: sources.first.sourceKey),
      );

      await tester.pumpWidget(
        TranslationProvider(
          child: ChangeNotifierProvider<MultiServerProvider>.value(
            value: provider,
            child: MaterialApp(
              builder: withNoticeLayer(
                (context, child) => InputModeTracker(
                  child: OverlaySheetHost(child: withProfileNavigationScope(child: child!)),
                ),
              ),
              theme: monoTheme(dark: true),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FocusableWrapper(
                      semanticLabel: 'open',
                      onSelect: () => unawaited(
                        activateUnifiedMediaGroup(
                          context,
                          group: unified,
                          intent: UnifiedActivationIntent.details,
                          environment: buildUnifiedActivationEnvironment(
                            group: unified,
                            health: unifiedServerHealth(isOnline: (_) => true, authErrorServerIds: const {}),
                            catalogServerIds: const {'server_1', 'server_2', 'server_3'},
                            availabilityRevision: ValueNotifier<int>(0),
                          ),
                        ),
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await _activateByLabel(tester, 'open');
      await tester.pumpAndSettle();
      await _activateByLabel(tester, 'server_2');
      await tester.pumpAndSettle();

      DeletionNotifier().notifyDeletedItem(item: show('server_2'));
      await tester.pump();
      await tester.pumpAndSettle();

      await _activateByLabel(tester, t.sourcePicker.change);
      await tester.pumpAndSettle();
      expect(find.text('server_2'), findsNothing, reason: 'no longer a choice');
      await _activateByLabel(tester, 'server_3');
      await tester.pumpAndSettle();

      final route = tester.widget<UnifiedTitleScope>(find.byType(UnifiedTitleScope)).title?.routeContext;
      expect(route?.sourceKey, 'server_3:show_1');
      expect(route?.availableSourceKeys, unorderedEquals(['server_1:show_1', 'server_3:show_1']));
      expect(route?.titleSources.map((s) => s.sourceKey), isNot(contains('server_2:show_1')));
    });

    testWidgets('F19/A14: the failure panel is the other door to the same switch', (tester) async {
      // The tests in the group above stop where the callback fires. This one
      // takes the offer: the whole chapter-21.7 flow, end to end, through the
      // production closure — failed load → "Andere bron kiezen" → the picker
      // → the alternative source's detail page.
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(_ThrowingMetadataClient())
        ..debugRegisterClientForTesting(clientFor('server_2', seasons: 2));
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      final observer = _RouteLog();
      final unified = group();

      await tester.pumpWidget(
        TranslationProvider(
          child: ChangeNotifierProvider<MultiServerProvider>.value(
            value: provider,
            child: MaterialApp(
              navigatorObservers: [observer],
              builder: withNoticeLayer(
                (context, child) => InputModeTracker(
                  child: OverlaySheetHost(child: withProfileNavigationScope(child: child!)),
                ),
              ),
              theme: monoTheme(dark: true),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FocusableWrapper(
                      semanticLabel: 'open',
                      onSelect: () => unawaited(
                        activateUnifiedMediaGroup(
                          context,
                          group: unified,
                          intent: UnifiedActivationIntent.details,
                          environment: buildUnifiedActivationEnvironment(
                            group: unified,
                            health: unifiedServerHealth(isOnline: (_) => true, authErrorServerIds: const {}),
                            catalogServerIds: const {'server_1', 'server_2'},
                            availabilityRevision: ValueNotifier<int>(0),
                          ),
                        ),
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await _activateByLabel(tester, 'open');
      await tester.pumpAndSettle();
      await _activateByLabel(tester, 'server_1');
      await tester.pumpAndSettle();
      // The panel itself opens from a post-frame callback once the failed load
      // has settled, which pumpAndSettle above does not wait for.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text(t.sourcePicker.detailLoadFailedTitle), findsOneWidget);

      await _activateByLabel(tester, t.sourcePicker.chooseAnotherSource);
      await tester.pumpAndSettle();
      expect(find.text(t.sourcePicker.detailsTitle), findsOneWidget, reason: 'the offer opens the real picker');

      await _activateByLabel(tester, 'server_2');
      await tester.pumpAndSettle();

      expect(
        find.text('server_2 · 2 sources'),
        findsOneWidget,
        reason: 'taking the offer actually lands on the alternative source',
      );
      expect(
        find.text(t.sourcePicker.detailLoadFailedTitle),
        findsNothing,
        reason: 'and the failed page is gone rather than stacked behind the good one',
      );
    });

    testWidgets('re-picking the source already open changes nothing at all', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final manager = MultiServerManager()
        ..debugRegisterClientForTesting(clientFor('server_1', seasons: 1))
        ..debugRegisterClientForTesting(clientFor('server_2', seasons: 2));
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      final observer = _RouteLog();
      final unified = group();

      await tester.pumpWidget(
        TranslationProvider(
          child: ChangeNotifierProvider<MultiServerProvider>.value(
            value: provider,
            child: MaterialApp(
              navigatorObservers: [observer],
              // The scope and the overlay host go *above* the navigator, not
              // inside `home`: the detail route is pushed on this navigator,
              // so anything it needs — `ProfileNavigationScope`, the sheet
              // host the picker opens into — has to be an ancestor of the
              // navigator rather than a sibling of the route it pushes.
              builder: withNoticeLayer(
                (context, child) => InputModeTracker(
                  child: OverlaySheetHost(child: withProfileNavigationScope(child: child!)),
                ),
              ),
              theme: monoTheme(dark: true),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FocusableWrapper(
                      semanticLabel: 'open',
                      onSelect: () => unawaited(
                        activateUnifiedMediaGroup(
                          context,
                          group: unified,
                          intent: UnifiedActivationIntent.details,
                          environment: buildUnifiedActivationEnvironment(
                            group: unified,
                            health: unifiedServerHealth(isOnline: (_) => true, authErrorServerIds: const {}),
                            catalogServerIds: const {'server_1', 'server_2'},
                            availabilityRevision: ValueNotifier<int>(0),
                          ),
                        ),
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await _activateByLabel(tester, 'open');
      await tester.pumpAndSettle();
      await _activateByLabel(tester, 'server_1');
      await tester.pumpAndSettle();

      final pushesBefore = observer.pushes;
      final popsBefore = observer.pops;

      await _activateByLabel(tester, t.sourcePicker.change);
      await tester.pumpAndSettle();
      await _activateByLabel(tester, 'server_1');
      await tester.pumpAndSettle();

      expect(
        observer.pops - popsBefore,
        0,
        reason: 'picking the source already open must not replace the route with an identical one',
      );
      expect(observer.pushes - pushesBefore, 0);
      expect(find.text('server_1 · 2 sources'), findsOneWidget);
    });
  });

  group('back/menu suppression after a child route pops', () {
    // Non-AppleTV only: handleBackKeyAction's AppleTV branch fires onBack on
    // KeyDownEvent and swallows every KeyUpEvent unconditionally regardless
    // of origin (see its own doc comment and BackKeySuppressorObserver's),
    // so the orphaned-KeyUp race these tests exercise cannot happen there —
    // this suite runs as "phone", matching pumpPhoneDetail's pattern.
    MediaItem buildMovie() => MediaItem(
      id: 'movie_1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: 'Back Suppression Movie',
    );

    Future<NavigatorState> pumpDetailUnderPushableRoot(
      WidgetTester tester, {
      required MediaItem movie,
      required RouteObserver<PageRoute<dynamic>> routeObserver,
      required NavigatorObserver popObserver,
    }) async {
      TvDetectionService.debugSetAppleTVOverride(false);
      await SettingsService.getInstance();

      // The phone/non-TV build reaches a Consumer<DownloadProvider> that the
      // TV build (this file's other, default-AppleTV tests) never does —
      // pumpPhoneDetail's own provider stack, trimmed to what a plain movie
      // with no serverId needs.
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      JellyfinApiCache.initialize(db);
      final downloadManager = DownloadManagerService(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
      );
      downloadManager.recoveryFuture = Future<void>.value();
      final downloadProvider = DownloadProvider.forTesting(downloadManager: downloadManager, database: db);
      await downloadProvider.ensureInitialized();
      final manager = MultiServerManager();
      final multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      final watchStateStore = WatchStateStore();
      addTearDown(() async {
        watchStateStore.dispose();
        downloadProvider.dispose();
        downloadManager.dispose();
        multiServerProvider.dispose();
        await db.close();
      });

      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<MultiServerProvider>.value(value: multiServerProvider),
              ChangeNotifierProvider<DownloadProvider>.value(value: downloadProvider),
              ChangeNotifierProvider<WatchStateStore>.value(value: watchStateStore),
            ],
            // BackKeyPressTracker only learns a back key is physically down
            // through InputModeTracker's global HardwareKeyboard handler — the
            // same wiring production has above MaterialApp in main.dart.
            // Without it here, tester.sendKeyDownEvent/sendKeyUpEvent would
            // still reach Focus.onKeyEvent handlers via the focus tree, but
            // the tracker these tests are exercising would never move off its
            // initial state.
            child: InputModeTracker(
              child: MaterialApp(
                builder: withNoticeLayer(),
                theme: monoTheme(dark: true),
                navigatorObservers: [routeObserver, popObserver],
                home: const Scaffold(body: Center(child: Text('root'))),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'detail'),
            builder: (_) => withProfileNavigationScope(
              routeObserver: routeObserver,
              child: MediaDetailScreen(metadata: movie),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // A plain movie has no initial-focus target on phone layout
      // (_scheduleInitialMobileDetailFocus only ever targets a show's season
      // tabs or episode rows), so nothing holds focus here otherwise —
      // dispatched key events would have nowhere to bubble from and
      // Focus(onKeyEvent: _handleMediaDetailBackKey) would never see them.
      // The root screen behind media-detail has its own Scaffold too, so this
      // must resolve against media-detail's specifically, not the first match.
      final detailScaffold = find.descendant(of: find.byType(MediaDetailScreen), matching: find.byType(Scaffold));
      Focus.of(tester.element(detailScaffold)).requestFocus();
      await tester.pump();

      return navigator;
    }

    testWidgets('a stray KeyUp from the press that closed the player does not also pop media-detail', (tester) async {
      addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
      final routeObserver = RouteObserver<PageRoute<dynamic>>();
      final popObserver = _RecordingPopObserver();
      final navigator = await pumpDetailUnderPushableRoot(
        tester,
        movie: buildMovie(),
        routeObserver: routeObserver,
        popObserver: popObserver,
      );

      // findsWidgets, not findsOneWidget: the northstar mobile layout
      // (I6, mobile_detail_view.dart) repeats the title in the compact app
      // bar and the body headline, both real on phone layout.
      expect(find.text('Back Suppression Movie'), findsWidgets);

      // Stand-in for the video player, pushed on top of media-detail.
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'player'),
            builder: (_) => const SizedBox(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // The press that is about to close the player is still physically
      // down at the moment of pop (its KeyUp hasn't been dispatched yet) —
      // InputModeTracker records that globally, same as it would for the
      // real KeyDownEvent that triggered this pop.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      expect(BackKeyPressTracker.isBackKeyDown, isTrue);
      navigator.pop();
      // One pump: enough for the pop's own transition (and focus returning
      // to media-detail) to settle, but not enough for didPopNext's window
      // to clear — that needs a *second* addPostFrameCallback, chained from
      // inside the one this first pump runs.
      await tester.pump();

      // That same press's KeyUp now arrives on the newly-visible media-detail
      // screen, orphaned. It must not be treated as a fresh back press.
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(popObserver.popped, ['player']);
      expect(find.text('Back Suppression Movie'), findsWidgets);
    });

    testWidgets('a fresh Menu press right after an automatic player return pops media-detail immediately', (
      tester,
    ) async {
      addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
      final routeObserver = RouteObserver<PageRoute<dynamic>>();
      final popObserver = _RecordingPopObserver();
      final navigator = await pumpDetailUnderPushableRoot(
        tester,
        movie: buildMovie(),
        routeObserver: routeObserver,
        popObserver: popObserver,
      );

      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'player'),
            builder: (_) => const SizedBox(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Playback reaches its own end and pops itself — no back key involved,
      // so nothing should arm any suppression at all.
      expect(BackKeyPressTracker.isBackKeyDown, isFalse);
      navigator.pop();
      await tester.pump();
      await tester.pump();

      expect(popObserver.popped, ['player']);
      expect(find.text('Back Suppression Movie'), findsWidgets);

      // The user's own, brand-new Menu press right after landing back on the
      // detail screen must work on the first try, not be eaten by leftover
      // suppression from the automatic return above.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();

      expect(popObserver.popped, ['player', 'detail']);
      expect(find.text('Back Suppression Movie'), findsNothing);
    });
  });

  group('watchlist action button', () {
    testWidgets('flips to Remove on the store, without asking the sources again', (tester) async {
      await SettingsService.getInstance();
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      final source = _CountingWatchlistSource();
      final watchlistProvider = WatchlistProvider(
        snapshots: WatchlistSnapshotStore(cache: PlexApiCache.instance),
        repository: WatchlistRepository(sources: [source]),
      );
      final watchlistStore = WatchlistStore();
      final manager = MultiServerManager();
      final multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
      final watchStateStore = WatchStateStore();
      addTearDown(() async {
        watchStateStore.dispose();
        multiServerProvider.dispose();
        manager.dispose();
        watchlistStore.dispose();
        watchlistProvider.dispose();
        await db.close();
      });

      // Load through runAsync: the snapshot store talks to real sqlite, which
      // the test binding's fake async never advances. After this the screen's
      // own ensureLoaded is a no-op, so the fetch count below stays readable.
      await tester.runAsync(() => watchlistProvider.load());
      expect(source.fetches, 1);

      final movie = MediaItem(
        id: 'movie_1',
        backend: MediaBackend.plex,
        kind: MediaKind.movie,
        title: 'Sintel',
        guid: 'plex://movie/abc',
        serverId: 'server_1',
      );

      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<MultiServerProvider>.value(value: multiServerProvider),
              ChangeNotifierProvider<WatchStateStore>.value(value: watchStateStore),
              ChangeNotifierProvider<WatchlistProvider>.value(value: watchlistProvider),
              ChangeNotifierProvider<WatchlistStore>.value(value: watchlistStore),
            ],
            child: MaterialApp(
              builder: withNoticeLayer(),
              theme: monoTheme(dark: true),
              home: withProfileNavigationScope(child: MediaDetailScreen(metadata: movie)),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byIcon(Symbols.bookmark_add_rounded), findsOneWidget);
      expect(find.byIcon(Symbols.bookmark_remove_rounded), findsNothing);

      await tester.tap(find.byIcon(Symbols.bookmark_add_rounded));
      await tester.pump();
      await tester.pump();

      expect(source.added, hasLength(1));
      expect(find.byIcon(Symbols.bookmark_remove_rounded), findsOneWidget);
      expect(find.byIcon(Symbols.bookmark_add_rounded), findsNothing);
      // The icon turned over on the optimistic patch; nothing was re-read.
      expect(source.fetches, 1);
    });
  });

  group('DET2: the info band survives a rail reservation taller than the active hub', () {
    const longSummary =
        'A lonely young woman helps and befriends a dragon, whom she calls Scales. '
        'But when he is kidnapped by an adult dragon, she decides to embark on a dangerous quest '
        'that takes her across the ashen plains and into the mountain caves where the old dragons '
        'still sleep, unaware that the journey is about to change everything she thought she knew.';

    List<MediaRole> castRoles(int count) => [
      for (var i = 0; i < count; i++) MediaRole(id: 'actor_$i', tag: 'Actor $i', role: 'Character $i'),
    ];

    List<MediaItem> extraItems(int count) => [
      for (var i = 0; i < count; i++)
        MediaItem(id: 'extra_$i', backend: MediaBackend.jellyfin, kind: MediaKind.clip, title: 'Extra $i'),
    ];

    Rect rectOfFocusLabel(WidgetTester tester, String label) {
      for (final element in tester.allElements) {
        final widget = element.widget;
        if (widget is Focus && widget.focusNode?.debugLabel == label) {
          return tester.getRect(find.byElementPredicate((e) => e == element));
        }
      }
      throw StateError('No Focus with debugLabel "$label" found');
    }

    Future<void> pumpNestedDetail(
      WidgetTester tester,
      MediaItem metadata,
      MultiServerProvider provider, {
      required Size panelSize,
      required Size nestedBoxSize,
      double? shellTopInset,
    }) async {
      tester.view.physicalSize = panelSize;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await SettingsService.getInstance();

      await tester.pumpWidget(
        TranslationProvider(
          child: ChangeNotifierProvider<MultiServerProvider>.value(
            value: provider,
            child: MaterialApp(
              builder: withNoticeLayer(),
              theme: monoTheme(dark: true),
              home: withProfileNavigationScope(
                child: TvDisplayMetrics(
                  size: panelSize,
                  child: TvNestedRouteScope(
                    dismiss: ([_]) {},
                    markResult: (_) {},
                    child: MediaQuery(
                      data: MediaQueryData(
                        size: nestedBoxSize,
                        padding: EdgeInsets.only(top: shellTopInset ?? 0),
                      ),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox.fromSize(
                          size: nestedBoxSize,
                          // `TvShellSurface` is what tells the screen the shell
                          // owns its top edge (DEC-115); left out, the screen
                          // frames itself the way a standalone push does.
                          child: shellTopInset == null
                              ? MediaDetailScreen(metadata: metadata)
                              : TvShellSurface(child: MediaDetailScreen(metadata: metadata)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 200));
    }

    // Standalone measurement (step 3 of the DET2 audit): the reservation the
    // screen asks `TvBrowseRail` for is `estimateHeight`, which takes the
    // *max* height across every hub, not the currently active one — this is
    // deliberate (no relayout jitter switching hubs), but nothing then clamps
    // how much of that max a screen may spend against the foreground. Here a
    // wide-card Extras hub is taller than the Cast hub the screen actually
    // shows, so the reservation the screen budgets for is the Extras height
    // even while Cast is active.
    test('estimateHeight reserves for the tallest hub, not the active one', () async {
      await SettingsService.getInstance();
      const panelSize = Size(1038, 584);
      final density = SettingsService.instance.read(SettingsService.libraryDensity);
      const episodePosterMode = EpisodePosterMode.seriesPoster;
      final castHub = MediaHub(
        id: 'detail_actors',
        title: 'Cast',
        type: 'person',
        items: castRoles(8)
            .map((r) => MediaItem(id: r.id!, backend: MediaBackend.jellyfin, kind: MediaKind.unknown, title: r.tag))
            .toList(),
        size: 8,
      );
      final extrasHub = MediaHub(id: 'detail_extras', title: 'Extras', type: 'clip', items: extraItems(6), size: 6);

      double heightFor(List<MediaHub> hubs) => TvBrowseRailLayout.estimateHeight(
        size: panelSize,
        hubs: hubs,
        density: density,
        episodePosterMode: episodePosterMode,
        widePosterScaleForHub: (_) => 1.0,
      );

      final castOnly = heightFor([castHub]);
      final withExtrasActive = heightFor([castHub, extrasHub]);

      // Both calls describe the *same* screen state (Cast is the one on
      // screen in both), yet the reservation grows once a taller hub merely
      // exists alongside it — the mechanism DET2 blames, independent of the
      // scale/inset terms `_buildTvDetailScreen` adds on top.
      expect(
        withExtrasActive,
        greaterThan(castOnly),
        reason: 'the reservation should not grow from a hub that is not the one on screen',
      );
    });

    testWidgets('a movie with cast and extras keeps title, synopsis and the action row on screen', (tester) async {
      final movie = MediaItem(
        id: 'movie_det2',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.movie,
        title: 'A Very Long Motion Picture Title For Overflow Testing',
        summary: longSummary,
        genres: const ['Action', 'Adventure', 'Science Fiction'],
        roles: castRoles(8),
        year: 2024,
        durationMs: 128 * 60 * 1000,
        contentRating: 'PG-13',
        serverId: 'server_1',
        serverName: 'Server',
      );

      final client = _FakeMediaServerClient(show: movie, childrenByParent: const {}, extras: extraItems(6));
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      const panelSize = Size(1038, 584);
      await pumpNestedDetail(tester, movie, provider, panelSize: panelSize, nestedBoxSize: const Size(1038, 480));

      expect(tester.takeException(), isNull);

      // The mandatory floor (title, metadata, genres, the action row, the
      // source line) is what DET2 guarantees unconditionally. Before DET6
      // (Michel, 13 september, hardware) the synopsis specifically still
      // collapsed to nothing here — a person hub alone already needed most
      // of a 584-logical-px panel (see the standalone measurement above).
      // DET6 shrinks the active rail itself when the ideal two-line target
      // does not otherwise fit, and that is enough even on this adversarial
      // fixture to keep at least one line on screen.
      expect(find.text(movie.title!), findsWidgets);
      expect(find.text(movie.summary!), findsOneWidget, reason: 'DET6 should keep the synopsis, not the rail, whole');

      final playButtonRect = rectOfFocusLabel(tester, 'play_button');
      expect(playButtonRect.bottom, lessThanOrEqualTo(panelSize.height));
    });

    // DET6 coverage for the exact reproduction of Michel's hardware report
    // (13 september): a movie opened as a destination root (not nested — no
    // shell topband to subtract) lands its ideal two-line reservation exactly
    // on `_buildTvDetailForeground`'s own line-count boundary.
    // `_tvDetailIdealForegroundHeight` and the loop's `lines: 2` branch compute
    // the same real number — `minLogoHeight` — by construction, but via
    // different orderings of the same additions; on the tvOS simulator this
    // landed one came out a few ULPs below the other (device log:
    // `remainingForLogo=50.99999999999997` against `minLogoHeight=51.0`),
    // which the pre-`_tvDetailEpsilon` comparison rejected, dropping the
    // second line for no real reason. This widget test's own arithmetic
    // rounds the other way on this fixture — it passes with or without
    // `_tvDetailEpsilon` — so it is not itself the negative control for that
    // ULP-level collision (a fragile thing to pin to a specific Dart runtime
    // and font metrics); the on-device log above is. Kept anyway as coverage
    // for the destination-root + cast&extras shape, so a future change to
    // this boundary that removes headroom on this host runtime still fails
    // loudly here.
    testWidgets(
      'a movie with cast and extras opened as a destination root keeps two lines despite the exact-fit boundary',
      (tester) async {
        final movie = MediaItem(
          id: 'movie_det6',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'A Very Long Motion Picture Title For Overflow Testing',
          summary: longSummary,
          genres: const ['Action', 'Adventure', 'Science Fiction'],
          roles: castRoles(8),
          year: 2024,
          durationMs: 128 * 60 * 1000,
          contentRating: 'PG-13',
          serverId: 'server_1',
          serverName: 'Server',
        );

        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {}, extras: extraItems(6));
        final manager = MultiServerManager()..debugRegisterClientForTesting(client);
        final provider = MultiServerProvider(manager, DataAggregationService(manager));
        addTearDown(provider.dispose);

        const panelSize = Size(1038, 584);
        await pumpNestedDetail(tester, movie, provider, panelSize: panelSize, nestedBoxSize: panelSize);

        expect(tester.takeException(), isNull);

        final summaryFinder = find.text(movie.summary!);
        expect(summaryFinder, findsOneWidget);
        final summaryText = tester.widget<Text>(summaryFinder);
        expect(
          summaryText.maxLines,
          greaterThanOrEqualTo(2),
          reason: 'an exact-fit reservation should not lose a line to floating-point noise',
        );

        final playButtonRect = rectOfFocusLabel(tester, 'play_button');
        expect(playButtonRect.bottom, lessThanOrEqualTo(panelSize.height));
      },
    );

    // DET3 negative control. Under the shell the info band used to start
    // at 8% of the box on top of the band the bar already reserved, which on
    // House left the band 127 px against a 151 px floor. It has to start at
    // the top inset the shell publishes instead.
    testWidgets('under the shell the info band starts at the inset the shell publishes, not a second margin', (
      tester,
    ) async {
      final movie = MediaItem(
        id: 'movie_det3',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.season,
        title: 'A Moderate Motion Picture Title',
        summary: longSummary,
        genres: const ['Drama'],
        roles: castRoles(4),
        year: 2024,
        durationMs: 100 * 60 * 1000,
        serverId: 'server_1',
        serverName: 'Server',
      );
      final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      const panelSize = Size(1038, 584);
      const shellTopInset = 13.0;
      await pumpNestedDetail(
        tester,
        movie,
        provider,
        panelSize: panelSize,
        nestedBoxSize: panelSize,
        shellTopInset: shellTopInset,
      );
      expect(tester.takeException(), isNull);

      final band = tester
          .widgetList<Positioned>(find.byType(Positioned))
          .where((p) => p.right == TvDetailLayout.rightMargin * panelSize.height / 1080)
          .toList();
      expect(band, hasLength(1), reason: 'the info band is the one Positioned that ends on the page margin');
      expect(
        band.single.top,
        shellTopInset,
        reason: 'the shell owns the top edge; the 8% standalone margin (${panelSize.height * 0.08}) stacks on its band',
      );
    });

    testWidgets(
      'a movie opened as a destination root (full panel height) keeps title, two lines of synopsis and the action row',
      (tester) async {
        final movie = MediaItem(
          id: 'movie_det2_moderate',
          backend: MediaBackend.jellyfin,
          kind: MediaKind.movie,
          title: 'A Moderate Motion Picture Title',
          summary: longSummary,
          genres: const ['Drama'],
          roles: castRoles(4),
          year: 2024,
          durationMs: 100 * 60 * 1000,
          serverId: 'server_1',
          serverName: 'Server',
        );

        final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});
        final manager = MultiServerManager()..debugRegisterClientForTesting(client);
        final provider = MultiServerProvider(manager, DataAggregationService(manager));
        addTearDown(provider.dispose);

        // Unlike the two adversarial tests above (nested under a topnav band,
        // cast *and* extras both active-hub-tall), this is the same canonical
        // panel but mounted as a destination root: the full 584 logical px
        // are this screen's own content box, and only one hub (cast) is
        // active. Room enough that the fix does not even need to touch the
        // rail's own margins — proving the mandatory-floor mechanism is not
        // what starves the synopsis when there is genuinely space for it.
        const panelSize = Size(1038, 584);
        await pumpNestedDetail(tester, movie, provider, panelSize: panelSize, nestedBoxSize: panelSize);

        expect(tester.takeException(), isNull);

        expect(find.text(movie.title!), findsWidgets);

        final summaryFinder = find.text(movie.summary!);
        expect(summaryFinder, findsOneWidget);
        final summaryText = tester.widget<Text>(summaryFinder);
        expect(summaryText.maxLines, greaterThanOrEqualTo(2));

        final playButtonRect = rectOfFocusLabel(tester, 'play_button');
        expect(playButtonRect.bottom, lessThanOrEqualTo(panelSize.height));
      },
    );

    // DET7 negative control (Michel, 13 september: "Rand moet nooit blijven
    // staan altijd volledig scherm"). A light title has room to spare, so the
    // reservation never gave `TvCatalogLayout.bottomSafeInset` back and the
    // rail stopped 81 × 0.85 logical px above the panel edge: the hard line
    // DET5 photographed on hardware. Detail runs to the bottom edge instead.
    testWidgets('the detail rail always runs to the bottom edge, also when the info band has room to spare', (
      tester,
    ) async {
      final movie = MediaItem(
        id: 'movie_det7_light',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.season,
        title: 'A Moderate Motion Picture Title',
        summary: longSummary,
        genres: const ['Drama'],
        roles: castRoles(4),
        year: 2024,
        durationMs: 100 * 60 * 1000,
        serverId: 'server_1',
        serverName: 'Server',
      );

      final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      const panelSize = Size(1038, 584);
      await pumpNestedDetail(tester, movie, provider, panelSize: panelSize, nestedBoxSize: panelSize);

      expect(tester.takeException(), isNull);

      final railRect = tester.getRect(find.byType(TvBrowseRail));
      expect(
        railRect.bottom,
        greaterThanOrEqualTo(panelSize.height),
        reason: 'no overscan band may stay under the detail rail',
      );
    });

    testWidgets('a title with more genres than fit on one line wraps to a second instead of hiding them', (
      tester,
    ) async {
      final movie = MediaItem(
        id: 'movie_det2_genres',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.movie,
        title: 'A Movie With Many Genres',
        summary: longSummary,
        genres: const ['Family', 'Animation', 'Action', 'Adventure', 'Comedy', 'Crime', 'Science Fiction'],
        year: 2024,
        serverId: 'server_1',
        serverName: 'Server',
      );

      final client = _FakeMediaServerClient(show: movie, childrenByParent: const {});
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      final provider = MultiServerProvider(manager, DataAggregationService(manager));
      addTearDown(provider.dispose);

      const panelSize = Size(1038, 584);
      await pumpNestedDetail(tester, movie, provider, panelSize: panelSize, nestedBoxSize: panelSize);

      expect(tester.takeException(), isNull);

      final genreFinder = find.text(movie.genres!.join(', '));
      expect(genreFinder, findsOneWidget, reason: 'the full genre list should still render as one string, wrapped');
      final genreText = tester.widget<Text>(genreFinder);
      expect(
        genreText.maxLines,
        greaterThan(1),
        reason: 'more than one line must be available before ellipsis kicks in',
      );

      final playButtonRect = rectOfFocusLabel(tester, 'play_button');
      expect(playButtonRect.bottom, lessThanOrEqualTo(panelSize.height));
    });
  });

  // ---------------------------------------------------------------------------
  // DET4: de seizoenchiprij reserveert de hoogte die een chip werkelijk vraagt
  // ---------------------------------------------------------------------------
}

Finder _tvTab(String label) => find.descendant(of: find.byType(TvDetailTabPill), matching: find.text(label));

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyUpEvent(key);
  // A bounded settle, not `pumpAndSettle()`: the detail screen behind this
  // panel runs its own long-lived animations unrelated to this interaction,
  // and letting the test wait for every scheduled frame to stop entirely can
  // walk it through an intermediate layout state that legitimately overflows
  // — a pre-existing fragility in that screen's hero layout, not something
  // this test is about.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Focuses the control showing [label] and presses Select on it.
///
/// `FocusableWrapper`/`TvPanelButton` are D-pad widgets and carry no tap
/// handler at all, so `tester.tap` on one of these silently does nothing —
/// which is also the honest way to drive a 10-foot surface in a test.
Future<void> _activateByLabel(WidgetTester tester, String label) async {
  final focus = Focus.maybeOf(tester.element(find.text(label)), scopeOk: true)!;
  focus.requestFocus();
  await tester.pump();
  expect(focus.hasPrimaryFocus, isTrue, reason: 'the control under test must actually hold the focus');
  SelectKeyUpSuppressor.clearSuppression();
  await _press(tester, LogicalKeyboardKey.select);
}

/// A watchlist source that counts what it was asked for, so a test can tell a
/// local patch apart from a round trip.
class _CountingWatchlistSource implements WatchlistSource {
  int fetches = 0;
  final added = <MediaItem>[];

  @override
  WatchlistScopeId get scope =>
      WatchlistScopeId(profileId: 'p1', backend: MediaBackend.plex, accountId: 'acc', userId: 'usr');

  @override
  bool accepts(MediaItem item) => true;

  @override
  Future<List<WatchlistEntry>> fetch() async {
    fetches++;
    return const [];
  }

  @override
  Future<WatchlistMembership> add(MediaItem item) async {
    added.add(item);
    return WatchlistMembership(scope: scope, remoteKey: 'abc');
  }

  @override
  Future<void> remove(WatchlistMembership membership) async {}

  @override
  Future<bool?> contains(MediaItem item) async => null;
}

/// Records the `settings.name` of every route this observer sees popped, in
/// order — lets a test assert exactly which route closed and how many times,
/// rather than inferring it from what's left on screen.
class _RecordingPopObserver extends NavigatorObserver {
  final List<String?> popped = [];

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    popped.add(route.settings.name);
  }
}

/// Never answers `fetchItemWithOnDeck`, standing in for the flaky-network case.
class _HangingMetadataClient implements MediaServerClient {
  @override
  ServerId get serverId => ServerId('server_1');

  @override
  String? get serverName => 'Server';

  @override
  MediaBackend get backend => MediaBackend.jellyfin;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.jellyfin;

  @override
  Future<({MediaItem? item, MediaItem? onDeckEpisode})> fetchItemWithOnDeck(String id) {
    return Completer<({MediaItem? item, MediaItem? onDeckEpisode})>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMediaServerClient implements MediaServerClient {
  final MediaItem show;
  final Map<String, List<MediaItem>> childrenByParent;
  final Map<String, Future<List<MediaItem>>> childrenPageFutures;
  final Map<String, Object> childrenPageErrors;
  final Future<List<MediaItem>>? pendingPlayableDescendants;
  final List<MediaItem> extras;
  final MediaFileInfo? fileInfo;
  final childrenPageCalls = <({String parentId, int? start, int? size})>[];
  final fetchItemCalls = <String>[];
  int onDeckCalls = 0;

  _FakeMediaServerClient({
    required this.show,
    required this.childrenByParent,
    this.childrenPageFutures = const {},
    this.childrenPageErrors = const {},
    this.pendingPlayableDescendants,
    this.extras = const [],
    this.fileInfo,
    this.fileInfoFuture,
    this.onDeck,
    this.episodes = const [],
    this.playableFuture,
    this.id = 'server_1',
    this.name = 'Server',
    this.externalIds = const {},
    this.identityMatches = const [],
    this.relatedHubs = const [],
    this.libraries = const [],
    this.moreHubItems = const [],
    this.capabilities = ServerCapabilities.jellyfin,
  });

  final List<MediaHub> relatedHubs;
  final List<MediaLibrary> libraries;
  final List<MediaItem> moreHubItems;

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => libraries;

  @override
  Future<List<MediaItem>> fetchMoreHubItems(String hubId, {int? limit}) async => moreHubItems;

  @override
  final ServerCapabilities capabilities;

  /// Provider numbers per item id, and what an identity lookup answers: what
  /// a page needs to find this server's copy of a title itself.
  final Map<String, ExternalIds> externalIds;
  final List<MediaItem> identityMatches;

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => externalIds[itemId] ?? const ExternalIds();

  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async => identityMatches;

  final markedWatched = <String>[];

  @override
  Future<void> markWatched(MediaItem item) async => markedWatched.add(item.id);

  /// Held open by a test that changes the source while the table loads.
  final Future<MediaFileInfo?>? fileInfoFuture;
  final MediaItem? onDeck;
  final List<MediaItem> episodes;

  /// Held open by a test in which this server answers later than the page.
  final Future<List<MediaItem>>? playableFuture;

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async => playableFuture ?? episodes;

  @override
  Future<List<MediaItem>> fetchExtras(String id) async => extras;

  @override
  Future<MediaFileInfo?> getFileInfo(MediaItem item) async => fileInfoFuture ?? fileInfo;

  /// D14 mounts two of these at once, so the server a fake speaks for has to
  /// be a parameter rather than a constant.
  final String id;
  final String name;

  @override
  ServerId get serverId => ServerId(id);

  @override
  String? get serverName => name;

  @override
  MediaBackend get backend => MediaBackend.jellyfin;

  @override
  Future<({MediaItem? item, MediaItem? onDeckEpisode})> fetchItemWithOnDeck(String id) async {
    onDeckCalls++;
    return (item: show, onDeckEpisode: onDeck);
  }

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async {
    return childrenByParent[parentId] ?? const [];
  }

  @override
  Future<LibraryPage<MediaItem>> fetchChildrenPage(
    String parentId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    childrenPageCalls.add((parentId: parentId, start: start, size: size));
    final error = childrenPageErrors[parentId];
    if (error != null) throw error;
    final all =
        await (childrenPageFutures[parentId] ?? Future.value(childrenByParent[parentId] ?? const <MediaItem>[]));
    final offset = start ?? 0;
    final limit = size ?? all.length;
    final end = (offset + limit).clamp(0, all.length).toInt();
    final items = offset >= all.length ? const <MediaItem>[] : all.sublist(offset, end);
    return LibraryPage(items: items, totalCount: all.length, offset: offset);
  }

  @override
  Future<LibraryPage<MediaItem>> fetchPlayableDescendantsPage(
    String parentId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    final items = await pendingPlayableDescendants!;
    return LibraryPage(items: items, totalCount: items.length, offset: start ?? 0);
  }

  @override
  Future<List<MediaHub>> fetchRelatedHubs(String id, {int count = 10}) async => relatedHubs;

  @override
  Future<LibraryPage<MediaItem>> fetchPersonMediaPage(
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => const LibraryPage(items: [], totalCount: 0);

  @override
  Future<MediaItem?> fetchItem(String id) async {
    fetchItemCalls.add(id);
    if (id == show.id) return show;
    for (final items in childrenByParent.values) {
      for (final item in items) {
        if (item.id == id) return item;
      }
    }
    return null;
  }

  // The poster hero sizes absolute artwork URLs through the client.
  @override
  String externalImageUrl(String url, {int? width, int? height}) => url;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Always throws from `fetchItemWithOnDeck` — the genuine-failure case, as
/// distinct from `_HangingMetadataClient`'s never-resolves one.
/// A server behind something that answers lists with a page of its own; the
/// clients throw then.
class _StrangeListsClient extends _FakeMediaServerClient {
  _StrangeListsClient({required super.show, required super.childrenByParent});

  bool strangeSeasons = false;

  /// The first episode a page can no longer start at.
  int? strangeFrom;

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async =>
      strangeSeasons ? throw StateError('not a list') : await super.fetchChildren(parentId);

  @override
  Future<LibraryPage<MediaItem>> fetchChildrenPage(String parentId, {int? start, int? size, AbortController? abort}) {
    final from = strangeFrom;
    if (from != null && (start ?? 0) >= from) return Future.error(StateError('not a list'));
    return super.fetchChildrenPage(parentId, start: start, size: size, abort: abort);
  }
}

class _ThrowingMetadataClient implements MediaServerClient {
  @override
  ServerId get serverId => ServerId('server_1');

  @override
  String? get serverName => 'Server';

  @override
  MediaBackend get backend => MediaBackend.jellyfin;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.jellyfin;

  @override
  Future<({MediaItem? item, MediaItem? onDeckEpisode})> fetchItemWithOnDeck(String id) async {
    throw StateError('server unreachable');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Counts route pushes and pops so "the route is replaced, not stacked" can be
/// asserted as a number rather than inferred from what happens to be on screen.
class _RouteLog extends NavigatorObserver {
  int pushes = 0;
  int pops = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushes++;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => pops++;
}

/// Records the [VideoPlayerScreen] a push would build, then drops the route:
/// a real player would start mpv, and the claim is about what it was handed.
class _PlayerRouteSpy extends NavigatorObserver {
  final screens = <VideoPlayerScreen>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRouteBuilder || route.settings.name != kVideoPlayerRouteName) return;
    screens.add(
      route.pageBuilder(route.navigator!.context, kAlwaysCompleteAnimation, kAlwaysCompleteAnimation)
          as VideoPlayerScreen,
    );
    scheduleMicrotask(() => route.navigator?.removeRoute(route));
  }
}
