import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../utils/app_logger.dart';

/// Totals of this process since it started, as the kernel counts them.
///
/// The fields are those of `getrusage(RUSAGE_SELF)`. [pageIns] is `ru_majflt`:
/// page faults that had to wait for the disk.
typedef ProcessUsage = ({Duration cpu, int pageIns, int voluntarySwitches, int involuntarySwitches});

/// Writes one line to the app log when the main isolate stood still, with what
/// the process used in that time.
///
/// Why this exists: three red iOS runs (24 and 25 December 2026) each had 8 to
/// 18 s without a log line between `Navigated to home` and the first
/// post-frame callback, and none has a usable stack sample. The runner only
/// notices at its own deadline, when the app is about to answer again, and on
/// a starved host `sample` does not finish either. This line needs no other
/// process and no luck with timing: it is written after the fact, by the app.
///
/// How to read it: CPU time close to the length of the gap is an app that was
/// computing. Little CPU and many page-ins is a process waiting for the disk.
/// Little of both is a wait for something else, or a process that was not
/// scheduled. The counters cover every thread, not the main one alone.
///
/// It observes and nothing else: no request, no step and no timeout reads it.
/// Gated by its caller like `AutomationFrameStats`.
class AutomationStallLog {
  AutomationStallLog({
    this.interval = const Duration(milliseconds: 250),
    this.threshold = const Duration(seconds: 2),
    this.readUsage = readProcessUsage,
  });

  static AutomationStallLog instance = AutomationStallLog();

  /// The time between two readings, so a gap can have begun this much later
  /// than the start the line names.
  final Duration interval;
  final Duration threshold;
  final ProcessUsage? Function() readUsage;

  Timer? _timer;

  void start() {
    if (_timer != null) return;
    final clock = Stopwatch()..start();
    var usage = readUsage();
    _timer = Timer.periodic(interval, (_) {
      final elapsed = clock.elapsed;
      clock.reset();
      final before = usage;
      final after = usage = readUsage();
      if (elapsed < threshold) return;
      appLogger.i(stallLine(elapsed, before, after));
    });
  }

  @visibleForTesting
  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}

@visibleForTesting
String stallLine(Duration elapsed, ProcessUsage? before, ProcessUsage? after) {
  final line = '[PleyaVerify] main isolate stood still for ${elapsed.inMilliseconds} ms';
  if (before == null || after == null) return '$line: no process counters on this platform';
  return '$line: cpu ${(after.cpu - before.cpu).inMilliseconds} ms, '
      'page-ins ${after.pageIns - before.pageIns}, '
      'context switches ${after.voluntarySwitches - before.voluntarySwitches} voluntary '
      '${after.involuntarySwitches - before.involuntarySwitches} involuntary';
}

/// Null where `struct rusage` does not have the layout read here: two
/// `timeval`s of 16 bytes and fourteen 64-bit counters, on Apple platforms and
/// 64-bit Linux.
ProcessUsage? readProcessUsage() {
  if (sizeOf<IntPtr>() != 8 || !(Platform.isIOS || Platform.isMacOS || Platform.isLinux)) return null;
  try {
    return _rusage?.call();
  } catch (_) {
    return null;
  }
}

final ProcessUsage? Function()? _rusage = _bindRusage();

ProcessUsage? Function()? _bindRusage() {
  final libc = DynamicLibrary.process();
  final getrusage = libc.lookupFunction<Int32 Function(Int32, Pointer<Void>), int Function(int, Pointer<Void>)>(
    'getrusage',
  );
  final calloc = libc.lookupFunction<Pointer<Void> Function(Size, Size), Pointer<Void> Function(int, int)>('calloc');
  // One buffer of 18 64-bit words for the life of the process.
  final buffer = calloc(18, 8);
  if (buffer == nullptr) return null;
  final words = buffer.cast<Int64>();
  // `tv_usec` is 32 bits with padding on Apple and 64 bits on Linux; the value
  // is below 2^31, so the low half is right on both (little-endian).
  final halves = buffer.cast<Int32>();
  return () {
    if (getrusage(0, buffer) != 0) return null;
    return (
      cpu: Duration(seconds: words[0] + words[2], microseconds: halves[2] + halves[6]),
      pageIns: words[9],
      voluntarySwitches: words[16],
      involuntarySwitches: words[17],
    );
  };
}
