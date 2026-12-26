import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/scheduler.dart';

import 'automation_frame_stats.dart';

/// Draws one blurred picture off screen, for `POST /v1/warmup`.
///
/// Why this exists: on 26 December 2026 the raster thread of an iOS simulator
/// stood still inside the first blur after a start, waiting for a render
/// pipeline, while the Metal compiler service of the simulator did not answer.
/// Asking for that pipeline before a scenario starts moves such a wait to a
/// place where nothing has a deadline on the screen.
///
/// The picture goes to an image and never into the widget tree, so nothing on
/// screen, in the focus or in the events changes. The runner only asks for it
/// on a simulator; a build without Verify never reaches this.
class AutomationRenderWarmup {
  AutomationRenderWarmup({Future<void> Function()? draw}) : _draw = draw ?? _drawAndDiscard;

  static final AutomationRenderWarmup instance = AutomationRenderWarmup();

  final Future<void> Function() _draw;
  final Stopwatch _watch = Stopwatch();
  String _state = 'idle';
  String? _error;

  /// Starts the drawing at the first call and reports how far it is at every
  /// call. It never waits for the drawing: an answer has to come while the
  /// raster thread stands still, that is the case it is for.
  Map<String, Object?> poll() {
    if (_state == 'idle') {
      _state = 'running';
      _watch.start();
      _draw().then((_) => _finish('done'), onError: (Object e) => _finish('failed', error: '$e'));
    }
    return {
      'state': _state,
      'elapsedMs': _watch.elapsedMilliseconds,
      'error': ?_error,
      'frames': AutomationFrameStats.instance.snapshot(),
    };
  }

  void _finish(String state, {String? error}) {
    _watch.stop();
    _state = state;
    _error = error;
    try {
      // One ordinary frame after it, so the runner can see the screen draw. A
      // start that already finished would otherwise have none left to show.
      SchedulerBinding.instance.scheduleFrame();
    } catch (_) {
      // No binding: the frame counters say so themselves.
    }
  }
}

Future<void> _drawAndDiscard() async => (await drawBlurOffScreen()).dispose();

/// The picture itself: eight stripes with empty gaps, seen through a blur.
@visibleForTesting
Future<ui.Image> drawBlurOffScreen() async {
  const side = 256.0;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  for (var i = 0; i < 8; i++) {
    canvas.drawRect(
      ui.Rect.fromLTWH(i * side / 8, 0, side / 16, side),
      ui.Paint()..color = ui.Color.fromARGB(255, 32 * i, 128, 255 - 32 * i),
    );
  }
  final stripes = recorder.endRecording();
  // A backdrop filter, like the glass surfaces of the app, with a sigma large
  // enough for the downsample pass the raster thread was waiting in.
  final builder = ui.SceneBuilder()
    ..addPicture(ui.Offset.zero, stripes)
    ..pushBackdropFilter(ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24))
    ..pop();
  final scene = builder.build();
  try {
    return await scene.toImage(side.toInt(), side.toInt());
  } finally {
    scene.dispose();
    stripes.dispose();
  }
}
