part of '../media_detail_screen.dart';

/// The episodes block on the phone detail page. Since DEC-140 a series
/// shows its seasons as a poster rail and each season opens its own page with
/// the "Afleveringen" list (DEC-131's row style); the season pill is gone.
/// The inline list stays for a series whose seasons have not loaded, failed
/// to load, or are only Specials, so those episodes remain reachable.
extension _MobileEpisodesSection on _MediaDetailScreenState {
  Widget _buildMobileSeasonsOrEpisodes(BuildContext context, MediaItem metadata) {
    if (metadata.isShow && _seasons.any((season) => season.index != 0)) {
      return DetailSeasonsRail(
        seasons: _seasons,
        client: _getMediaClientForMetadata(context),
        // Back from a season page that changed watch state refreshes the
        // posters' progress.
        onOpen: (season) => unawaited(
          navigateToMediaItemDetails(
            context,
            season,
            isOffline: widget.isOffline,
            onRefresh: widget.isOffline ? null : (_) => unawaited(_loadSeasons()),
            unifiedRouteContext: _routeContext,
          ),
        ),
      );
    }
    return _buildMobileEpisodesSection(context, metadata);
  }

  /// One target for the season's play action, progress and tech table.
  MediaItem? get _seasonPlaybackContainer => _metadata.isSeason
      ? _metadata
      : _selectedSeasonIndex >= 0 && _selectedSeasonIndex < _seasons.length
      ? _seasons[_selectedSeasonIndex]
      : null;

  String? get _currentSeasonPlaybackKey =>
      _seasonPlaybackContainer == null ? null : '${_seasonPlaybackContainer!.globalKey}:$_episodesLoadGeneration';

  MediaItem? get _seasonNextEpisode {
    final fresh = _freshAll(_episodes);
    final season = _seasonPlaybackContainer;
    // The backend can know the episode to resume even when it is outside the
    // currently visible (lazy) episode page. It must be from this season and
    // this source; never carry a target from a different season.
    final onDeck = _episodeListHasMore ? _serverOnDeckEpisode : _onDeckEpisode;
    if (season != null && onDeck != null && onDeck.parentId == season.id && onDeck.serverId == season.serverId) {
      final current = _fresh(onDeck);
      final fromPage = episodeToContinue(fresh);
      if (_episodeListHasMore || fromPage?.globalKey == current.globalKey) return current;
    }
    if (season != null && !widget.isOffline && _episodeListHasMore) {
      // Let the Pleya on-deck lookup finish before starting a second long read.
      if (_deferredResume != null) return null;
      _resolvePagedSeasonPlayback(season);
      if (_seasonPlaybackLookupKey != _currentSeasonPlaybackKey) return null;
      return _seasonPlaybackResolved == null ? null : _fresh(_seasonPlaybackResolved!);
    }
    return episodeToContinue(fresh) ?? fresh.firstOrNull;
  }

  void _resolvePagedSeasonPlayback(MediaItem season) {
    final key = '${season.globalKey}:$_episodesLoadGeneration';
    if (_seasonPlaybackLookupKey == key) return;
    final client = _getMediaClientForMetadata(context);
    if (client == null) return;
    _seasonPlaybackLookupKey = key;
    _seasonPlaybackResolved = null;
    final lookup = Future<MediaItem?>.microtask(() => resolveWatchTarget(client, season)).then(
      (episode) {
        if (mounted && _seasonPlaybackLookupKey == key && _currentSeasonPlaybackKey == key) {
          setStateIfMounted(() => _seasonPlaybackResolved = episode);
        }
        return episode;
      },
      onError: (Object error, StackTrace stack) {
        appLogger.d('Season resume target could not be resolved', error: error, stackTrace: stack);
        return null;
      },
    );
    _seasonPlaybackLookup = lookup;
  }

  Widget _buildMobileEpisodesSection(BuildContext context, MediaItem metadata) {
    return Column(
      crossAxisAlignment: .start,
      children: [
        _buildMobileSectionTitle(context, t.libraries.groupings.episodes),
        const SizedBox(height: 12),
        _buildMobileEpisodesContent(context, metadata),
      ],
    );
  }

  Widget _buildMobileEpisodesContent(BuildContext context, MediaItem metadata) {
    final showFlattened = _showEpisodesDirectly || metadata.isSeason;

    return Column(
      crossAxisAlignment: .start,
      children: [
        if (showFlattened) ...[
          if (_isLoadingSeasons || _isLoadingEpisodes)
            _MediaDetailScreenState._sectionLoading
          else if (_allEpisodesPageError && _episodes.isEmpty)
            _sectionError(t.messages.episodesLoadFailed, () => unawaited(_fetchAllEpisodes()))
          else if (_episodes.isNotEmpty)
            _buildEpisodesList()
          else
            _sectionEmpty(context, t.messages.noEpisodesFoundGeneral),
        ] else ...[
          if (_isLoadingSeasons)
            _MediaDetailScreenState._sectionLoading
          else if (_seasonsLoadFailed)
            _sectionError(t.messages.seasonsLoadFailed, () => unawaited(_loadSeasons()))
          else if (_seasons.isEmpty)
            _sectionEmpty(context, t.messages.noSeasonsFound)
          else if (_isLoadingSeasonEpisodes)
            _MediaDetailScreenState._sectionLoading
          else if (_seasonEpisodesFirstPageError && _episodes.isEmpty)
            _sectionError(t.messages.episodesLoadFailed, () => unawaited(_fetchSeasonEpisodes(_selectedSeasonIndex)))
          else if (_episodes.isNotEmpty)
            _buildEpisodesList()
          else
            _sectionEmpty(context, t.messages.noEpisodesFoundGeneral),
        ],
      ],
    );
  }
}
