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
//
// The services that compile Metal shaders are sampled as well: on 26 December
// 2026 the app was not stuck at all, its raster thread waited for a pipeline
// and the compiler service of the simulator did not answer. What such a
// service is doing at that moment is not in the sample of the app.

/// How long `sample` watches the process. Short: the silence it is meant to
/// catch lasts ten seconds or more, and the analysis after the sampling has to
/// fit under [stallSampleTimeout] as well.
const int stallSampleSeconds = 3;

/// Ceiling for one `sample`, sampling and analysis together. On the CI runner
/// of 26 December it took 14.6 s by itself; now up to three of them run side by
/// side, and the one of the app is not allowed to be lost to that.
const Duration stallSampleTimeout = Duration(seconds: 40);

/// Describes the process [pid]: its state and CPU use from `ps`, its thread
/// stacks from `sample`, and the memory of the host from `vm_stat`.
///
/// `vm_stat` is there because the resident size of the app dropped by tens to
/// over a hundred MB across several of these silences, which is what a host
/// short of memory looks like. It runs beside the other two, so it does not
/// delay the sample. Its counters run from the boot of the host.
///
/// Every command runs under [diagnosisCommandTimeout] ([stallSampleTimeout] for
/// a `sample`) and none is judged: one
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
  final compilers = _compilerServices(pid, run, log, scratch);
  String? conclusion;
  try {
    for (final command in commands) {
      final line = command.join(' ');
      final watch = Stopwatch()..start();
      final ceiling = command.first == 'sample' ? stallSampleTimeout : diagnosisCommandTimeout;
      out.writeln('\n\$ $line');
      try {
        final result = await run(command.first, command.sublist(1), timeout: ceiling);
        log('stall diagnosis: $line (exit ${result.exitCode}, ${watch.elapsedMilliseconds} ms)');
        out.writeln('[exit ${result.exitCode}, ${watch.elapsedMilliseconds} ms]');
        out.writeln(result.stdout.toString().trimRight());
        final stderr = result.stderr.toString().trimRight();
        if (stderr.isNotEmpty) out.writeln('stderr: $stderr');
        if (command.first == 'sample' && sampleFile.existsSync()) {
          try {
            final report = sampleFile.readAsStringSync();
            conclusion = stallConclusion(report);
            out.writeln(report);
          } on FileSystemException catch (e) {
            log('stall diagnosis: the report of sample could not be read ($e)');
            out.writeln('[the report of sample could not be read: $e]');
          }
        }
      } on ProcessTimeoutException {
        log('stall diagnosis: $line did not answer within $ceiling');
        out.writeln('[did not answer within $ceiling]');
      } on Exception catch (e) {
        log('stall diagnosis: $line could not be run ($e)');
        out.writeln('[could not be run: $e]');
      }
    }
    out.write(await compilers);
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
  if (conclusion == null) return out.toString();
  log('stall diagnosis: conclusion: $conclusion');
  return 'conclusion: $conclusion\n\n$out';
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

/// How many compiler services are sampled at most. A Mac can run one for
/// itself and one per booted simulator.
const int _maxCompilerSamples = 2;

/// Samples the `MTLCompilerService` processes beside the app, and says so when
/// there is none. The ones under the same parent as the app come first and
/// alone: for an app on a simulator that parent is the simulator's own
/// `launchd_sim`. Never throws.
Future<String> _compilerServices(
  int appPid,
  ProcessRunner run,
  void Function(String line) log,
  Directory scratch,
) async {
  const name = 'MTLCompilerService';
  final out = StringBuffer('\n$name (compiles the Metal shaders)\n');
  void note(String text) {
    log('stall diagnosis: $name: $text');
    out.writeln('[$text]');
  }

  try {
    final list = await run('ps', const ['-Ao', 'pid,ppid,stat,etime,pcpu,comm'], timeout: diagnosisCommandTimeout);
    final processes = [
      for (final line in list.stdout.toString().split('\n'))
        if (RegExp(r'^\s*(\d+)\s+(\d+)\s').firstMatch(line) case final m?)
          (pid: int.parse(m.group(1)!), parent: int.parse(m.group(2)!), line: line.trim()),
    ];
    if (processes.isEmpty) {
      note('the list of processes could not be read (exit ${list.exitCode})');
      return out.toString();
    }
    final all = processes.where((p) => p.line.endsWith(name)).toList();
    final parent = processes.where((p) => p.pid == appPid).firstOrNull?.parent;
    final own = all.where((p) => p.parent == parent).toList();
    if (all.isEmpty) note('no such process is running');
    if (all.isNotEmpty && own.isEmpty) note('none runs under the parent of the app; sampled are those of others');
    final chosen = own.isEmpty ? all : own;
    if (chosen.length > _maxCompilerSamples) note('${chosen.length} are running, $_maxCompilerSamples are sampled');
    final reports = await Future.wait([
      for (final p in chosen.take(_maxCompilerSamples)) _compilerSample(p.pid, p.line, run, log, scratch),
    ]);
    out.writeAll(reports);
  } on ProcessTimeoutException {
    note('ps did not answer within $diagnosisCommandTimeout');
  } on Exception catch (e) {
    note('ps could not be run ($e)');
  }
  return out.toString();
}

Future<String> _compilerSample(
  int pid,
  String processLine,
  ProcessRunner run,
  void Function(String line) log,
  Directory scratch,
) async {
  final file = File('${scratch.path}/sample-compiler-$pid.txt');
  final watch = Stopwatch()..start();
  String outcome;
  var report = '';
  try {
    final result = await run('sample', [
      '$pid',
      '$stallSampleSeconds',
      '-file',
      file.path,
    ], timeout: stallSampleTimeout);
    outcome = 'exit ${result.exitCode}, ${watch.elapsedMilliseconds} ms';
    report = file.existsSync() ? file.readAsStringSync() : result.stderr.toString().trimRight();
  } on ProcessTimeoutException {
    outcome = 'did not answer within $stallSampleTimeout';
  } on Exception catch (e) {
    outcome = 'could not be sampled ($e)';
  }
  log('stall diagnosis: sample of MTLCompilerService $pid: $outcome');
  return '\n$processLine\n[$outcome]\n$report\n';
}

/// What a stack sample of the app says about a frame that does not come, in one
/// line, or null when it does not show this one case: the raster thread spent
/// (nearly) all samples waiting for a render pipeline. Also says whether the
/// connection to the compiler service was waiting for an answer meanwhile.
String? stallConclusion(String sample) {
  String? raster;
  String? connection;
  for (final block in sample.split(RegExp(r'^(?= {4}\d+ Thread_)', multiLine: true))) {
    final head = RegExp(r'^ {4}(\d+) Thread_[^\n]*').firstMatch(block);
    if (head == null) continue;
    final total = int.parse(head.group(1)!);
    String? share(String frame) {
      final counts = [
        for (final m in RegExp('^[ +!:|]*(\\d+) [^\\n]*${RegExp.escape(frame)}', multiLine: true).allMatches(block))
          int.parse(m.group(1)!),
      ];
      if (total == 0 || counts.isEmpty) return null;
      final most = counts.reduce((a, b) => a > b ? a : b);
      return most * 10 >= total * 9 ? 'in $most of $total samples' : null;
    }

    if (head.group(0)!.endsWith('.raster')) raster ??= share('PipelineHandle::WaitAndGet');
    if (head.group(0)!.contains('MTLCompilerConnectionQueue')) connection ??= share('checkConnectionAlive');
  }
  if (raster == null) return null;
  return 'the raster thread waits for a render pipeline (WaitAndGet $raster)'
      '${connection == null ? '' : ', and the Metal compiler service does not answer (checkConnectionAlive $connection)'}';
}
