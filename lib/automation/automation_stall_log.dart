import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../utils/app_logger.dart';

/// What this process used since it started, from `getrusage(RUSAGE_SELF)`, and
/// the memory it holds now ([rss], in bytes). [pageIns] is `ru_majflt`: page
/// faults that had to wait for the disk.
typedef ProcessUsage = ({Duration cpu, int pageIns, int contextSwitches, int rss});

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
/// computing; little CPU is one that waited or was not scheduled, and the
/// counters do not tell those two apart. Many page-ins point at the disk. Few
/// page-ins do not rule out memory pressure: a page that comes back out of
/// compressed memory is no page-in. A resident size that dropped over the gap
/// is a hint of that. The counters cover every thread, not the main one alone.
///
/// What it cannot show: a gap that never ends or that the app does not survive
/// leaves no line, and neither do several gaps just under [threshold]. An app
/// that iOS suspended, or a device that slept, reads as one that stood still.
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
      'context switches ${after.contextSwitches - before.contextSwitches}, '
      'rss ${before.rss >> 20} -> ${after.rss >> 20} MB';
}

/// Null where `struct rusage` does not have the layout [usageFromRusage]
/// reads: Apple platforms and 64-bit Linux have it.
ProcessUsage? readProcessUsage() {
  if (sizeOf<IntPtr>() != 8 || !(Platform.isIOS || Platform.isMacOS || Platform.isLinux)) return null;
  try {
    return _rusage?.call();
  } catch (_) {
    return null;
  }
}

const int _rusageBytes = 144;

/// Reads a `struct rusage`: two `timeval`s of 16 bytes (user, system) and
/// fourteen 64-bit counters.
///
/// `tv_usec` is 32 bits with padding on Apple and 64 bits on Linux; the value
/// is below 2^31, so its low half is right on both (little-endian).
///
/// The two counters of context switches are added up. Linux splits them into
/// voluntary and involuntary, but the Apple kernel counts only a sleep in its
/// BSD layer as voluntary and every other switch as involuntary, a wait on a
/// Mach message or a lock included. The split says nothing about waiting there.
@visibleForTesting
ProcessUsage usageFromRusage(ByteData data, {required int rss}) {
  int word(int index) => data.getInt64(index * 8, Endian.little);
  int micros(int index) => data.getInt32(index * 8, Endian.little);
  return (
    cpu: Duration(seconds: word(0) + word(2), microseconds: micros(1) + micros(3)),
    pageIns: word(9),
    contextSwitches: word(16) + word(17),
    rss: rss,
  );
}

final ProcessUsage? Function()? _rusage = _bindRusage();

ProcessUsage? Function()? _bindRusage() {
  final libc = DynamicLibrary.process();
  final getrusage = libc.lookupFunction<Int32 Function(Int32, Pointer<Void>), int Function(int, Pointer<Void>)>(
    'getrusage',
  );
  final calloc = libc.lookupFunction<Pointer<Void> Function(Size, Size), Pointer<Void> Function(int, int)>('calloc');
  // One buffer for the life of the process.
  final buffer = calloc(1, _rusageBytes);
  if (buffer == nullptr) return null;
  final data = ByteData.sublistView(buffer.cast<Uint8>().asTypedList(_rusageBytes));
  return () => getrusage(0, buffer) == 0 ? usageFromRusage(data, rss: ProcessInfo.currentRss) : null;
}
