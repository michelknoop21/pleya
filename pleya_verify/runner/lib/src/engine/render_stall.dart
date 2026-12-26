import 'dart:async';
import 'dart:io';

import '../redact.dart';
import '../transport/verify_client.dart';

// What the engine does about a simulator whose raster thread waits for the
// Metal compiler service.
//
// Why this exists: on 26 December 2026 `ios.unified.artwork-fallback` failed on
// a `wait_until` of 20 s while the app answered every poll. The stack sample
// showed the raster thread in the first blur, waiting for a render pipeline,
// and the connection to the compiler service of the simulator waiting for an
// answer. No frame was drawn for the whole wait, so the state the scenario
// asked for could not appear. Earlier silences of this kind ended by themselves
// after 12 to 30 s.
//
// Two things follow: [warmUpRendering] asks for such a pipeline before the
// scenario needs one, and [RenderStallTracker] tells a wait that could not
// succeed because nothing was drawn from one that failed on its own.

/// Limits for both. Only the tests pass other values.
class RenderStallPolicy {
  const RenderStallPolicy({
    this.warmupLimit = const Duration(seconds: 30),
    this.warmupPoll = const Duration(milliseconds: 250),
    this.slowWarmup = const Duration(seconds: 5),
    this.minStill = const Duration(seconds: 3),
    this.sampleEvery = const Duration(seconds: 1),
    this.maxAnswer = const Duration(seconds: 1),
    this.maxExtraWait = const Duration(seconds: 60),
  });

  /// All warm-ups of one scenario together. With [maxExtraWait] it adds at
  /// most a minute and a half to a scenario; the job in CI has room for that
  /// (four scenarios in 24 to 35 minutes of its 45).
  final Duration warmupLimit;
  final Duration warmupPoll;

  /// A warm-up that took longer is reported also when it worked. In CI it took
  /// 0.6 to 1.8 s.
  final Duration slowWarmup;

  /// How long no frame may have come before it counts as standing still.
  final Duration minStill;
  final Duration sampleEvery;

  /// An answer that took longer is not one of an app that is free: it can have
  /// come between two moments in which the main thread was held.
  final Duration maxAnswer;

  /// All extra waiting of one scenario together.
  final Duration maxExtraWait;
}

/// The targets this is for, warm-up and extra time alike: a simulator has a
/// Metal compiler service of its own that can be slow to answer. macOS uses
/// the one of the host, and nothing there was ever seen waiting for it.
const Set<String> simulatorTargets = {'ios-sim', 'tvos-sim'};

/// Lets the app draw a blur off screen and waits, within [limit], until that is
/// done and the screen has drawn a frame since.
///
/// It is preparation and never a verdict: whatever goes wrong is in the
/// returned record, nothing is thrown, and the scenario goes on.
Future<Map<String, Object?>> warmUpRendering(VerifyClient client, RenderStallPolicy policy, Duration limit) async {
  final watch = Stopwatch()..start();
  int? rasterizedAtStart;
  Map<String, Object?>? last;
  Map<String, Object?> outcome(String name, [String? detail]) => {
    'outcome': name,
    'ms': watch.elapsedMilliseconds,
    if (last != null) 'frames': last['frames'],
    if (detail != null) 'detail': redact(detail),
  };
  while (watch.elapsed < limit) {
    try {
      last = await client.warmup().timeout(limit - watch.elapsed);
    } on VerifyClientException catch (e) {
      // An app from before the endpoint existed.
      if (e.statusCode == 404) return outcome('unsupported');
      return outcome('failed', '$e');
    } on TimeoutException {
      break;
    } on VerifyClientTimeoutException {
      continue;
    } catch (e) {
      return outcome('failed', '$e');
    }
    if (last['state'] == 'failed') return outcome('failed', '${last['error']}');
    final frames = last['frames'];
    final rasterized = frames is Map ? frames['rasterized'] : null;
    if (rasterized is int) rasterizedAtStart ??= rasterized;
    if (last['state'] == 'done' && rasterized is int && rasterized > rasterizedAtStart!) return outcome('ready');
    await Future<void>.delayed(policy.warmupPoll);
  }
  return outcome('timed_out');
}

/// Follows the `frames` field of `/v1/health` during one wait and says whether
/// the app is standing still because nothing is drawn.
///
/// Every condition has to hold between two readings: the app answered both,
/// frames are enabled, a frame was scheduled at both, and neither the built nor
/// the rasterized counter moved. An app whose main thread hangs gives no
/// reading, a screen with the wrong content moves the counters or has no frame
/// scheduled, and an app in the background has its frames off. None of those
/// counts.
class RenderStallTracker {
  RenderStallTracker(this.minStill);

  final Duration minStill;
  ({Duration at, int built, int rasterized})? _previous;
  Duration _still = Duration.zero;
  Duration _total = Duration.zero;

  /// The time nothing was drawn, over the whole wait.
  Duration get total => _total;

  /// Whether nothing is being drawn right now, and long enough to say so.
  bool get stalled => _still >= minStill;

  void add(Duration at, Map<String, Object?>? frames) {
    final reading = _waiting(at, frames);
    final previous = _previous;
    if (reading != null &&
        previous != null &&
        reading.built == previous.built &&
        reading.rasterized == previous.rasterized) {
      _still += at - previous.at;
      _total += at - previous.at;
    } else {
      _still = Duration.zero;
    }
    _previous = reading;
  }

  /// The counters, when the app wants to draw a frame; null in any other case.
  static ({Duration at, int built, int rasterized})? _waiting(Duration at, Map<String, Object?>? frames) {
    if (frames == null || frames['hasScheduledFrame'] != true || frames['framesEnabled'] != true) return null;
    final built = frames['built'];
    final rasterized = frames['rasterized'];
    if (built is! int || rasterized is! int) return null;
    return (at: at, built: built, rasterized: rasterized);
  }
}

/// What is left of [RenderStallPolicy.maxExtraWait] in this scenario.
class ExtraWaitBudget {
  ExtraWaitBudget(this.left);

  Duration left;

  bool used = false;

  void spend(Duration time) {
    used = true;
    left = time >= left ? Duration.zero : left - time;
  }
}

/// Appends [notices] to the job summary of GitHub Actions, so a run that needed
/// extra time shows it without anyone opening the bundle. Does nothing outside
/// a job or without notices, and never fails a run.
void appendJobSummary(String? summaryPath, String scenario, String result, List<String> notices) {
  if (summaryPath == null || summaryPath.isEmpty || notices.isEmpty) return;
  try {
    File(summaryPath).writeAsStringSync(
      redact('### $scenario ($result)\n\n${[for (final n in notices) '- $n'].join('\n')}\n\n'),
      mode: FileMode.append,
    );
  } on FileSystemException catch (e) {
    stderr.writeln('job summary could not be written: $e');
  }
}
