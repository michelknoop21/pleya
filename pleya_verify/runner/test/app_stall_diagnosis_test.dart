import 'dart:io';

import 'package:pleya_verify_runner/src/driver/app_stall_diagnosis.dart';
import 'package:pleya_verify_runner/src/driver/bounded_process.dart';
import 'package:pleya_verify_runner/src/driver/simulator_boot.dart';
import 'package:test/test.dart';

enum Tool { answers, timesOut, missing, refused, unreadableReport }

/// `ps` and `sample` of the host, as far as the diagnosis uses them. `sample`
/// writes its report to the file named after `-file`, like the real one.
class FakeHost {
  FakeHost({
    this.ps = Tool.answers,
    this.sample = Tool.answers,
    this.vmStat = Tool.answers,
    this.processes = const [' 4242  900 Ss 00:41  4.2 Runner'],
    this.report = 'Call graph:\n  2400 Thread_1  com.apple.main-thread\n',
  });

  /// The lines of `ps -Ao pid,ppid,...` below its header.
  final List<String> processes;

  /// What `sample` of the app reports.
  final String report;

  final Tool ps;
  final Tool sample;
  final Tool vmStat;
  final calls = <List<String>>[];
  final ceilings = <String, Duration>{};

  Future<ProcessResult> run(String executable, List<String> args, {Duration timeout = defaultProcessTimeout}) async {
    calls.add([executable, ...args]);
    ceilings[executable] = timeout;
    final behaviour = switch (executable) {
      'ps' => ps,
      'vm_stat' => vmStat,
      _ => sample,
    };
    switch (behaviour) {
      case Tool.timesOut:
        throw ProcessTimeoutException(executable: executable, arguments: args, timeout: timeout);
      case Tool.missing:
        throw ProcessException(executable, args, 'No such file or directory', 2);
      case Tool.refused:
        return ProcessResult(1, 1, '', 'sample cannot examine process 4242 because it is not permitted');
      case Tool.unreadableReport:
        // A report cut off in the middle of a character: decoding it fails.
        File(args[args.indexOf('-file') + 1]).writeAsBytesSync([0x43, 0x61, 0xE2, 0x82]);
        return ProcessResult(1, 0, 'Sampling process 4242\n', '');
      case Tool.answers:
        if (executable == 'vm_stat') return ProcessResult(1, 0, 'Pages occupied by compressor:   312345.\n', '');
        if (executable == 'ps' && args.first == '-Ao') {
          return ProcessResult(1, 0, ['  PID  PPID STAT ELAPSED %CPU COMM', ...processes].join('\n'), '');
        }
        if (executable == 'ps') {
          return ProcessResult(
            1,
            0,
            '  PID STAT ELAPSED  %CPU      TIME COMM\n 4242 R    00:51   99.8   0:42.10 Runner\n',
            '',
          );
        }
        File(
          args[args.indexOf('-file') + 1],
        ).writeAsStringSync(args.first == '4242' ? report : 'compiler sample of ${args.first}\n');
        return ProcessResult(1, 0, 'Sampling process 4242 for 3 seconds with 1 millisecond of run time\n', '');
    }
  }
}

void main() {
  late Directory scratch;
  setUp(() => scratch = Directory.systemTemp.createTempSync('stall-diagnosis-test-'));
  tearDown(() => scratch.deleteSync(recursive: true));

  Future<String> diagnose(FakeHost host, List<String> log) =>
      appStallDiagnosis(pid: 4242, run: host.run, log: log.add, scratchDir: scratch);

  test('asks ps and sample about the pid, each under the diagnosis ceiling, and returns both answers', () async {
    final host = FakeHost();
    final log = <String>[];
    final text = await diagnose(host, log);

    final ps = host.calls.where((c) => c.first == 'ps').toList();
    final samples = host.calls.where((c) => c.first == 'sample').toList();
    expect(host.calls.where((c) => c.first == 'vm_stat'), hasLength(1));
    expect(ps.where((c) => c.contains('-p')).single, containsAllInOrder(['-p', '4242']));
    expect(samples.single.sublist(0, 3), ['sample', '4242', '$stallSampleSeconds']);
    expect(samples.single, isNot(contains('-mayDie')), reason: 'it delays the start of the sampling');
    expect(host.ceilings['ps'], diagnosisCommandTimeout);
    expect(host.ceilings['sample'], stallSampleTimeout);
    expect(host.ceilings['vm_stat'], diagnosisCommandTimeout);
    expect(diagnosisCommandTimeout, lessThan(defaultProcessTimeout));
    // The sampling itself has to leave room for the analysis under the ceiling.
    expect(Duration(seconds: stallSampleSeconds), lessThan(stallSampleTimeout));
    expect(text, contains('99.8'));
    expect(text, contains('com.apple.main-thread'));
    expect(text, contains('occupied by compressor:   312345'));
    expect(log, hasLength(4), reason: 'three commands and the search for the compiler service');
    expect(text, contains('[no such process is running]'));
    expect(text, startsWith('app stall diagnosis'), reason: 'this sample supports no conclusion');
    expect(log.every((l) => l.startsWith('stall diagnosis: ')), isTrue);
  });

  test('a sample that is refused leaves the ps answer and the refusal in the text', () async {
    final text = await diagnose(FakeHost(sample: Tool.refused), []);

    expect(text, contains('99.8'));
    expect(text, contains('[exit 1'));
    expect(text, contains('not permitted'));
  });

  test('a report that cannot be read is named as that, not as a sample that could not run', () async {
    final log = <String>[];
    final text = await diagnose(FakeHost(sample: Tool.unreadableReport), log);

    expect(text, contains('the report of sample could not be read'));
    expect(text, isNot(contains('could not be run')));
    expect(log.last, contains('the report of sample could not be read'));
  });

  for (final broken in [Tool.timesOut, Tool.missing]) {
    test('commands that are ${broken.name} do not throw and are named in the text and the log', () async {
      final log = <String>[];
      final text = await diagnose(FakeHost(ps: broken, sample: broken, vmStat: broken), log);

      final marker = broken == Tool.timesOut ? 'did not answer within' : 'could not be run';
      expect(RegExp(RegExp.escape(marker)).allMatches(text), hasLength(4), reason: 'ps is asked twice');
      expect(log.where((l) => l.contains(marker)), hasLength(4));
    });
  }

  test('without a scratch directory it cleans up its own', () async {
    final before = Directory.systemTemp.listSync().where((e) => e.path.contains('pleya-verify-stall-')).length;
    await appStallDiagnosis(pid: 4242, run: FakeHost().run, log: (_) {});
    final after = Directory.systemTemp.listSync().where((e) => e.path.contains('pleya-verify-stall-')).length;
    expect(after, before);
  });

  group('the Metal compiler service', () {
    const app = ' 4242  900 Ss 00:41  4.2 /Devices/A/Runner.app/Runner';
    const own = ' 5001  900 S  09:10  0.0 /RuntimeRoot/Metal.framework/XPCServices/MTLCompilerService';
    const other = ' 6001    1 S  59:10  0.0 /System/Metal.framework/XPCServices/MTLCompilerService';

    List<String> sampled(FakeHost host) => [
      for (final c in host.calls)
        if (c.first == 'sample' && c[1] != '4242') c[1],
    ];

    test('the one under the parent of the app is sampled, another one is not', () async {
      final host = FakeHost(processes: [app, other, own]);
      final text = await diagnose(host, []);
      expect(sampled(host), ['5001']);
      expect(text, contains('compiler sample of 5001'));
      expect(text, contains('Metal.framework/XPCServices/MTLCompilerService'));
    });

    test('without one of its own the others are sampled, two at most, and the text says so', () async {
      final host = FakeHost(
        processes: [
          app,
          other,
          for (final n in [2, 3]) other.replaceFirst('6001', '600$n'),
        ],
      );
      final text = await diagnose(host, []);
      expect(sampled(host), ['6001', '6002']);
      expect(text, contains('none runs under the parent of the app'));
      expect(text, contains('3 are running, 2 are sampled'));
    });

    test('a compiler sample that fails leaves the one of the app', () async {
      final text = await diagnose(FakeHost(processes: [app, own], sample: Tool.refused), []);
      expect(text, contains('MTLCompilerService'));
      expect(text, contains('99.8'));
    });
  });

  group('the conclusion', () {
    final sample = File('test/fixtures/stall_sample_wait_and_get.txt').readAsStringSync();

    test('names the raster thread and the compiler service of the run of 26 December, on the first line', () async {
      final log = <String>[];
      final text = await diagnose(FakeHost(report: sample), log);
      const line =
          'conclusion: the raster thread waits for a render pipeline (WaitAndGet in 1023 of 1023 samples), '
          'and the Metal compiler service does not answer (checkConnectionAlive in 1023 of 1023 samples)';
      expect(text.split('\n').first, line);
      expect(log, contains('stall diagnosis: $line'));
    });

    test('without the compiler connection it names only the raster thread', () {
      final conclusion = stallConclusion(sample.replaceAll('checkConnectionAlive', 'somethingElse'));
      expect(conclusion, 'the raster thread waits for a render pipeline (WaitAndGet in 1023 of 1023 samples)');
    });

    test('a raster thread that waited in only part of the samples is not a conclusion', () {
      expect(stallConclusion(sample.replaceAll('1023 impeller::GenericRender', '600 impeller::GenericRender')), isNull);
    });

    test('the same wait on another thread is not a conclusion', () {
      expect(stallConclusion(sample.replaceAll('io.flutter.1.raster', 'io.worker.1')), isNull);
    });

    test('a hanging main thread with an idle raster thread is not a conclusion', () {
      expect(stallConclusion(sample.replaceAll('WaitAndGet', 'mach_msg2_trap')), isNull);
      expect(stallConclusion(''), isNull);
    });
  });
}
