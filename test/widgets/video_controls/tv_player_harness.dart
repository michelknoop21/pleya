import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pleya/mpv/mpv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/playback_state_provider.dart';
import 'package:pleya/providers/shader_provider.dart';
import 'package:pleya/screens/video_player/widgets/player_prompt_overlays.dart';
import 'package:pleya/services/apple_tv_remote_touch_service.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/watch_together/providers/watch_together_provider.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/video_controls/player_chrome_controller.dart';
import 'package:pleya/widgets/video_controls/video_controls.dart';
import 'package:pleya/widgets/video_controls/widgets/player_toast_indicator.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';
import '../../test_helpers/watch_together_fakes.dart';

const tvPlayerTestTokens = MonoTokens(
  radiusSm: 8,
  radiusMd: 12,
  space: 8,
  fast: Duration(milliseconds: 1),
  normal: Duration(milliseconds: 1),
  slow: Duration(milliseconds: 1),
  bg: Colors.black,
  surface: Colors.black,
  surfaceElevated: Color(0xFF2F2F2F),
  outline: Colors.white24,
  text: Colors.white,
  textMuted: Colors.white70,
  isLight: false,
  accent: Color(0xFFF42B1F),
  accentAlt: Color(0xFFFFB020),
  splashFactory: NoSplash.splashFactory,
);

/// Calls every arrow-down a swipe, the gesture that opens the info panel.
class SwipeDownTouch extends AppleTvRemoteTouchService {
  @override
  bool isSwipeDirectional(LogicalKeyboardKey key) => key == LogicalKeyboardKey.arrowDown;
}

class ControlsPlayer extends FakeSyncPlayer {
  // A real player reports every move: the strip and the skip marker follow it.
  ControlsPlayer({super.playing, super.position, super.duration, this.subtitle}) {
    reportsPosition = true;
  }

  final SubtitleTrack? subtitle;
  @override
  PlayerState get state => super.state.copyWith(track: TrackSelection(subtitle: subtitle));
  @override
  Future<void> playOrPause() => state.playing ? pause() : play();
  @override
  Future<void> setProperty(String name, String value) async {
    commandLog.add('$name=$value');
  }

  @override
  String get playerType => 'mpv';
}

/// Registers the setUp/tearDown a TV player test needs: English strings, clean
/// prefs, and detection of an Apple TV, or of an Android TV without [appleTv].
void setUpTvPlayerEnvironment({bool appleTv = true}) {
  setUp(() async {
    LocaleSettings.setLocaleSync(AppLocale.en);
    await initializeDateFormatting('en');
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    TvDetectionService.debugSetAppleTVOverride(appleTv);
    TvDetectionService.debugSetTVOverride(true);
  });
  tearDown(() {
    TvDetectionService.debugSetAppleTVOverride(null);
    TvDetectionService.debugSetTVOverride(null);
  });
}

/// The real "Still watching?" card over the player, wired as the screen does it.
class StillWatchingCard {
  final visible = ValueNotifier(false);
  final pause = FocusNode(debugLabel: 'StillWatchingPause');
  final resume = FocusNode(debugLabel: 'StillWatchingContinue');
  int resumed = 0;

  Widget build(PlayerChromeController chrome) => VideoPlayerStillWatchingOverlay(
    visible: visible.value,
    countdown: 30,
    pauseFocusNode: pause,
    continueFocusNode: resume,
    chromeController: chrome,
    onPause: () {},
    onContinue: () => resumed++,
  );

  void dispose() {
    visible.dispose();
    pause.dispose();
    resume.dispose();
  }
}

class TvPlayerRig {
  TvPlayerRig(this.chrome, this.player);
  final PlayerChromeController chrome;
  final ControlsPlayer player;
}

/// The logical canvas of a real set: 1920x1080 through the 1.85 scale on Apple
/// TV, 960x540 on Android TV.
const appleTvCanvas = Size(1920 / 1.85, 1080 / 1.85);
const androidTvCanvas = Size(960, 540);

/// Pumps [PlexVideoControls] on a [canvas] of logical pixels inside an overlay
/// sheet host, with every provider the controls read.
Future<TvPlayerRig> pumpTvPlayer(
  WidgetTester tester, {
  bool visible = false,
  bool playing = false,
  MediaKind kind = MediaKind.movie,
  String? serverId,
  Duration position = const Duration(minutes: 3),
  ValueChanged<bool>? onSheetOpenChanged,
  FocusNode? playNextFocusNode,
  FocusNode? cornerCardEntryFocusNode,
  StillWatchingCard? stillWatching,
  ValueNotifier<bool>? subtitleVisibility,
  SubtitleTrack? subtitle,
  Size canvas = const Size(1920, 1080),
  String title = 'Titel',
  bool canControl = true,
  ValueNotifier<bool>? control,
  bool isLive = false,
}) async {
  final player = ControlsPlayer(
    playing: playing,
    position: position,
    duration: const Duration(minutes: 90),
    subtitle: subtitle,
  );
  addTearDown(player.dispose);
  tester.view.physicalSize = canvas;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final chrome = PlayerChromeController(controlsVisible: visible);
  addTearDown(chrome.dispose);
  final toast = PlayerToastController();
  addTearDown(toast.dispose);
  final watchTogether = WatchTogetherProvider();
  addTearDown(watchTogether.dispose);
  final manager = MultiServerManager();
  addTearDown(manager.dispose);
  final servers = MultiServerProvider(manager, DataAggregationService(manager));
  addTearDown(servers.dispose);
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<WatchTogetherProvider>.value(value: watchTogether),
        ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
        ChangeNotifierProvider<PlaybackStateProvider>(create: (_) => PlaybackStateProvider()),
        ChangeNotifierProvider<ShaderProvider>(create: (_) => ShaderProvider()),
        Provider<AppDatabase>.value(value: db),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: const [tvPlayerTestTokens]),
        home: InputModeTracker(
          child: OverlaySheetHost(
            onOpenChanged: onSheetOpenChanged,
            child: Material(
              type: MaterialType.transparency,
              child: ListenableBuilder(
                listenable: Listenable.merge([stillWatching?.visible, control]),
                builder: (_, _) => Stack(
                  children: [
                    // Stands in for the Play Next card, which owns [playNextFocusNode].
                    if (playNextFocusNode != null)
                      Focus(focusNode: playNextFocusNode, child: const SizedBox(width: 10, height: 10)),
                    // Stands in for the corner card beside the skip button.
                    if (cornerCardEntryFocusNode != null)
                      Focus(focusNode: cornerCardEntryFocusNode, child: const SizedBox(width: 10, height: 10)),
                    PlexVideoControls(
                      player: player,
                      subtitleVisibility: subtitleVisibility,
                      metadata: MediaItem(
                        id: '1',
                        backend: MediaBackend.plex,
                        kind: kind,
                        serverId: serverId,
                        title: title,
                      ),
                      toastController: toast,
                      chromeController: chrome,
                      onNext: null,
                      canControl: control?.value ?? canControl,
                      isLive: isLive,
                      onPrevious: null,
                      playNextFocusNode: playNextFocusNode,
                      cornerCardEntryFocusNode: (stillWatching?.visible.value ?? false)
                          ? stillWatching!.resume
                          : cornerCardEntryFocusNode,
                    ),
                    if (stillWatching != null) stillWatching.build(chrome),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  return TvPlayerRig(chrome, player);
}
