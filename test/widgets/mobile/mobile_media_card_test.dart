import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_watch_state.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/local_library_provider.dart';
import 'package:pleya/services/local_library/local_library_store.dart';
import 'package:pleya/services/local_library/scan_diagnostics.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/widgets/optimized_media_image.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/media_markers.dart';
import 'package:pleya/widgets/mobile/mobile_media_card.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/catalog_artwork_client.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/temp_dir.dart';

/// The 2:3/16:9 card the northstar's Home rails and Verder kijken use — see
/// `docs/ios-unified-2026-fase1-plan.md` stap 4's BEWIJS list.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
  });

  MediaItem item({
    String id = 'i1',
    String serverId = 'nas',
    int? year,
    List<String>? genres,
    int? viewOffsetMs,
    int? durationMs,
    int? addedAt,
    int? viewCount,
    int? leafCount,
    int? viewedLeafCount,
    MediaKind kind = MediaKind.movie,
  }) => MediaItem(
    id: id,
    backend: .plex,
    kind: kind,
    title: 'Dune',
    year: year,
    genres: genres,
    viewOffsetMs: viewOffsetMs,
    durationMs: durationMs,
    addedAt: addedAt,
    viewCount: viewCount,
    leafCount: leafCount,
    viewedLeafCount: viewedLeafCount,
    serverId: serverId,
    serverName: serverId,
  );

  UnifiedMediaGroup group(
    MediaItem representative, {
    List<MediaItem>? extraSources,
    bool isWatched = false,
    bool hasActiveProgress = false,
  }) {
    final sources = [representative, ...?extraSources].map(UnifiedMediaSource.fromItem).toList();
    return UnifiedMediaGroup(
      groupId: 'g1',
      identity: CanonicalMediaIdentity.movie(title: representative.title, year: representative.year),
      sources: sources,
      representativeSourceKey: sources.first.sourceKey,
      watchState: UnifiedWatchState(
        representativeSourceKey: sources.first.sourceKey,
        isWatched: isWatched,
        hasActiveProgress: hasActiveProgress,
      ),
    );
  }

  Future<void> pump(WidgetTester tester, Widget card, {double width = 393, bool connected = true}) async {
    tester.view.physicalSize = Size(width, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final manager = MultiServerManager();
    final multiServerProvider = connected
        ? CatalogArtworkServers(manager)
        : MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(multiServerProvider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<MultiServerProvider>.value(
        value: multiServerProvider,
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(body: Center(child: card)),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('a mobile card counts its build for the frame timing log', (tester) async {
    ScanDiagnostics.cardBuilds = 0;
    addTearDown(() => ScanDiagnostics.cardBuilds = 0);

    await pump(tester, MobileMediaCard(group: group(item()), shape: MobileCardShape.portrait, width: 120));

    expect(ScanDiagnostics.cardBuilds, greaterThanOrEqualTo(1));
  });

  testWidgets('cold offline card reads a persisted poster without a server client', (tester) async {
    final (root, store, changes, local, cached) = (await tester.runAsync(() async {
      final root = await Directory.systemTemp.createTemp('pleya-card-cache-');
      final store = LocalLibraryStore(root);
      await store.load();
      const library = MediaLibrary(id: 'films', backend: .plex, title: 'Films', kind: MediaKind.movie, serverId: 'nas');
      final cached = item().copyWith(libraryId: 'films', thumbPath: '/poster');
      await store.saveLibrary(library, [cached], complete: true);
      await store.savePoster(
        'nas',
        '/poster',
        base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aN1cAAAAASUVORK5CYII='),
      );
      final changes = ChangeNotifier();
      final local = LocalLibraryProvider(
        profileId: 'a',
        directory: root,
        librariesForSync: () => [],
        clientFor: (_) => null,
        mayReadServer: (_) => true,
        mayReadLibrary: (_) => true,
        networkConnected: () => false,
        wifiConnected: () => false,
        changes: changes,
      );
      await local.ready;
      return (root, store, changes, local, cached);
    }))!;
    await pump(
      tester,
      ChangeNotifierProvider<LocalLibraryProvider>.value(
        value: local,
        child: MobileMediaCard(group: group(cached), shape: MobileCardShape.portrait, width: 118),
      ),
      connected: false,
    );
    final image = tester.widget<OptimizedMediaImage>(find.byType(OptimizedMediaImage));
    expect(image.client, isNull);
    expect(image.localFilePath, store.posterPath('nas', '/poster'));
    final rendered = tester.widget<Image>(find.byType(Image));
    expect((rendered.image as ResizeImage).imageProvider, isA<FileImage>());
    await tester.pumpWidget(const SizedBox());
    local.dispose();
    changes.dispose();
    await tester.runAsync(() => deleteTempDir(root));
  });

  testWidgets('a portrait card measures its poster at 2:3', (tester) async {
    const width = 118.0;
    await pump(tester, MobileMediaCard(group: group(item()), shape: MobileCardShape.portrait, width: width));

    final clip = tester.widget<ClipRRect>(find.byType(ClipRRect));
    final sizedBox = clip.child! as SizedBox;
    expect(sizedBox.width, width);
    expect(sizedBox.height, closeTo(width * 3 / 2, 0.01));
  });

  testWidgets('a wide card measures its still at 16:9', (tester) async {
    const width = 220.0;
    await pump(tester, MobileMediaCard(group: group(item()), shape: MobileCardShape.wide, width: width));

    final clip = tester.widget<ClipRRect>(find.byType(ClipRRect));
    final sizedBox = clip.child! as SizedBox;
    expect(sizedBox.height, closeTo(width * 9 / 16, 0.01));
  });

  // Mockup 22 (4 oktober 2026): in Verder kijken the caption is the status
  // line, `S3 E4 · 18 min left` with a bar or `S3 E5 · Next episode` without.
  MediaItem episode({required int episode, int? viewOffsetMs}) => MediaItem(
    id: 'bear-$episode',
    backend: .jellyfin,
    kind: MediaKind.episode,
    title: 'Violet',
    grandparentTitle: 'The Bear',
    parentIndex: 3,
    index: episode,
    durationMs: 48 * 60 * 1000,
    viewOffsetMs: viewOffsetMs,
    serverId: 'nas',
    serverName: 'nas',
  );

  testWidgets('an episode without a still of its own draws its series backdrop, not an empty tile (zvu4o)', (
    tester,
  ) async {
    final drawn = <String?>[];
    OptimizedMediaImage.debugImageBuilder = (_, path) {
      drawn.add(path);
      return const SizedBox.expand();
    };
    addTearDown(() => OptimizedMediaImage.debugImageBuilder = null);
    final bare = episode(episode: 5, viewOffsetMs: 30 * 60 * 1000).copyWith(grandparentArtPath: '/series/art');
    final withStill = bare.copyWith(thumbPath: '/episode/still');

    await pump(
      tester,
      MobileMediaCard(group: group(bare), shape: MobileCardShape.wide, width: 220, isInContinueWatching: true),
    );
    await pump(
      tester,
      MobileMediaCard(group: group(withStill), shape: MobileCardShape.wide, width: 220, isInContinueWatching: true),
    );

    expect(drawn.first, '/series/art');
    expect(drawn.last, '/episode/still', reason: 'a still of its own still wins');
  });

  testWidgets('begonnen: place and what is left', (tester) async {
    final item = episode(episode: 4, viewOffsetMs: 30 * 60 * 1000);
    await pump(
      tester,
      MobileMediaCard(
        group: group(item, hasActiveProgress: true),
        shape: MobileCardShape.wide,
        width: 212,
        isInContinueWatching: true,
      ),
    );
    expect(find.text('The Bear'), findsOneWidget);
    expect(find.text('S3 E4 · 18 min left'), findsOneWidget);
  });

  testWidgets('volgende aflevering: the state is in the text, not only in a missing bar', (tester) async {
    await pump(
      tester,
      MobileMediaCard(
        group: group(episode(episode: 5)),
        shape: MobileCardShape.wide,
        width: 212,
        isInContinueWatching: true,
      ),
    );
    expect(find.text('S3 E5 · Next episode'), findsOneWidget);
  });

  testWidgets('outside Verder kijken a wide card keeps its episode label', (tester) async {
    await pump(tester, MobileMediaCard(group: group(episode(episode: 5)), shape: MobileCardShape.wide, width: 212));
    expect(find.text('S3 E5'), findsOneWidget);
    expect(find.textContaining('Next episode'), findsNothing);
  });

  testWidgets('the source capsule is absent with a single source', (tester) async {
    await pump(tester, MobileMediaCard(group: group(item()), shape: MobileCardShape.portrait, width: 118));
    expect(find.byType(SourceCountCapsule), findsNothing);
  });

  testWidgets('the source capsule appears once a group has more than one source', (tester) async {
    await pump(
      tester,
      MobileMediaCard(
        group: group(
          item(),
          extraSources: [item(id: 'i2', serverId: 'attic')],
        ),
        shape: MobileCardShape.portrait,
        width: 118,
      ),
    );
    expect(find.byType(SourceCountCapsule), findsOneWidget);
    expect(find.text('2 sources'), findsOneWidget);
  });

  testWidgets('the watched tick and the new marker never render together', (tester) async {
    final watched = group(item(viewCount: 1), isWatched: true);
    await pump(tester, MobileMediaCard(group: watched, shape: MobileCardShape.portrait, width: 118));
    expect(find.byType(WatchedTick), findsOneWidget);
    expect(find.byType(NewEpisodeDot), findsNothing);

    // NewEpisodeDot maps only to `newBadgeLabel == 'NEW EPISODE'` (a show
    // with unwatched, recently-added episodes) — a plain movie's `NEW` has
    // no marker on this card, per the fase-1 plan's stap-4 spec.
    final newEpisode = group(
      item(
        kind: MediaKind.show,
        addedAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        leafCount: 10,
        viewedLeafCount: 8,
      ),
    );
    await pump(tester, MobileMediaCard(group: newEpisode, shape: MobileCardShape.portrait, width: 118));
    expect(find.byType(WatchedTick), findsNothing);
    expect(find.byType(NewEpisodeDot), findsOneWidget);
  });

  testWidgets('the caption grows to fit a larger text scale without overflowing', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final manager = MultiServerManager();
    final multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(multiServerProvider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<MultiServerProvider>.value(
        value: multiServerProvider,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: Scaffold(
              body: Center(
                child: MobileMediaCard(
                  group: group(item(year: 2021, genres: const ['Science Fiction'])),
                  shape: MobileCardShape.portrait,
                  width: 118,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 430.0]) {
    testWidgets('no overflow at $width pt', (tester) async {
      await pump(
        tester,
        MobileMediaCard(
          group: group(item(year: 2021, genres: const ['Science Fiction'])),
          shape: MobileCardShape.portrait,
          width: 118,
        ),
        width: width,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('missing representative poster uses another source without changing the title or watch state', (
    tester,
  ) async {
    OptimizedMediaImage.debugImageBuilder = (_, path) => Text(path ?? 'NO POSTER');
    addTearDown(() => OptimizedMediaImage.debugImageBuilder = null);
    final primary = item(serverId: 'primary', year: 2021);
    final alternate = item(serverId: 'alternate').copyWith(thumbPath: '/alternate-poster');
    final media = group(primary, extraSources: [alternate], isWatched: true);
    await pump(tester, MobileMediaCard(group: media, shape: MobileCardShape.portrait, width: 118));
    expect(find.text('/alternate-poster'), findsOneWidget);
    expect(find.text('Dune'), findsOneWidget);
    expect(find.byType(WatchedTick), findsOneWidget);
    expect(media.representativeSource.item, same(primary));
  });
}
