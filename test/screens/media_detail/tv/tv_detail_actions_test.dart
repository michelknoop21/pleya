/// The row and the line under it (T2, TVUX-22), through the real screen: four
/// actions, everything else in Meer, and one line for what Play starts with.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/automation/automation_ids.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_file_info.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_role.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/source_availability.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/media/watchlist_entry.dart';
import 'package:pleya/media/watchlist_scope.dart';
import 'package:pleya/media/watchlist_source.dart';
import 'package:pleya/navigation/main_screen_scope.dart';
import 'package:pleya/navigation/tv/tv_nested_surface.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/offline_mode_provider.dart';
import 'package:pleya/providers/trackers_provider.dart';
import 'package:pleya/providers/trakt_account_provider.dart';
import 'package:pleya/providers/watchlist_provider.dart';
import 'package:pleya/providers/watchlist_store.dart';
import 'package:pleya/screens/media_detail/tv/tv_detail_action_panel.dart';
import 'package:pleya/screens/media_detail/tv/tv_detail_hero_widgets.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/watchlist/watchlist_repository.dart';
import 'package:pleya/services/watchlist/watchlist_snapshot_store.dart';
import 'package:pleya/services/watch_actions.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/layout_constants.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/rating_bottom_sheet.dart';
import 'package:provider/provider.dart';

import '../../../test_helpers/notice_layer.dart';
import '../../../test_helpers/prefs.dart';
import '../../../test_helpers/profile_navigation.dart';

const Size _panel = Size(1038, 584);
const int _minute = 60 * 1000;

MediaItem _item(MediaKind kind, {int? offset, MediaBackend backend = MediaBackend.jellyfin}) => MediaItem(
  id: 'item',
  backend: backend,
  kind: kind,
  title: kind == MediaKind.season ? 'Season 2' : 'Saltwater',
  grandparentTitle: kind == MediaKind.episode ? 'Saltwater' : null,
  parentTitle: kind == MediaKind.season ? 'Saltwater' : null,
  parentIndex: kind == MediaKind.episode ? 2 : null,
  index: kind == MediaKind.episode ? 3 : (kind == MediaKind.season ? 2 : null),
  summary: 'After her father dies, Mare goes back to the island she grew up on.',
  year: 2024,
  genres: const ['Drama', 'Mystery'],
  durationMs: 50 * _minute,
  viewOffsetMs: offset,
  roles: const [MediaRole(id: 'p1', tag: 'Kate Winslet', role: 'Mare')],
  serverId: 'server_1',
  serverName: 'Attic',
);

MediaItem _episode(int number, {int? offset}) =>
    _item(MediaKind.episode, offset: offset).copyWith(id: 'e$number', index: number, parentId: 'item');

MediaFileInfo _file() => MediaFileInfo(
  videoResolution: '4k',
  videoCodec: 'hevc',
  audioTracks: [MediaAudioTrack(id: 1, languageCode: 'eng', codec: 'eac3', channels: 6, selected: true)],
  subtitleTracks: [MediaSubtitleTrack(id: 7, languageCode: 'nld', selected: false, forced: false)],
);

class _Client implements MediaServerClient {
  _Client(
    this.item, {
    this.id = 'server_1',
    this.onDeck,
    List<String>? marked,
    this.fileInfo,
    this.capabilities = ServerCapabilities.jellyfin,
    this.children = const [],
  }) : marked = marked ?? [];

  final String id;
  final MediaItem item;
  final MediaItem? onDeck;

  /// Shared between two servers when the order of the marks counts.
  final List<String> marked;
  final MediaFileInfo? fileInfo;
  final List<MediaItem> children;
  @override
  final ServerCapabilities capabilities;

  @override
  ServerId get serverId => ServerId(id);
  @override
  String? get serverName => 'Attic';
  @override
  MediaBackend get backend => item.backend;
  @override
  Future<({MediaItem? item, MediaItem? onDeckEpisode})> fetchItemWithOnDeck(String id) async =>
      (item: item, onDeckEpisode: onDeck);
  @override
  Future<void> markWatched(MediaItem item) async => marked.add(item.id);
  @override
  Future<MediaItem?> fetchItem(String id) async => marked.isEmpty ? item : item.copyWith(viewCount: 1, viewOffsetMs: 0);
  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async => children;
  @override
  Future<LibraryPage<MediaItem>> fetchChildrenPage(
    String parentId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => LibraryPage<MediaItem>(
    items: (start ?? 0) >= children.length ? const [] : children,
    totalCount: children.length,
    offset: start ?? 0,
  );
  @override
  Future<List<MediaItem>> fetchExtras(String id) async => const [];
  @override
  Future<MediaFileInfo?> getFileInfo(MediaItem item) async => fileInfo;
  @override
  Future<List<MediaHub>> fetchRelatedHubs(String id, {int count = 10}) async => const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WatchlistSource implements WatchlistSource {
  @override
  WatchlistScopeId get scope =>
      WatchlistScopeId(profileId: 'p1', backend: MediaBackend.plex, accountId: 'a', userId: 'u');
  @override
  bool accepts(MediaItem item) => true;
  @override
  Future<List<WatchlistEntry>> fetch() async => const [];
  @override
  Future<bool?> contains(MediaItem item) async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoDownloads extends ChangeNotifier implements DownloadProvider {
  @override
  bool isDownloaded(String globalKey) => false;
  @override
  Future<MediaItem?> lookupOfflineMetadata(ServerId serverId, String itemId) async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

String? get _focus => FocusManager.instance.primaryFocus?.debugLabel;

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
  await tester.pumpAndSettle();
}

/// The row from left to right, by automation id.
List<String?> _row(WidgetTester tester) => [
  for (final node in tester.widgetList<AutomationNode>(find.byType(AutomationNode)))
    if (node.id == AutomationIds.mediaDetailPlay)
      'play'
    else if (node.id == AutomationIds.mediaDetailAction)
      node.instance,
];

List<String> _line(WidgetTester tester) => [
  for (final track in tester.widget<TvDetailTrackLine>(find.byType(TvDetailTrackLine)).tracks) track.text,
];

UnifiedMediaRouteContext _route(List<String> sources) => UnifiedMediaRouteContext(
  groupId: 'g',
  identity: CanonicalMediaIdentity.movie(title: 'Saltwater', year: 2024),
  sourceKey: 'server_1:item',
  availableSourceKeys: sources,
  coverage: SourceCoverageState.complete({for (final key in sources) key.split(':').first}),
  intent: UnifiedActivationIntent.details,
);

/// What overflows to the side while [run] runs. The captions of the cards
/// on this page overflow downwards at 200% text and did before.
Future<List<String>> _sidewaysOverflows(Future<void> Function() run) async {
  final found = <String>[];
  final report = FlutterError.onError;
  FlutterError.onError = (details) {
    final message = details.exceptionAsString();
    if (!message.contains('overflowed')) return report?.call(details);
    if (!message.contains('on the bottom')) found.add(message);
  };
  // Back before anything is expected: a failure needs the test's own handler.
  try {
    await run();
  } finally {
    FlutterError.onError = report;
  }
  return found;
}

/// [chosen] is what Play starts, on the page of [main].
UnifiedMediaRouteContext _routeTo(MediaItem main, MediaItem chosen) {
  UnifiedMediaSource source(MediaItem item) => UnifiedMediaSource.fromItem(
    item,
    availability: SourceAvailability.online,
    externalIds: const ExternalIds(tmdb: 7),
  );
  final page = source(main);
  final picked = source(chosen);
  return UnifiedMediaRouteContext(
    groupId: 'g',
    identity: CanonicalMediaIdentity.movie(title: 'Saltwater', year: 2024),
    sourceKey: picked.sourceKey,
    pageSourceKey: page.sourceKey,
    playItem: picked.item,
    titleSources: [picked, page],
    availableSourceKeys: [page.sourceKey, picked.sourceKey],
    coverage: SourceCoverageState.complete(const {'server_1', 'server_2'}),
    intent: UnifiedActivationIntent.details,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    resetNotices();
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    TvDetectionService.debugSetAppleTVOverride(true);
  });

  tearDown(() {
    resetNotices();
    TvDetectionService.debugSetAppleTVOverride(null);
  });

  Future<void> pumpDetail(
    WidgetTester tester,
    _Client client, {
    bool twoSources = false,
    List<String>? sources,
    _Client? chosen,
    bool watchlist = false,
    bool offline = false,
  }) async {
    tester.view.physicalSize = _panel;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await SettingsService.getInstance();
    final keys = twoSources ? const ['server_1:item', 'server_2:item'] : sources;
    final route = chosen != null ? _routeTo(client.item, chosen.item) : (keys == null ? null : _route(keys));
    final manager = MultiServerManager()..debugRegisterClientForTesting(client);
    if (chosen != null) {
      manager.debugRegisterClientForTesting(chosen);
      // A mark only goes to a copy on a server of the viewer's own.
      for (final server in [client, chosen]) {
        manager.debugMarkAdministeredForTesting(server.serverId);
      }
    }
    final watchState = WatchStateStore();
    addTearDown(watchState.dispose);
    final offlineMode = OfflineModeProvider(manager);
    addTearDown(offlineMode.dispose);
    final servers = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(servers.dispose);
    WatchlistProvider? list;
    WatchlistStore? store;
    if (watchlist) {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      PlexApiCache.initialize(db);
      list = WatchlistProvider(
        snapshots: WatchlistSnapshotStore(cache: PlexApiCache.instance),
        repository: WatchlistRepository(sources: [_WatchlistSource()]),
      );
      store = WatchlistStore();
      await tester.runAsync(list.load);
      addTearDown(() async {
        list!.dispose();
        store!.dispose();
        await db.close();
      });
    }

    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
            ChangeNotifierProvider<OfflineModeProvider>.value(value: offlineMode),
            ChangeNotifierProvider<WatchStateStore>.value(value: watchState),
            ChangeNotifierProvider<TraktAccountProvider>(
              create: (_) => TraktAccountProvider(kidsProfileCheck: () async => false),
            ),
            ChangeNotifierProvider<TrackersProvider>(create: (_) => TrackersProvider()),
            if (offline) ChangeNotifierProvider<DownloadProvider>(create: (_) => _NoDownloads()),
            if (list != null) ChangeNotifierProvider<WatchlistProvider>.value(value: list),
            if (store != null) ChangeNotifierProvider<WatchlistStore>.value(value: store),
          ],
          child: MaterialApp(
            theme: monoTheme(dark: true),
            builder: (context, child) => withProfileNavigationScope(
              child: InputModeTracker(
                child: MainScreenFocusScope(
                  focusSidebar: () {},
                  focusContent: () {},
                  isSidebarFocused: false,
                  sideNavigationWidth: 0,
                  child: TvDisplayMetrics(
                    size: _panel,
                    child: OverlaySheetHost(child: withNoticeLayer()(context, child)),
                  ),
                ),
              ),
            ),
            home: TvNestedRouteScope(
              dismiss: ([_]) {},
              markResult: (_) {},
              child: MediaDetailScreen(
                metadata: client.item,
                isOffline: offline,
                unifiedRouteContext: route,
                onChangeSource: route != null ? (_, _, {pageFailed = false}) async => null : null,
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  testWidgets('Play with the time left, restart, watchlist and Meer, in that focus order', (tester) async {
    await pumpDetail(tester, _Client(_item(MediaKind.movie, offset: 33 * _minute)), watchlist: true);

    expect(_row(tester), ['play', 'restart', 'watchlist', 'more']);
    expect(find.text('Resume · 17 min left'), findsOneWidget);
    expect(find.text(t.detailActions.watchlist), findsOneWidget);

    final order = [_focus];
    for (var i = 0; i < 4; i++) {
      await _press(tester, LogicalKeyboardKey.arrowRight);
      if (_focus != order.last) order.add(_focus);
    }
    expect(order, ['play_button', 'detail_restart', 'detail_watchlist', 'detail_more']);
  });

  testWidgets('the four stand on one line, with one gap between them', (tester) async {
    await pumpDetail(tester, _Client(_item(MediaKind.movie, offset: 33 * _minute)), watchlist: true);
    // Off the pill: a focused button is drawn larger.
    await _press(tester, LogicalKeyboardKey.arrowDown);

    final rects = [
      tester.getRect(find.byType(TvDetailPlayPill)),
      tester.getRect(find.byType(TvDetailRoundButton).first),
      tester.getRect(find.byType(TvDetailLabelButton)),
      tester.getRect(find.byType(TvDetailRoundButton).last),
    ];
    for (final rect in rects.skip(1)) {
      expect(rect.center.dy, closeTo(rects.first.center.dy, 0.5));
      expect(rect.height, closeTo(rects.first.height, 0.5));
    }
    final gaps = [for (var i = 1; i < rects.length; i++) rects[i].left - rects[i - 1].right];
    for (final gap in gaps) {
      expect(gap, closeTo(gaps.first, 0.5));
    }
  });

  testWidgets('nothing to resume: no restart, and Play says Play', (tester) async {
    await pumpDetail(tester, _Client(_item(MediaKind.movie)));

    expect(_row(tester), ['play', 'more']);
    expect(tester.widget<TvDetailPlayPill>(find.byType(TvDetailPlayPill)).label, 'Play');
  });

  for (final (name, capabilities) in [
    ('a server that keeps ratings', ServerCapabilities.jellyfin),
    ('a server that does not', ServerCapabilities.local),
  ]) {
    testWidgets('$name: what left the row is in Meer, and rating gives the focus back to ⋮', (tester) async {
      await pumpDetail(tester, _Client(_item(MediaKind.movie), capabilities: capabilities));
      await _press(tester, LogicalKeyboardKey.arrowRight);
      expect(_focus, 'detail_more');
      await _press(tester, LogicalKeyboardKey.enter);

      final rows = [
        for (final row in tester.widget<TvDetailActionPanel>(find.byType(TvDetailActionPanel)).rows) row.id,
      ];
      expect(rows, containsAll(['watch', 'rate']));

      for (var i = 0; i < rows.indexOf('rate'); i++) {
        await _press(tester, LogicalKeyboardKey.arrowDown);
      }
      expect(_focus, 'action_row_rate');
      await _press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(TvDetailActionPanel), findsNothing);
      expect(find.byType(RatingBottomSheet), findsOneWidget);

      await _press(tester, LogicalKeyboardKey.escape);
      expect(find.byType(RatingBottomSheet), findsNothing);
      expect(_focus, 'detail_more');
      expect(find.byType(MediaDetailScreen), findsOneWidget);
    });
  }

  testWidgets('watched from Meer with the other source chosen: both copies, and Play starts over', (tester) async {
    final marked = <String>[];
    final main = _Client(_item(MediaKind.movie, offset: 33 * _minute), marked: marked);
    final second = _Client(
      _item(MediaKind.movie, offset: 33 * _minute).copyWith(id: 'other', serverId: 'server_2', serverName: 'Shed'),
      id: 'server_2',
      marked: marked,
    );
    await pumpDetail(tester, main, chosen: second);
    expect(find.text('Resume · 17 min left'), findsOneWidget);

    await _press(tester, LogicalKeyboardKey.arrowRight);
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(_focus, 'detail_more');
    await _press(tester, LogicalKeyboardKey.enter);
    final rows = [for (final row in tester.widget<TvDetailActionPanel>(find.byType(TvDetailActionPanel)).rows) row.id];
    for (var i = 0; i < 20 && _focus != 'action_row_watch'; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_focus, 'action_row_watch', reason: '$rows');
    await _press(tester, LogicalKeyboardKey.enter);
    await tester.runAsync(WatchActions.copiesReached);
    await tester.pumpAndSettle();

    expect(marked, ['other', 'item'], reason: 'the chosen source first, then its copy');
    expect(find.text('Play'), findsOneWidget);
    expect(_focus, 'detail_more');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('offline there is no Meer, so watched stays on the row', (tester) async {
    await pumpDetail(tester, _Client(_item(MediaKind.movie)), offline: true);

    expect(_row(tester), ['play', 'watched']);
  });

  group('the line under the row', () {
    testWidgets('picture, audio, subtitles and source, right under the actions', (tester) async {
      await pumpDetail(tester, _Client(_item(MediaKind.movie), fileInfo: _file()), twoSources: true);

      expect(_line(tester), ['4K (HEVC)', 'English (EAC3 5.1)', 'Off', 'Attic · 2 sources']);
      final pill = tester.getRect(find.byType(TvDetailPlayPill));
      final line = tester.getRect(find.byType(TvDetailTrackLine));
      expect(line.top, greaterThan(pill.bottom));
      expect(line.top - pill.bottom, lessThan(pill.height / 2));
    });

    testWidgets('DOWN from the row is Wijzigen, UP is the row again, DOWN the first section', (tester) async {
      await pumpDetail(tester, _Client(_item(MediaKind.movie), fileInfo: _file()), twoSources: true);

      await _press(tester, LogicalKeyboardKey.arrowDown);
      final change = tester.widget<AutomationNode>(
        find.byWidgetPredicate((w) => w is AutomationNode && w.id == AutomationIds.mediaDetailSource),
      );
      expect(change.focusNode!.hasFocus, isTrue);
      await _press(tester, LogicalKeyboardKey.arrowUp);
      expect(_focus, 'play_button');
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(_focus, contains('TvDetailCard_cast'));
    });

    testWidgets('one source: no source on it, and DOWN skips it', (tester) async {
      await pumpDetail(tester, _Client(_item(MediaKind.movie), fileInfo: _file()), sources: const ['server_1:item']);

      expect(_line(tester), ['4K (HEVC)', 'English (EAC3 5.1)', 'Off']);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(_focus, contains('TvDetailCard_cast'));
    });

    testWidgets('a name too long for the line gives way, the button does not', (tester) async {
      await pumpDetail(
        tester,
        _Client(_item(MediaKind.movie).copyWith(serverName: 'The server in the attic ' * 12), fileInfo: _file()),
        twoSources: true,
      );

      expect(tester.takeException(), isNull);
      final change = tester.getRect(find.text(t.sourcePicker.change));
      expect(change.right, lessThan(_panel.width));
      for (final short in ['4K (HEVC)', 'Off']) {
        final text = find.text(short);
        final wanted = tester
            .renderObject<RenderBox>(find.descendant(of: text, matching: find.byType(RichText)))
            .getMaxIntrinsicWidth(double.infinity);
        expect(tester.getSize(text).width, greaterThanOrEqualTo(wanted - 0.5), reason: short);
      }
    });

    testWidgets('without file info or a choice there is no line', (tester) async {
      await pumpDetail(tester, _Client(_item(MediaKind.movie)));

      expect(find.byType(TvDetailTrackLine), findsNothing);
    });
  });

  testWidgets('an episode on its own has the same row and line', (tester) async {
    await pumpDetail(
      tester,
      _Client(_item(MediaKind.episode, offset: 33 * _minute), fileInfo: _file()),
      twoSources: true,
    );

    expect(tester.takeException(), isNull);
    expect(_row(tester), ['play', 'restart', 'more']);
    expect(find.text('Resume · 17 min left'), findsOneWidget);
    expect(_line(tester), ['4K (HEVC)', 'English (EAC3 5.1)', 'Off', 'Attic · 2 sources']);
  });

  testWidgets('a season on its own plays, and reads, its next episode', (tester) async {
    await pumpDetail(
      tester,
      _Client(
        _item(MediaKind.season),
        fileInfo: _file(),
        children: [
          _episode(1, offset: 33 * _minute),
          _episode(2),
        ],
      ),
      twoSources: true,
    );

    expect(tester.takeException(), isNull);
    expect(_row(tester), ['play', 'restart', 'more']);
    expect(find.text('Resume · S2 E1 · 17 min left'), findsOneWidget);
    expect(_line(tester), hasLength(4));
    final change = tester.getRect(find.text(t.sourcePicker.change));
    final cards = tester.getRect(find.byType(TvDetailTrackLine));
    expect(change.bottom, lessThanOrEqualTo(cards.bottom + 0.5));
  });

  group('in Dutch', () {
    setUp(() => TestWidgetsFlutterBinding.instance.platformDispatcher.textScaleFactorTestValue = 1);
    tearDown(() async {
      TestWidgetsFlutterBinding.instance.platformDispatcher.clearTextScaleFactorTestValue();
      await LocaleSettings.setLocale(AppLocale.en);
    });

    testWidgets('a season on its own writes an episode one way: button, meta line and cards', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
      await pumpDetail(
        tester,
        _Client(
          _item(MediaKind.season),
          children: [
            _episode(1, offset: 33 * _minute),
            _episode(2),
          ],
        ),
      );

      final texts = [
        for (final text in tester.widgetList<Text>(find.byType(Text))) text.data ?? text.textSpan?.toPlainText() ?? '',
      ];
      expect(texts, contains('Hervatten · S2 A1 · nog 17 min'));
      expect(texts, contains('S2 A1'), reason: 'the meta line of the episode in focus');
      expect(texts, contains('50 min'));
      expect(texts.where((text) => text.startsWith(' A1')), isNotEmpty, reason: 'the card');
      expect(texts.where((text) => RegExp(r'(^| )E\d').hasMatch(text)), isEmpty);
    });

    testWidgets('the row fits at 200% text: the button gives way, the rest does not', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      final sideways = await _sidewaysOverflows(
        () => pumpDetail(
          tester,
          _Client(
            _item(MediaKind.show),
            onDeck: _episode(110, offset: _minute).copyWith(parentIndex: 12, durationMs: 200 * _minute),
          ),
          watchlist: true,
        ),
      );

      expect(sideways, isEmpty);
      expect(find.text('Hervatten · S12 A110 · nog 3 u 19 min'), findsOneWidget);
      expect(_row(tester), ['play', 'restart', 'watchlist', 'more']);
      expect(tester.getRect(find.byType(TvDetailRoundButton).last).right, lessThanOrEqualTo(_panel.width));
      for (final button in tester.widgetList(find.byType(TvDetailRoundButton))) {
        expect(tester.getSize(find.byWidget(button)).width, closeTo(tester.getSize(find.byWidget(button)).height, 0.5));
      }
    });
  });
}
