import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/unified/source_availability.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/navigation/tv/tv_content_route_registry.dart';
import 'package:pleya/navigation/tv/tv_navigation_coordinator.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/screens/tv/tv_media_source_picker_route.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/overlay_sheet.dart';

import '../../test_helpers/prefs.dart';
import '../../test_helpers/tv_discovery_fixtures.dart';

void main() {
  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
  });

  for (final backend in MediaBackend.values) {
    for (final kind in [MediaKind.episode, MediaKind.movie]) {
      testWidgets('More info opens selected $backend $kind details despite play preferences', (tester) async {
        final settings = await SettingsService.getInstance();
        await settings.write(SettingsService.episodeAction, EpisodeAction.play);
        await settings.write(SettingsService.continueWatchingAction, ContinueWatchingAction.play);
        final item = MediaItem(
          id: 'episode',
          backend: backend,
          kind: kind,
          title: 'Episode',
          grandparentId: 'series',
          grandparentTitle: 'Series',
          parentId: 'season',
          parentIndex: 2,
          index: 3,
          serverId: 'chosen-server',
        );
        final group = (kind == MediaKind.episode ? tvDiscoveryEpisodeGroup : tvDiscoveryGroup)('continue-group', [
          item.copyWith(id: 'other-episode', grandparentId: 'other-series', serverId: 'other-server'),
          item,
        ]);
        TvNestedRoute? opened;
        Future<Object?> capture(TvNestedRoute route) async {
          opened = route;
          return null;
        }

        tvContentRouteRegistry.attach(capture);
        addTearDown(() => tvContentRouteRegistry.detach(capture));
        late BuildContext context;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (c) {
                context = c;
                return const SizedBox();
              },
            ),
          ),
        );
        final restore = TvFocusRestoreTarget(itemId: group.groupId, containerId: 'continueWatching');
        final activation = activateUnifiedMediaGroup(
          context,
          group: group,
          intent: UnifiedActivationIntent.details,
          forceDetails: true,
          environment: const UnifiedActivationEnvironment(availabilityFor: _online),
          restoreTarget: restore,
        );
        await tester.runAsync(() => activation);
        expect(opened, isNotNull);
        final detail = opened!.builder(context) as MediaDetailScreen;
        expect(detail.metadata.id, kind == MediaKind.episode ? 'series' : 'episode');
        expect(detail.metadata.serverId, 'chosen-server');
        expect(detail.initialSeasonId, kind == MediaKind.episode ? 'season' : null);
        expect(detail.initialEpisodeId, kind == MediaKind.episode ? 'episode' : null);
        expect(opened!.restoreTarget, same(restore));
        expect(detail.unifiedRouteContext?.sourceKey, 'chosen-server:episode');
      });
    }
  }

  // The page failed to load and the viewer takes another copy. That replaces a
  // page with a page; the Episode Action setting must not turn it into a play.
  testWidgets('another source for an episode page that failed to load opens a page, not the player', (tester) async {
    addTearDown(SelectKeyUpSuppressor.clearSuppression);
    final settings = await SettingsService.getInstance();
    await settings.write(SettingsService.episodeAction, EpisodeAction.play);
    MediaItem episode(String server) => MediaItem(
      id: 'episode-$server',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      title: 'Episode',
      grandparentId: 'series-$server',
      grandparentTitle: 'Series',
      parentId: 'season-$server',
      parentIndex: 2,
      index: 3,
      serverId: server,
      serverName: server,
    );
    final group = tvDiscoveryEpisodeGroup('continue-group', [episode('a'), episode('b')]);
    final opened = <TvNestedRoute>[];
    Future<Object?> capture(TvNestedRoute route) async {
      opened.add(route);
      return null;
    }

    tvContentRouteRegistry.attach(capture);
    addTearDown(() => tvContentRouteRegistry.detach(capture));
    late BuildContext context;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: InputModeTracker(
            child: OverlaySheetHost(
              child: Builder(
                builder: (c) {
                  context = c;
                  return const Scaffold(body: SizedBox.expand());
                },
              ),
            ),
          ),
        ),
      ),
    );
    var onlyA = true;
    unawaited(
      activateUnifiedMediaGroup(
        context,
        group: group,
        intent: UnifiedActivationIntent.details,
        forceDetails: true,
        environment: UnifiedActivationEnvironment(
          availabilityFor: (source) =>
              onlyA && source.serverId.value == 'b' ? SourceAvailability.offline : SourceAvailability.online,
        ),
      ),
    );
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await settle();
    final first = opened.single.builder(context) as MediaDetailScreen;
    expect(first.metadata.serverId, 'a');

    onlyA = false;
    unawaited(first.onChangeSource!(context, first.unifiedRouteContext!, pageFailed: true));
    await settle();
    Focus.maybeOf(tester.element(find.text('b')), scopeOk: true)!.requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await settle();

    expect(opened, hasLength(2));
    expect((opened.last.builder(context) as MediaDetailScreen).metadata.id, 'series-b');
  });
}

SourceAvailability _online(UnifiedMediaSource source) =>
    source.serverId.value == 'chosen-server' ? SourceAvailability.online : SourceAvailability.offline;
