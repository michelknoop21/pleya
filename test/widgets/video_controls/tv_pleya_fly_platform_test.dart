import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/services/airplay_service.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/video_controls/desktop_video_controls.dart';
import 'package:pleya/widgets/video_controls/tv_info_panel.dart';
import 'package:pleya/widgets/video_controls/tv_info_panel/tv_panel_types.dart';
import 'package:pleya/widgets/video_controls/tv_info_panel/tv_panel_widgets.dart';

import 'tv_player_harness.dart';

/// AN-7: the player decides once, in `canHandoff`, whether Pleya Fly is
/// offered. The bar button and the panel row must agree on both TVs.
void main() {
  setUpTvPlayerEnvironment();
  setUp(() => AirPlayService.debugAvailableOverride = false);
  tearDown(() {
    AirPlayService.debugAvailableOverride = null;
    TvDetectionService.debugSetTVOverride(null);
  });

  final button = find.byTooltip('${t.playbackHandoff.button} · ${t.playbackHandoff.description}');

  for (final (name, apple) in [('Apple TV', true), ('Android TV', false)]) {
    testWidgets('Pleya Fly on $name: ${apple ? 'button and row' : 'no button, no row'}', (tester) async {
      if (!apple) {
        TvDetectionService.debugSetAppleTVOverride(false);
        TvDetectionService.debugSetTVOverride(true);
      }
      // With a server id the controls load the playback extras from the cache.
      final cache = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(cache.close);
      PlexApiCache.initialize(cache);
      await pumpTvPlayer(tester, visible: true, serverId: 'srv');
      // The rest of the bar is there, so an absent button is not an empty bar.
      expect(find.byType(DesktopVideoControls), findsOneWidget);
      expect(find.byTooltip(t.videoControls.tracksButton), findsOneWidget);
      expect(button, apple ? findsOneWidget : findsNothing);

      tester.widget<DesktopVideoControls>(find.byType(DesktopVideoControls)).onTvInfoPanelTabRequested!(
        TvInfoPanelRequest.video,
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(TvInfoPanel), findsOneWidget);
      expect(find.widgetWithText(TvPanelRow, 'Sleep Timer', skipOffstage: false), findsOneWidget);
      expect(
        find.widgetWithText(TvPanelRow, t.playbackHandoff.button, skipOffstage: false),
        apple ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}
