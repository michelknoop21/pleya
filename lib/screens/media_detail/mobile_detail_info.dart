part of '../media_detail_screen.dart';

/// Synopsis, credits, the play button with its icon row and the section
/// headings of the mobile detail page (northstar 06, DEC-131; D-01, DEC-140).
extension _MobileMediaDetailInfo on _MediaDetailScreenState {
  /// Synopsis (reuses [CollapsibleText] unchanged, DEC-109: mobile/desktop
  /// keep this in-place expand rather than the TV "Meer lezen" panel) plus
  /// the compact "Cast: … / Regie: …" text lines from mockup 06/the
  /// serie-detail comp.
  Widget _buildMobileSynopsisAndCredits(BuildContext context, MediaItem metadata) {
    final theme = Theme.of(context);
    final summary = metadata.summary;
    final roles = metadata.roles;
    final directors = metadata.directors;
    final genres = metadata.genres;
    final studio = metadata.studio;
    final mutedStyle = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    Widget labelled(String label, String value) => Text.rich(
      TextSpan(
        style: mutedStyle,
        children: [
          TextSpan(
            text: '$label: ',
            style: mutedStyle?.copyWith(fontWeight: .w600),
          ),
          TextSpan(text: value),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: .start,
      children: [
        // The meta line names the first genres; the whole list only when that
        // line leaves some out.
        if (genres != null && genres.length > MobilePosterHero.metaGenres) ...[
          Text(genres.join(' · '), style: mutedStyle?.copyWith(fontWeight: .w600)),
          const SizedBox(height: 8),
        ],
        if (summary != null && summary.isNotEmpty) ...[
          CollapsibleText(text: summary, maxLines: 6, style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
          const SizedBox(height: 12),
        ],
        if (roles != null && roles.isNotEmpty) labelled(t.discover.cast, roles.take(3).map((r) => r.tag).join(', ')),
        if (directors != null && directors.isNotEmpty) ...[
          const SizedBox(height: 4),
          labelled(t.metadataEdit.director, directors.join(', ')),
        ],
        if (studio != null && studio.isNotEmpty) ...[const SizedBox(height: 4), labelled(t.discover.studio, studio)],
      ],
    );
  }

  /// Play, "play from start" and the icon row (D-01/D-03, DEC-140). Every
  /// tap reuses the handler the TV row and the context menu already call;
  /// Delen and Aanvragen moved into the Meer menu, which this owns
  /// ([_contextMenuKey]) so the app bar's more button opens the same menu.
  Widget _buildMobilePrimaryActions(BuildContext context, MediaItem metadata) {
    final offlineTarget = widget.isOffline ? _offlinePlaybackTarget(metadata) : null;
    final resumeTarget = widget.isOffline
        ? (offlineTarget ?? metadata)
        : metadata.isShow
        ? (_onDeckEpisode ?? metadata)
        : metadata.isSeason
        ? (_seasonNextEpisode ?? metadata)
        : metadata;
    // The copy Play starts: the chosen source may be further along than the
    // one the page shows.
    final resumeItem = widget.isOffline ? resumeTarget : (_unifiedResumeItem(metadata) ?? resumeTarget);
    final viewOffsetMs = resumeItem.viewOffsetMs ?? 0;
    final isResuming = (!widget.isOffline || offlineTarget != null) && viewOffsetMs > 0;
    final detail = StringBuffer();
    if ((metadata.isShow || metadata.isSeason) && resumeTarget.parentIndex != null && resumeTarget.index != null) {
      detail.write(
        '· ${t.unifiedCatalog.discovery.episodeLabel(season: resumeTarget.parentIndex!, episode: resumeTarget.index!)} ',
      );
    }
    final remaining = isResuming
        ? formatPlayButtonTimeLeft(resumeItem.durationMs ?? resumeTarget.durationMs, viewOffsetMs)
        : null;
    if (remaining != null) detail.write('· $remaining');
    final playDetail = detail.toString().trim();

    final (onWatchlist, canOfferWatchlist) = _mobileWatchlistState(context, metadata);
    final trailer = _getPrimaryTrailer();
    final seerrConfigured = context.watch<SeerrProvider?>()?.isConfigured ?? false;
    final canDownload =
        !metadata.isShow && !widget.isOffline && !PlatformDetector.isAppleTV() && _sourceTakesDownloads(metadata);

    void openMore() {
      final box = _contextMenuKey.currentContext?.findRenderObject() as RenderBox?;
      final position = box == null ? Offset.zero : box.localToGlobal(box.size.center(Offset.zero));
      _contextMenuKey.currentState?.showContextMenu(context, position: position);
    }

    DetailPrimaryActions buildActions(DownloadProvider? downloadProvider) => DetailPrimaryActions(
      playLabel: isResuming ? t.common.resume : t.common.play,
      playDetail: playDetail.isEmpty ? null : playDetail,
      // A season plays its next episode, not its first (DEC-140).
      onPlay: !widget.isOffline || _offlinePlaybackTarget(metadata) != null
          ? () => unawaited(
              _handlePlayPressed(
                widget.isOffline
                    ? metadata
                    : metadata.isSeason
                    ? resumeTarget
                    : metadata,
              ),
            )
          : null,
      unavailableMessage: widget.isOffline && _offlinePlaybackTarget(metadata) == null
          ? t.localLibrary.playbackUnavailable
          : null,
      onPlayFromStart: isResuming && (!widget.isOffline || _offlinePlaybackTarget(resumeTarget) != null)
          ? () => unawaited(_handlePlayFromStartPressed(resumeTarget))
          : null,
      actions: [
        if (canOfferWatchlist)
          DetailActionItem(
            key: const Key('media-detail.action.watchlist'),
            icon: onWatchlist ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            label: t.detailActions.watchlist,
            semanticLabel: onWatchlist ? t.watchlist.remove : t.watchlist.add,
            active: onWatchlist,
            onTap: () => unawaited(WatchlistUiActions.toggle(context, metadata, announce: false)),
          ),
        if (trailer != null)
          DetailActionItem(
            key: const Key('media-detail.action.trailer'),
            icon: Icons.movie_outlined,
            label: t.detailActions.trailer,
            semanticLabel: t.tooltips.playTrailer,
            onTap: () => unawaited(navigateToVideoPlayer(context, metadata: trailer)),
          ),
        DetailActionItem(
          key: const Key('media-detail.action.watched'),
          // Filled when watched: the circle no longer shows the state.
          icon: metadata.isWatched ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
          label: t.detailActions.watched,
          semanticLabel: metadata.isWatched ? t.tooltips.markAsUnwatched : t.tooltips.markAsWatched,
          active: metadata.isWatched,
          onTap: () => unawaited(_handleWatchedTogglePressed(metadata)),
        ),
        if (canDownload &&
            downloadProvider != null &&
            // Only when the chosen source can (I2). A copy that is already here
            // keeps its button: that is where it is paused or removed.
            (_sourceTakesDownloads(_menuItem(metadata)) || downloadProvider.getProgress(metadata.globalKey) != null))
          _mobileDownloadAction(downloadProvider, metadata),
        if (!widget.isOffline)
          DetailActionItem(
            key: const Key('media-detail.action.more'),
            icon: Icons.more_vert_rounded,
            label: t.detailActions.more,
            semanticLabel: MaterialLocalizations.of(context).moreButtonTooltip,
            onTap: openMore,
          ),
      ],
    );

    return MediaContextMenu(
      key: _contextMenuKey,
      item: _menuItem(metadata),
      onRefresh: (_) => unawaited(_refreshItemInPlace(metadata.id)),
      onPlayTrailer: trailer == null ? null : () => unawaited(navigateToVideoPlayer(context, metadata: trailer)),
      onShare: () {
        final anchor = _contextMenuKey.currentContext;
        if (anchor != null) unawaited(shareMediaItem(anchor, metadata));
      },
      // Out of the row since I2; the page's own sheet, so a rating still
      // reaches the other sources of this title.
      onRate: widget.isOffline ? null : () => _showRatingDialog(context, metadata),
      onRequest: (seerrConfigured && !widget.isOffline && (metadata.isMovie || metadata.isShow))
          ? () => unawaited(_handleRequestPressed(metadata))
          : null,
      // Download progress rebuilds only this row, not the whole page.
      child: (canDownload || widget.isOffline)
          ? Consumer<DownloadProvider>(builder: (context, downloadProvider, _) => buildActions(downloadProvider))
          : buildActions(null),
    );
  }

  /// Whether the server that holds [item] lets this device keep a copy.
  bool _sourceTakesDownloads(MediaItem item) {
    final serverId = item.serverId;
    final client = serverId == null
        ? _getMediaClientForMetadata(context)
        : context.tryGetMediaClientForServer(ServerId(serverId));
    return client?.capabilities.clientDownloads ?? (item.backend != MediaBackend.pleyaServer);
  }

  /// "Downloaden" with the state of the download as icon and spoken label;
  /// [_handleDownloadButtonPressed] runs the whole state machine (queue,
  /// pause/resume, retry, delete) unchanged.
  DetailActionItem _mobileDownloadAction(DownloadProvider downloadProvider, MediaItem metadata) {
    final globalKey = metadata.globalKey;
    final (icon, semanticLabel) = switch (downloadProvider.getProgress(globalKey)?.status) {
      _ when downloadProvider.isQueueing(globalKey) => (Icons.schedule_rounded, t.downloads.queuedTooltip),
      DownloadStatus.queued => (Icons.schedule_rounded, t.downloads.queuedTooltip),
      DownloadStatus.downloading => (Icons.downloading_rounded, t.downloads.downloadingTooltip),
      DownloadStatus.paused => (Icons.pause_circle_outline_rounded, t.downloads.resumeDownload),
      DownloadStatus.failed => (Icons.error_outline_rounded, t.downloads.retryDownload),
      DownloadStatus.cancelled => (Icons.cancel_rounded, t.downloads.cancelledDownload),
      _ when downloadProvider.isDownloaded(globalKey) => (Icons.download_done_rounded, t.downloads.downloadAction),
      _ => (Icons.download_rounded, t.downloads.downloadAction),
    };
    return DetailActionItem(
      key: const Key('media-detail.action.download'),
      active: downloadProvider.isDownloaded(globalKey),
      icon: icon,
      label: t.detailActions.download,
      semanticLabel: semanticLabel,
      onTap: () => unawaited(_handleDownloadButtonPressed(metadata)),
    );
  }

  /// The restart button: the context menu's "Play from beginning" core
  /// ([playFromBeginning]), then the same refresh a normal play gets.
  Future<void> _handlePlayFromStartPressed(MediaItem target) async {
    final title = _unifiedTitle;
    final played = title == null ? target : (await title.targetFor(target)).item;
    if (!mounted) return;
    final pick = _detailTrackPickFor(played);
    await playFromBeginning(
      context,
      played,
      isOffline: widget.isOffline,
      preferredAudioTrack: pick.audio,
      preferredSubtitleTrack: pick.subtitle,
      unifiedTitle: title,
    );
    if (!widget.isOffline && mounted) unawaited(refreshAfterPlayback(playedItemId: target.id));
  }

  /// Section heading over the inline episodes, extras and cast blocks: the
  /// same `titleLarge` bold the tablet/desktop layout uses for its sections.
  Widget _buildMobileSectionTitle(BuildContext context, String title, {Key? key}) {
    return Text(
      key: key,
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: .bold),
    );
  }

  /// Whether the film is on the kijklijst, and whether a toggle can be
  /// offered (online, a movie or show, a source that takes it).
  (bool onList, bool canOffer) _mobileWatchlistState(BuildContext context, MediaItem metadata) {
    final watchlistProvider = context.watch<WatchlistProvider?>();
    final watchlistStore = context.watch<WatchlistStore?>();
    final isWatchlistKind = metadata.isMovie || metadata.isShow;
    final onWatchlist = WatchlistUiActions.isOnList(store: watchlistStore, provider: watchlistProvider, item: metadata);
    final canOffer =
        !widget.isOffline &&
        isWatchlistKind &&
        WatchlistUiActions.canOffer(provider: watchlistProvider, item: metadata, onList: onWatchlist);
    return (onWatchlist, canOffer);
  }
}
