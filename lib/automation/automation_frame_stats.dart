import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Counts frames and reads the scheduler's own state, for the `frames` field
/// of `/v1/health`.
///
/// Why this exists: in three red iOS runs (21 to 23 December 2026) the app
/// answered every request while 12 to 30 s passed between the sign-in and the
/// first build of the main screen. The only thing between those two log lines
/// is a frame. Whether none was requested, none was allowed (lifecycle), or
/// one was requested and never came (vsync, raster) is what these fields say.
///
/// It only observes. It never requests a frame: a diagnosis that schedules
/// frames would cure the thing it is meant to show.
///
/// Gated by its caller (`AutomationBootstrap` only calls [start] under
/// `kPleyaVerify`), like `AutomationFocusLog`, so it stays unit-testable
/// without a build define.
class AutomationFrameStats {
  AutomationFrameStats._();

  static AutomationFrameStats instance = AutomationFrameStats._();

  @visibleForTesting
  static void debugReset() => instance = AutomationFrameStats._();

  // Neither callback can be told apart per instance once registered, and a
  // persistent frame callback cannot be removed at all. Both are installed at
  // most once per binding and re-read [instance] every time, the same
  // arrangement as `AutomationFocusLog._installFrameWatch`.
  static bool _installed = false;

  bool _started = false;
  int _built = 0;
  int _rasterized = 0;

  void start() {
    _started = true;
    if (_installed) return;
    try {
      final binding = SchedulerBinding.instance;
      binding.addPersistentFrameCallback((_) {
        final current = instance;
        if (current._started) current._built++;
      });
      binding.addTimingsCallback((timings) => instance.onTimings(timings));
      _installed = true;
    } catch (_) {
      // No binding yet: the counters stay at zero and [snapshot] says so.
    }
  }

  /// The engine's report of frames that were rasterized. It arrives in
  /// batches, about 100 ms apart in a debug build and a second apart in
  /// release, so this counter trails [_built] by up to that much.
  @visibleForTesting
  void onTimings(List<FrameTiming> timings) {
    if (_started) _rasterized += timings.length;
  }

  /// `built`: frames the framework ran its build/layout/paint for since
  /// [start]. `rasterized`: frames the engine reported as drawn.
  /// `lifecycleState`, `framesEnabled` and `hasScheduledFrame` are the
  /// scheduler's own values, read and not touched.
  Map<String, Object?> snapshot() {
    try {
      final binding = SchedulerBinding.instance;
      return {
        'available': _started,
        'built': _built,
        'rasterized': _rasterized,
        'lifecycleState': binding.lifecycleState?.name,
        'framesEnabled': binding.framesEnabled,
        'hasScheduledFrame': binding.hasScheduledFrame,
      };
    } catch (_) {
      return {'available': false, 'built': _built, 'rasterized': _rasterized};
    }
  }
}
