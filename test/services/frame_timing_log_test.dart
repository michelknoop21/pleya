import 'dart:ui' show FrameTiming;

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/frame_timing_log.dart';
import 'package:pleya/services/local_library/scan_diagnostics.dart';
import 'package:pleya/utils/app_logger.dart';

void main() {
  test('percentiles come from the sorted durations, not the arrival order', () {
    final summary = FrameTimingSummary.of([9000, 1000, 5000], [3000, 2000, 1000]);

    expect(summary.frames, 3);
    expect(summary.buildP50, 5000);
    expect(summary.buildMax, 9000);
    expect(summary.rasterP50, 2000);
  });

  test('a frame over budget on either thread counts once as missed', () {
    final summary = FrameTimingSummary.of([20000, 1000, 20000], [1000, 20000, 20000]);

    expect(summary.missed, 3);
  });

  test('only a frame over twice the budget on either thread counts as missed32', () {
    final summary = FrameTimingSummary.of([34000, 1000, 20000, 33000], [1000, 40000, 1000, 33334]);

    expect(summary.missed, 4);
    expect(summary.missed32, 2);
  });

  test('a frame inside the budget on both threads is not missed', () {
    expect(FrameTimingSummary.of([16000], [16000]).missed, 0);
  });

  test('the log line reads p50, p95 and max in milliseconds', () {
    final line = FrameTimingSummary.of([2000], [24000]).toString();

    expect(line, 'frames=1 missed=1 missed32=0 build=2.0/2.0/2.0 raster=24.0/24.0/24.0 pacing=0.0/0.0');
  });

  test('pacing shows a dropped frame and leaves idle time out', () {
    final summary = FrameTimingSummary.of(
      [1000, 1000, 1000, 1000, 1000],
      [1000, 1000, 1000, 1000, 1000],
      starts: [0, 16667, 33334, 66667, 400000],
    );

    expect(summary.pacingP50, 16667);
    expect(summary.pacingMax, 33333);
  });

  test('the log line counts card builds since the previous line, then starts over', () {
    ScanDiagnostics.cardBuilds = 42;
    ScanDiagnostics.posterPathCalls = 7;

    final line = frameTimingLine(FrameTimingSummary.of([1000], [1000]));

    expect(line, matches(RegExp(r'posterPath=7 cards=42 rss=\d+/\d+MB$')));
    expect(ScanDiagnostics.cardBuilds, 0);
    expect(ScanDiagnostics.posterPathCalls, 0);
  });

  test('the frame budget follows the refresh rate and falls back to 60 Hz', () {
    expect(frameBudgetMicros(60), 16667);
    expect(frameBudgetMicros(120), 8333);
    expect(frameBudgetMicros(50), 20000);
    expect(frameBudgetMicros(0), 16667);
    expect(frameBudgetMicros(double.nan), 16667);
    expect(frameBudgetMicros(double.infinity), 16667);
  });

  // Five frames 10 ms apart, each with 10 ms of build and 1 ms of raster.
  List<FrameTiming> tenMsFrames() => [
    for (var i = 0; i < 5; i++)
      FrameTiming(
        vsyncStart: i * 10000,
        buildStart: i * 10000,
        buildFinish: i * 10000 + 10000,
        rasterStart: i * 10000 + 10000,
        rasterFinish: i * 10000 + 11000,
        rasterFinishWallTime: i * 10000 + 11000,
      ),
  ];

  test('a phone, tablet or desktop is logged too, against the budget of its own display', () {
    final line = frameTimingLineFor(tenMsFrames(), isTV: false, refreshRate: 120);

    expect(line, startsWith('FrameTiming: frames=5 missed=5 missed32=0 '));
    expect(line, contains(' budget=8.3 '));
  });

  test('the same frames fit a 60 Hz display', () {
    final line = frameTimingLineFor(tenMsFrames(), isTV: false, refreshRate: 60);

    expect(line, startsWith('FrameTiming: frames=5 missed=0 '));
    expect(line, contains(' budget=16.7 '));
  });

  test('a TV keeps the 60 Hz budget whatever the output reports', () {
    final line = frameTimingLineFor(tenMsFrames(), isTV: true, refreshRate: 120);

    expect(line, startsWith('FrameTiming: frames=5 missed=0 '));
    expect(line, contains(' budget=16.7 '));
  });

  test('a burst under five frames is not logged', () {
    expect(frameTimingLineFor(tenMsFrames().sublist(1), isTV: false, refreshRate: 60), isNull);
  });

  List<String> frameTimingLogLines() => [
    for (final entry in MemoryLogOutput.getLogs())
      if (entry.message.startsWith('FrameTiming:')) entry.message,
  ];

  test('off a TV a batch from the engine reaches the log while debug logging is on', () {
    addTearDown(() => setLoggerLevel(false));
    setLoggerLevel(true);
    MemoryLogOutput.clearLogs();

    onFrameTimings(tenMsFrames());

    expect(frameTimingLogLines(), hasLength(1));
  });

  test(
    'with debug logging off a batch writes nothing, and the counters start over for the first line after it is on',
    () {
      setLoggerLevel(false);
      MemoryLogOutput.clearLogs();
      ScanDiagnostics.cardBuilds = 3;
      ScanDiagnostics.posterPathCalls = 2;

      onFrameTimings(tenMsFrames());

      expect(frameTimingLogLines(), isEmpty);
      expect(ScanDiagnostics.cardBuilds, 0);
      expect(ScanDiagnostics.posterPathCalls, 0);
    },
    // A Verify build keeps the level at debug whatever the setting says.
    skip: const bool.fromEnvironment('PLEYA_VERIFY'),
  );
}
