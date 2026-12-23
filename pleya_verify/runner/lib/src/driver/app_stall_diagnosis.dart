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
// An app on the iOS simulator is a process of the host, with the pid it
// writes to `instance.json`, so the same two host commands serve the macOS
// app and the simulator.

/// How long `sample` watches the process. Short: the silence it is meant to
/// catch lasts ten seconds or more, and the analysis after the sampling has to
/// fit under [diagnosisCommandTimeout] as well.
const int stallSampleSeconds = 3;

/// Describes the process [pid]: its state and CPU use from `ps`, and its
/// thread stacks from `sample`.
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
    ['sample', '$pid', '$stallSampleSeconds', '-mayDie', '-file', sampleFile.path],
  ];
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
        if (command.first == 'sample' && sampleFile.existsSync()) out.writeln(sampleFile.readAsStringSync());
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
  return out.toString();
}
