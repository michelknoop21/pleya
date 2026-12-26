import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/automation/automation_stall_log.dart';
import 'package:pleya/utils/app_logger.dart';

void main() {
  final supported = Platform.isMacOS || Platform.isLinux;
  late AutomationStallLog log;

  List<String> lines() => [
    for (final entry in MemoryLogOutput.since(0))
      if (entry.message.contains('main isolate stood still')) entry.message,
  ];

  setUp(() {
    MemoryLogOutput.clearLogs();
    log = AutomationStallLog(interval: const Duration(milliseconds: 20), threshold: const Duration(milliseconds: 400));
  });
  tearDown(() => log.stop());

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 100));

  int cpuOf(String line) => int.parse(RegExp(r'cpu (\d+) ms').firstMatch(line)!.group(1)!);
  int gapOf(String line) => int.parse(RegExp(r'still for (\d+) ms').firstMatch(line)!.group(1)!);

  test('an isolate that keeps running leaves no line', () async {
    log.start();
    await settle();
    await settle();
    expect(lines(), isEmpty);
  });

  test('a main isolate that waits is one line with little CPU time', () async {
    log.start();
    await settle();
    sleep(const Duration(seconds: 1));
    await settle();

    expect(lines(), hasLength(1));
    expect(gapOf(lines().single), greaterThanOrEqualTo(1000));
    expect(cpuOf(lines().single), lessThan(500));
  }, skip: !supported);

  test('a main isolate that computes is one line with the CPU time of the gap', () async {
    log.start();
    await settle();
    final usedBefore = readProcessUsage()!.cpu;
    // Until the process used the CPU time, however long a busy host takes.
    while (readProcessUsage()!.cpu - usedBefore < const Duration(seconds: 1)) {}
    await settle();

    expect(lines(), hasLength(1));
    expect(cpuOf(lines().single), greaterThanOrEqualTo(1000));
  }, skip: !supported);

  ProcessUsage usage({int cpuMs = 0, int pageIns = 0, int switches = 0, int rssMb = 0}) =>
      (cpu: Duration(milliseconds: cpuMs), pageIns: pageIns, contextSwitches: switches, rss: rssMb << 20);

  test('the line names what changed between the two readings, each under its own name', () {
    expect(
      stallLine(
        const Duration(milliseconds: 8555),
        usage(cpuMs: 100, pageIns: 10, switches: 7, rssMb: 628),
        usage(cpuMs: 350, pageIns: 5010, switches: 28, rssMb: 504),
      ),
      '[PleyaVerify] main isolate stood still for 8555 ms: cpu 250 ms, page-ins 5000, '
      'context switches 21, rss 628 -> 504 MB',
    );
    expect(stallLine(const Duration(seconds: 3), null, null), contains('no process counters'));
  });

  test('every gap is held against the reading just before it, not against an older one', () async {
    // One reading is one step on in every counter, so a line that spans one
    // reading shows exactly one step.
    var n = 0;
    log = AutomationStallLog(
      interval: const Duration(milliseconds: 20),
      threshold: const Duration(milliseconds: 400),
      readUsage: () {
        n++;
        return usage(cpuMs: 3 * n, pageIns: 5 * n, switches: 7 * n, rssMb: 900 - n);
      },
    );
    log.start();
    for (var i = 0; i < 2; i++) {
      await settle();
      sleep(const Duration(milliseconds: 500));
      await settle();
    }

    expect(lines(), hasLength(2));
    for (final line in lines()) {
      expect(line, contains(': cpu 3 ms, page-ins 5, context switches 7, rss '));
      final rss = RegExp(r'rss (\d+) -> (\d+) MB').firstMatch(line)!;
      expect(int.parse(rss.group(1)!) - int.parse(rss.group(2)!), 1);
    }
  });

  test('reads each value from its own place in struct rusage', () {
    // Every 64-bit word gets its own value, so a wrong place is a wrong number.
    final data = ByteData(144);
    for (var i = 0; i < 18; i++) {
      data.setInt64(i * 8, 1000 + i, Endian.little);
    }
    data.setInt64(0, 2, Endian.little); // ru_utime.tv_sec
    data.setInt32(8, 300000, Endian.little); // ru_utime.tv_usec
    data.setInt32(12, -1, Endian.little); // padding on Apple
    data.setInt64(16, 4, Endian.little); // ru_stime.tv_sec
    data.setInt32(24, 50000, Endian.little); // ru_stime.tv_usec
    data.setInt32(28, -1, Endian.little);

    final read = usageFromRusage(data, rss: 77);
    expect(read.cpu, const Duration(milliseconds: 6350));
    expect(read.pageIns, 1009, reason: 'ru_majflt is the sixth of the fourteen counters');
    expect(read.contextSwitches, 1016 + 1017, reason: 'ru_nvcsw and ru_nivcsw are the last two');
    expect(read.rss, 77);
  });

  test('the live reading has the memory of this process', () {
    expect(readProcessUsage()!.rss, greaterThan(1 << 20));
  }, skip: !supported);
}
