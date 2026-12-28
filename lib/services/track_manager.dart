import 'dart:async';

import '../mpv/mpv.dart';

import '../media/media_item.dart';
import '../media/track_language_choice.dart';
import '../media/media_server_user_profile.dart';
import '../media/media_source_info.dart';
import '../media/playback_language_intent.dart';
import '../media/playback_language_notice.dart';
import '../services/pleya_profile_language_preference_store.dart';
import '../services/settings_service.dart';
import '../services/storage_service.dart';
import '../services/track_preference_store.dart';
import '../services/track_selection_service.dart';
import '../utils/app_logger.dart';
import '../utils/external_ids.dart';
import '../utils/language_codes.dart';
import '../utils/track_label_builder.dart';

/// Persists a track choice for the current part to the server.
/// Backends that persist through another path (Jellyfin uses playback progress
/// stream indexes) or lack server-side stream selection leave this null.
/// [trackType] is `'audio'` or `'subtitle'`.
typedef TrackPreferencePersister =
    Future<void> Function({required int partId, required String trackType, int? streamID});

/// Mirrors a remembered language choice onto the show's own Plex preferences,
/// so devices Pleya's iCloud sync cannot reach (Android, Windows) and the
/// official Plex clients start the next episode the same way.
///
/// Only Plex has a per-series override; Jellyfin leaves this null and relies on
/// the local store alone. [subtitleMode] follows Plex's own encoding:
/// 0 manually selected, 1 shown with foreign audio, 2 always enabled.
typedef SeriesLanguagePersister =
    Future<void> Function({
      required String seriesRatingKey,
      String? audioLanguage,
      String? subtitleLanguage,
      int? subtitleMode,
    });

/// Manages track (audio + subtitle) lifecycle: external subtitle loading,
/// automatic track selection, server preference sync, and cycling.
///
/// Follows the same manager pattern as [VideoFilterManager]:
/// constructed with a [Player] + callbacks, mutated via public setters,
/// disposed when the player screen tears down.
class TrackManager {
  final Player player;

  /// Returns false once the owning widget is unmounted or disposed.
  final bool Function() isActive;

  /// Optional hook for persisting a track choice to Plex immediately. `null`
  /// for backends with a different persistence path (Jellyfin) or no
  /// server-side track preferences.
  final TrackPreferencePersister? persistTrackPreference;

  /// Optional hook for writing the remembered language onto the show's Plex
  /// preferences. Null for backends without a per-series override (Jellyfin).
  final SeriesLanguagePersister? persistSeriesLanguage;

  /// Optional per-user language preferences, translated by the backend adapter.
  final String? serverAccountId;
  final bool Function()? isServerLanguageCurrent;
  final Future<TrackLanguageChoice?> Function(String itemId)? readServerLanguage;
  final Future<void> Function(String itemId, TrackLanguageChoice choice)? persistServerLanguage;

  /// Asks the server that plays for the show's TMDB and TVDB numbers, so a
  /// deliberate choice is also kept where the other copy of the series finds
  /// it (DEC-XXX). Null where there is no server to ask, as offline.
  final Future<ExternalIds?> Function(MediaItem item)? readSeriesIds;

  /// Resolves the user's profile settings (may be null during loading).
  final MediaServerUserProfile? Function() getProfileSettings;

  /// Waits until profile settings are available (offline path).
  final Future<void> Function() waitForProfileSettings;

  /// Shows a transient message to the user (e.g., snackbar).
  final void Function(String message, {Duration? duration})? showMessage;

  /// Reports a language decision worth telling the viewer about — mockups
  /// 31 C and 31 D.
  ///
  /// Semantic, not a sentence: the player screen owns the wording and the
  /// toast, so this manager never has to know what a toast is. Null on every
  /// path that has no surface to show one on, which is every test and every
  /// background reload.
  final void Function(PlaybackLanguageNotice notice)? onLanguageNotice;

  // ── Mutable configuration (updated on episode navigation) ──────────

  MediaItem metadata;
  MediaSourceInfo? mediaInfo;

  /// What the viewer changed by hand earlier in this playback session — layer 1
  /// of DEC-109.
  ///
  /// Owned by the player screen rather than by this manager: a manager is
  /// rebuilt per item, and the whole point of the session layer is that it
  /// survives the jump to the next episode while the resolved tracks do not.
  PlaybackLanguageIntent? sessionIntent;

  AudioTrack? preferredAudioTrack;
  SubtitleTrack? preferredSubtitleTrack;
  SubtitleTrack? preferredSecondarySubtitleTrack;

  // ── Internal state ─────────────────────────────────────────────────

  bool waitingForExternalSubsTrackSelection = false;
  bool _externalSubtitleAddsInFlight = false;
  final Set<String> _expectedExternalSubtitleUris = {};
  bool _isApplyingTrackSelection = false;
  bool Function()? _externalSubtitleSelectionScope;
  List<SubtitleTrack> _lastExternalSubtitles = const [];

  /// The selected subtitle is a deferred track, so post-open selection leaves subtitles alone.
  bool subtitleArrivesLater = false;
  StreamSubscription<Tracks>? _trackLoadingSubscription;
  Timer? _subtitleFallbackTimer;
  Timer? _trackSelectionFallbackTimer;

  /// Cached external subtitles for re-use after backend fallback.
  List<SubtitleTrack> get lastExternalSubtitles => _lastExternalSubtitles;

  TrackManager({
    required this.player,
    required this.isActive,
    this.persistTrackPreference,
    this.persistSeriesLanguage,
    this.serverAccountId,
    this.isServerLanguageCurrent,
    this.readServerLanguage,
    this.persistServerLanguage,
    this.readSeriesIds,
    required this.getProfileSettings,
    required this.waitForProfileSettings,
    required this.metadata,
    this.mediaInfo,
    this.sessionIntent,
    this.preferredAudioTrack,
    this.preferredSubtitleTrack,
    this.preferredSecondarySubtitleTrack,
    this.showMessage,
    this.onLanguageNotice,
  }) {
    _lookUpSeriesIds(metadata);
  }

  // ── External subtitles ─────────────────────────────────────────────

  /// Cache external subtitles for backend fallback recovery.
  void cacheExternalSubtitles(List<SubtitleTrack> externalSubtitles) {
    _lastExternalSubtitles = externalSubtitles;
    _expectedExternalSubtitleUris
      ..clear()
      ..addAll(externalSubtitles.map((s) => s.uri).whereType<String>());
  }

  /// Add external subtitle tracks to the player in metadata order.
  ///
  /// MPV assigns subtitle track IDs in completion order, so parallel sub-adds
  /// make the track list nondeterministic. Keep this ordered for the fallback
  /// paths that cannot attach sidecars through loadfile.
  Future<void> addExternalSubtitles(
    List<SubtitleTrack> externalSubtitles, {
    Future<void>? waitUntilReady,
    bool Function()? isCurrent,
  }) async {
    bool live() => isActive() && (isCurrent?.call() ?? true);
    if (waitingForExternalSubsTrackSelection) _externalSubtitleSelectionScope = isCurrent;
    if (externalSubtitles.isEmpty || !live()) return;

    _externalSubtitleAddsInFlight = true;
    _expectedExternalSubtitleUris.clear();
    try {
      if (waitUntilReady != null) {
        try {
          await waitUntilReady;
        } catch (e) {
          appLogger.w('Continuing external subtitle load after readiness wait failed', error: e);
        }
        if (!live()) return;
      }

      appLogger.d('Adding ${externalSubtitles.length} external subtitle(s) to player');

      for (final subtitleTrack in externalSubtitles.where((s) => s.uri != null)) {
        if (!live()) return;
        try {
          await player.addSubtitleTrack(
            uri: subtitleTrack.uri!,
            title: subtitleTrack.title,
            language: subtitleTrack.language,
            select: subtitleTrack.isDefault,
          );
          if (!live()) return;
          _expectedExternalSubtitleUris.add(subtitleTrack.uri!);
          appLogger.d('Added external subtitle: ${subtitleTrack.title ?? subtitleTrack.uri}');
        } catch (e) {
          appLogger.w('Failed to add external subtitle: ${subtitleTrack.title ?? subtitleTrack.uri}', error: e);
        }
      }
    } finally {
      _externalSubtitleAddsInFlight = false;
    }
  }

  /// Resume playback after external subtitles have been loaded (or failed).
  /// Sets up a 3-second fallback in case playbackRestart doesn't fire.
  Future<void> resumeAfterSubtitleLoad({bool Function()? isCurrent}) async {
    bool live() => isActive() && (isCurrent?.call() ?? true);
    _externalSubtitleSelectionScope = isCurrent;
    if (!live()) return;

    try {
      await player.play();
      if (!live()) return;
      final pos = player.state.position;
      try {
        await player.seek(pos.inMilliseconds > 0 ? pos : Duration.zero);
      } catch (e) {
        appLogger.w('Non-critical seek after subtitle load failed', error: e);
      }
    } catch (e) {
      // play() failed — clear the flag immediately since playbackRestart won't fire
      appLogger.w('Resume after subtitle load failed, applying track selection directly', error: e);
      waitingForExternalSubsTrackSelection = false;
      if (!live()) return;
      applyTrackSelectionWhenReady(isCurrent: isCurrent);
      return;
    }

    if (!live()) return;
    // Fallback if playbackRestart doesn't fire
    _subtitleFallbackTimer?.cancel();
    _subtitleFallbackTimer = Timer(const Duration(seconds: 3), () {
      if (waitingForExternalSubsTrackSelection && live()) {
        waitingForExternalSubsTrackSelection = false;
        applyTrackSelectionWhenReady(isCurrent: isCurrent);
      }
    });
  }

  // ── Track selection ────────────────────────────────────────────────

  /// Apply track selection once tracks are available.
  /// If tracks are not yet loaded, subscribes to the stream.
  void applyTrackSelectionWhenReady({bool Function()? isCurrent}) {
    bool live() => isActive() && (isCurrent?.call() ?? true);
    if (!live()) return;
    final currentTracks = player.state.tracks;
    if (_tracksReadyForSelection(currentTracks)) {
      applyTrackSelection(isCurrent: isCurrent);
    } else {
      _trackLoadingSubscription?.cancel();
      _trackLoadingSubscription = player.streams.tracks.listen((tracks) {
        if (!live() || !_tracksReadyForSelection(tracks)) return;

        _trackLoadingSubscription?.cancel();
        _trackLoadingSubscription = null;
        _trackSelectionFallbackTimer?.cancel();
        _trackSelectionFallbackTimer = null;
        applyTrackSelection(isCurrent: isCurrent);
      });

      _trackSelectionFallbackTimer?.cancel();
      _trackSelectionFallbackTimer = Timer(const Duration(seconds: 5), () {
        if (!live()) return;
        _trackLoadingSubscription?.cancel();
        _trackLoadingSubscription = null;
        applyTrackSelection(isCurrent: isCurrent);
      });
    }
  }

  bool _tracksReadyForSelection(Tracks tracks) {
    // Native sub-add can finish before its track-list event; do not resolve against a partial list.
    if (_externalSubtitleAddsInFlight ||
        !_expectedExternalSubtitleUris.every((uri) => tracks.subtitle.any((track) => track.uri == uri)))
      return false;
    final hasAnyTracks = tracks.audio.isNotEmpty || tracks.subtitle.isNotEmpty;
    if (!hasAnyTracks) return false;

    final info = mediaInfo;
    if (info == null || tracks.subtitle.isNotEmpty) return true;

    // Plex can legitimately report subtitles without selecting one. During an
    // in-place item reload Android clears the old track list before the new
    // demuxed subtitles arrive; applying selection at the first audio-only
    // update would treat that temporary empty subtitle list as an explicit
    // server "off" decision and leave the next episode without selectable subs.
    return info.subtitleTracks.isEmpty;
  }

  Future<TrackSelectionService?> _selectionService(MediaSourceInfo? sourceInfo, bool Function() live) async {
    await waitForProfileSettings();
    if (!live()) return null;

    final profileSettings = getProfileSettings();
    if (!live()) return null;

    // Re-read per item: episode navigation swaps [metadata] underneath us,
    // and the choice may have arrived from another device via iCloud since
    // the last item started.
    final storedChoice = await TrackPreferenceStore.read(
      metadata,
      serverAccountId: serverAccountId,
      // A server that keeps the choice itself is read under its own key only:
      // what the other copy chose reaches it through [_lookUpSeriesIds], which
      // leaves alone what the server holds.
      seriesIds: readServerLanguage == null ? knownSeriesIds() : null,
    );
    if (!live()) return null;
    _selectionReadFor = metadata;
    final localChoice = storedChoice?.fromServer == true ? null : storedChoice;
    TrackLanguageChoice? serverChoice = storedChoice?.fromServer == true ? storedChoice : null;
    var answered = false;
    if (live() && readServerLanguage != null) {
      try {
        serverChoice = await readServerLanguage!(metadata.id);
        answered = true;
      } catch (e) {
        appLogger.w('Failed to read server language preference', error: e);
      }
    }
    if (answered && live()) {
      await TrackPreferenceStore.cacheServerChoice(
        metadata,
        serverChoice,
        serverAccountId: serverAccountId,
        isCurrent: live,
      );
    }
    final stickyChoice = localChoice == null
        ? serverChoice
        : TrackLanguageChoice(
            audioLanguage: localChoice.hasAudio ? localChoice.audioLanguage : serverChoice?.audioLanguage,
            audioTitle: localChoice.audioTitle,
            subtitleLanguage: localChoice.hasSubtitle ? localChoice.subtitleLanguage : serverChoice?.subtitleLanguage,
            subtitleTitle: localChoice.subtitleTitle,
            subtitleForced: localChoice.hasSubtitle
                ? localChoice.subtitleForced
                : (serverChoice?.subtitleForced ?? false),
            subtitlesOff: localChoice.hasSubtitle ? localChoice.subtitlesOff : (serverChoice?.subtitlesOff ?? false),
            updatedAt: localChoice.updatedAt,
          );
    if (!live()) return null;

    // The global layer is the Pleya profile and applies to every backend
    // alike — Plex, Jellyfin, Pleya Server, offline (DEC-109 lid 5). Read
    // per item for the same reason the series preference is: it may have
    // arrived from another device via iCloud since the last one started.
    //
    // The one-time initialisation runs here as well as on the settings page,
    // because those are the two doors into this preference and a viewer may
    // reach either first. It is guarded and idempotent.
    await PleyaProfileLanguagePreferenceStore.ensureInitialised(profileSettings);
    if (!live()) return null;
    final globalPreferences = await PleyaProfileLanguagePreferenceStore.read();
    if (!live()) return null;

    return TrackSelectionService(
      player: player,
      profileSettings: profileSettings,
      metadata: metadata,
      plexMediaInfo: sourceInfo,
      stickyChoice: stickyChoice,
      globalPreferences: globalPreferences,
      sessionIntent: sessionIntent,
    );
  }

  /// Resolve source tracks before HLS removes the unselected streams. Uses the same preference owner as post-open selection.
  Future<({int? audioStreamId, int? subtitleStreamId})> selectSourceTracks(
    MediaSourceInfo sourceInfo, {
    bool Function()? isCurrent,
  }) async {
    final live = await _languageGuard(isCurrent);
    final service = await _selectionService(sourceInfo, live);
    if (service == null || !live()) throw StateError('Playback selection is no longer current');
    final audio = service.selectAudioTrack([
      for (final track in sourceInfo.audioTracks)
        AudioTrack(
          id: '${track.id}',
          language: track.languageCode,
          title: track.title,
          codec: track.codec,
          channels: track.channels,
          isDefault: track.selected,
        ),
    ], preferredAudioTrack)?.track;
    final subtitle = service
        .selectSubtitleTrack(
          [
            for (final track in sourceInfo.subtitleTracks)
              SubtitleTrack(
                id: '${track.id}',
                language: track.languageCode,
                title: track.title,
                codec: track.codec,
                isDefault: track.selected,
                isForced: track.forced,
                isExternal: track.isExternal,
              ),
          ],
          preferredSubtitleTrack,
          audio,
        )
        .track;
    return (
      audioStreamId: int.tryParse(audio?.id ?? ''),
      subtitleStreamId: subtitle.id == 'no' ? 0 : int.tryParse(subtitle.id),
    );
  }

  /// Core track selection: delegates to [TrackSelectionService].
  Future<void> applyTrackSelection({bool Function()? isCurrent}) async {
    if (!isActive() || _isApplyingTrackSelection) return;

    _isApplyingTrackSelection = true;
    try {
      final live = await _languageGuard(isCurrent);
      if (!live()) return;
      final trackService = await _selectionService(mediaInfo, live);
      if (trackService == null || !live()) return;
      final settingsService = await SettingsService.getInstance();
      if (!live()) return;

      await trackService.selectAndApplyTracks(
        preferredAudioTrack: preferredAudioTrack,
        preferredSubtitleTrack: preferredSubtitleTrack,
        preferredSecondarySubtitleTrack: preferredSecondarySubtitleTrack,
        defaultPlaybackSpeed: settingsService.read(SettingsService.defaultPlaybackSpeed),
        isCurrent: live,
        skipSubtitles: subtitleArrivesLater,
        onAudioTrackChanged: (track, {required userInitiated}) =>
            onAudioTrackChanged(track, userInitiated: userInitiated, isCurrent: live),
        onSubtitleTrackChanged: (track, {required userInitiated}) =>
            onSubtitleTrackChanged(track, userInitiated: userInitiated, isCurrent: live),
        onLanguageNotice: (notice) {
          if (live()) onLanguageNotice?.call(notice);
        },
      );
    } catch (e) {
      appLogger.w('Failed to apply track selection', error: e);
    } finally {
      _isApplyingTrackSelection = false;
      // The other copy's choice came in while this selection ran, after it
      // had read the store: once more, with that choice.
      final again = _reselectFor;
      _reselectFor = null;
      if (again != null && _mayReselect(again)) applyTrackSelectionWhenReady();
    }
  }

  /// Called when playbackRestart fires — checks the flag and applies selection.
  void onPlaybackRestart() {
    if (waitingForExternalSubsTrackSelection) {
      if (_externalSubtitleAddsInFlight) return;
      waitingForExternalSubsTrackSelection = false;
      final scope = _externalSubtitleSelectionScope;
      _externalSubtitleSelectionScope = null;
      applyTrackSelectionWhenReady(isCurrent: scope);
    }
  }

  // ── Backend fallback ───────────────────────────────────────────────

  /// Handle ExoPlayer → MPV backend switch: re-add external subs and reapply selection.
  Future<void> onBackendSwitched() async {
    appLogger.i('Player backend switched from ExoPlayer to MPV (native fallback)');

    if (_lastExternalSubtitles.isNotEmpty && !player.attachesExternalSubtitlesAtOpen) {
      try {
        await addExternalSubtitles(_lastExternalSubtitles);
      } catch (e) {
        appLogger.w('Failed to re-add external subtitles after backend switch', error: e);
      }
    }

    if (!isActive()) return;

    applyTrackSelectionWhenReady();
  }

  // ── Track cycling (remote/keyboard shortcuts) ──────────────────────

  /// Cycle to the next subtitle track and save the preference.
  void cycleSubtitleTrack() {
    final tracks = player.state.tracks.subtitle.where((t) => t.id != 'auto').toList();
    if (tracks.isEmpty) return;

    final current = player.state.track.subtitle;
    final currentIndex = tracks.indexWhere((t) => t.id == current?.id);
    final nextIndex = (currentIndex + 1) % tracks.length;
    final next = tracks[nextIndex];
    player.selectSubtitleTrack(next);
    onSubtitleTrackChanged(next);

    if (isActive()) {
      final label = next.id == 'no'
          ? 'Subtitles: Off'
          : 'Subtitles: ${TrackLabelBuilder.subtitleLabel(title: next.title, language: next.language, codec: next.codec, forced: next.isForced, index: nextIndex).joined}';
      showMessage?.call(label, duration: const Duration(seconds: 1));
    }
  }

  /// Cycle to the next audio track and save the preference.
  void cycleAudioTrack() {
    final tracks = player.state.tracks.audio.where((t) => t.id != 'auto' && t.id != 'no').toList();
    if (tracks.length <= 1) return;

    final current = player.state.track.audio;
    final currentIndex = tracks.indexWhere((t) => t.id == current?.id);
    final nextIndex = (currentIndex + 1) % tracks.length;
    final next = tracks[nextIndex];
    player.selectAudioTrack(next);
    onAudioTrackChanged(next);

    if (isActive()) {
      final label =
          'Audio: ${TrackLabelBuilder.audioLabel(title: next.title, language: next.language, codec: next.codec, channels: next.channelsCount, index: nextIndex).joined}';
      showMessage?.call(label, duration: const Duration(seconds: 1));
    }
  }

  // ── Server preference sync ─────────────────────────────────────────

  /// Handle an audio track becoming active.
  ///
  /// [userInitiated] is the whole distinction of DEC-109 lid 1. True means a
  /// person picked this track, so it becomes the session intent and — with
  /// "Onthoud keuzes per serie" on — the series preference. False means
  /// automatic resolution landed here, and then only the source is told which
  /// stream is playing: a resolution is never written back as a wish.
  Future<void> onAudioTrackChanged(AudioTrack track, {bool userInitiated = true, bool Function()? isCurrent}) async {
    if (!(isCurrent?.call() ?? true)) return;
    if (userInitiated) _viewerChoseOn = metadata;
    if (userInitiated) await _rememberAudioLanguage(track, isCurrent: isCurrent);
    if (!(isCurrent?.call() ?? true)) return;

    final info = mediaInfo;
    final partId = await _guardTrackChange(info);
    if (!(isCurrent?.call() ?? true)) return;
    if (partId == null || info == null) return;

    int? streamID = _matchTrackByAttributes(
      mpvLanguage: track.language,
      mpvTitle: track.title,
      plexTracks: info.audioTracks,
      getLanguageCode: (t) => t.languageCode,
      getDisplayTitle: (t) => t.displayTitle,
      getTitle: (t) => t.title,
      getId: (t) => t.id,
    );

    if (streamID != null) {
      appLogger.d('Matched audio by lang/title: streamID $streamID');
    } else {
      final matchedPlex = findPlexTrackForMpvAudio(track, info.audioTracks, allMpvTracks: player.state.tracks.audio);
      streamID = matchedPlex?.id;
      if (streamID != null) {
        appLogger.d('Matched audio by properties: streamID $streamID');
      } else {
        appLogger.e('Could not match audio track to any Plex track');
      }
    }

    if (!(isCurrent?.call() ?? true)) return;
    await _saveTrackPreferences(partId: partId, trackType: 'audio', streamID: streamID);
  }

  /// Handle a subtitle track becoming active. See [onAudioTrackChanged] for
  /// what [userInitiated] decides.
  Future<void> onSubtitleTrackChanged(
    SubtitleTrack track, {
    bool userInitiated = true,
    bool Function()? isCurrent,
  }) async {
    if (!(isCurrent?.call() ?? true)) return;
    if (userInitiated) _viewerChoseOn = metadata;
    if (userInitiated) await _rememberSubtitleLanguage(track, isCurrent: isCurrent);
    if (!(isCurrent?.call() ?? true)) return;

    final info = mediaInfo;
    final partId = await _guardTrackChange(info);
    if (!(isCurrent?.call() ?? true)) return;
    if (partId == null) return;

    int? streamID;

    if (track.id == 'no') {
      streamID = 0;
      appLogger.i('User turned subtitles off, saving preference');
    } else if (info != null) {
      streamID = _matchTrackByAttributes(
        mpvLanguage: track.language,
        mpvTitle: track.title,
        plexTracks: info.subtitleTracks,
        getLanguageCode: (t) => t.languageCode,
        getDisplayTitle: (t) => t.displayTitle,
        getTitle: (t) => t.title,
        getId: (t) => t.id,
      );

      if (streamID != null) {
        appLogger.d('Matched subtitle by lang/title: streamID $streamID');
      } else {
        final matchedPlex = findPlexTrackForMpvSubtitle(
          track,
          info.subtitleTracks,
          allMpvTracks: player.state.tracks.subtitle,
        );
        streamID = matchedPlex?.id;
        if (streamID != null) {
          appLogger.d('Matched subtitle by properties: streamID $streamID');
        } else {
          appLogger.e('Could not match subtitle track to any Plex track');
        }
      }
    }

    if (!(isCurrent?.call() ?? true)) return;
    await _saveTrackPreferences(partId: partId, trackType: 'subtitle', streamID: streamID);
  }

  /// Handle secondary subtitle track changes — no server save needed.
  void onSecondarySubtitleTrackChanged(SubtitleTrack track) {
    // Secondary subtitle preference is carried via player.state.track.secondarySubtitle
    // which is automatically read during episode navigation. No additional state needed.
  }

  // ── Remembered language per series/movie ───────────────────────────

  Future<bool> _remembersTrackSelections() async =>
      (await PleyaProfileLanguagePreferenceStore.read()).rememberPerSeries;

  /// Store the language behind [track] for this title. Runs before
  /// [_guardTrackChange] on purpose: that guard bails out for backends without
  /// a server-side stream write (Jellyfin), which would otherwise never
  /// remember anything at all.
  Future<void> _rememberAudioLanguage(AudioTrack track, {bool Function()? isCurrent}) async {
    isCurrent = await _languageGuard(isCurrent, server: false);
    if (!isCurrent()) return;
    final language = track.language;
    // A track without a language code says nothing about what to pick on the
    // next episode, so leave the previous choice alone rather than clear it.
    if (language == null || language.isEmpty) return;

    // The session layer holds regardless of the remember switch: turning
    // "Onthoud keuzes per serie" off means the choice stops at this playback,
    // not that it stops at this episode (DEC-109 lid 3).
    sessionIntent = _mergeSessionIntent(audioLanguage: language, audioTitle: track.title);

    await TrackPreferenceStore.saveAudio(
      metadata,
      language: language,
      title: track.title,
      isCurrent: isCurrent,
      serverAccountId: serverAccountId,
      seriesIds: knownSeriesIds(),
      ownOnly: readServerLanguage != null,
    );
    if (!isCurrent()) return;
    await announceRememberedChoice(kind: LanguageTrackKind.audio, language: language);
    await _mirrorSeriesLanguageToServer(isCurrent: isCurrent, chosen: LanguageTrackKind.audio);
  }

  Future<void> _rememberSubtitleLanguage(SubtitleTrack track, {bool Function()? isCurrent}) async {
    isCurrent = await _languageGuard(isCurrent, server: false);
    if (!isCurrent()) return;
    if (track.id == 'no') {
      sessionIntent = _mergeSessionIntent(subtitlesOff: true);
      await TrackPreferenceStore.saveSubtitle(
        metadata,
        off: true,
        isCurrent: isCurrent,
        serverAccountId: serverAccountId,
        seriesIds: knownSeriesIds(),
        ownOnly: readServerLanguage != null,
      );
      if (!isCurrent()) return;
      await announceRememberedChoice(kind: LanguageTrackKind.subtitles, subtitlesOff: true);
    } else {
      final language = track.language;
      if (language == null || language.isEmpty) return;
      sessionIntent = _mergeSessionIntent(
        subtitleLanguage: language,
        subtitleTitle: track.title,
        subtitleForced: track.isForced,
      );
      await TrackPreferenceStore.saveSubtitle(
        metadata,
        language: language,
        title: track.title,
        forced: track.isForced,
        isCurrent: isCurrent,
        serverAccountId: serverAccountId,
        seriesIds: knownSeriesIds(),
        ownOnly: readServerLanguage != null,
      );
      if (!isCurrent()) return;
      await announceRememberedChoice(kind: LanguageTrackKind.subtitles, language: language);
    }
    await _mirrorSeriesLanguageToServer(isCurrent: isCurrent, chosen: LanguageTrackKind.subtitles);
  }

  /// Tell the viewer what just happened to their choice — mockup 31 C.
  ///
  /// Public because there are two paths into a deliberate choice, not one.
  /// While Plex transcodes, the pickers do not change an mpv track: they select
  /// a different source stream and reload, which never reaches
  /// [onSubtitleTrackChanged]. `episode_navigation.dart` writes the preference
  /// itself on that path, and calls this so the transport does not decide
  /// whether the viewer gets told.
  ///
  /// Says which of the two promises was actually made: with "Onthoud keuzes per
  /// serie" on the choice became the series preference, and with it off it
  /// holds for this playback and nothing was stored (DEC-109 lid 3). Naming the
  /// wrong one would be the toast lying about what is on disk.
  ///
  /// The unchanged global preference is part of the sentence because that is
  /// the question this toast exists to answer: a viewer who switches one series
  /// to English wants to know they have not just changed everything.
  Future<void> announceRememberedChoice({
    required LanguageTrackKind kind,
    String? language,
    bool subtitlesOff = false,
  }) async {
    final notify = onLanguageNotice;
    if (notify == null) return;
    final global = await PleyaProfileLanguagePreferenceStore.read();
    if (!isActive()) return;
    notify(
      LanguageChoiceRemembered(
        kind: kind,
        language: language,
        subtitlesOff: subtitlesOff,
        storedForSeries: global.rememberPerSeries,
        globalLanguage: kind == LanguageTrackKind.audio ? global.audioLanguage : global.subtitleLanguage,
        seriesTitle: metadata.grandparentTitle ?? metadata.title,
      ),
    );
  }

  /// Fold one deliberate choice into the session intent, keeping whatever the
  /// viewer decided about the other track type earlier in this playback.
  PlaybackLanguageIntent _mergeSessionIntent({
    String? audioLanguage,
    String? audioTitle,
    String? subtitleLanguage,
    String? subtitleTitle,
    bool subtitleForced = false,
    bool subtitlesOff = false,
  }) {
    final current = sessionIntent;
    final touchesSubtitles = subtitlesOff || subtitleLanguage != null;
    return PlaybackLanguageIntent(
      origin: PlaybackIntentOrigin.session,
      audioLanguage: audioLanguage ?? current?.audioLanguage,
      audioTitle: audioLanguage != null ? audioTitle : current?.audioTitle,
      subtitleLanguage: touchesSubtitles ? subtitleLanguage : current?.subtitleLanguage,
      subtitleTitle: touchesSubtitles ? subtitleTitle : current?.subtitleTitle,
      subtitleForced: touchesSubtitles ? subtitleForced : (current?.subtitleForced ?? false),
      subtitlesOff: touchesSubtitles ? subtitlesOff : (current?.subtitlesOff ?? false),
    );
  }

  /// Push the remembered choice onto the show's own Plex preferences. Episodes
  /// only: movies have no per-item language override.
  ///
  /// A server that keeps the choice itself gets only [chosen], the field the
  /// viewer just picked, and what an earlier pick could not send. The rest of
  /// the stored choice may come from the other copy of the series, and the
  /// server may hold something else for it.
  Future<void> _mirrorSeriesLanguageToServer({bool Function()? isCurrent, LanguageTrackKind? chosen}) async {
    if (!(isCurrent?.call() ?? true)) return;
    if (!(await PleyaProfileLanguagePreferenceStore.read()).rememberPerSeries) return;
    if (!(isCurrent?.call() ?? true)) return;
    final personal = persistServerLanguage;
    if (personal != null) {
      if (chosen == null) return;
      _unsentToServer.add(chosen);
      // Kept on this device either way; the next choice sends it along.
      if (!(isServerLanguageCurrent?.call() ?? true)) return;
      final stored = await TrackPreferenceStore.read(metadata, serverAccountId: serverAccountId);
      if (!(isCurrent?.call() ?? true) || stored == null) return;
      // Only what goes out now is ticked off: a field picked while this is
      // under way still has to follow.
      final sending = {..._unsentToServer};
      final audio = sending.contains(LanguageTrackKind.audio);
      final subtitle = sending.contains(LanguageTrackKind.subtitles);
      final choice = TrackLanguageChoice(
        audioLanguage: audio ? stored.audioLanguage : null,
        audioTitle: audio ? stored.audioTitle : null,
        subtitleLanguage: subtitle ? stored.subtitleLanguage : null,
        subtitleTitle: subtitle ? stored.subtitleTitle : null,
        subtitleForced: subtitle && stored.subtitleForced,
        subtitlesOff: subtitle && stored.subtitlesOff,
        updatedAt: stored.updatedAt,
      );
      if (choice.isEmpty) return;
      try {
        await personal(TrackPreferenceStore.serverSeriesKeyFor(metadata), choice);
        _unsentToServer.removeAll(sending);
      } catch (e) {
        appLogger.w('Failed to save server language preference', error: e);
      }
      return;
    }
    final persist = persistSeriesLanguage;
    final seriesRatingKey = metadata.grandparentId;
    if (persist == null || seriesRatingKey == null || seriesRatingKey.isEmpty) return;
    if (!isActive()) return;

    final choice = await TrackPreferenceStore.read(
      metadata,
      serverAccountId: serverAccountId,
      seriesIds: knownSeriesIds(),
    );
    if (!(isCurrent?.call() ?? true)) return;
    if (choice == null || choice.isEmpty) return;

    try {
      await persist(
        seriesRatingKey: seriesRatingKey,
        audioLanguage: choice.audioLanguage,
        subtitleLanguage: choice.plexSubtitleLanguage,
        subtitleMode: choice.plexSubtitleMode,
      );
    } catch (e) {
      appLogger.w('Failed to mirror language choice onto the series', error: e);
    }
  }

  /// The show's TMDB and TVDB numbers for [item] as far as they are known
  /// now, null otherwise. They are what lets the other copy of a series find
  /// this choice ([TrackPreferenceStore.sharedSeriesKeysFor]).
  ///
  /// Never waits: asking the server is a request, and neither the start of
  /// playback nor a choice the viewer just made may hang on it. The answer is
  /// asked for when the manager is built; when it comes, [_lookUpSeriesIds]
  /// brings the stored entries in line.
  ExternalIds? knownSeriesIds([MediaItem? item]) {
    final target = item ?? metadata;
    _lookUpSeriesIds(target);
    return _seriesIds[_showKey(target)];
  }

  final Map<String, ExternalIds> _seriesIds = {};
  final Set<String> _seriesIdLookups = {};

  /// The item whose stored choice the last selection read.
  MediaItem? _selectionReadFor;

  /// The item to select tracks for once more when the running selection ends.
  MediaItem? _reselectFor;

  /// The item the viewer picked a track on by hand. A choice taken over from
  /// the other copy is never applied over that, whether or not the track
  /// carried a language code.
  MediaItem? _viewerChoseOn;

  bool _disposed = false;

  /// What the viewer chose here and a server that keeps the choice itself has
  /// not received yet.
  final Set<LanguageTrackKind> _unsentToServer = {};

  bool _mayReselect(MediaItem item) =>
      !_disposed && isActive() && identical(metadata, item) && !identical(_viewerChoseOn, item);

  static String? _showKey(MediaItem item) {
    final show = item.grandparentId;
    return show == null ? null : '${item.serverId}|$show';
  }

  /// Asks once a show, a failed answer included. A choice saved meanwhile sits
  /// under the server's own key; the answer shares it. A newer choice from the
  /// other copy is taken over, sent to the server like any choice, and applied
  /// if this item already started without it.
  void _lookUpSeriesIds(MediaItem item) {
    final read = readSeriesIds;
    final key = _showKey(item);
    if (read == null || key == null || !_seriesIdLookups.add(key)) return;
    unawaited(() async {
      try {
        // Asked before anything is awaited, so the request is under way while
        // playback opens.
        final answer = read(item);
        unawaited(answer.then<void>((_) {}, onError: (_) {}));
        final storage = await StorageService.getInstance();
        final scope = storage.activeUserScope();
        final ids = await answer;
        if (ids == null) return;
        _seriesIds[key] = ids;
        // What a server that keeps the choice itself holds for this account.
        // Without its answer nothing is taken over: only sharing is safe.
        TrackLanguageChoice? serverChoice;
        var takeOver = true;
        final readServer = readServerLanguage;
        if (readServer != null) {
          try {
            serverChoice = await readServer(item.id);
          } catch (e) {
            takeOver = false;
            appLogger.d('No server language preference to compare with', error: e);
          }
        }
        if (_disposed) return;
        final tookOver = await TrackPreferenceStore.alignShared(
          item,
          ids,
          serverAccountId: serverAccountId,
          takeOver: takeOver,
          serverChoice: serverChoice,
          isCurrent: () => storage.activeUserScope() == scope && (isServerLanguageCurrent?.call() ?? true),
        );
        if (!tookOver || !_mayReselect(item)) return;
        // To the Plex series, where a transcode picks its stream. Not to a
        // server that keeps the choice itself: it gives no stamp, so this
        // choice is not provably newer than the one it has.
        if (persistServerLanguage == null) {
          await _mirrorSeriesLanguageToServer(isCurrent: () => _mayReselect(item));
        }
        if (!identical(_selectionReadFor, item) || !_mayReselect(item)) return;
        if (_isApplyingTrackSelection) {
          _reselectFor = item;
        } else {
          applyTrackSelectionWhenReady();
        }
      } catch (e) {
        appLogger.d('No provider numbers for the series language preference', error: e);
      }
    }());
  }

  /// [server] false leaves out whether the server is the current one: a
  /// choice the viewer makes is kept on this device and holds for the session
  /// whatever the server is doing, and only sending it there waits.
  Future<bool Function()> _languageGuard(bool Function()? upstream, {bool server = true}) async {
    final item = metadata;
    final storage = await StorageService.getInstance();
    final scope = storage.activeUserScope();
    return () =>
        isActive() &&
        identical(metadata, item) &&
        storage.activeUserScope() == scope &&
        (!server || (isServerLanguageCurrent?.call() ?? true)) &&
        (upstream?.call() ?? true);
  }

  // ── Private helpers ────────────────────────────────────────────────

  /// Common guard checks for track change handlers.
  Future<int?> _guardTrackChange(MediaSourceInfo? info) async {
    if (!await _remembersTrackSelections()) return null;

    if (persistTrackPreference == null) return null;

    if (info == null) {
      appLogger.w('No media info available, cannot save stream selection');
      return null;
    }

    final partId = info.getPartId();
    if (partId == null) {
      appLogger.w('No part ID available, cannot save stream selection');
    }
    return partId;
  }

  /// Save the stream selection for the current part to the server.
  Future<void> _saveTrackPreferences({required int partId, required String trackType, int? streamID}) async {
    try {
      if (!isActive()) return;
      final persist = persistTrackPreference;
      if (persist == null) {
        return;
      }
      await persist(partId: partId, trackType: trackType, streamID: streamID);
      appLogger.d('Successfully saved $trackType stream selection');
    } catch (e) {
      appLogger.e('Failed to save $trackType stream selection', error: e);
    }
  }

  /// Match an mpv track against Plex tracks by language and title.
  int? _matchTrackByAttributes<T>({
    required String? mpvLanguage,
    required String? mpvTitle,
    required List<T> plexTracks,
    required String? Function(T) getLanguageCode,
    required String? Function(T) getDisplayTitle,
    required String? Function(T) getTitle,
    required int Function(T) getId,
  }) {
    final normalizedLang = _iso6391To6392(mpvLanguage);

    for (final plexTrack in plexTracks) {
      final matchLang = getLanguageCode(plexTrack) == normalizedLang;
      final matchTitle = (mpvTitle == null || mpvTitle.isEmpty)
          ? true
          : (getDisplayTitle(plexTrack) == mpvTitle || getTitle(plexTrack) == mpvTitle);

      if (matchLang && matchTitle) {
        return getId(plexTrack);
      }
    }
    return null;
  }

  /// Convert ISO 639-1 code (e.g. "fr") to ISO 639-2/B (e.g. "fre"). Plex
  /// streams use the 3-letter form.
  static String? _iso6391To6392(String? code) {
    if (code == null || code.isEmpty) return null;
    final lang = code.split('-').first.toLowerCase();

    try {
      final variations = LanguageCodes.getVariations(lang);
      for (final variation in variations) {
        if (variation.length == 3) {
          return variation;
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Clean up subscriptions.
  void dispose() {
    _disposed = true;
    _expectedExternalSubtitleUris.clear();
    _externalSubtitleAddsInFlight = false;
    _externalSubtitleSelectionScope = null;
    _trackLoadingSubscription?.cancel();
    _trackLoadingSubscription = null;
    _subtitleFallbackTimer?.cancel();
    _subtitleFallbackTimer = null;
    _trackSelectionFallbackTimer?.cancel();
    _trackSelectionFallbackTimer = null;
  }
}
