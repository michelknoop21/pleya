part of '../media_detail_screen.dart';

extension _MediaDetailAudioSelector on _MediaDetailScreenState {
  MediaItem? _audioTargetFor(MediaItem metadata) {
    if (metadata.isMovie || metadata.isEpisode) return metadata;
    if (metadata.isShow) return _onDeckEpisode ?? (_episodes.isEmpty ? null : _episodes.first);
    if (metadata.isSeason) return _seasonNextEpisode;
    return null;
  }

  List<MediaAudioTrack> get _detailAudioTracks => _detailFileInfo?.audioTracks ?? const [];
  List<MediaSubtitleTrack> get _detailSubtitleTracks => _detailFileInfo?.subtitleTracks ?? const [];

  /// What the table asked for: the page's item on the chosen source. Another
  /// source is another request, so a source change reloads the table.
  String _detailAudioRequestFor(MediaItem requested) => '${requested.globalKey}>${_routeContext?.sourceKey}';

  bool _isDetailAudioTarget(MediaItem item) {
    final target = _detailAudioTarget;
    return target != null && item.id == target.id && (item.serverId ?? target.serverId) == target.serverId;
  }

  // Offline too: Plex answers getFileInfo from its cache, so a downloaded
  // item keeps its table.
  void _scheduleDetailAudioTracksLoad(MediaItem metadata) {
    final requested = _audioTargetFor(metadata);
    if (requested == null || _detailAudioRequestFor(requested) == _detailAudioRequest) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadDetailAudioTracks(requested));
    });
  }

  /// Loads the table from the server that will play [requested]. The newest
  /// request wins: a source change during a load must not land the tracks of
  /// the previous server on the page.
  Future<void> _loadDetailAudioTracks(MediaItem requested) async {
    final request = _detailAudioRequestFor(requested);
    if (request == _detailAudioRequest) return;
    _detailAudioRequest = request;
    bool superseded() => !mounted || _detailAudioRequest != request;

    // Only when there is something to clear: a load that cannot start leaves
    // the request open for the next build, and a state change here would make
    // that build itself, every frame.
    final tableIsEmpty = _detailAudioTarget == null && _detailFileInfo == null;
    if (!tableIsEmpty) {
      _updateDetailAudioState(() {
        _detailAudioTarget = null;
        _detailFileInfo = null;
        _selectedDetailAudioTrackId = null;
        _selectedDetailSubtitleTrackId = null;
        _detailAudioPickId = null;
        _detailSubtitlePickId = null;
        _detailSubtitlePicked = false;
      });
    }

    try {
      final title = _unifiedTitle;
      final target = title == null ? requested : (await title.targetFor(requested)).item;
      if (superseded()) return;
      final serverId = target.serverId ?? _metadata.serverId;
      final client = serverId == null ? null : context.tryGetMediaClientForServer(ServerId(serverId));
      if (client == null) {
        _detailAudioRequest = null;
        return;
      }
      final described = target.copyWith(
        serverId: serverId,
        serverName: target.serverName ?? _metadata.serverName,
        libraryId: target.libraryId ?? _metadata.libraryId,
        libraryTitle: target.libraryTitle ?? _metadata.libraryTitle,
      );
      _updateDetailAudioState(() => _detailAudioTarget = described);
      // Asked while the file loads, never waited for: the table shows what
      // is known and is set again when the numbers bring another choice.
      final show = _detailShowKey(described);
      _detailSeriesIds = null;
      final numbers = _fetchDetailSeriesIds(client, described);
      final fileInfo = await client.getFileInfo(described);
      if (fileInfo == null || superseded()) return;
      await _showDetailTracksPlaybackStartsWith(described, fileInfo);
      unawaited(
        numbers.then((ids) async {
          if (ids == null || show == null || superseded()) return;
          _detailSeriesIds = (show: show, ids: ids);
          await _showDetailTracksPlaybackStartsWith(described);
        }),
      );
    } catch (e) {
      appLogger.d('Failed to load detail audio tracks', error: e);
    }
  }

  static String? _detailShowKey(MediaItem target) {
    final show = target.grandparentId;
    return target.isEpisode && show != null ? '${target.serverId}|$show' : null;
  }

  /// The show's TMDB and TVDB numbers, asked of the server that will play
  /// while the file loads. Under them stands a choice made on another copy
  /// of the series, which the player reads too.
  Future<ExternalIds?> _fetchDetailSeriesIds(MediaServerClient client, MediaItem target) async {
    final show = target.grandparentId;
    if (_detailShowKey(target) == null || show == null) return null;
    try {
      return await client.fetchExternalIds(show).timeout(const Duration(seconds: 3));
    } catch (e) {
      appLogger.d('No provider numbers for the series of ${target.id}', error: e);
      return null;
    }
  }

  /// The numbers of [target]'s show as far as they are known, never those of
  /// another title the page loaded since. A pick made before they are known
  /// stands under the server's own key; the player shares it.
  ExternalIds? _detailSeriesIdsOf(MediaItem target) {
    final known = _detailSeriesIds;
    return known != null && known.show == _detailShowKey(target) ? known.ids : null;
  }

  /// Sets the table to the tracks the next playback from this page starts
  /// with ([resolveDetailTracks]), the page's own pick included. [loaded]
  /// is the file just loaded, otherwise the one on the page.
  Future<void> _showDetailTracksPlaybackStartsWith(MediaItem target, [MediaFileInfo? loaded]) async {
    final info = loaded ?? _detailFileInfo;
    if (info == null) return;
    final pick = _detailTrackPickFor(target);
    final resolved = await resolveDetailTracks(
      target,
      info,
      audioPick: pick.audio,
      subtitlePick: pick.subtitle,
      seriesIds: _detailSeriesIdsOf(target),
    );
    if (!mounted || !_isDetailAudioTarget(target)) return;
    _updateDetailAudioState(() {
      _detailFileInfo = info;
      _selectedDetailAudioTrackId = resolved.audioId;
      _selectedDetailSubtitleTrackId = resolved.subtitleId;
      _detailPickRemembered = resolved.remembered;
    });
  }

  /// [sheetContext] sits under the page's own OverlaySheetHost, which the
  /// State's context does not.
  Widget _buildMobileTechTable(BuildContext sheetContext, MediaItem metadata) {
    final info = _detailFileInfo;
    final target = _detailAudioTarget;
    // Hoofdstuk 15: a title with one source has nothing to choose, so no row.
    final route = _routeContext;
    final source = route != null && route.hasAlternativeSources ? route : null;
    final sourceRow = source == null
        ? null
        : DetailTechSource(
            label: _unifiedSourceCountLabel(source),
            server: _unifiedSourceParts(source).first,
            onTap: widget.onChangeSource == null ? null : () => unawaited(_changeUnifiedSource(sheetContext)),
          );
    // Changing the source comes before what the source holds: the row is there
    // while the tracks load, and when they never do.
    if (info == null || target == null) return DetailTechTable(source: sourceRow);
    final audio = _detailAudioTracks.where((track) => track.id == _selectedDetailAudioTrackId).firstOrNull;
    final subtitle = _detailSubtitleTracks.where((track) => track.id == _selectedDetailSubtitleTrackId).firstOrNull;
    return DetailTechTable(
      source: sourceRow,
      heading: metadata.isSeason && target.parentIndex != null && target.index != null
          ? t.discover.techEpisode(season: target.parentIndex!, episode: target.index!)
          : null,
      videoLabel: detailVideoLabel(info, item: target),
      audioLabel: audio == null ? null : detailAudioLabel(audio),
      onAudioTap: _detailAudioTracks.length > 1 ? () => unawaited(_chooseDetailAudioTrack(sheetContext)) : null,
      subtitleLabel: subtitle?.label.primary ?? t.common.off,
      onSubtitleTap: _detailSubtitleTracks.isEmpty ? null : () => unawaited(_chooseDetailSubtitleTrack(sheetContext)),
    );
  }

  /// "Sintel · geldt voor deze film" or "… · voor deze serie": an episode's
  /// choice is stored per series ([TrackPreferenceStore.seriesKeyFor]).
  String _trackScopeLabel(MediaItem target) => target.isEpisode
      ? t.discover.trackScopeSeries(title: target.grandparentTitle ?? target.title ?? '')
      : t.discover.trackScopeMovie(title: target.title ?? '');

  /// True for a Pleya Server that keeps the language choice per account, the
  /// same test the player makes before it starts.
  bool _detailServerKeepsChoice(MediaItem target) {
    final serverId = target.serverId ?? _metadata.serverId;
    final client = serverId == null ? null : context.tryGetMediaClientForServer(ServerId(serverId));
    return client is PleyaServerClient &&
        client.connection.accountUserId != null &&
        client.capabilities.trackPreferencePersistence;
  }

  /// Stores the track as the series preference when "per serie onthouden" is
  /// on (the store checks), keeps it as this page's pick for the player, and
  /// shows what playback will then start with. Starts nothing.
  Future<void> _chooseDetailAudioTrack(BuildContext sheetContext) async {
    final target = _detailAudioTarget;
    if (target == null) return;
    final track = await showMobileAudioTrackPickerSheet(
      sheetContext,
      tracks: _detailAudioTracks,
      selectedTrackId: _selectedDetailAudioTrackId,
      scopeLabel: _trackScopeLabel(target),
      remembered: _detailPickRemembered,
    );
    if (track == null || !mounted) return;
    await _applyDetailAudioTrack(target, track);
  }

  /// What a pick does, whichever picker it came from.
  Future<void> _applyDetailAudioTrack(MediaItem target, MediaAudioTrack track) async {
    await rememberDetailAudio(
      target,
      track,
      seriesIds: _detailSeriesIdsOf(target),
      keepsOwn: _detailServerKeepsChoice(target),
    );
    if (!mounted) return;
    _updateDetailAudioState(() => _detailAudioPickId = track.id);
    await _showDetailTracksPlaybackStartsWith(target);
  }

  Future<void> _chooseDetailSubtitleTrack(BuildContext sheetContext) async {
    final target = _detailAudioTarget;
    if (target == null) return;
    final choice = await showMobileSubtitleTrackPickerSheet(
      sheetContext,
      tracks: _detailSubtitleTracks,
      selectedTrackId: _selectedDetailSubtitleTrackId,
      scopeLabel: _trackScopeLabel(target),
      remembered: _detailPickRemembered,
    );
    if (choice == null || !mounted) return;
    await _applyDetailSubtitleTrack(target, choice.track);
  }

  /// [track] null is subtitles off.
  Future<void> _applyDetailSubtitleTrack(MediaItem target, MediaSubtitleTrack? track) async {
    await rememberDetailSubtitle(
      target,
      track,
      seriesIds: _detailSeriesIdsOf(target),
      keepsOwn: _detailServerKeepsChoice(target),
    );
    if (!mounted) return;
    _updateDetailAudioState(() {
      _detailSubtitlePickId = track?.id;
      _detailSubtitlePicked = true;
    });
    await _showDetailTracksPlaybackStartsWith(target);
  }

  /// The tracks picked on this page for [item], for the player to start with.
  /// Held in the page, so the pick also holds when the store keeps nothing
  /// (remembering switched off, or a track without a language code).
  ({AudioTrack? audio, SubtitleTrack? subtitle}) _detailTrackPickFor(MediaItem item) {
    if (!_isDetailAudioTarget(item)) return (audio: null, subtitle: null);
    final audio = _detailAudioTracks.where((track) => track.id == _detailAudioPickId).firstOrNull;
    final subtitle = _detailSubtitleTracks.where((track) => track.id == _detailSubtitlePickId).firstOrNull;
    return (
      audio: audio == null ? null : detailPlayerAudioTrack(audio),
      subtitle: !_detailSubtitlePicked
          ? null
          : subtitle == null
          ? SubtitleTrack.off
          : detailPlayerSubtitleTrack(subtitle),
    );
  }
}
