/// "View all" of a Home row and the page of a person, for a profile that hides
/// a library: its titles are not there, and nothing hangs or is miscounted.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/actor_media_screen.dart';
import 'package:pleya/screens/hub_detail_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/widgets/focusable_media_card.dart';
import 'package:provider/provider.dart';

import '../test_helpers/prefs.dart';

/// 450 films, every third one in the library that gets hidden.
class _Server implements MediaServerClient {
  _Server({this.capabilities = ServerCapabilities.plex, this.placed = true});

  @override
  final ServerCapabilities capabilities;

  /// Whether a title names its library.
  final bool placed;

  final pages = <int>[];

  late final films = [
    for (var i = 0; i < 450; i++)
      MediaItem(
        id: '$i',
        backend: backend,
        kind: MediaKind.movie,
        title: i % 3 == 0 ? 'Kids $i' : 'Film $i',
        serverId: 'srv',
        libraryId: !placed ? null : (i % 3 == 0 ? 'kids' : 'main'),
      ),
  ];

  @override
  MediaBackend get backend => capabilities.richHubs ? MediaBackend.plex : MediaBackend.jellyfin;

  @override
  ServerId get serverId => ServerId('srv');

  @override
  String? get serverName => 'Server';

  @override
  void close() {}

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => [
    for (final id in ['main', 'kids'])
      MediaLibrary(id: id, backend: backend, title: id, kind: MediaKind.movie, serverId: 'srv'),
  ];

  LibraryPage<MediaItem> _page(int? start, int? size) {
    pages.add(start ?? 0);
    return LibraryPage(items: films.skip(start ?? 0).take(size ?? 450).toList(), totalCount: 450, offset: start ?? 0);
  }

  @override
  Future<LibraryPage<MediaItem>> fetchMoreHubItemsPage(
    String hubId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => _page(start, size);

  @override
  Future<List<MediaItem>> fetchMoreHubItems(String hubId, {int? limit}) async => films;

  @override
  Future<LibraryPage<MediaItem>> fetchPersonMediaPage(
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => _page(start, size);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A choice that storage has not handed over yet.
class _LateHiddenLibraries extends HiddenLibrariesProvider {
  _LateHiddenLibraries() : super(profileId: 'p1');
  final read = Completer<void>();

  @override
  bool get isInitialized => read.isCompleted;

  @override
  Set<String> get hiddenLibraryKeys => isInitialized ? {'srv:kids'} : const {};

  @override
  Future<void> ensureInitialized() => read.future;

  @override
  Future<Set<String>> loadedHiddenLibraryKeys() => read.future.then((_) => {'srv:kids'});
}

class _NoDownloads extends ChangeNotifier implements DownloadProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(() => LocaleSettings.setLocaleSync(AppLocale.en));

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
  });

  Future<void> pump(
    WidgetTester tester,
    _Server server,
    Widget screen, {
    bool hide = true,
    HiddenLibrariesProvider? choice,
  }) async {
    final manager = MultiServerManager()..debugRegisterClientForTesting(server);
    final servers = MultiServerProvider(manager, DataAggregationService(manager));
    late HiddenLibrariesProvider hidden;
    addTearDown(servers.dispose);
    addTearDown(() => hidden.dispose());
    await tester.runAsync(() async {
      hidden = choice ?? HiddenLibrariesProvider(profileId: 'p1');
      if (choice != null) return;
      await hidden.ensureInitialized();
      if (hide) await hidden.hideLibrary('srv:kids');
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
          ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
          ChangeNotifierProvider<DownloadProvider>(create: (_) => _NoDownloads()),
        ],
        child: TranslationProvider(
          child: MaterialApp(theme: monoTheme(dark: true), home: screen),
        ),
      ),
    );
    // The hidden libraries are read from storage, outside the test's own clock.
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// The choice, made while the screen is up.
  Future<void> choose(WidgetTester tester, Future<void> Function(HiddenLibrariesProvider hidden) change) async {
    final hidden = tester.element(find.byType(Scaffold).first).read<HiddenLibrariesProvider>();
    await tester.runAsync(() => change(hidden));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Every title [screen] shows from top to bottom.
  Future<Set<String>> scrolledThrough(WidgetTester tester) async {
    final seen = <String>{};
    for (var i = 0; i < 400; i++) {
      seen.addAll([
        for (final card in tester.widgetList<FocusableMediaCard>(find.byType(FocusableMediaCard)))
          if (card.item case final MediaItem item) item.title!,
      ]);
      final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      if (position.pixels >= position.maxScrollExtent) break;
      position.jumpTo((position.pixels + 400).clamp(0, position.maxScrollExtent));
      await tester.pump(const Duration(milliseconds: 150));
    }
    return seen;
  }

  final hub = MediaHub(
    id: '/hubs/x',
    title: 'Recent',
    type: 'movie',
    items: const [],
    size: 0,
    more: true,
    serverId: 'srv',
  );
  final person = const ActorMediaScreen(
    actorName: 'Someone',
    personId: 'p',
    serverId: 'srv',
    backend: MediaBackend.plex,
  );
  Matcher only(int count) => allOf(hasLength(count), everyElement(startsWith('Film ')));

  testWidgets('view all: a library hidden or shown again while it is open counts there too', (tester) async {
    await pump(tester, _Server(), HubDetailScreen(hub: hub), hide: false);
    await choose(tester, (hidden) => hidden.hideLibrary('srv:kids'));
    expect(await scrolledThrough(tester), only(300));
    await choose(tester, (hidden) => hidden.unhideLibrary('srv:kids'));
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(await scrolledThrough(tester), hasLength(450));
  });

  testWidgets('view all: a library hidden while it is open goes, also when asking again fails', (tester) async {
    final server = _Server();
    var asked = 0;
    await pump(
      tester,
      server,
      HubDetailScreen(
        hub: hub,
        loadItems: () async => asked++ == 0 ? server.films.take(30).toList() : throw StateError('offline'),
      ),
      hide: false,
    );
    expect(find.text('Kids 0'), findsWidgets);
    await choose(tester, (hidden) => hidden.hideLibrary('srv:kids'));
    expect(asked, 2);
    expect(find.textContaining('Kids '), findsNothing);
  });

  testWidgets('view all: a library hidden while a short row is open goes, and comes back', (tester) async {
    final server = _Server();
    final short = hub.copyWith(items: server.films.take(6).toList(), more: false);
    await pump(tester, server, HubDetailScreen(hub: short), hide: false);
    expect(await scrolledThrough(tester), hasLength(6));
    await choose(tester, (hidden) => hidden.hideLibrary('srv:kids'));
    expect(await scrolledThrough(tester), only(4));
    await choose(tester, (hidden) => hidden.unhideLibrary('srv:kids'));
    expect(await scrolledThrough(tester), hasLength(6));
  });

  testWidgets('person: a library hidden while the page is open counts there too', (tester) async {
    await pump(tester, _Server(), person, hide: false);
    expect(find.text(t.unifiedCatalog.titleCount(count: 450)), findsOneWidget);
    await choose(tester, (hidden) => hidden.hideLibrary('srv:kids'));
    expect(find.text(t.unifiedCatalog.titleCount(count: 300)), findsOneWidget);
  });

  testWidgets('view all: a server that mixes libraries in a row leaves the hidden one out', (tester) async {
    await pump(tester, _Server(), HubDetailScreen(hub: hub));
    expect(await scrolledThrough(tester), only(300));
  });

  testWidgets('view all: a row of one visible library shows whole, also when its titles name none', (tester) async {
    await pump(tester, _Server(capabilities: ServerCapabilities.jellyfin, placed: false), HubDetailScreen(hub: hub));
    expect(await scrolledThrough(tester), hasLength(450));
  });

  testWidgets('person: the hidden library is out, the count is right and no place stays empty', (tester) async {
    await pump(tester, _Server(), person);
    expect(find.text(t.unifiedCatalog.titleCount(count: 300)), findsOneWidget);
    expect(await scrolledThrough(tester), only(300));
  });

  testWidgets('person: a choice that is not read yet is waited for', (tester) async {
    final choice = _LateHiddenLibraries();
    await pump(tester, _Server(), person, choice: choice);
    expect(find.byType(FocusableMediaCard), findsNothing);
    choice.read.complete();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text(t.unifiedCatalog.titleCount(count: 300)), findsOneWidget);
  });

  testWidgets('person: with nothing hidden it still loads page by page', (tester) async {
    final server = _Server();
    await pump(tester, server, person, hide: false);
    expect(server.pages, [0]);
    expect(find.text(t.unifiedCatalog.titleCount(count: 450)), findsOneWidget);
  });
}
