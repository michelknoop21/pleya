import '../media/media_file_info.dart';
import '../media/media_item.dart';
import '../media/media_source_info.dart';
import '../media/media_stream.dart';
import '../media/media_version.dart';
import 'codec_utils.dart';
import 'resolution_label.dart';

List<String> buildMediaQualityLabels(MediaItem item, {int versionIndex = 0, bool audio = true}) {
  final version = _selectedVersion(item.mediaVersions, versionIndex);
  if (version == null) return const [];

  final labels = <String>[];
  final resolution = _formatResolution(version);
  if (resolution != null) labels.add(resolution);

  final video = _firstStreamOfKind(version, MediaStreamKind.video);
  if (video?.dolbyVision == true) {
    labels.add(_formatDolbyVision(video!));
  } else if (video?.hdr == true) {
    labels.add('HDR');
  }

  if (audio) {
    final audioLabel = _formatAudio(_selectedAudioStream(version));
    if (audioLabel != null) labels.add(audioLabel);
  }

  return labels;
}

String _formatDolbyVision(MediaStream stream) {
  final profile = stream.dolbyVisionProfile;
  return profile == null || profile <= 0 ? 'DV' : 'DV P$profile';
}

MediaVersion? _selectedVersion(List<MediaVersion>? versions, int versionIndex) {
  if (versions == null || versions.isEmpty) return null;
  if (versionIndex >= 0 && versionIndex < versions.length) return versions[versionIndex];
  return versions.first;
}

String? _formatResolution(MediaVersion version) {
  final raw = version.videoResolution?.trim();
  if (raw != null && raw.isNotEmpty) return _formatResolutionValue(raw);

  final fallback = resolutionLabelFromDimensions(version.width, version.height);
  return fallback == null ? null : _formatResolutionValue(fallback);
}

String _formatResolutionValue(String value) {
  final normalized = value.trim().toLowerCase();
  if (normalized == '4k' || normalized == 'uhd') return '4K';
  if (normalized == 'sd') return 'SD';

  final numeric = RegExp(r'^(\d+)(?:p)?$').firstMatch(normalized);
  if (numeric != null) {
    final height = int.tryParse(numeric.group(1)!);
    if (height != null && height >= 2160) return '4K';
    return '${numeric.group(1)}p';
  }

  return value.toUpperCase();
}

MediaStream? _firstStreamOfKind(MediaVersion version, MediaStreamKind kind) {
  for (final part in version.parts) {
    for (final stream in part.streams) {
      if (stream.kind == kind) return stream;
    }
  }
  return null;
}

MediaStream? _selectedAudioStream(MediaVersion version) {
  MediaStream? first;
  for (final part in version.parts) {
    for (final stream in part.streams) {
      if (stream.kind != MediaStreamKind.audio) continue;
      first ??= stream;
      if (stream.selected) return stream;
    }
  }
  return first;
}

String? _formatAudio(MediaStream? stream) {
  if (stream == null) return null;

  final parts = <String>[];
  final codec = stream.codec?.trim();
  if (codec != null && codec.isNotEmpty) parts.add(_formatAudioCodec(codec));

  if (_isAtmos(stream)) {
    parts.add('Atmos');
  } else {
    final channels = CodecUtils.formatAudioChannels(stream.channels);
    if (channels != null) parts.add(channels);
  }

  return parts.isEmpty ? null : parts.join(' ');
}

String _formatAudioCodec(String codec) {
  return switch (codec.toLowerCase()) {
    'eac3' || 'ec3' => 'EAC3',
    'ac3' => 'AC3',
    _ => CodecUtils.formatAudioCodec(codec),
  };
}

/// Atmos is announced in the server's codec *profile* — Plex `audioProfile`,
/// Jellyfin `Profile`. The codec itself only ever says `eac3`/`truehd`, so
/// reading it can never distinguish an Atmos track from a plain one.
///
/// Title sniffing stays as a fallback: release names carry "Atmos" often
/// enough, and some servers leave the profile empty.
bool _isAtmos(MediaStream stream) {
  return [
    stream.profile,
    stream.codec,
    stream.title,
    stream.displayTitle,
  ].whereType<String>().any((value) => value.toLowerCase().contains('atmos'));
}

/// The Video row of the detail tech table (mockup D-01), e.g.
/// `4K Dolby Vision (HEVC Main 10)`. The dynamic range comes from [item]'s
/// first version, since [MediaFileInfo] does not carry it.
String? detailVideoLabel(MediaFileInfo info, {MediaItem? item}) {
  final rawResolution = info.videoResolution ?? resolutionLabelFromDimensions(info.width, info.height);
  final versions = item?.mediaVersions;
  final video = versions == null || versions.isEmpty ? null : _firstStreamOfKind(versions.first, MediaStreamKind.video);
  final range = video?.dolbyVision == true ? 'Dolby Vision' : (video?.hdr == true ? 'HDR' : null);
  final codec = [
    if (info.videoCodec case final c? when c.isNotEmpty) CodecUtils.formatVideoCodec(c),
    if (info.videoProfile case final p? when p.isNotEmpty) _capitalizeWords(p),
  ].join(' ');
  final head = [
    if (rawResolution != null && rawResolution.isNotEmpty) _formatResolutionValue(rawResolution),
    ?range,
  ].join(' ');
  if (head.isEmpty) return codec.isEmpty ? null : codec;
  return codec.isEmpty ? head : '$head ($codec)';
}

/// The Audio row of the detail tech table and its sheet, e.g.
/// `Nederlands (EAC3 5.1)`.
String detailAudioLabel(MediaAudioTrack track) {
  final tech = [
    if (track.codec case final c? when c.isNotEmpty) _formatAudioCodec(c),
    ?CodecUtils.formatAudioChannels(track.channels),
    if (track.profile?.toLowerCase().contains('atmos') ?? false) 'Atmos',
  ];
  final language = track.label.primary;
  return tech.isEmpty ? language : '$language (${tech.join(' ')})';
}

String _capitalizeWords(String value) =>
    value.split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
