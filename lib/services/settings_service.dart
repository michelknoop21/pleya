import 'dart:convert';
import '../media/ids.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import '../models/hotkey_model.dart';
import 'image_cache_service.dart';
import 'package:pleya/utils/app_logger.dart';
import '../i18n/strings.g.dart';
import '../models/mpv_config_models.dart';
import '../media/device_display_capabilities.dart' show DisplayResolutionCap;
import '../media/pleya_profile_language_preferences.dart';
import '../media/track_language_choice.dart';
import '../media/unified/remembered_source_choice.dart';
import 'unified_catalog/unified_catalog_filters.dart';
import '../mpv/models.dart' show AudioNormalizationMode;
import 'audio_output_decision.dart' show AudioOutputMode, AudioPriority;
import '../models/external_player_models.dart';
import 'base_shared_preferences_service.dart';
import 'device_performance.dart';
import 'icloud_sync_service.dart';
import 'preferences/preference_mutation.dart';
import 'preferences/preference_reconcile_scheduler.dart';
import 'preferences/preference_refresh.dart';
export 'base_shared_preferences_service.dart'
    show Pref, BoolPref, IntPref, DoublePref, StringPref, NullableStringPref, StringListPref, EnumPref, JsonPref;
import '../models/transcode_quality_preset.dart';
import '../navigation/navigation_tabs.dart';
import '../utils/platform_detector.dart';
import 'trackers/tracker_constants.dart';

enum ThemeMode { system, light, dark, oled }

/// Library density is now an int 1–5 (1 = most compact, 5 = most comfortable).
/// Default is 3.
class LibraryDensity {
  static const int min = 1;
  static const int max = 5;
  static const int defaultValue = 3;

  /// Returns a 0.0–1.0 factor for interpolation (0 = most compact, 1 = most comfortable).
  static double factor(int density) => (density.clamp(min, max) - min) / (max - min);
}

enum ViewMode { grid, list }

enum EpisodePosterMode { seriesPoster, seasonPoster, episodeThumbnail }

enum ContinueWatchingAction { play, details }

enum EpisodeAction { play, details }

enum SubAssOverride { no, yes, scale, force, strip }

/// Resolution ASS/image subtitles are rasterized at.
///
/// iOS/tvOS (avfoundation VO) uses the [screen] vs [video] basis (video is much
/// cheaper on 4K displays; subs can't carry more detail than the video they're
/// typeset against). Android (libass overlay) instead downscales by a fixed
/// fraction of the surface — [screen] is full, and [threeQuarter]/[half]/[third]/
/// [quarter] trade sharpness for raster throughput on render-bound low-end TVs.
enum SubtitleRenderResolution { screen, video, threeQuarter, half, third, quarter }

extension SubtitleRenderScale on SubtitleRenderResolution {
  /// Android libass overlay render scale (fraction of the surface resolution).
  /// Only Android reads this; the iOS-only [video] basis maps to full scale here.
  double get androidRenderScale => switch (this) {
    SubtitleRenderResolution.screen => 1.0,
    SubtitleRenderResolution.video => 1.0,
    SubtitleRenderResolution.threeQuarter => 0.75,
    SubtitleRenderResolution.half => 0.5,
    SubtitleRenderResolution.third => 1 / 3,
    SubtitleRenderResolution.quarter => 0.25,
  };
}

enum DvConversionModePreference { auto, disabled, dv81, hevcStrip }

extension DvConversionModePreferenceNativeValue on DvConversionModePreference {
  String get nativeValue => switch (this) {
    DvConversionModePreference.auto => 'auto',
    DvConversionModePreference.disabled => 'disabled',
    DvConversionModePreference.dv81 => 'dv81',
    DvConversionModePreference.hevcStrip => 'hevc_strip',
  };
}

const String _bufferSizeMigratedKey = 'buffer_size_migrated_to_auto';
const String _legacyUseSeasonPosterKey = 'use_season_poster';
const String _legacyMpvConfigEntriesKey = 'mpv_config_entries';

/// One-time auto-reset migration for buffer size.
class _BufferSizePref extends IntPref {
  const _BufferSizePref() : super('buffer_size');

  @override
  int readFrom(BaseSharedPreferencesService svc) {
    // SharedPreferences updates in-memory cache synchronously, so the
    // unawaited disk-flush futures are safe here (idempotent if re-run).
    if (svc.prefs.getBool(_bufferSizeMigratedKey) != true) {
      svc.prefs.remove(key);
      svc.prefs.setBool(_bufferSizeMigratedKey, true);
    }
    return super.readFrom(svc);
  }
}

/// Migrates from the legacy enum-string format and clamps to 1..5.
class _LibraryDensityPref extends Pref<int> {
  const _LibraryDensityPref() : super('library_density');

  @override
  int readFrom(BaseSharedPreferencesService svc) {
    try {
      final intVal = svc.prefs.getInt(key);
      if (intVal != null) return intVal.clamp(LibraryDensity.min, LibraryDensity.max);
    } on TypeError {
      // Stored value is a String from old enum format — fall through to migration.
    }
    String? strVal;
    try {
      strVal = svc.prefs.getString(key);
    } on TypeError {
      // Value exists but isn't a String either.
    }
    final result = switch (strVal) {
      'compact' => 2,
      'comfortable' => 4,
      _ => LibraryDensity.defaultValue,
    };
    svc.prefs.setInt(key, result);
    return result;
  }

  @override
  Future<void> writeTo(BaseSharedPreferencesService svc, int value) =>
      svc.writeInt(key, value.clamp(LibraryDensity.min, LibraryDensity.max));
}

/// Migrates from the legacy `use_season_poster` boolean key.
class _EpisodePosterModePref extends EnumPref<EpisodePosterMode> {
  const _EpisodePosterModePref()
    : super('episode_poster_mode', values: EpisodePosterMode.values, defaultValue: EpisodePosterMode.episodeThumbnail);

  @override
  EpisodePosterMode readFrom(BaseSharedPreferencesService svc) {
    final legacyValue = svc.prefs.getBool(_legacyUseSeasonPosterKey);
    if (legacyValue != null) {
      final migrated = legacyValue ? EpisodePosterMode.seasonPoster : EpisodePosterMode.seriesPoster;
      svc.prefs.remove(_legacyUseSeasonPosterKey);
      svc.prefs.setString(key, migrated.name);
      return migrated;
    }
    return super.readFrom(svc);
  }
}

/// Stored as the language code; null/empty falls back to the device locale.
class _AppLocalePref extends Pref<AppLocale> {
  const _AppLocalePref() : super('app_locale');

  @override
  AppLocale readFrom(BaseSharedPreferencesService svc) {
    final code = svc.prefs.getString(key);
    if (code == null || code.isEmpty) return AppLocaleUtils.findDeviceLocale();
    return AppLocale.values.asNameMap()[code] ?? AppLocale.en;
  }

  @override
  Future<void> writeTo(BaseSharedPreferencesService svc, AppLocale value) => svc.writeString(key, value.languageCode);
}

/// Mobile-only with a macOS-disabled-by-default rule; forced off on TV and non-mobile platforms.
class _AutoPipPref extends Pref<bool> {
  const _AutoPipPref() : super('auto_pip');

  @override
  bool readFrom(BaseSharedPreferencesService svc) {
    if (!Platform.isAndroid && !Platform.isIOS && !Platform.isMacOS) return false;
    if (PlatformDetector.isTV()) return false;
    return svc.prefs.getBool(key) ?? !Platform.isMacOS;
  }

  @override
  Future<void> writeTo(BaseSharedPreferencesService svc, bool value) => svc.writeBool(key, value);
}

class _UseExternalPlayerPref extends Pref<bool> {
  const _UseExternalPlayerPref() : super('use_external_player');

  @override
  bool readFrom(BaseSharedPreferencesService svc) {
    if (!PlatformDetector.supportsExternalPlayers()) return false;
    return svc.prefs.getBool(key) ?? false;
  }

  @override
  Future<void> writeTo(BaseSharedPreferencesService svc, bool value) => svc.writeBool(key, value);
}

/// The ceiling on normal playback volume. mpv's software volume is a cubic
/// gain applied after the whole filter chain, so anything above unity there is
/// an unlimited boost behind the limiter; the boost lives in the chain instead
/// ([SettingsService.volumeBoost]).
const int kNormalVolumeMax = 100;

/// Normal volume never leaves unity. A stored value above 100 is from before
/// the boost moved into the filter chain, when this pref carried both.
double _clampVolume(double v) => v.clamp(0.0, kNormalVolumeMax.toDouble());

String? _trimEmptyAsNull(String? v) {
  final t = v?.trim();
  return (t == null || t.isEmpty) ? null : t;
}

String _legacyMpvEntriesToText(List<dynamic> entries) {
  final lines = <String>[];
  for (final item in entries) {
    if (item is Map<String, dynamic>) {
      final k = item['key'] as String? ?? '';
      final v = item['value'] as String? ?? '';
      final enabled = item['isEnabled'] as bool? ?? true;
      if (k.isNotEmpty) {
        lines.add(enabled ? '$k=$v' : '#$k=$v');
      }
    }
  }
  return lines.join('\n');
}

class _MpvConfigTextPref extends StringPref {
  const _MpvConfigTextPref() : super('mpv_config_text');

  @override
  String readFrom(BaseSharedPreferencesService svc) {
    final text = svc.prefs.getString(key);
    if (text != null) return text;

    final legacyJson = svc.prefs.getString(_legacyMpvConfigEntriesKey);
    if (legacyJson == null) return '';

    try {
      final migrated = _legacyMpvEntriesToText(json.decode(legacyJson) as List<dynamic>);
      svc.prefs.setString(key, migrated);
      return migrated;
    } catch (e, st) {
      appLogger.w('SettingsService: failed to migrate mpv config', error: e, stackTrace: st);
      return '';
    }
  }
}

List<MpvPreset> _decodeMpvPresets(dynamic raw) {
  return (raw as List).map((e) {
    final map = e as Map<String, dynamic>;
    if (map.containsKey('entries') && !map.containsKey('text')) {
      map['text'] = _legacyMpvEntriesToText(map['entries'] as List);
    }
    return MpvPreset.fromJson(map);
  }).toList();
}

Map<String, String> _defaultKeyboardShortcuts() => {
  'play_pause': 'Space',
  'volume_up': 'Arrow Up',
  'volume_down': 'Arrow Down',
  'seek_forward': 'Arrow Right',
  'seek_backward': 'Arrow Left',
  'seek_forward_large': 'Shift+Arrow Right',
  'seek_backward_large': 'Shift+Arrow Left',
  'fullscreen_toggle': 'F',
  'mute_toggle': 'M',
  'subtitle_toggle': 'S',
  'audio_track_next': 'A',
  'subtitle_track_next': 'Shift+S',
  'chapter_next': 'N',
  'chapter_previous': 'P',
  'speed_increase': 'Plus',
  'speed_decrease': 'Minus',
  'speed_reset': 'R',
  'zoom_in': 'Alt+Plus',
  'zoom_out': 'Alt+Minus',
  'zoom_reset': 'Alt+Backspace',
  'sub_seek_next': 'Ctrl+Right',
  'sub_seek_prev': 'Ctrl+Left',
  'screenshot': 'Ctrl+S',
};

Map<String, HotKey> _defaultKeyboardHotkeys() => {
  'play_pause': const HotKey(key: PhysicalKeyboardKey.space),
  'volume_up': const HotKey(key: PhysicalKeyboardKey.arrowUp),
  'volume_down': const HotKey(key: PhysicalKeyboardKey.arrowDown),
  'seek_forward': const HotKey(key: PhysicalKeyboardKey.arrowRight),
  'seek_backward': const HotKey(key: PhysicalKeyboardKey.arrowLeft),
  'seek_forward_large': const HotKey(key: PhysicalKeyboardKey.arrowRight, modifiers: [HotKeyModifier.shift]),
  'seek_backward_large': const HotKey(key: PhysicalKeyboardKey.arrowLeft, modifiers: [HotKeyModifier.shift]),
  'fullscreen_toggle': const HotKey(key: PhysicalKeyboardKey.keyF),
  'mute_toggle': const HotKey(key: PhysicalKeyboardKey.keyM),
  'subtitle_toggle': const HotKey(key: PhysicalKeyboardKey.keyS),
  'audio_track_next': const HotKey(key: PhysicalKeyboardKey.keyA),
  'subtitle_track_next': const HotKey(key: PhysicalKeyboardKey.keyS, modifiers: [HotKeyModifier.shift]),
  'chapter_next': const HotKey(key: PhysicalKeyboardKey.keyN),
  'chapter_previous': const HotKey(key: PhysicalKeyboardKey.keyP),
  'episode_next': const HotKey(key: PhysicalKeyboardKey.keyN, modifiers: [HotKeyModifier.shift]),
  'episode_previous': const HotKey(key: PhysicalKeyboardKey.keyP, modifiers: [HotKeyModifier.shift]),
  'speed_increase': const HotKey(key: PhysicalKeyboardKey.equal),
  'speed_decrease': const HotKey(key: PhysicalKeyboardKey.minus),
  'speed_reset': const HotKey(key: PhysicalKeyboardKey.keyR),
  'zoom_in': const HotKey(key: PhysicalKeyboardKey.equal, modifiers: [HotKeyModifier.alt]),
  'zoom_out': const HotKey(key: PhysicalKeyboardKey.minus, modifiers: [HotKeyModifier.alt]),
  'zoom_reset': const HotKey(key: PhysicalKeyboardKey.backspace, modifiers: [HotKeyModifier.alt]),
  'sub_seek_next': const HotKey(key: PhysicalKeyboardKey.arrowRight, modifiers: [HotKeyModifier.control]),
  'sub_seek_prev': const HotKey(key: PhysicalKeyboardKey.arrowLeft, modifiers: [HotKeyModifier.control]),
  'shader_toggle': const HotKey(key: PhysicalKeyboardKey.keyG),
  'skip_marker': const HotKey(key: PhysicalKeyboardKey.enter),
  'screenshot': const HotKey(key: PhysicalKeyboardKey.keyS, modifiers: [HotKeyModifier.control]),
};

Map<String, String> _decodeKeyboardShortcuts(dynamic raw) {
  final stored = (raw as Map<String, dynamic>).map((k, v) => MapEntry(k, v.toString()));
  // Merge with defaults so newly-added defaults appear without resetting customizations.
  return {..._defaultKeyboardShortcuts(), ...stored};
}

Map<String, HotKey> _decodeKeyboardHotkeys(dynamic raw) {
  final result = <String, HotKey>{};
  for (final entry in (raw as Map<String, dynamic>).entries) {
    final hk = SettingsService.deserializeHotKey(entry.value as Map<String, dynamic>);
    if (hk != null) result[entry.key] = hk;
  }
  return {..._defaultKeyboardHotkeys(), ...result};
}

class SettingsService extends BaseSharedPreferencesService {
  static const String defaultIntroPattern = r'(?:^|\b)(?:intro(?:duction)?|opening)(?:\b|$)|^op(?:\s?\d+)?$';
  static const String defaultCreditsPattern = r'(?:^|\b)(?:outro|closing|credits?|ending)(?:\b|$)|^ed(?:\s?\d+)?$';

  static const enableDebugLogging = BoolPref('enable_debug_logging', onWrite: setLoggerLevel);
  static const crashReporting = BoolPref('crash_reporting', defaultValue: true);

  /// Sync user settings across Apple devices via iCloud (NSUbiquitousKeyValueStore).
  /// Deliberately excluded from [_resettablePrefs] and denylisted from export/sync
  /// so it never fights itself across devices or survives a settings reset toggled off.
  static const icloudSyncEnabled = BoolPref('icloud_sync_enabled');
  static const enableHardwareDecoding = BoolPref('enable_hardware_decoding', defaultValue: true);
  static const enableHDR = BoolPref('enable_hdr', defaultValue: true);

  /// Recent search queries, most-recent first, capped at 15 by the search UI.
  ///
  /// The device-wide key from before search recency became per profile. Only
  /// the base name now: `SearchRecencyStore` reads and writes it under the
  /// active profile's prefix and deletes this device-wide copy.
  static const searchHistory = StringListPref('search_history');

  /// The titles opened from a search result, most-recent first, each entry a
  /// JSON-encoded `MediaItem`. Drawn as "Recent gezocht" on TV (mockup 36 A);
  /// desktop and mobile keep showing [searchHistory]'s query chips. Capped by
  /// `searchRecentsLimit` in `services/search_recents.dart`, which owns the
  /// read and write.
  /// Base name only, same story as [searchHistory].
  static const searchRecentItems = StringListPref('search_recent_items');
  static const viewMode = EnumPref<ViewMode>('view_mode', values: ViewMode.values, defaultValue: ViewMode.grid);

  /// When this device first ran a version that downloads nested collections
  /// (ms since epoch, 0 = not yet). A sync rule from before then keeps skipping
  /// them, see `SyncRuleExecutor.nestedCollectionsSince`.
  static const nestedCollectionsSince = IntPref('nested_collections_since');
  static const seekTimeSmall = IntPref('seek_time_small', defaultValue: 10);
  static const seekTimeLarge = IntPref('seek_time_large', defaultValue: 30);
  static const rewindOnResume = IntPref('rewind_on_resume');
  static const showHeroSection = BoolPref('show_hero_section', defaultValue: true);
  // On-device personalized recommendation rows (Top Picks, Because you like…,
  // Hidden Gems). Learns locally per profile; nothing leaves the device.
  static const personalizedRecommendations = BoolPref('personalized_recommendations', defaultValue: true);
  // Desktop-only Netflix-style hover-expand card (boxart overlay with quick
  // actions). Defaults on; ignored on non-desktop platforms.
  static const hoverExpandCards = BoolPref('hover_expand_cards', defaultValue: true);
  static const tvFullCardLayout = BoolPref('tv_full_card_layout', defaultValue: false);
  static const focusGlow = BoolPref('focus_glow', defaultValue: true);
  // PB-10 (MOC-20): four Appearance switches for TV, each defaulting to the
  // behavior that predates them.
  static const tvShowTitlesUnderPosters = BoolPref('tv_show_titles_under_posters', defaultValue: true);
  static const tvHeroClearLogo = BoolPref('tv_hero_clear_logo', defaultValue: true);
  static const tvHeroAutoAdvance = BoolPref('tv_hero_auto_advance', defaultValue: true);
  static const tvReduceMotion = BoolPref('tv_reduce_motion', defaultValue: false);
  static const bigPVoice = BoolPref('big_p_voice', defaultValue: true);
  static const useGlobalHubs = BoolPref('use_global_hubs', defaultValue: true);
  static const showServerNameOnHubs = BoolPref('show_server_name_on_hubs');
  static const groupLibrariesByServer = BoolPref('group_libraries_by_server', defaultValue: true);
  static const sleepTimerDuration = IntPref('sleep_timer_duration', defaultValue: 30);
  static const audioSyncOffset = IntPref('audio_sync_offset');
  static const subtitleSyncOffset = IntPref('subtitle_sync_offset');
  static const subtitleSearchLanguage = NullableStringPref('subtitle_search_language');

  /// Normal playback volume, 0 to 100. Never above: a boost is a separate
  /// setting with its own stage in the filter chain ([volumeBoost]).
  static const volume = DoublePref('volume', defaultValue: 100.0, transform: _clampVolume);
  static const rotationLocked = BoolPref('rotation_locked', defaultValue: true);
  static const subtitleFontSize = IntPref('subtitle_font_size', defaultValue: 38);
  static const subtitleTextColor = StringPref('subtitle_text_color', defaultValue: '#FFFFFF');
  static const subtitleBorderSize = IntPref('subtitle_border_size', defaultValue: 3);
  static const subtitleBorderColor = StringPref('subtitle_border_color', defaultValue: '#000000');
  static const subtitleBackgroundColor = StringPref('subtitle_background_color', defaultValue: '#000000');
  static const subtitleBackgroundOpacity = IntPref('subtitle_background_opacity');
  static const subAssOverride = EnumPref<SubAssOverride>(
    'sub_ass_override',
    values: SubAssOverride.values,
    defaultValue: SubAssOverride.no,
  );
  static const subtitleRenderResolution = EnumPref<SubtitleRenderResolution>(
    'subtitle_render_resolution',
    values: SubtitleRenderResolution.values,
    defaultValue: SubtitleRenderResolution.screen,
  );
  static const subtitleBold = BoolPref('subtitle_bold');
  static const subtitleItalic = BoolPref('subtitle_italic');
  static const cleanedOldImageCache = BoolPref('cleaned_old_image_cache');
  static const rememberTrackSelections = BoolPref('remember_track_selections', defaultValue: true);

  /// Mirror a remembered language choice onto the show's Plex preferences.
  /// Reaches devices iCloud cannot (Android, Windows) and the official Plex
  /// clients, at the cost of overwriting what the user set by hand in Plex.
  static const writeSeriesLanguageToServer = BoolPref('write_series_language_to_server', defaultValue: true);
  static const showChapterMarkersOnTimeline = BoolPref('show_chapter_markers_on_timeline', defaultValue: true);
  static const clickVideoTogglesPlayback = BoolPref('click_video_toggles_playback');
  static const autoSkipIntro = BoolPref('auto_skip_intro');
  static const autoSkipCredits = BoolPref('auto_skip_credits');
  static const forceSkipMarkerFallback = BoolPref('force_skip_marker_fallback');
  static const autoSkipDelay = IntPref('auto_skip_delay', defaultValue: 5);
  static const introPattern = StringPref('intro_pattern', defaultValue: defaultIntroPattern);
  static const creditsPattern = StringPref('credits_pattern', defaultValue: defaultCreditsPattern);
  static const customDownloadPathType = NullableStringPref('custom_download_path_type');
  static const downloadOnWifiOnly = BoolPref('download_on_wifi_only');
  static const autoRemoveWatchedDownloads = BoolPref('auto_remove_watched_downloads');

  /// Remembered state of the "Include Specials" toggle on the show download
  /// dialog. Defaults to true (include) so existing behavior is unchanged;
  /// turning it off persists so the next download keeps the choice.
  static const downloadIncludeSpecials = BoolPref('download_include_specials', defaultValue: true);
  static const autoCheckUpdatesOnStartup = BoolPref('auto_check_updates_on_startup', defaultValue: true);
  static const showPerformanceOverlay = BoolPref('show_performance_overlay');
  static const autoHidePerformanceOverlay = BoolPref('auto_hide_performance_overlay', defaultValue: true);
  static const enableDiscordRPC = BoolPref('enable_discord_rpc');
  // Off until the user allows it right after linking Trakt (or under Trakt in
  // Settings): linking alone sends no viewing data back to Trakt.
  static const enableTraktScrobble = BoolPref('enable_trakt_scrobble', defaultValue: false);
  static const enableTraktWatchedSync = BoolPref('enable_trakt_watched_sync', defaultValue: false);
  static const enableMalScrobble = BoolPref('enable_mal_scrobble', defaultValue: true);
  static const enableAnilistScrobble = BoolPref('enable_anilist_scrobble', defaultValue: true);
  static const enableSimklScrobble = BoolPref('enable_simkl_scrobble', defaultValue: true);
  static const matchContentFrameRate = BoolPref('match_content_frame_rate');
  static const tunneledPlayback = BoolPref('tunneled_playback', defaultValue: true);
  static const dvConversionMode = EnumPref<DvConversionModePreference>(
    'dv_conversion_mode',
    values: DvConversionModePreference.values,
    defaultValue: DvConversionModePreference.auto,
  );
  static const defaultQualityPreset = EnumPref<TranscodeQualityPreset>(
    'default_quality_preset',
    values: TranscodeQualityPreset.values,
    defaultValue: TranscodeQualityPreset.original,
  );
  static const autoPlayNextEpisode = BoolPref('auto_play_next_episode', defaultValue: true);
  static const useExoPlayer = BoolPref('use_exoplayer', defaultValue: true);
  static const startupSection = EnumPref<NavigationTabId>(
    'startup_section',
    values: NavigationTabId.values,
    defaultValue: NavigationTabId.discover,
  );
  static const alwaysKeepSidebarOpen = BoolPref('always_keep_sidebar_open');
  static const showUnwatchedCount = BoolPref('show_unwatched_count', defaultValue: true);
  static const showEpisodeNumberOnCards = BoolPref('show_episode_number_on_cards', defaultValue: true);
  static const showSeasonPostersOnTabs = BoolPref('show_season_posters_on_tabs');
  static const hideSpoilers = BoolPref('hide_spoilers');
  // Public reactions from Trakt on a TV detail page. See the privacy page.
  static const showTraktDiscussions = BoolPref('show_trakt_discussions', defaultValue: true);
  // Mirror local-folder playback progress onto matched Plex/Jellyfin items.
  static const syncLocalWatchState = BoolPref('sync_local_watch_state', defaultValue: true);
  static const showNavBarLabels = BoolPref('show_nav_bar_labels', defaultValue: true);
  // Liquid Glass surfaces (tab bar, player, film page, tvOS top bar/panel).
  // See lib/theme/glass/ for the tier/token machinery this gates.
  static const liquidGlass = BoolPref('liquid_glass', defaultValue: false);
  static const globalShaderPreset = StringPref('global_shader_preset', defaultValue: 'none');
  static const requireProfileSelectionOnOpen = BoolPref('require_profile_selection_on_open');
  static const useExternalPlayer = _UseExternalPlayerPref();
  static const forceTvMode = BoolPref('force_tv_mode');
  static const visualEffects = EnumPref<VisualEffectsSetting>(
    'visual_effects',
    values: VisualEffectsSetting.values,
    defaultValue: VisualEffectsSetting.auto,
  );

  /// Ceiling on what this device asks a backend for. A hardware capability
  /// override on the display layer of `DeviceCapabilities`, which is why it is
  /// device-local: it describes this screen and has no business travelling to
  /// another one over iCloud.
  static const displayMaxResolution = EnumPref<DisplayResolutionCap>(
    'display_max_resolution',
    values: DisplayResolutionCap.values,
    defaultValue: DisplayResolutionCap.auto,
  );

  static const ambientLighting = BoolPref('ambient_lighting');

  /// Ambient lighting glow intensity: 'subtle' | 'balanced' | 'bright'.
  static const ambientLightingIntensity = StringPref('ambient_lighting_intensity', defaultValue: 'balanced');

  /// Legacy on/off Dolby passthrough. Superseded by [audioOutputMode]; kept
  /// only so its value can seed that default.
  static const audioPassthrough = BoolPref('audio_passthrough');

  /// Auto / Passthrough / PCM. Auto follows the output route: bitstream Dolby
  /// where the far end decodes it (real Atmos), multichannel PCM where the
  /// route is wide enough, stereo otherwise. Users who had the legacy toggle
  /// on keep forced passthrough; everyone else lands on auto.
  static final audioOutputMode = EnumPref<AudioOutputMode>(
    'audio_output_mode',
    values: AudioOutputMode.values,
    defaultValueProvider: () => instance.read(audioPassthrough) ? AudioOutputMode.passthrough : AudioOutputMode.auto,
  );
  static const audioNormalization = BoolPref('audio_normalization');

  /// Legacy single-axis loudness mode. Superseded by [audioLevelVolume] and
  /// [audioReduceLoudSounds]; kept only so its value can seed their defaults.
  static final audioNormalizationMode = EnumPref<AudioNormalizationMode>(
    'audio_normalization_mode',
    values: AudioNormalizationMode.values,
    defaultValueProvider: () =>
        instance.read(audioNormalization) ? AudioNormalizationMode.normalize : AudioNormalizationMode.off,
  );

  /// Bring every title to the same average level, so Pleya sits where the rest
  /// of the television sits instead of well below it.
  static final audioLevelVolume = BoolPref(
    'audio_level_volume',
    defaultValueProvider: () => instance.read(audioNormalizationMode) != AudioNormalizationMode.off,
  );

  /// Narrow the gap between dialogue and loud effects. Only the old night mode
  /// asked for this, so only night seeds it on.
  static final audioReduceLoudSounds = BoolPref(
    'audio_reduce_loud_sounds',
    defaultValueProvider: () => instance.read(audioNormalizationMode) == AudioNormalizationMode.night,
  );

  /// Which property [AudioOutputMode.auto] protects when they conflict. Someone
  /// who deliberately forced passthrough clearly wanted the object layer, so
  /// their choice carries over rather than being levelled away.
  static final audioPriority = EnumPref<AudioPriority>(
    'audio_priority',
    values: AudioPriority.values,
    defaultValueProvider: () => instance.read(audioOutputMode) == AudioOutputMode.passthrough
        ? AudioPriority.originalDolby
        : AudioPriority.evenVolume,
  );
  static const liveTvDefaultFavorites = BoolPref('live_tv_default_favorites');
  static const matchRefreshRate = BoolPref('match_refresh_rate');
  static const matchDynamicRange = BoolPref('match_dynamic_range');
  static const appLocale = _AppLocalePref();
  static const autoPip = _AutoPipPref();
  static const customDownloadPath = NullableStringPref('custom_download_path');
  static final customRelayUrl = NullableStringPref('custom_relay_url', transform: _trimEmptyAsNull);
  static const recentRooms = NullableStringPref('watch_together_recent_rooms');
  static final companionRemoteLastHostAddress = NullableStringPref(
    'companion_remote_last_host_address',
    transform: _trimEmptyAsNull,
  );

  /// The volume boost, as a linear percentage; 100 is off. Keeps the old
  /// `max_volume` key, because the stored numbers carry over unchanged: what
  /// moved is where the boost is applied. It used to raise mpv's `volume-max`
  /// and `volume` together, a cubic software gain behind the whole filter
  /// chain; it is now a gain stage inside that chain, in front of the limiter
  /// (`AudioLoudness.boostPercent`).
  static final volumeBoost = IntPref('max_volume', defaultValue: 100, transform: (v) => v.clamp(100, 300));
  static final subtitlePosition = IntPref('subtitle_position', defaultValue: 100, transform: (v) => v.clamp(0, 100));
  static final defaultPlaybackSpeed = DoublePref(
    'default_playback_speed',
    defaultValue: 1.0,
    transform: (v) => v.clamp(0.5, 3.0),
  );
  static final defaultBoxFitMode = IntPref('default_box_fit_mode', transform: (v) => v.clamp(0, 2));

  /// Device-local, profile/title-keyed fit and zoom. A display setting chosen
  /// for one screen should not change how that title fills another device.
  static final videoDisplayPreferences = JsonPref<Map<String, dynamic>>(
    'video_display_preferences',
    defaultValue: const {},
    encode: json.encode,
    decode: (raw) => Map<String, dynamic>.from(raw as Map),
  );
  static final displaySwitchDelay = IntPref('display_switch_delay', transform: (v) => v.clamp(0, 10));

  // Dark-first: OLED (true black) is the default on every platform, not just TV.
  static const themeMode = EnumPref<ThemeMode>('theme_mode', values: ThemeMode.values, defaultValue: ThemeMode.oled);
  static const videoPlayerNavigationEnabled = BoolPref(
    'video_player_navigation_enabled',
    defaultValueProvider: TvDetectionService.isTVSync,
  );
  static bool _companionRemoteServerDefault() =>
      companionRemoteServerDefaultFor(desktop: PlatformDetector.isDesktopOS(), appleTv: PlatformDetector.isAppleTV());

  /// Desktop hosts a remote; an Apple TV listens so a phone can hand playback over (A-23).
  @visibleForTesting
  static bool companionRemoteServerDefaultFor({required bool desktop, required bool appleTv}) => desktop || appleTv;

  static const enableCompanionRemoteServer = BoolPref(
    'enable_companion_remote_server',
    // Apple TV listens by default: it is the receiver of a Playback Handoff (A-23).
    defaultValueProvider: _companionRemoteServerDefault,
  );
  static bool _pleyaFlyReceiveDefault() => pleyaFlyReceiveDefaultFor(
    iosHandheld: Platform.isIOS && !PlatformDetector.isTV() && !TvDetectionService.isIOSAppOnMacSync(),
  );

  /// An iPhone or iPad listens for Pleya Fly from the Apple TV while Pleya is
  /// open (A-23d, decision Michel 20 October 2026); nothing else receives one.
  @visibleForTesting
  static bool pleyaFlyReceiveDefaultFor({required bool iosHandheld}) => iosHandheld;

  static const enablePleyaFlyReceive = BoolPref(
    'enable_pleya_fly_receive',
    defaultValueProvider: _pleyaFlyReceiveDefault,
  );
  static const startInFullscreen = BoolPref('start_in_fullscreen');
  static const exitFullscreenOnPlayerClose = BoolPref('exit_fullscreen_on_player_close');

  static const bufferSize = _BufferSizePref();
  static const libraryDensity = _LibraryDensityPref();
  static const episodePosterMode = _EpisodePosterModePref();
  static const continueWatchingAction = EnumPref<ContinueWatchingAction>(
    'continue_watching_action',
    values: ContinueWatchingAction.values,
    defaultValue: ContinueWatchingAction.play,
  );
  static const episodeAction = EnumPref<EpisodeAction>(
    'episode_action',
    values: EpisodeAction.values,
    defaultValue: EpisodeAction.play,
  );
  static const mpvConfigText = _MpvConfigTextPref();

  static final keyboardShortcuts = JsonPref<Map<String, String>>(
    'keyboard_shortcuts',
    defaultValue: _defaultKeyboardShortcuts(),
    encode: json.encode,
    decode: _decodeKeyboardShortcuts,
  );
  static final keyboardHotkeys = JsonPref<Map<String, HotKey>>(
    'keyboard_hotkeys',
    defaultValue: _defaultKeyboardHotkeys(),
    encode: (v) => json.encode(v.map((k, hk) => MapEntry(k, SettingsService.serializeHotKey(hk)))),
    decode: _decodeKeyboardHotkeys,
  );
  static final mediaVersionPreferences = JsonPref<Map<String, int>>(
    'media_version_preferences',
    defaultValue: const {},
    encode: json.encode,
    decode: (raw) => (raw as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int)),
  );

  /// Last hand-picked audio/subtitle language per series or movie, keyed by
  /// `{profileScope}|{grandparentId ?? id}`. The profile scope is part of the
  /// key rather than the pref name so two Plex Home users on one device keep
  /// separate choices while the whole map still travels as a single iCloud
  /// key-value entry. Read and written through `TrackPreferenceStore`.
  static final trackLanguagePreferences = JsonPref<Map<String, TrackLanguageChoice>>(
    'track_language_preferences',
    defaultValue: const {},
    encode: (v) => json.encode(v.map((key, choice) => MapEntry(key, choice.toJson()))),
    decode: (raw) => (raw as Map<String, dynamic>).map(
      (key, value) => MapEntry(key, TrackLanguageChoice.fromJson(value as Map<String, dynamic>)),
    ),
  );

  /// The Pleya profile's own global audio/subtitle preference, keyed by
  /// `{profileScope}` (DEC-109 lid 5).
  ///
  /// The *owner* of the global layer. A Plex account or a Jellyfin user only
  /// speaks for its own server, while the requirement is that the preference
  /// holds for all content across servers and backends, so those remain a
  /// mirror and a one-time seed. Same shape and same reasoning as
  /// [trackLanguagePreferences]: the profile scope lives in the key rather
  /// than the pref name, so two Plex Home users on one device keep separate
  /// preferences while the whole map still travels as one iCloud key-value
  /// entry. Read and written through `PleyaProfileLanguagePreferenceStore` —
  /// never directly, or the write lock is bypassed.
  static final pleyaProfileLanguagePreferences = JsonPref<Map<String, PleyaProfileLanguagePreferences>>(
    'pleya_profile_language_preferences',
    defaultValue: const {},
    encode: (v) => json.encode(v.map((key, prefs) => MapEntry(key, prefs.toJson()))),
    decode: (raw) => (raw as Map<String, dynamic>).map(
      (key, value) => MapEntry(key, PleyaProfileLanguagePreferences.fromJson(value as Map<String, dynamic>)),
    ),
  );

  /// Last hand-picked unified source per canonical title, keyed by
  /// `{profileScope}|{CanonicalMediaIdentity.bucketKey}` (hoofdstuk 14.8).
  /// Same shape and same reasoning as [trackLanguagePreferences]: the profile
  /// scope lives in the key rather than the pref name, so two Plex Home users
  /// on one device keep separate choices while the whole map still travels as
  /// one iCloud key-value entry. Read and written through
  /// `SourcePreferenceStore` — never directly, or the LRU cap and the write
  /// lock are bypassed.
  static final unifiedSourcePreferences = JsonPref<Map<String, RememberedSourceChoice>>(
    'unified_source_preferences',
    defaultValue: const {},
    encode: (v) => json.encode(v.map((key, choice) => MapEntry(key, choice.toJson()))),
    decode: (raw) => (raw as Map<String, dynamic>).map(
      (key, value) => MapEntry(key, RememberedSourceChoice.fromJson(value as Map<String, dynamic>)),
    ),
  );

  /// The profile's default server for duplicate content, keyed by
  /// `{profileScope}` and holding a stable `serverId`.
  ///
  /// A different kind of preference from [unifiedSourcePreferences], and
  /// deliberately a separate pref rather than another entry in that map: this
  /// one is global to the profile and *may* select a source without asking,
  /// while a remembered per-title choice only ever sets the picker's focus.
  /// Collapsing them would make one storage key mean two different amounts of
  /// authority. Read and written through `PreferredServerStore`.
  ///
  /// The value is a server id and never a server name: names are user-editable
  /// and duplicate across servers (case A7), so a name-keyed preference would
  /// silently follow a rename onto the wrong machine.
  /// How each profile last left the Films and Series pages — sort plus the
  /// filters it applied — keyed `{profileScope}|{kind}`.
  ///
  /// A *view* setting, and deliberately a third pref rather than a field on
  /// either of the two above: [unifiedSourcePreferences] and
  /// [preferredUnifiedServer] both answer "which concrete source opens", while
  /// this one answers "what does this page show, in what order", and may never
  /// select a source for anyone. At most two entries per profile, so unlike
  /// [unifiedSourcePreferences] there is no LRU cap to keep. Read and written
  /// through `UnifiedCatalogQueryStore`.
  static final unifiedCatalogPreferences = JsonPref<Map<String, UnifiedCatalogPreferences>>(
    'unified_catalog_preferences',
    defaultValue: const {},
    encode: (v) => json.encode(v.map((key, prefs) => MapEntry(key, prefs.toJson()))),
    decode: (raw) => (raw as Map<String, dynamic>).map(
      (key, value) => MapEntry(key, UnifiedCatalogPreferences.fromJson(value as Map<String, dynamic>)),
    ),
  );

  /// Whether a profile is known to have Live TV — keyed by profile scope.
  ///
  /// A capability, not an availability: read and written through
  /// `TvLiveTvCapabilityStore`, which explains why a negative poll may not
  /// clear it. One entry per profile, so no cap is needed.
  static final tvLiveTvCapability = JsonPref<Map<String, bool>>(
    'tv_live_tv_capability',
    defaultValue: const {},
    encode: json.encode,
    decode: (raw) => (raw as Map<String, dynamic>).map((key, value) => MapEntry(key, value as bool)),
  );

  static final preferredUnifiedServer = JsonPref<Map<String, String>>(
    'preferred_unified_server',
    defaultValue: const {},
    encode: json.encode,
    decode: (raw) => (raw as Map<String, dynamic>).map((key, value) => MapEntry(key, value as String)),
  );

  static final customShaderPresets = JsonPref<List<Map<String, dynamic>>>(
    'custom_shader_presets',
    defaultValue: const [],
    encode: json.encode,
    decode: (raw) => (raw as List).cast<Map<String, dynamic>>(),
  );
  static final selectedExternalPlayer = JsonPref<ExternalPlayer>(
    'selected_external_player',
    defaultValue: KnownPlayers.systemDefault,
    encode: (p) => json.encode(p.toJson()),
    decode: (raw) => ExternalPlayer.fromJson(raw as Map<String, dynamic>),
  );
  static final customExternalPlayers = JsonPref<List<ExternalPlayer>>(
    'custom_external_players',
    defaultValue: const [],
    encode: (v) => json.encode(v.map((p) => p.toJson()).toList()),
    decode: (raw) => (raw as List).map((e) => ExternalPlayer.fromJson(e as Map<String, dynamic>)).toList(),
  );
  static final mpvPresets = JsonPref<List<MpvPreset>>(
    'mpv_config_presets',
    defaultValue: const [],
    encode: (v) => json.encode(v.map((p) => p.toJson()).toList()),
    decode: _decodeMpvPresets,
  );

  static IntPref watchedThresholdPref(ServerId serverId) => IntPref('watched_threshold_$serverId', defaultValue: 90);

  static EnumPref<TrackerLibraryFilterMode> trackerFilterModePref(TrackerService s) => EnumPref(
    'tracker_library_filter_mode_${s.name}',
    values: TrackerLibraryFilterMode.values,
    defaultValue: TrackerLibraryFilterMode.blacklist,
  );

  static StringListPref trackerFilterIdsPref(TrackerService s) =>
      StringListPref('tracker_library_filter_ids_${s.name}');

  SettingsService._();

  static SettingsService? _cachedInstance;

  static Future<SettingsService> getInstance() async {
    _cachedInstance ??= await BaseSharedPreferencesService.initializeInstance(() => SettingsService._());
    return _cachedInstance!;
  }

  /// Synchronous access to the singleton, or null if not yet initialized.
  static SettingsService? get instanceOrNull => _cachedInstance;

  /// Synchronous access to the bootstrapped singleton.
  static SettingsService get instance {
    final instance = _cachedInstance;
    if (instance == null) {
      throw StateError('SettingsService has not been initialized. Call SettingsService.getInstance() first.');
    }
    return instance;
  }

  /// Drop the cached singleton so the next [getInstance] call rebuilds against
  /// the current SharedPreferences state. Test-only — pair with
  /// [BaseSharedPreferencesService.resetForTesting].
  @visibleForTesting
  static void resetForTesting() {
    _cachedInstance = null;
  }

  static Map<String, String> defaultKeyboardShortcuts() => _defaultKeyboardShortcuts();
  static Map<String, HotKey> defaultKeyboardHotkeys() => _defaultKeyboardHotkeys();

  /// Unknown libraries are allowed only when no filter is configured.
  bool isLibraryAllowedForTracker(TrackerService service, String? libraryGlobalKey) {
    final filterIds = read(trackerFilterIdsPref(service));
    final mode = read(trackerFilterModePref(service));
    if (libraryGlobalKey == null) {
      return mode == TrackerLibraryFilterMode.blacklist && filterIds.isEmpty;
    }
    final inList = filterIds.contains(libraryGlobalKey);
    return mode == TrackerLibraryFilterMode.blacklist ? !inList : inList;
  }

  Future<void> removeCustomExternalPlayer(String id) async {
    final players = read(customExternalPlayers).where((p) => p.id != id).toList();
    await write(customExternalPlayers, players);
    if (read(selectedExternalPlayer).id == id) {
      await write(selectedExternalPlayer, KnownPlayers.systemDefault);
    }
  }

  /// Parse raw config text into a `Map<String, String>` (skip blanks and # comments).
  static Map<String, String> parseMpvConfigText(String text) {
    final result = <String, String>{};
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final eqIndex = trimmed.indexOf('=');
      if (eqIndex <= 0) continue;
      final k = trimmed.substring(0, eqIndex).trim();
      final v = trimmed.substring(eqIndex + 1).trim();
      if (k.isNotEmpty) result[k] = v;
    }
    return result;
  }

  /// Save a new preset (overwrites existing with same name).
  Future<void> saveMpvPreset(String name, String text) async {
    final presets = read(mpvPresets).where((p) => p.name != name).toList();
    presets.add(MpvPreset(name: name, text: text, createdAt: DateTime.now()));
    await write(mpvPresets, presets);
  }

  Future<void> deleteMpvPreset(String name) async {
    final presets = read(mpvPresets).where((p) => p.name != name).toList();
    await write(mpvPresets, presets);
  }

  /// Load a preset (replaces current config text).
  Future<void> loadMpvPreset(String name) async {
    final presets = read(mpvPresets);
    final preset = presets.firstWhere((p) => p.name == name, orElse: () => throw Exception('Preset not found: $name'));
    await write(mpvConfigText, preset.text);
  }

  static const _modifierMap = <String, HotKeyModifier>{
    'alt': HotKeyModifier.alt,
    'control': HotKeyModifier.control,
    'shift': HotKeyModifier.shift,
    'meta': HotKeyModifier.meta,
    'capsLock': HotKeyModifier.capsLock,
    'fn': HotKeyModifier.fn,
  };

  static Map<String, dynamic> serializeHotKey(HotKey hotKey) {
    // Use USB HID code for reliable serialization across debug/release modes.
    final usbHidCode = hotKey.key.usbHidUsage.toRadixString(16).padLeft(8, '0');
    return {'key': usbHidCode, 'modifiers': hotKey.modifiers?.map((m) => m.name).toList() ?? []};
  }

  static HotKey? deserializeHotKey(Map<String, dynamic> data) {
    try {
      final keyString = data['key'] as String;
      final modifierNames = (data['modifiers'] as List<dynamic>).cast<String>();
      final modifiers = modifierNames
          .map((name) => _modifierMap[name])
          .where((m) => m != null)
          .cast<HotKeyModifier>()
          .toList();
      // Try parsing as USB HID code first (new format), fall back to string parsing.
      final usbHidCode = int.tryParse(keyString, radix: 16);
      final key = usbHidCode != null ? PhysicalKeyboardKey(usbHidCode) : _findKeyByString(keyString);
      if (key != null) {
        return HotKey(key: key, modifiers: modifiers.isNotEmpty ? modifiers : null);
      }
    } catch (_) {
      // Ignore deserialization errors.
    }
    return null;
  }

  // Pattern-based key name matching (lowercase keys for case-insensitive matching).
  static const _keyNameMap = <String, PhysicalKeyboardKey>{
    'space': PhysicalKeyboardKey.space,
    'backspace': PhysicalKeyboardKey.backspace,
    'delete': PhysicalKeyboardKey.delete,
    'enter': PhysicalKeyboardKey.enter,
    'escape': PhysicalKeyboardKey.escape,
    'tab': PhysicalKeyboardKey.tab,
    'capslock': PhysicalKeyboardKey.capsLock,
    'arrowleft': PhysicalKeyboardKey.arrowLeft,
    'arrowup': PhysicalKeyboardKey.arrowUp,
    'arrowright': PhysicalKeyboardKey.arrowRight,
    'arrowdown': PhysicalKeyboardKey.arrowDown,
    'home': PhysicalKeyboardKey.home,
    'end': PhysicalKeyboardKey.end,
    'pageup': PhysicalKeyboardKey.pageUp,
    'pagedown': PhysicalKeyboardKey.pageDown,
    'equal': PhysicalKeyboardKey.equal,
    'minus': PhysicalKeyboardKey.minus,
  };

  static const _functionKeyMap = <String, PhysicalKeyboardKey>{
    'f1': PhysicalKeyboardKey.f1,
    'f2': PhysicalKeyboardKey.f2,
    'f3': PhysicalKeyboardKey.f3,
    'f4': PhysicalKeyboardKey.f4,
    'f5': PhysicalKeyboardKey.f5,
    'f6': PhysicalKeyboardKey.f6,
    'f7': PhysicalKeyboardKey.f7,
    'f8': PhysicalKeyboardKey.f8,
    'f9': PhysicalKeyboardKey.f9,
    'f10': PhysicalKeyboardKey.f10,
    'f11': PhysicalKeyboardKey.f11,
    'f12': PhysicalKeyboardKey.f12,
  };

  static const _digitKeyMap = <String, PhysicalKeyboardKey>{
    'digit0': PhysicalKeyboardKey.digit0,
    'digit1': PhysicalKeyboardKey.digit1,
    'digit2': PhysicalKeyboardKey.digit2,
    'digit3': PhysicalKeyboardKey.digit3,
    'digit4': PhysicalKeyboardKey.digit4,
    'digit5': PhysicalKeyboardKey.digit5,
    'digit6': PhysicalKeyboardKey.digit6,
    'digit7': PhysicalKeyboardKey.digit7,
    'digit8': PhysicalKeyboardKey.digit8,
    'digit9': PhysicalKeyboardKey.digit9,
  };

  static const _letterKeyMap = <String, PhysicalKeyboardKey>{
    'keya': PhysicalKeyboardKey.keyA,
    'keyb': PhysicalKeyboardKey.keyB,
    'keyc': PhysicalKeyboardKey.keyC,
    'keyd': PhysicalKeyboardKey.keyD,
    'keye': PhysicalKeyboardKey.keyE,
    'keyf': PhysicalKeyboardKey.keyF,
    'keyg': PhysicalKeyboardKey.keyG,
    'keyh': PhysicalKeyboardKey.keyH,
    'keyi': PhysicalKeyboardKey.keyI,
    'keyj': PhysicalKeyboardKey.keyJ,
    'keyk': PhysicalKeyboardKey.keyK,
    'keyl': PhysicalKeyboardKey.keyL,
    'keym': PhysicalKeyboardKey.keyM,
    'keyn': PhysicalKeyboardKey.keyN,
    'keyo': PhysicalKeyboardKey.keyO,
    'keyp': PhysicalKeyboardKey.keyP,
    'keyq': PhysicalKeyboardKey.keyQ,
    'keyr': PhysicalKeyboardKey.keyR,
    'keys': PhysicalKeyboardKey.keyS,
    'keyt': PhysicalKeyboardKey.keyT,
    'keyu': PhysicalKeyboardKey.keyU,
    'keyv': PhysicalKeyboardKey.keyV,
    'keyw': PhysicalKeyboardKey.keyW,
    'keyx': PhysicalKeyboardKey.keyX,
    'keyy': PhysicalKeyboardKey.keyY,
    'keyz': PhysicalKeyboardKey.keyZ,
  };

  static PhysicalKeyboardKey? _findKeyByString(String keyString) {
    final normalized = keyString.toLowerCase();

    // Try extracting USB HID code from toString() output:
    // PhysicalKeyboardKey#ec9ed(usbHidUsage: "0x0007002c", debugName: "Space")
    final usbHidMatch = RegExp(r'usbhidusage: "0x([0-9a-f]+)"').firstMatch(normalized);
    if (usbHidMatch != null) {
      final code = int.tryParse(usbHidMatch.group(1)!, radix: 16);
      if (code != null) return PhysicalKeyboardKey(code);
    }

    for (final entry in _keyNameMap.entries) {
      if (normalized.contains(entry.key)) return entry.value;
    }
    // Function keys before digits to avoid f1 matching f10.
    for (final entry in _functionKeyMap.entries) {
      if (normalized.contains(entry.key)) return entry.value;
    }
    for (final entry in _digitKeyMap.entries) {
      if (normalized.contains(entry.key)) return entry.value;
    }
    for (final entry in _letterKeyMap.entries) {
      if (normalized.contains(entry.key)) return entry.value;
    }

    return null;
  }

  /// Settings that "Reset All Settings" actually resets. Mirrors the original
  /// reset surface — notably excludes user-customized data (intro/credits regex
  /// patterns) and opt-in toggles prior versions didn't reset, so behavior
  /// stays identical for users.
  static List<Pref<Object?>> _resettablePrefs() => [
    enableDebugLogging,
    bufferSize,
    enableHardwareDecoding,
    enableHDR,
    viewMode,
    showHeroSection,
    hoverExpandCards,
    tvShowTitlesUnderPosters,
    tvHeroClearLogo,
    tvHeroAutoAdvance,
    tvReduceMotion,
    continueWatchingAction,
    episodeAction,
    seekTimeSmall,
    seekTimeLarge,
    sleepTimerDuration,
    audioSyncOffset,
    subtitleSyncOffset,
    subtitleSearchLanguage,
    volume,
    volumeBoost,
    subtitleFontSize,
    subtitleTextColor,
    subtitleBorderSize,
    subtitleBorderColor,
    subtitleBackgroundColor,
    subtitleBackgroundOpacity,
    subtitlePosition,
    rememberTrackSelections,
    customDownloadPathType,
    downloadOnWifiOnly,
    downloadIncludeSpecials,
    autoCheckUpdatesOnStartup,
    showPerformanceOverlay,
    autoHidePerformanceOverlay,
    enableDiscordRPC,
    enableTraktScrobble,
    enableTraktWatchedSync,
    enableMalScrobble,
    enableAnilistScrobble,
    enableSimklScrobble,
    matchContentFrameRate,
    tunneledPlayback,
    dvConversionMode,
    defaultPlaybackSpeed,
    defaultBoxFitMode,
    videoDisplayPreferences,
    autoPlayNextEpisode,
    useExoPlayer,
    startupSection,
    alwaysKeepSidebarOpen,
    showUnwatchedCount,
    showEpisodeNumberOnCards,
    showSeasonPostersOnTabs,
    hideSpoilers,
    showTraktDiscussions,
    syncLocalWatchState,
    showNavBarLabels,
    globalShaderPreset,
    requireProfileSelectionOnOpen,
    useExternalPlayer,
    forceTvMode,
    visualEffects,
    displayMaxResolution,
    ambientLighting,
    ambientLightingIntensity,
    audioPassthrough,
    audioOutputMode,
    audioPriority,
    audioNormalization,
    // audioNormalizationMode was missing here, so a reset left the old loudness
    // choice behind while clearing the output mode next to it.
    audioNormalizationMode,
    audioLevelVolume,
    audioReduceLoudSounds,
    themeMode,
    keyboardShortcuts,
    keyboardHotkeys,
    libraryDensity,
    episodePosterMode,
    mediaVersionPreferences,
    appLocale,
    customDownloadPath,
    videoPlayerNavigationEnabled,
    mpvConfigText,
    mpvPresets,
    autoPip,
    customShaderPresets,
    selectedExternalPlayer,
    customExternalPlayers,
    customRelayUrl,
    companionRemoteLastHostAddress,
  ];

  Future<void> resetAllSettings() async {
    final resettable = _resettablePrefs();
    await Future.wait([
      ...resettable.map((p) => prefs.remove(p.key)),
      // Legacy migration sentinels — removed alongside the keys they guarded.
      prefs.remove(_legacyUseSeasonPosterKey),
      prefs.remove(_legacyMpvConfigEntriesKey),
      prefs.remove(_bufferSizeMigratedKey),
      ...TrackerService.values.expand(
        (s) => [prefs.remove(trackerFilterModePref(s).key), prefs.remove(trackerFilterIdsPref(s).key)],
      ),
    ]);
    refreshListenables();
    // A reset carries its own source rather than arriving as a burst of
    // ordinary local writes: the removals must propagate, but they are one
    // deliberate act, so they reconcile as a batch.
    for (final pref in resettable) {
      await BaseSharedPreferencesService.notifyMutation(
        PreferenceMutation.remove(pref.key, source: PreferenceSource.reset),
      );
    }
    // Providers that cached a preference reload from the same signal a remote
    // apply uses; a reset is the local version of the same event.
    PreferenceRefreshBus.instance.invalidateAll();
    await ICloudSyncService.instance?.pushAllIfEnabled(trigger: ReconcileTrigger.reset);
  }

  /// Push current stored values into every active listenable. Use after bulk
  /// operations that bypass [write] (e.g. import-from-file rewrites the
  /// underlying SharedPreferences directly).
  void refreshListenables() {
    refreshActiveListenables();
  }

  Future<void> clearCache() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await PlexImageCacheManager.instance.emptyCache();
  }
}
