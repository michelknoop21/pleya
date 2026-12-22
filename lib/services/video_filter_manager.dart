import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rate_limiter/rate_limiter.dart';

import '../mpv/mpv.dart';

import '../utils/app_logger.dart';
import 'ambient_lighting_service.dart';

/// Manages video filtering, aspect ratio modes, and subtitle positioning for video playback.
///
/// This service handles:
/// - BoxFit mode cycling (contain → cover → fill)
/// - Video cropping calculations for fill screen mode
/// - Subtitle positioning adjustments based on crop parameters
/// - Debounced video filter updates on resize events
/// - Ambient-lighting-friendly reset to contain mode
class VideoFilterManager {
  static const double minZoomScale = 0.5;
  static const double maxZoomScale = 2.0;
  static const double zoomStep = 0.01;

  final Player player;

  /// BoxFit mode state: 0=contain (letterbox), 1=cover (fill screen), 2=fill (stretch)
  int _boxFitMode;

  /// Store the boxFitMode before entering PiP so it can be restored
  int? _prePipBoxFitMode;

  /// Store the zoom level before entering PiP so it can be restored
  double? _prePipZoomScale;
  bool _isInPipMode = false;
  int _displayRestoreGeneration = 0;
  Future<void>? _pendingAmbientRestore;
  Future<void>? _pendingDisplayRestore;

  /// PiP/startup ambient restoration can be waiting on player properties when
  /// another title opens. Keep it visible to the title restoration path.
  Future<void> runAmbientRestore(Future<void> Function() restore) {
    final displayRestore = _pendingDisplayRestore;
    return _pendingAmbientRestore ??= (() async {
      if (displayRestore != null) {
        await displayRestore;
        // Ambient restore started during a title switch: the incoming title
        // now owns the geometry, so a saved crop/zoom must keep taking priority.
        if (_boxFitMode != 0 || zoomScale != 1.0) return;
      }
      await restore();
    })().whenComplete(() => _pendingAmbientRestore = null);
  }

  /// Store whether ambient lighting was active before entering PiP
  bool? _prePipAmbientLighting;

  /// Ambient lighting service reference - when active, video-aspect-override is managed by ambient lighting
  AmbientLightingService? ambientLightingService;

  /// Custom video zoom layered on top of the selected fit mode.
  final ValueNotifier<double> _zoomScale;

  /// Current player viewport size
  Size? _playerSize;

  /// Percent of the screen height the subtitles must clear at the bottom
  /// (the TV player's control block while it is up); 0 when nothing covers it.
  int _subtitleLiftPercent = 0;

  /// Debounced video filter update with leading edge execution
  late final Debounce _debouncedUpdateVideoFilter;

  /// Last values actually written to the player. A missing key means unknown,
  /// so the next run rewrites it.
  final Map<String, String> _appliedProps = {};
  int? _appliedBoxFitMode;
  double? _appliedVideoZoom;

  /// In-progress update loop; concurrent callers mark it dirty and share it.
  Future<void>? _updateLoop;
  bool _updateDirty = false;

  /// Callback invoked when boxFitMode changes, for external persistence
  final void Function(int mode)? onBoxFitModeChanged;

  /// User changes only: restoring a title, PiP and ambient resets never write
  /// over the remembered fit/zoom pair.
  final void Function(int mode, double zoomScale)? onDisplaySettingsChanged;

  /// The user's configured `sub-pos`, read fresh on every apply. Used to keep
  /// subtitles inside the visible rect while cropped or zoomed.
  final int Function()? subtitleBasePosition;

  /// Whether the platform scales the video outside of mpv (iOS/tvOS Core
  /// Animation transform on the video layer). On other mpv backends the crop
  /// happens inside mpv via panscan, so compensation is aspect-based instead.
  final bool useLayerScaleCompensation;

  /// Default for [useLayerScaleCompensation], shared with the `sub-ass-override`
  /// choice in the player so both always agree. tvOS reports as iOS here.
  static bool get platformScalesVideoLayer => Platform.isIOS;

  VideoFilterManager({
    required this.player,
    int initialBoxFitMode = 0,
    double initialZoomScale = 1.0,
    Size? initialPlayerSize,
    this.onBoxFitModeChanged,
    this.onDisplaySettingsChanged,
    this.subtitleBasePosition,
    bool? useLayerScaleCompensation,
  }) : _boxFitMode = initialBoxFitMode,
       _zoomScale = ValueNotifier(normalizeZoomScale(initialZoomScale)),
       _playerSize = initialPlayerSize,
       useLayerScaleCompensation = useLayerScaleCompensation ?? platformScalesVideoLayer {
    _debouncedUpdateVideoFilter = debounce(
      updateVideoFilter,
      const Duration(milliseconds: 50),
      leading: true,
      trailing: true,
    );
  }

  /// Current BoxFit mode (0=contain, 1=cover, 2=fill)
  int get boxFitMode => _boxFitMode;

  double get zoomScale => _zoomScale.value;

  ValueListenable<double> get zoomScaleListenable => _zoomScale;

  Size? get playerSize => _playerSize;

  static double normalizeZoomScale(double scale) {
    final clamped = scale.clamp(minZoomScale, maxZoomScale).toDouble();
    final percent = (clamped * 100).round();
    if (percent == 100) return 1.0;
    return percent / 100;
  }

  /// `no` makes mpv ignore sub-pos and sub-scale for ASS, and `yes` ignores
  /// sub-scale. Where the app scales the video layer (all of iOS, Apple TV
  /// included) the OSD layer grows with zoom and fill screen, and only
  /// sub-scale and sub-pos undo that. So [layerScaled] turns `no` and `yes`
  /// into `scale` (mpv's own default): `yes` plus `sub-scale`, rendering
  /// exactly like `yes` at `sub-scale` 1. `force` and `strip` stay as chosen.
  ///
  /// [plainConvertedText] marks a text subtitle that only looks like ASS
  /// because FFmpeg converted it (see [isPlainConvertedAssHeader]). It has no
  /// styling of its own, so `no`, `yes` and `scale` become `force`: the track
  /// then takes the chosen size, font and position like any other text track.
  static String subtitleAssOverrideForPlayer(
    String configured, {
    required bool layerScaled,
    bool plainConvertedText = false,
  }) {
    if (configured == 'force' || configured == 'strip') return configured;
    if (plainConvertedText) return 'force';
    return layerScaled && (configured == 'no' || configured == 'yes') ? 'scale' : configured;
  }

  /// Whether an ASS header ([extradata], mpv's `sub-ass-extradata`) is the one
  /// FFmpeg writes when it converts a text subtitle to ASS: PlayRes 384x288
  /// and a single style that equals `ff_ass_subtitle_header_default` in every
  /// field (Default, Arial 16, white on black, no bold or italic, outline 1,
  /// bottom centre, margins 10). mpv renders such a track from that header,
  /// at 16/288 of the video height, and ignores `sub-font-size`. Anything
  /// else, a second style or one own colour, weight, alignment or margin, is
  /// authored ASS.
  static bool isPlainConvertedAssHeader(String? extradata) {
    if (extradata == null || extradata.isEmpty) return false;
    int? playResX;
    int? playResY;
    final styles = <String>[];
    for (final raw in extradata.split('\n')) {
      final line = raw.trim();
      final lower = line.toLowerCase();
      if (lower.startsWith('playresx:')) {
        playResX = int.tryParse(line.substring(9).trim());
      } else if (lower.startsWith('playresy:')) {
        playResY = int.tryParse(line.substring(9).trim());
      } else if (lower.startsWith('style:')) {
        styles.add(line.substring(6).trim());
      }
    }
    if (playResX != 384 || playResY != 288 || styles.length != 1) return false;
    final fields = styles.single.split(',').map((f) => f.trim()).toList();
    if (fields.length != _ffmpegDefaultAssStyle.length) return false;
    for (var i = 0; i < fields.length; i++) {
      final expected = _ffmpegDefaultAssStyle[i];
      if (i >= 3 && i <= 6) {
        // Colours: `&Hffffff` and `&H00FFFFFF` are the same value.
        if (_assColour(fields[i]) != _assColour(expected)) return false;
      } else if (i == fields.length - 1) {
        // Encoding: FFmpeg wrote 0 before it wrote 1; neither is styling.
        if (fields[i] != '0' && fields[i] != '1') return false;
      } else if (fields[i] != expected) {
        return false;
      }
    }
    return true;
  }

  /// `Style:` fields of FFmpeg's default ASS header, in V4+ order.
  static const _ffmpegDefaultAssStyle = [
    'Default', 'Arial', '16', '&Hffffff', '&Hffffff', '&H0', '&H0', '0', '0', '0', '0', //
    '100', '100', '0', '0', '1', '1', '0', '2', '10', '10', '10', '1',
  ];

  static int? _assColour(String field) {
    final lower = field.toLowerCase();
    if (!lower.startsWith('&h')) return null;
    return int.tryParse(lower.substring(2).replaceAll('&', ''), radix: 16);
  }

  /// `sub-scale` that undoes the layer transform on subtitle size, so text set
  /// to "Small" still looks small on fill screen or zoomed in, and is not
  /// shrunk when zoomed out. Takes the full factor from [layerScaleForSubtitles].
  static String subtitleScaleForLayer(double layerScale) {
    if (!layerScale.isFinite || layerScale <= 0 || (layerScale - 1).abs() <= 0.0001) return '1';
    return (1 / layerScale).toStringAsFixed(4);
  }

  static double videoZoomPropertyForScale(double scale) {
    final normalized = normalizeZoomScale(scale);
    if (normalized == 1.0) return 0.0;
    return math.log(normalized) / math.ln2;
  }

  /// The fill-screen part of the iOS/tvOS layer transform: `panscan` maps onto
  /// a centered Core Animation scale in `updateVideoGravityIfNeeded`
  /// (MpvPlayerCoreBase.swift). Stretch uses an aspect override instead.
  static double effectiveLayerScale({required bool coverMode, required bool aspectOverrideActive}) {
    return coverMode && !aspectOverrideActive ? 1.0 + 0.33 : 1.0;
  }

  /// The whole iOS/tvOS layer transform as the subtitles see it: zoom times
  /// the fill-screen factor. mpv's OSD layer is a sibling of the video layer;
  /// `syncOverlaySiblingFrames` in MpvPlayerCoreBase.swift copies the video
  /// layer's frame onto it on every transform, so subtitles grow and move with
  /// zoom too. Before that sync existed they only did so after mpv happened to
  /// resync (new title, fill screen toggle), which made the size unpredictable.
  static double layerScaleForSubtitles({
    required bool coverMode,
    required bool aspectOverrideActive,
    required double zoomScale,
  }) {
    return normalizeZoomScale(zoomScale) *
        effectiveLayerScale(coverMode: coverMode, aspectOverrideActive: aspectOverrideActive);
  }

  /// The factor by which cover mode (panscan=1) blows the video up to fill the
  /// player: vertical crop only happens when the video is taller (relatively)
  /// than the player, i.e. playerAspect > videoAspect. Wide content in a wider
  /// window crops horizontally instead, so no vertical compensation is needed.
  static double coverCropScale({required double playerAspect, required double videoAspect}) {
    if (!playerAspect.isFinite || playerAspect <= 0 || !videoAspect.isFinite || videoAspect <= 0) {
      return 1.0;
    }
    return math.max(1.0, playerAspect / videoAspect);
  }

  /// Pull `sub-pos` inward so the subtitles land where the user asked for them
  /// once [scale] has blown the layer up around its center: a point at fraction
  /// p from the top ends up at 0.5 + (p - 0.5) * scale, so aim for the inverse.
  /// A scale below 1 (zoomed out) pushes the target outward instead.
  static int subtitlePositionForScale(int basePosition, double scale) {
    if (!scale.isFinite || scale <= 0 || (scale - 1).abs() <= 0.0001) return basePosition;
    final target = basePosition / 100;
    final compensated = 0.5 + (target - 0.5) / scale;
    return (compensated * 100).round().clamp(0, 100);
  }

  /// On-screen `sub-pos` target that keeps the subtitle bottom above a block
  /// covering the bottom [liftPercent] of the screen. libass moves the line up
  /// by (100 - sub-pos)% of (screen height - sub-margin-y), and at sub-pos 100
  /// it already sits one margin above the bottom, so lifting by the block's
  /// full screen share over-clears by less than that margin. A user position
  /// that is already higher stays where it is.
  static int liftedSubtitlePosition(int basePosition, int liftPercent) {
    if (liftPercent <= 0) return basePosition;
    return math.min(basePosition, math.max(0, 100 - liftPercent));
  }

  /// Keep subtitles clear of the bottom [fraction] of the screen. Rounds up to
  /// whole sub-pos percent and only re-applies when that value changes, so a
  /// rebuild with the same block height writes nothing.
  void setSubtitleLift(double fraction) {
    final percent = (fraction.clamp(0.0, 1.0) * 100).ceil();
    if (percent == _subtitleLiftPercent) return;
    _subtitleLiftPercent = percent;
    updateVideoFilter();
  }

  double setZoomScale(double scale) {
    final next = normalizeZoomScale(scale);
    if (zoomScale == next) return next;
    _zoomScale.value = next;
    onDisplaySettingsChanged?.call(_boxFitMode, zoomScale);
    updateVideoFilter();
    return next;
  }

  double adjustZoom(double delta) => setZoomScale(zoomScale + delta);

  double resetZoom() => setZoomScale(1.0);

  /// Cycle through BoxFit modes: contain → cover → fill → contain (for button)
  void cycleBoxFitMode() => setBoxFitMode((_boxFitMode + 1) % 3);

  /// Set a BoxFit mode directly: 0 contain, 1 cover, 2 fill.
  void setBoxFitMode(int mode) {
    _boxFitMode = mode.clamp(0, 2);
    onBoxFitModeChanged?.call(_boxFitMode);
    onDisplaySettingsChanged?.call(_boxFitMode, zoomScale);
    updateVideoFilter();
  }

  /// Restore a different title without treating it as a user selection.
  Future<void> restoreDisplaySettings({required int boxFitMode, required double zoomScale}) {
    final restoration = _restoreDisplaySettings(boxFitMode: boxFitMode, zoomScale: zoomScale);
    _pendingDisplayRestore = restoration;
    return restoration.whenComplete(() {
      if (identical(_pendingDisplayRestore, restoration)) _pendingDisplayRestore = null;
    });
  }

  Future<void> _restoreDisplaySettings({required int boxFitMode, required double zoomScale}) async {
    final generation = ++_displayRestoreGeneration;
    final ambientRestore = _pendingAmbientRestore;
    if (ambientRestore != null) await ambientRestore;
    if (generation != _displayRestoreGeneration) return;
    if ((boxFitMode != 0 || zoomScale != 1.0) && ambientLightingService?.isEnabled == true) {
      await ambientLightingService!.disable();
      if (generation != _displayRestoreGeneration) return;
    }
    if (_isInPipMode) {
      _prePipBoxFitMode = boxFitMode.clamp(0, 2);
      _prePipZoomScale = normalizeZoomScale(zoomScale);
      return;
    }
    _boxFitMode = boxFitMode.clamp(0, 2);
    _zoomScale.value = normalizeZoomScale(zoomScale);
    updateVideoFilter();
  }

  /// Reset to contain mode (mode 0). Used when enabling ambient lighting.
  void resetToContain() {
    if (_boxFitMode != 0 || (zoomScale - 1.0).abs() > 0.0001) {
      _boxFitMode = 0;
      _zoomScale.value = 1.0;
      updateVideoFilter();
    }
  }

  /// Force contain mode for PiP (no cropping/stretching)
  void enterPipMode() {
    if (_isInPipMode) return;
    _isInPipMode = true;
    // Disable ambient lighting for PiP — it wastes space on blurred borders
    if (ambientLightingService?.isEnabled == true) {
      _prePipAmbientLighting = true;
      ambientLightingService!.disable();
    }
    if (_boxFitMode != 0) {
      _prePipBoxFitMode = _boxFitMode;
      _boxFitMode = 0; // Contain mode
    }
    if ((zoomScale - 1.0).abs() > 0.0001) {
      _prePipZoomScale = zoomScale;
      _zoomScale.value = 1.0;
    }
    if (_prePipBoxFitMode != null || _prePipZoomScale != null) {
      updateVideoFilter();
    }
  }

  /// Restore previous mode when exiting PiP
  void exitPipMode() {
    _isInPipMode = false;
    var shouldUpdate = false;
    if (_prePipBoxFitMode != null) {
      _boxFitMode = _prePipBoxFitMode!;
      _prePipBoxFitMode = null;
      shouldUpdate = true;
    }
    if (_prePipZoomScale != null) {
      _zoomScale.value = normalizeZoomScale(_prePipZoomScale!);
      _prePipZoomScale = null;
      shouldUpdate = true;
    }
    if (shouldUpdate) updateVideoFilter();
  }

  /// Whether ambient lighting was active before entering PiP
  bool get hadAmbientLightingBeforePip => _prePipAmbientLighting == true;

  void clearPipAmbientLightingFlag() {
    _prePipAmbientLighting = null;
  }

  void updatePlayerSize(Size size) {
    // Check if size actually changed to avoid unnecessary updates
    if (_playerSize == null ||
        (_playerSize!.width - size.width).abs() > 0.1 ||
        (_playerSize!.height - size.height).abs() > 0.1) {
      _playerSize = size;
      debouncedUpdateVideoFilter();
    }
  }

  /// Update the video scaling and positioning based on current display mode.
  /// Writes are diffed against the last applied values and serialized: while a
  /// run is in flight, further calls coalesce into one trailing re-run instead
  /// of interleaving stale writes (pinch zoom calls this per gesture tick).
  /// When ambient lighting is active, video-aspect-override is managed by ambient lighting.
  Future<void> updateVideoFilter() {
    final running = _updateLoop;
    if (running != null) {
      _updateDirty = true;
      return running;
    }
    final loop = _runUpdateLoop();
    _updateLoop = loop;
    return loop;
  }

  Future<void> _runUpdateLoop() async {
    try {
      do {
        _updateDirty = false;
        await _applyVideoFilter();
      } while (_updateDirty);
    } finally {
      _updateLoop = null;
    }
  }

  Future<void> _applyVideoFilter() async {
    try {
      final boxFitMode = _boxFitMode;
      final zoomScale = this.zoomScale;
      final subtitleLiftPercent = _subtitleLiftPercent;
      final playerSize = _playerSize;
      final ambientActive = ambientLightingService?.isEnabled == true;
      final coverMode = boxFitMode == 1;

      // ExoPlayer handles scaling via AspectRatioFrameLayout (no-op on mpv
      // backends). The MPV properties below still run — on ExoPlayer they
      // forward to setMpvProperty, which queues them for any future fallback.
      if (_appliedBoxFitMode != boxFitMode) {
        _appliedBoxFitMode = null;
        await player.setBoxFitMode(boxFitMode);
        _appliedBoxFitMode = boxFitMode;
      }
      if (_appliedVideoZoom != zoomScale) {
        _appliedVideoZoom = null;
        await player.setVideoZoom(zoomScale);
        _appliedVideoZoom = zoomScale;
      }

      // Compute final target values up-front: each mpv write takes effect
      // immediately, so transient intermediate values would flash on screen.
      String? aspectOverride = ambientActive ? null : 'no';
      if (boxFitMode == 2) {
        // Fill/stretch mode - override aspect ratio to match player (stretches video)
        if (playerSize != null && playerSize.width > 0 && playerSize.height > 0) {
          final playerAspect = playerSize.width / playerSize.height;
          if (playerAspect.isFinite && playerAspect > 0) {
            aspectOverride = playerAspect.toString();
            appLogger.d('Stretch mode: aspect-override=$playerAspect (player: $playerSize)');
          }
        }
      }

      if (aspectOverride != null) {
        await _applyProperty('video-aspect-override', aspectOverride);
      }
      if (ambientActive) {
        // Ambient lighting writes video-aspect-override out-of-band, so any
        // cached value is unreliable; forget it so the next run rewrites it.
        _appliedProps.remove('video-aspect-override');
      }
      // Layer-owned zoom scales the OSD layer as a whole; the sub-scale and
      // sub-pos compensation below handle it, so ASS margins stay as authored.
      final cropped = coverMode || (!useLayerScaleCompensation && zoomScale > 1.0001);
      await _applyProperty('sub-ass-force-margins', cropped ? 'yes' : 'no');
      // ASS font size follows the video rect by default (text subs already
      // follow the window), so panscan/zoom would enlarge ASS subtitles.
      await _applyProperty('sub-ass-scale-with-window', cropped ? 'yes' : 'no');
      await _applyProperty('panscan', coverMode ? '1.0' : '0');
      await _applyProperty('video-zoom', videoZoomPropertyForScale(zoomScale).toString());
      if (useLayerScaleCompensation) {
        // iOS/tvOS scale the video layer on fill screen and zoom, subtitles
        // included; undo that so the configured size is what the viewer sees.
        final layerScale = layerScaleForSubtitles(
          coverMode: coverMode,
          aspectOverrideActive: boxFitMode == 2,
          zoomScale: zoomScale,
        );
        await _applyProperty('sub-scale', subtitleScaleForLayer(layerScale));
      }

      // Cropping and zoom push subtitles off the visible area. Compensate by
      // pulling sub-pos inward; contain mode at 100% resolves to scale 1.0,
      // which resets to the user's base position.
      final basePosition = subtitleBasePosition?.call();
      if (basePosition != null) {
        double? scale;
        if (useLayerScaleCompensation) {
          // iOS/tvOS: the OSD layer follows the full layer transform, zoom
          // included (see layerScaleForSubtitles).
          scale = layerScaleForSubtitles(
            coverMode: coverMode,
            aspectOverrideActive: boxFitMode == 2,
            zoomScale: zoomScale,
          );
        } else if (!Platform.isAndroid) {
          // mpv-native (macOS/Windows/Linux): panscan crops inside mpv, and
          // zoom scales around the center; both hide the bottom band.
          var coverScale = 1.0;
          if (coverMode) {
            final dwidth = double.tryParse(await player.getProperty('dwidth') ?? '');
            final dheight = double.tryParse(await player.getProperty('dheight') ?? '');
            if (dwidth != null &&
                dheight != null &&
                dheight > 0 &&
                playerSize != null &&
                playerSize.width > 0 &&
                playerSize.height > 0) {
              coverScale = coverCropScale(
                playerAspect: playerSize.width / playerSize.height,
                videoAspect: dwidth / dheight,
              );
            }
          }
          // Zooming out leaves the position alone here, as before.
          scale = math.max(1.0, normalizeZoomScale(zoomScale) * coverScale);
        }
        if (scale != null) {
          // The lift is an on-screen target, so it goes in before the
          // crop/zoom compensation maps that target back through the scale.
          final target = liftedSubtitlePosition(basePosition, subtitleLiftPercent);
          await _applyProperty('sub-pos', subtitlePositionForScale(target, scale).toString());
        }
      }
    } catch (e) {
      appLogger.w('Failed to update video filter', error: e);
    }
  }

  Future<void> _applyProperty(String name, String value) async {
    if (_appliedProps[name] == value) return;
    // Uncache while in flight so a failed write is retried on the next run.
    _appliedProps.remove(name);
    await player.setProperty(name, value);
    _appliedProps[name] = value;
  }

  /// Debounced version of updateVideoFilter for resize events.
  /// Uses leading-edge debounce: first call executes immediately,
  /// subsequent calls within 50ms are debounced.
  void debouncedUpdateVideoFilter() => _debouncedUpdateVideoFilter();

  void dispose() {
    _displayRestoreGeneration++;
    _debouncedUpdateVideoFilter.cancel();
    _zoomScale.dispose();
  }
}
