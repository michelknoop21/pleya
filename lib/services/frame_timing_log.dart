import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/scheduler.dart';

import '../utils/app_logger.dart';
import 'local_library/scan_diagnostics.dart';
import '../utils/platform_detector.dart';

/// Frame cost at one moment of use, in microseconds.
class FrameTimingSummary {
  const FrameTimingSummary({
    required this.frames,
    required this.buildP50,
    required this.buildP95,
    required this.buildMax,
    required this.rasterP50,
    required this.rasterP95,
    required this.rasterMax,
    required this.missed,
    required this.missed32,
    required this.pacingP50,
    required this.pacingMax,
  });

  /// [missed] counts frames whose build or raster alone took longer than
  /// [budgetMicros], [missed32] those over twice that (33.3 ms at 60 Hz, 16.7 ms
  /// at 120 Hz), a stutter the eye sees; a pipeline that only just fits keeps up, so the two
  /// durations are not added. [starts] are the vsync times of the frames in
  /// order; the gaps between them show dropped frames the two threads cannot,
  /// because GPU time counts towards neither. A gap over 100 ms is the app being
  /// idle, not a dropped frame.
  factory FrameTimingSummary.of(
    List<int> build,
    List<int> raster, {
    List<int> starts = const [],
    int budgetMicros = 16667,
  }) {
    final sortedBuild = [...build]..sort();
    final sortedRaster = [...raster]..sort();
    var missed = 0;
    var missed32 = 0;
    for (var i = 0; i < build.length; i++) {
      final worst = build[i] > raster[i] ? build[i] : raster[i];
      if (worst > budgetMicros) missed++;
      if (worst > 2 * budgetMicros) missed32++;
    }
    final gaps = [
      for (var i = 1; i < starts.length; i++)
        if (starts[i] - starts[i - 1] <= 100000) starts[i] - starts[i - 1],
    ]..sort();
    return FrameTimingSummary(
      frames: build.length,
      buildP50: _percentile(sortedBuild, 50),
      buildP95: _percentile(sortedBuild, 95),
      buildMax: sortedBuild.last,
      rasterP50: _percentile(sortedRaster, 50),
      rasterP95: _percentile(sortedRaster, 95),
      rasterMax: sortedRaster.last,
      missed: missed,
      missed32: missed32,
      pacingP50: gaps.isEmpty ? 0 : _percentile(gaps, 50),
      pacingMax: gaps.isEmpty ? 0 : gaps.last,
    );
  }

  final int frames;
  final int buildP50;
  final int buildP95;
  final int buildMax;
  final int rasterP50;
  final int rasterP95;
  final int rasterMax;
  final int missed;
  final int missed32;
  final int pacingP50;
  final int pacingMax;

  static int _percentile(List<int> sorted, int percent) => sorted[((sorted.length - 1) * percent / 100).round()];

  static String _ms(int micros) => (micros / 1000).toStringAsFixed(1);

  @override
  String toString() =>
      'frames=$frames missed=$missed missed32=$missed32 '
      'build=${_ms(buildP50)}/${_ms(buildP95)}/${_ms(buildMax)} '
      'raster=${_ms(rasterP50)}/${_ms(rasterP95)}/${_ms(rasterMax)} '
      'pacing=${_ms(pacingP50)}/${_ms(pacingMax)}';
}

/// One frame at [refreshRate] Hz, in microseconds; 60 Hz when the display does
/// not report a usable rate.
int frameBudgetMicros(double refreshRate) =>
    refreshRate.isFinite && refreshRate >= 1 ? (1000000 / refreshRate).round() : 16667;

/// The FrameTiming log line for [summary], and the start of the next count.
///
/// budget= is the frame time the missed counts were held against. scan= is the
/// state when the batch arrives, about once a second; posterPath
/// counts the local poster lookups the cards made since the previous line, and
/// cards the catalog cards that were built in that time: the TV card,
/// `MediaCard` and `MobileMediaCard`, so the count reads on TV, desktop and
/// phone. Cards outside those three are not counted. rss is current/peak
/// process memory, so a peak between two scan lines can be placed in time.
String frameTimingLine(FrameTimingSummary summary, {int budgetMicros = 16667}) {
  final line =
      'FrameTiming: $summary budget=${FrameTimingSummary._ms(budgetMicros)} '
      'scan=${ScanDiagnostics.scanning ? 'on' : 'off'} '
      'posterPath=${ScanDiagnostics.posterPathCalls} cards=${ScanDiagnostics.cardBuilds} rss=$rssNow';
  ScanDiagnostics.posterPathCalls = 0;
  ScanDiagnostics.cardBuilds = 0;
  return line;
}

/// The log line for one batch of [timings], or null for a short burst: a lone
/// frame says nothing about a scroll.
///
/// A TV keeps the 60 Hz budget its earlier measurements were read against.
/// Elsewhere the budget follows the display, because a 120 Hz screen drops a
/// frame at half the time.
String? frameTimingLineFor(List<FrameTiming> timings, {required bool isTV, required double refreshRate}) {
  if (timings.length < 5) return null;
  final budget = isTV ? 16667 : frameBudgetMicros(refreshRate);
  final summary = FrameTimingSummary.of(
    [for (final t in timings) t.buildDuration.inMicroseconds],
    [for (final t in timings) t.rasterDuration.inMicroseconds],
    starts: [for (final t in timings) t.timestampInMicroseconds(FramePhase.vsyncStart)],
    budgetMicros: budget,
  );
  return frameTimingLine(summary, budgetMicros: budget);
}

double _displayRefreshRate() {
  try {
    return SchedulerBinding.instance.platformDispatcher.views.first.display.refreshRate;
  } catch (_) {
    // Not every embedder reports its displays.
    return 60;
  }
}

/// One batch of frame timings from the engine, about once a second.
///
/// Builds no line when debug logging is off. The counters still start over,
/// so the first line after it is turned on covers one batch and not the whole
/// session.
void onFrameTimings(List<FrameTiming> timings) {
  if (!debugLogEnabled) {
    ScanDiagnostics.posterPathCalls = 0;
    ScanDiagnostics.cardBuilds = 0;
    return;
  }
  final isTV = PlatformDetector.isTV();
  final line = frameTimingLineFor(timings, isTV: isTV, refreshRate: isTV ? 60 : _displayRefreshRate());
  if (line != null) appLogger.d(line);
}

/// Writes frame cost to the diagnostic log while debug logging is on.
///
/// A Release build cannot be attached to from Instruments or DevTools, so this
/// is the only view on frame cost from a real device. Build is the Flutter
/// UI thread and raster the GPU side, which is what separates widget work from
/// full-screen effects.
void startFrameTimingLog() => SchedulerBinding.instance.addTimingsCallback(onFrameTimings);
