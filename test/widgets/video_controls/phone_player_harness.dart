import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/media/media_version.dart';
import 'package:pleya/models/transcode_quality_preset.dart';
import 'package:pleya/mpv/mpv.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/playback_state_provider.dart';
import 'package:pleya/providers/shader_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/watch_together/providers/watch_together_provider.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/video_controls/player_chrome_controller.dart';
import 'package:pleya/widgets/video_controls/video_controls.dart';
import 'package:pleya/widgets/video_controls/widgets/player_toast_indicator.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/watch_together_fakes.dart';

/// A player with tracks whose selection answers like mpv does: the call is
/// logged, the state changes and the stream says so.
class PhonePlayer extends FakeSyncPlayer {
  PhonePlayer({
    this._tracks = const Tracks(),
    this._selection = const TrackSelection(),
    this.supportsSecondarySubtitles = true,
    super.playing,
  }) : super(position: const Duration(minutes: 41), duration: const Duration(minutes: 90));

  Tracks _tracks;
  TrackSelection _selection;
  final _tracksController = StreamController<Tracks>.broadcast();
  final _selectionController = StreamController<TrackSelection>.broadcast();

  @override
  final bool supportsSecondarySubtitles;

  @override
  String get playerType => 'mpv';

  @override
  PlayerState get state => super.state.copyWith(tracks: _tracks, track: _selection);

  @override
  PlayerStreams get streams {
    final base = super.streams;
    return PlayerStreams(
      playing: base.playing,
      completed: base.completed,
      buffering: base.buffering,
      position: base.position,
      duration: base.duration,
      seekable: base.seekable,
      buffer: base.buffer,
      volume: base.volume,
      rate: base.rate,
      tracks: _tracksController.stream,
      track: _selectionController.stream,
      log: base.log,
      error: base.error,
      audioDevice: base.audioDevice,
      audioDevices: base.audioDevices,
      bufferRanges: base.bufferRanges,
      playbackRestart: base.playbackRestart,
      backendSwitched: base.backendSwitched,
    );
  }

  void setTracks(Tracks tracks, TrackSelection selection) {
    _tracks = tracks;
    _tracksController.add(tracks);
    _select(selection);
  }

  void _select(TrackSelection selection) {
    _selection = selection;
    _selectionController.add(selection);
  }

  @override
  Future<void> selectAudioTrack(AudioTrack track) async {
    commandLog.add('audio=${track.id}');
    _select(
      TrackSelection(audio: track, subtitle: _selection.subtitle, secondarySubtitle: _selection.secondarySubtitle),
    );
  }

  @override
  Future<void> selectSubtitleTrack(SubtitleTrack track) async {
    commandLog.add('subtitle=${track.id}');
    _select(TrackSelection(audio: _selection.audio, subtitle: track, secondarySubtitle: _selection.secondarySubtitle));
  }

  @override
  Future<void> selectSecondarySubtitleTrack(SubtitleTrack track) async {
    commandLog.add('secondary=${track.id}');
    _select(
      TrackSelection(
        audio: _selection.audio,
        subtitle: _selection.subtitle,
        secondarySubtitle: track.id == 'no' ? null : track,
      ),
    );
  }

  @override
  Future<void> setProperty(String name, String value) async {
    commandLog.add('$name=$value');
  }
}

/// What the player screen hands its controls for one title.
class PhoneSource {
  final MediaBackend backend;
  final bool offline;
  final bool live;
  final List<MediaVersion> versions;
  final bool transcoding;
  final TranscodeQualityPreset preset;
  final bool serverAudio;
  final List<MediaAudioTrack> audio;
  final int? audioId;
  final bool serverSubtitles;
  final List<MediaSubtitleTrack> subtitles;
  final int? subtitleId;

  const PhoneSource({
    this.backend = MediaBackend.plex,
    this.offline = false,
    this.live = false,
    this.versions = const [],
    this.transcoding = false,
    this.preset = TranscodeQualityPreset.original,
    this.serverAudio = false,
    this.audio = const [],
    this.audioId,
    this.serverSubtitles = false,
    this.subtitles = const [],
    this.subtitleId,
  });
}

class PhonePlayerRig {
  PhonePlayerRig(this.player, this.chrome, this.hasFirstFrame, this.source);
  final PhonePlayer player;
  final PlayerChromeController chrome;
  final ValueNotifier<bool> hasFirstFrame;
  final ValueNotifier<PhoneSource> source;

  /// Player calls and player-screen callbacks, in the order they arrived.
  List<String> get log => player.commandLog;
}

void setUpPhonePlayerEnvironment({AppLocale locale = AppLocale.en}) {
  // Real glyph widths: the test font is a square per letter and overflows
  // rows that fit on a phone.
  setUpAll(loadAppFontsForGoldens);
  setUp(() async {
    await LocaleSettings.setLocale(locale);
    await initializeDateFormatting(locale.languageCode);
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
  });
}

/// The real [PlexVideoControls] in the player's sheet host on an iPhone (or,
/// with [platform] and a tablet [size], another handheld).
Future<PhonePlayerRig> pumpPhonePlayer(
  WidgetTester tester, {
  required PhonePlayer player,
  PhoneSource source = const PhoneSource(),
  Size size = const Size(393, 852),
  TargetPlatform platform = TargetPlatform.iOS,
  double textScale = 1,
  bool firstFrame = true,
  Widget? background,
  GlobalKey? boundary,
}) async {
  addTearDown(player.dispose);
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = size.width > size.height
      ? const FakeViewPadding(left: 59 * 3, right: 59 * 3, bottom: 21 * 3)
      : FakeViewPadding(top: size.height < 700 ? 20 * 3 : 59 * 3, bottom: size.height < 700 ? 0 : 34 * 3);
  tester.view.viewPadding = tester.view.padding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final chrome = PlayerChromeController(controlsVisible: true);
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
  PlexApiCache.initialize(db);
  final hasFirstFrame = ValueNotifier(firstFrame);
  addTearDown(hasFirstFrame.dispose);
  final sources = ValueNotifier(source);
  addTearDown(sources.dispose);
  final log = player.commandLog;
  // Styles without a family use the system face on a device and squares in a
  // test; Inter is close in width.
  final base = monoTheme(dark: true);
  final theme = base.copyWith(
    platform: platform,
    textTheme: base.textTheme.apply(fontFamily: 'Inter'),
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<WatchTogetherProvider>.value(value: watchTogether),
          ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
          ChangeNotifierProvider<PlaybackStateProvider>(create: (_) => PlaybackStateProvider()),
          ChangeNotifierProvider<ShaderProvider>(create: (_) => ShaderProvider()),
          Provider<AppDatabase>.value(value: db),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: InputModeTracker(
            child: OverlaySheetHost(
              overVideo: true,
              child: Material(
                color: Colors.black,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ?background,
                    ValueListenableBuilder(
                      valueListenable: sources,
                      builder: (context, s, _) => PlexVideoControls(
                        player: player,
                        metadata: MediaItem(
                          id: '1',
                          backend: s.backend,
                          kind: MediaKind.movie,
                          title: 'Aurora',
                          // The other backends would look for a cached copy of the item.
                          serverId: s.backend == MediaBackend.plex ? 'server' : null,
                        ),
                        toastController: toast,
                        chromeController: chrome,
                        hasFirstFrame: hasFirstFrame,
                        isOfflinePlayback: s.offline,
                        isLive: s.live,
                        availableVersions: s.versions,
                        selectedMediaIndex: 0,
                        selectedQualityPreset: s.preset,
                        serverSupportsTranscoding: s.transcoding,
                        serverSupportsAudioSelection: s.serverAudio,
                        serverSupportsSubtitleSelection: s.serverSubtitles,
                        sourceAudioTracks: s.audio,
                        selectedAudioStreamId: s.audioId,
                        sourceSubtitleTracks: s.subtitles,
                        selectedSubtitleStreamId: s.subtitleId,
                        onAudioTrackChanged: (track) => log.add('onAudio=${track.id}'),
                        onSubtitleTrackChanged: (track) => log.add('onSubtitle=${track.id}'),
                        onSecondarySubtitleTrackChanged: (track) => log.add('onSecondary=${track.id}'),
                        onPlaybackSourceChanged:
                            ({newMediaIndex, newPreset, newAudioStreamId, newSubtitleStreamId}) async {
                              final change = (newMediaIndex, newPreset?.name, newAudioStreamId, newSubtitleStreamId);
                              log.add('source=$change');
                            },
                        onNext: null,
                        onPrevious: null,
                      ),
                    ),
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
  return PhonePlayerRig(player, chrome, hasFirstFrame, sources);
}

/// Takes the player down and lets its hide timers run out.
Future<void> endPhonePlayer(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 20));
}
