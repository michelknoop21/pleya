part of '../../media_detail_screen.dart';

/// The pills and the round actions under the synopsis.
extension _MediaDetailTvActionRow on _MediaDetailScreenState {
  /// A round action, addressable by [id] like every button on the row.
  Widget _tvDetailRoundAction(
    FocusableActionBuildState state,
    String id, {
    required Widget icon,
    required String? label,
    required VoidCallback? onPressed,
  }) {
    return AutomationNode(
      id: AutomationIds.mediaDetailAction,
      instance: id,
      role: 'button',
      label: label,
      focusNode: state.focusNode,
      state: () => {'enabled': onPressed != null},
      child: Pressable(
        onTap: onPressed,
        child: Semantics(
          button: true,
          label: label,
          child: TvDetailRoundButton(focused: state.showFocus, child: icon),
        ),
      ),
    );
  }

  /// The four of T2 (TVUX-22): Play with the time left, restart while there is
  /// something to resume, the watchlist and Meer. Rating, watched, trailer,
  /// request and shuffle are rows of that panel. Two things stay on the row
  /// because the panel cannot carry them: watched while offline, where there is
  /// no panel, and the download on Android TV, whose button is also where a
  /// download is resumed or retried.
  Widget _buildTvDetailActionRow(MediaItem metadata) {
    final model = _detailActionModel(metadata);
    final pt = TvHig.of(context);
    final iconSize = TvHig.body * pt;
    final play = model.of(_DetailActionKind.play)!;
    final onPlay = _tvDetailPlayAction(metadata, play.onPressed);
    // A series resumes into an episode, so that is what the ring reads. On a
    // title across servers that is the copy Play starts, at the title's position.
    final target = _tvDetailResumeTarget(metadata);
    final shown = _unifiedResumeItem(metadata) ?? target;
    final durationMs = shown?.durationMs ?? target?.durationMs;
    final resumable = (shown?.viewOffsetMs ?? 0) > 0;
    final progress = resumable && (durationMs ?? 0) > 0
        ? (shown!.viewOffsetMs! / durationMs!).clamp(0.0, 1.0).toDouble()
        : null;
    final season = target?.parentIndex;
    final episode = target?.index;
    final label = [
      if (resumable) t.common.resume else t.common.play,
      if (!metadata.isMovie && !metadata.isEpisode && season != null && episode != null)
        t.unifiedCatalog.discovery.episodeLabel(season: season, episode: episode),
      if (resumable) ?formatPlayButtonTimeLeft(durationMs, shown?.viewOffsetMs),
    ].join(' · ');

    final watchlist = model.of(_DetailActionKind.watchlist);
    final download = model.of(_DetailActionKind.download);
    final more = model.of(_DetailActionKind.more);
    final request = model.of(_DetailActionKind.request);
    void onRestart() => unawaited(_handlePlayFromStartPressed(target ?? metadata));

    return FocusableActionBar(
      spacing: TvDetailLayout.actionGap * pt,
      onFocusChange: _setTvDetailActionRowFocus,
      onNavigateUp: _focusAboveActionRow,
      onNavigateDown: _focusBelowActionRow,
      actions: [
        FocusableAction(
          debugLabel: 'detail_play',
          flexible: true,
          focusNode: _playButtonFocusNode,
          // The page takes its first focus itself; the band above a rail counts
          // on the button.
          autofocus: !_tvDetailUsesPage(_metadata) && InputModeTracker.isKeyboardMode(context),
          onPressed: onPlay,
          builder: (context, state) => AutomationNode(
            id: AutomationIds.mediaDetailPlay,
            role: 'button',
            label: label,
            state: () => {'enabled': onPlay != null, 'resumable': resumable},
            focusNode: _playButtonFocusNode,
            child: Pressable(
              onTap: onPlay,
              child: Semantics(
                button: true,
                child: TvDetailPlayPill(
                  label: label,
                  icon: _getPlayButtonIcon(metadata),
                  progress: progress,
                  focused: state.showFocus,
                  enabled: onPlay != null,
                ),
              ),
            ),
          ),
        ),
        if (resumable && !widget.isOffline)
          FocusableAction(
            debugLabel: 'detail_restart',
            onPressed: onRestart,
            builder: (context, state) => _tvDetailRoundAction(
              state,
              'restart',
              icon: AppIcon(Symbols.replay_rounded, fill: 1, size: iconSize),
              label: t.mediaMenu.playFromBeginning,
              onPressed: onRestart,
            ),
          ),
        if (watchlist != null)
          FocusableAction(
            debugLabel: 'detail_${_DetailActionKind.watchlist.name}',
            onPressed: watchlist.onPressed,
            builder: (context, state) => AutomationNode(
              id: AutomationIds.mediaDetailAction,
              instance: _DetailActionKind.watchlist.name,
              role: 'button',
              label: watchlist.tooltip,
              focusNode: state.focusNode,
              state: () => {'enabled': watchlist.onPressed != null},
              child: Pressable(
                onTap: watchlist.onPressed,
                child: Semantics(
                  button: true,
                  label: watchlist.tooltip,
                  excludeSemantics: true,
                  child: TvDetailLabelButton(
                    label: t.detailActions.watchlist,
                    icon: AppIcon(watchlist.icon!, fill: watchlist.iconFilled ? 1 : 0, size: iconSize),
                    focused: state.showFocus,
                  ),
                ),
              ),
            ),
          ),
        if (widget.isOffline)
          FocusableAction(
            debugLabel: 'detail_${_DetailActionKind.watched.name}',
            onPressed: model.of(_DetailActionKind.watched)!.onPressed,
            builder: (context, state) => _tvDetailRoundAction(
              state,
              _DetailActionKind.watched.name,
              icon: AppIcon(
                metadata.isWatched ? Symbols.remove_done_rounded : Symbols.check_rounded,
                fill: 1,
                size: iconSize,
              ),
              label: metadata.isWatched ? t.tooltips.markAsUnwatched : t.tooltips.markAsWatched,
              onPressed: model.of(_DetailActionKind.watched)!.onPressed,
            ),
          ),
        if (download != null) _tvDetailDownloadAction(metadata, iconSize),
        if (more != null)
          FocusableAction(
            debugLabel: 'detail_more',
            onPressed: more.onPressed,
            builder: (context, state) => AutomationNode(
              id: AutomationIds.mediaDetailAction,
              instance: _DetailActionKind.more.name,
              role: 'button',
              label: t.discover.moreActions,
              focusNode: state.focusNode,
              child: MediaContextMenu(
                key: _contextMenuKey,
                item: _menuItem(metadata),
                onRefresh: (_) => unawaited(_refreshItemInPlace(metadata.id)),
                onPlayTrailer: model.onPlayTrailer,
                onRequest: request?.onPressed,
                // The page's own dialog, so a rating still reaches the other
                // sources of this title.
                onRate: () => _showRatingDialog(context, metadata),
                child: Semantics(
                  button: true,
                  label: t.discover.moreActions,
                  child: TvDetailRoundButton(
                    focused: state.showFocus,
                    child: AppIcon(Symbols.more_vert_rounded, fill: 1, size: iconSize),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// A season tab with no episode of its own in hand, for whatever reason. Play
  /// must not fall back here: that fallback is the first episode of the series.
  bool _tvDetailSeasonHasNoEpisode(MediaItem target) =>
      target.isSeason && target.id != _metadata.id && _seasonNextEpisode == null;

  /// Off while the page is on its way or its retry card stands in the row, both
  /// of which say so themselves. A season that really is empty says why.
  VoidCallback? _tvDetailPlayAction(MediaItem target, VoidCallback? play) {
    if (!_tvDetailSeasonHasNoEpisode(target)) return play;
    if (_episodeListHasMore) return play;
    if (_isLoadingSeasonEpisodes || _seasonEpisodesFirstPageError) return null;
    return () => showAppSnackBar(context, t.messages.noEpisodesFoundGeneral);
  }

  /// What Play starts, for the ring and the restart button.
  MediaItem? _tvDetailResumeTarget(MediaItem metadata) {
    if (metadata.isMovie || metadata.isEpisode) return metadata;
    if (metadata.isShow) {
      final onDeck = _onDeckEpisode;
      return onDeck == null ? null : _fresh(onDeck);
    }
    final next = _seasonNextEpisode;
    return next == null ? null : _fresh(next);
  }
}
