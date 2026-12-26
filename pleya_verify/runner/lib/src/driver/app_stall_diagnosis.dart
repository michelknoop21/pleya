import 'dart:io';

import 'bounded_process.dart';
import 'simulator_boot.dart';

// What the app process is doing while it does not answer its own `/v1/*`.
//
// Why this exists: four red iOS runs (21 to 23 December 2026) each had 12 to
// 42 s without a single line in `app.log` right after `sign_in`, while the
// app had answered `/v1/health` moments before. The logs show where and how
// long, not which call held the thread. A stack sample taken during the
// silence is what names it.
//
// What to expect of the sample: the Verify build is a debug build, so Dart
// code is JIT-compiled and its frames have no names (`???`). A thread held in
// a native call shows that call; a thread busy in Dart code only shows that
// it is busy. The redaction of the bundle runs over the text as well and can
// blank part of a line that looks like a header or an address.
//
// An app on the iOS simulator is a process of the host, with the pid it
// writes to `instance.json`, so the same two host commands serve the macOS
// app and the simulator.

/// How long `sample` watches the process. Short: the silence it is meant to
/// catch lasts ten seconds or more, and the analysis after the sampling has to
/// fit under [diagnosisCommandTimeout] as well.
const int stallSampleSeconds = 3;

/// Describes the process [pid]: its state and CPU use from `ps`, its thread
/// stacks from `sample`, and the memory of the host from `vm_stat`.
///
/// `vm_stat` is there because the resident size of the app dropped by tens to
/// over a hundred MB across several of these silences, which is what a host
/// short of memory looks like. It runs beside the other two, so it does not
/// delay the sample. Its counters run from the boot of the host.
///
/// Every command runs under [diagnosisCommandTimeout] and none is judged: one
/// that is missing, is refused, times out or answers with something else ends
/// up in the returned text as exactly that. Nothing here throws for a command
/// that failed.
Future<String> appStallDiagnosis({
  required int pid,
  required ProcessRunner run,
  required void Function(String line) log,
  Directory? scratchDir,
}) async {
  final scratch = scratchDir ?? Directory.systemTemp.createTempSync('pleya-verify-stall-');
  final sampleFile = File('${scratch.path}/sample-$pid.txt');
  final out = StringBuffer('app stall diagnosis for pid $pid at ${DateTime.now().toUtc().toIso8601String()}\n');
  final commands = <List<String>>[
    // STAT tells a stopped process (T) from a running one; %CPU tells a busy
    // thread from one that waits.
    ['ps', '-o', 'pid,stat,etime,pcpu,time,comm', '-p', '$pid'],
    // No `-mayDie`: it reads the symbols before the sampling starts, and the
    // silence this is after may be over by then.
    ['sample', '$pid', '$stallSampleSeconds', '-file', sampleFile.path],
  ];
  final hostMemory = _hostMemory(run, log);
  try {
    for (final command in commands) {
      final line = command.join(' ');
      final watch = Stopwatch()..start();
      out.writeln('\n\$ $line');
      try {
        final result = await run(command.first, command.sublist(1), timeout: diagnosisCommandTimeout);
        log('stall diagnosis: $line (exit ${result.exitCode}, ${watch.elapsedMilliseconds} ms)');
        out.writeln('[exit ${result.exitCode}, ${watch.elapsedMilliseconds} ms]');
        out.writeln(result.stdout.toString().trimRight());
        final stderr = result.stderr.toString().trimRight();
        if (stderr.isNotEmpty) out.writeln('stderr: $stderr');
        if (command.first == 'sample' && sampleFile.existsSync()) {
          try {
            out.writeln(sampleFile.readAsStringSync());
          } on FileSystemException catch (e) {
            log('stall diagnosis: the report of sample could not be read ($e)');
            out.writeln('[the report of sample could not be read: $e]');
          }
        }
      } on ProcessTimeoutException {
        log('stall diagnosis: $line did not answer within $diagnosisCommandTimeout');
        out.writeln('[did not answer within $diagnosisCommandTimeout]');
      } on Exception catch (e) {
        log('stall diagnosis: $line could not be run ($e)');
        out.writeln('[could not be run: $e]');
      }
    }
  } finally {
    if (scratchDir == null) {
      try {
        scratch.deleteSync(recursive: true);
      } on FileSystemException {
        // A leftover temp directory is not worth a failure.
      }
    }
  }
  out.write(await hostMemory);
  return out.toString();
}

/// The answer of `vm_stat`, or what became of it. Never throws.
Future<String> _hostMemory(ProcessRunner run, void Function(String line) log) async {
  final watch = Stopwatch()..start();
  String outcome;
  String text;
  try {
    final result = await run('vm_stat', const [], timeout: diagnosisCommandTimeout);
    outcome = 'exit ${result.exitCode}, ${watch.elapsedMilliseconds} ms';
    text = '[$outcome]\n${result.stdout.toString().trimRight()}';
  } on ProcessTimeoutException {
    outcome = 'did not answer within $diagnosisCommandTimeout';
    text = '[$outcome]';
  } on Exception catch (e) {
    outcome = 'could not be run ($e)';
    text = '[$outcome]';
  }
  log('stall diagnosis: vm_stat: $outcome');
  return '\n\$ vm_stat\n$text\n';
}
