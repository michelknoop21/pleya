import 'dart:io';

import 'package:pleya_verify_runner/src/driver/app_stall_diagnosis.dart';
import 'package:pleya_verify_runner/src/driver/bounded_process.dart';
import 'package:pleya_verify_runner/src/driver/simulator_boot.dart';
import 'package:test/test.dart';

enum Tool { answers, timesOut, missing, refused, unreadableReport }

/// `ps` and `sample` of the host, as far as the diagnosis uses them. `sample`
/// writes its report to the file named after `-file`, like the real one.
class FakeHost {
  FakeHost({this.ps = Tool.answers, this.sample = Tool.answers, this.vmStat = Tool.answers});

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
        ).writeAsStringSync('Call graph:\n  2400 Thread_1  com.apple.main-thread\n');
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

    expect(host.calls.map((c) => c.first), ['vm_stat', 'ps', 'sample']);
    expect(host.calls[1], containsAllInOrder(['-p', '4242']));
    expect(host.calls[2].sublist(0, 3), ['sample', '4242', '$stallSampleSeconds']);
    expect(host.calls[2], isNot(contains('-mayDie')), reason: 'it delays the start of the sampling');
    expect(host.ceilings['ps'], diagnosisCommandTimeout);
    expect(host.ceilings['sample'], diagnosisCommandTimeout);
    expect(host.ceilings['vm_stat'], diagnosisCommandTimeout);
    expect(diagnosisCommandTimeout, lessThan(defaultProcessTimeout));
    // The sampling itself has to leave room for the analysis under the ceiling.
    expect(Duration(seconds: stallSampleSeconds), lessThan(diagnosisCommandTimeout));
    expect(text, contains('99.8'));
    expect(text, contains('com.apple.main-thread'));
    expect(text, contains('occupied by compressor:   312345'));
    expect(log, hasLength(3));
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
      expect(RegExp(RegExp.escape(marker)).allMatches(text), hasLength(3));
      expect(log.where((l) => l.contains(marker)), hasLength(3));
    });
  }

  test('without a scratch directory it cleans up its own', () async {
    final before = Directory.systemTemp.listSync().where((e) => e.path.contains('pleya-verify-stall-')).length;
    await appStallDiagnosis(pid: 4242, run: FakeHost().run, log: (_) {});
    final after = Directory.systemTemp.listSync().where((e) => e.path.contains('pleya-verify-stall-')).length;
    expect(after, before);
  });
}
