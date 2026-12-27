import '../media/deferred_subtitle.dart';
import '../media/media_item.dart';
import '../media/media_source_info.dart';
import '../media/media_version.dart';
import '../models/transcode_quality_preset.dart';
import '../mpv/mpv.dart';
import 'playback_stream_evidence.dart';

/// Resolves existing language preferences against the version actually chosen by the server.
typedef SourceTrackSelector = Future<({int? audioStreamId, int? subtitleStreamId})> Function(MediaSourceInfo source);

/// Inputs for [MediaServerClient.getPlaybackInitialization]. Most fields
/// are backend-specific knobs (transcode preset, audio stream, session ids).
class PlaybackInitializationOptions {
  /// The item to play.
  final MediaItem metadata;

  /// Picks among multiple `MediaSources[]` versions when an item has them.
  final int selectedMediaIndex;

  /// Stable backend source id for the selected media version. Jellyfin merged
  /// versions can reorder between item fetches, so this wins over index there.
  final String? selectedMediaSourceId;

  /// Transcode preset. `original` means direct-play; anything else asks the
  /// server to transcode when supported.
  final TranscodeQualityPreset qualityPreset;

  /// Audio stream id forwarded to the transcoder. `null` means "let the
  /// server pick".
  final int? selectedAudioStreamId;

  /// Shared source-subtitle id; zero means off, null preserves selection policy.
  final int? selectedSubtitleStreamId;

  final SourceTrackSelector? selectSourceTracks;

  /// Plex transcode `X-Plex-Session-Identifier`. Required for Plex transcode.
  final String? sessionIdentifier;

  /// Plex transcode `playSessionId`. Same as [sessionIdentifier] — required
  /// for Plex transcode.
  final String? transcodeSessionId;

  /// The player keeps a stream's own timestamps (mpv with
  /// `rebase-start-time=no`), so a conversion may start at
  /// [MediaItem.viewOffsetMs] and still report positions in the title. A
  /// player that counts from zero leaves this false and gets a stream from
  /// the start, as before.
  final bool startAtViewOffset;

  const PlaybackInitializationOptions({
    required this.metadata,
    required this.selectedMediaIndex,
    this.selectedMediaSourceId,
    this.qualityPreset = TranscodeQualityPreset.original,
    this.selectedAudioStreamId,
    this.selectedSubtitleStreamId,
    this.selectSourceTracks,
    this.sessionIdentifier,
    this.transcodeSessionId,
    this.startAtViewOffset = false,
  });
}

/// Reason the transcode branch fell back to direct play.
enum TranscodeFallbackReason {
  /// Plex decision said only direct-play is available.
  directPlayOnly,

  /// The decision endpoint errored (HTTP error, code >= 2000, parse failure).
  decisionFailed,
}

/// Result of playback initialization
class PlaybackInitializationResult {
  final List<MediaVersion> availableVersions;
  final String? videoUrl;
  final MediaSourceInfo? mediaInfo;
  final List<SubtitleTrack> externalSubtitles;

  /// The selected track when the backend has to prepare it first; the player
  /// adds it after opening, while the film plays.
  final DeferredSubtitle? deferredSubtitle;
  final bool isOffline;

  /// `true` when [videoUrl] points at a backend transcoding stream.
  final bool isTranscoding;
  final PlaybackStreamEvidence streamEvidence;

  /// Non-null when a non-original preset was requested but fallback kicked in.
  final TranscodeFallbackReason? fallbackReason;

  /// Source audio stream ID selected by the backend (`null` when unknown).
  final int? activeAudioStreamId;

  /// Server playback session ID that must be echoed in progress/stop reports.
  /// Jellyfin returns this from `PlaybackInfo` / `TranscodingUrl`.
  final String? playSessionId;

  /// Backend playback method value to report with playback progress. Jellyfin
  /// expects one of `DirectPlay`, `DirectStream`, or `Transcode`.
  final String? playMethod;

  /// Effective media version after backend clamping/fallback.
  final int selectedMediaIndex;

  /// The headers the player sends for [videoUrl] and [externalSubtitles],
  /// when they differ from the client's [MediaServerClient.streamHeaders].
  /// Null means the client default applies.
  final Map<String, String>? streamHeaders;

  /// Keeps what the backend needs alive while this result is in the player,
  /// such as a stream credential through a long pause. The player calls
  /// [hold] when it takes the result and [release] when the result leaves it,
  /// whether or not a stop report goes out. A result the player never takes
  /// holds nothing. Both are idempotent and touch only this result.
  ///
  /// A result nobody takes is released as well: the backend may have opened a
  /// credential for it that would otherwise stay in use.
  final void Function()? hold;
  final void Function()? release;

  /// The credential behind this stream, when the server can take it back while
  /// the player still has it. Null for every other stream.
  final PlaybackStreamLease? streamLease;

  /// Where in the title the stream's first frame lies, when the backend started
  /// a conversion there and its segments keep the title's timestamps. The
  /// player then opens with absolute timestamps, and a seek before this point
  /// needs a new stream. Null for a stream that starts at zero.
  final Duration? streamStart;

  /// True when [videoUrl] points at a downloaded/local copy. This is a media
  /// source detail, not a statement about whether server reporting is possible.
  bool get usesLocalMedia => isOffline;

  /// The [MediaVersion] selected by [selectedMediaIndex], or null when no
  /// version metadata is available (e.g. cached offline flows).
  MediaVersion? get selectedVersion => selectedMediaIndex >= 0 && selectedMediaIndex < availableVersions.length
      ? availableVersions[selectedMediaIndex]
      : null;

  PlaybackInitializationResult({
    required this.availableVersions,
    this.videoUrl,
    this.mediaInfo,
    this.externalSubtitles = const [],
    this.deferredSubtitle,
    this.isOffline = false,
    this.isTranscoding = false,
    this.streamEvidence = const PlaybackStreamEvidence(),
    this.fallbackReason,
    this.activeAudioStreamId,
    this.playSessionId,
    this.playMethod,
    this.selectedMediaIndex = 0,
    this.streamHeaders,
    this.hold,
    this.release,
    this.streamLease,
    this.streamStart,
  });
}

/// A stream credential the server can end while a player holds it, because
/// another device took the place of one that had gone quiet or because it
/// expired. The player says whether it is playing and hears when it is gone.
abstract class PlaybackStreamLease {
  /// Called once, when the server says this credential no longer opens the
  /// stream.
  void Function()? onLost;

  /// Whether the player plays. A long pause gives the place up; playing on
  /// asks at once whether the credential survived it.
  void setPlaying(bool playing);

  /// Asks the server now. True when the credential is gone, in which case
  /// [onLost] has been called.
  Future<bool> check();
}

/// Exception thrown when playback initialization fails
class PlaybackException implements Exception {
  final String message;

  PlaybackException(this.message);

  @override
  String toString() => message;
}

/// The server knows the media file is out of reach (Plex: every version's
/// `Part.exists`/`Part.accessible` from `checkFiles=1` says no). Thrown before
/// a stream URL is ever opened, so the user hears what is wrong instead of a
/// generic "playback stopped" from mpv's 404.
class PlaybackFileUnavailableException extends PlaybackException {
  PlaybackFileUnavailableException(super.message);
}

/// As many other devices watch with this account as the server allows, so it
/// gave this one no stream. [limit] is that number, null when the server did
/// not say.
class PlaybackDeviceLimitException extends PlaybackException {
  final int? limit;

  PlaybackDeviceLimitException(this.limit) : super('The device limit of this account is reached.');
}
