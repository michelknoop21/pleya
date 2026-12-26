part of '../../media_detail_screen.dart';

/// The line under the actions (T2, TVUX-22): what Play starts with, and from
/// which source.
extension _MediaDetailTvTrackLine on _MediaDetailScreenState {
  /// What the file holds. The tracks are the prediction of what Play uses
  /// ([resolveDetailTracks]); before that loads, or on a server that does not
  /// answer, what the media versions say of the picture.
  List<TvDetailTrack> _tvDetailTracks(MediaItem metadata) {
    if (_tvDetailSeasonHasNoEpisode(metadata)) return const [];
    TvDetailTrack picture(String text) =>
        TvDetailTrack(icon: Symbols.monitor_rounded, name: t.fileInfo.video, text: text);
    final info = _detailFileInfo;
    final target = _detailAudioTarget;
    if (info == null || target == null) {
      final played = metadata.isMovie || metadata.isEpisode ? metadata : _tvDetailResumeTarget(metadata);
      final labels = played == null ? const <String>[] : buildMediaQualityLabels(_playedItem(played), audio: false);
      return [if (labels.isNotEmpty) picture(labels.join(' · '))];
    }
    final audio = _detailAudioTracks.where((track) => track.id == _selectedDetailAudioTrackId).firstOrNull;
    final subtitle = _detailSubtitleTracks.where((track) => track.id == _selectedDetailSubtitleTrackId).firstOrNull;
    return [
      if (detailVideoLabel(info, item: target) case final video?) picture(video),
      if (audio != null)
        TvDetailTrack(icon: Symbols.volume_up_rounded, name: t.fileInfo.audio, text: detailAudioLabel(audio)),
      TvDetailTrack(
        icon: Symbols.subtitles_rounded,
        name: t.discover.techSubtitles,
        text: subtitle?.label.primary ?? t.common.off,
      ),
    ];
  }

  /// The context with something to change to. A title with one source has no
  /// source on the line (hoofdstuk 15).
  UnifiedMediaRouteContext? get _tvDetailSourceChoice {
    final route = _routeContext;
    return route != null && route.hasAlternativeSources ? route : null;
  }

  /// The height of [_buildTvDetailTrackLine], its gap included, for the band
  /// that has to reserve it.
  double _tvDetailTrackLineHeight(BuildContext context, MediaItem metadata) {
    final pt = TvHig.of(context);
    if (_tvDetailSourceChoice != null && widget.onChangeSource != null) {
      return (TvDetailLayout.trackLineGap + TvDetailLayout.trackLineButtonHeight) * pt;
    }
    if (_tvDetailSourceChoice == null && _tvDetailTracks(metadata).isEmpty) return 0;
    return (TvDetailLayout.trackLineGap + TvDetailLayout.trackLineHeight) * pt;
  }

  /// Nothing at all when there is nothing to say.
  List<Widget> _buildTvDetailTrackLine(MediaItem metadata) {
    final pt = TvHig.of(context);
    final route = _tvDetailSourceChoice;
    final tracks = [
      ..._tvDetailTracks(metadata),
      if (route != null)
        TvDetailTrack(icon: Symbols.dns_rounded, name: t.sourcePicker.source, text: _unifiedSourceCountLabel(route)),
    ];
    if (tracks.isEmpty) return const [];
    final height = _tvDetailTrackLineHeight(context, metadata) - TvDetailLayout.trackLineGap * pt;
    return [
      SizedBox(height: TvDetailLayout.trackLineGap * pt),
      AutomationNode(
        id: AutomationIds.mediaDetailTracks,
        role: 'text',
        state: () => {'parts': tracks.length},
        child: SizedBox(
          height: height,
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: TvDetailTrackLine(
              tracks: tracks,
              color: tokens(context).textMuted,
              trailing: route == null || widget.onChangeSource == null
                  ? null
                  : _unifiedSourceChangeButton(route, fontSize: TvHig.caption2 * pt, padding: 16 * pt, height: height),
            ),
          ),
        ),
      ),
    ];
  }
}
