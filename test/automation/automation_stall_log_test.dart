import 'dart:io';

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

  test('the line names what changed between the two readings', () {
    ProcessUsage usage(int cpuMs, int pageIns, int voluntary, int involuntary) => (
      cpu: Duration(milliseconds: cpuMs),
      pageIns: pageIns,
      voluntarySwitches: voluntary,
      involuntarySwitches: involuntary,
    );
    expect(
      stallLine(const Duration(milliseconds: 8555), usage(100, 10, 5, 7), usage(350, 5010, 25, 8)),
      '[PleyaVerify] main isolate stood still for 8555 ms: cpu 250 ms, page-ins 5000, '
      'context switches 20 voluntary 1 involuntary',
    );
    expect(stallLine(const Duration(seconds: 3), null, null), contains('no process counters'));
  });
}
