import 'simulator_boot.dart';

// Waiting, within a limit, for the app starts a simulator is still working on.
//
// Why this exists: a simulator starts one app at a time. Right after a cold boot
// its home screen starts Spotlight in advance, at background priority. On a CI
// Mac with three processors, busy with everything else a cold simulator starts,
// that start sometimes gets no processor time for minutes, and every
// `simctl launch` waits behind it. Measured on 26 December 2026 in six cold
// boots on `macos-26`: in two of them Spotlight was stuck, from about two
// minutes after the boot until 430 and 600 s after it, and the launch of the app
// was killed on its four minutes or nearly so. A spindump showed the simulator's
// `runningboardd` inside that one start, with ours behind it. The retry passed
// once Spotlight was through, not because of the terminate. In the other four
// the launch took 1 to 3 s, although the machine was just as busy: the load of
// the host says nothing about this. Raising the priority of the stuck start from
// outside (`taskpolicy`, `renice`) was tried and changed nothing.

/// How long [awaitLaunchQueue] waits at most. The two stuck starts kept the
/// queue for 270 and about 440 s from the moment the app was to be launched;
/// this and the first [simulatorLaunchTimeout] together cover both.
const Duration launchQueueLimit = Duration(minutes: 5);

/// Ceiling for one look at the process list: 40 s was seen on a starved host.
const Duration _lookTimeout = Duration(seconds: 60);

/// What [awaitLaunchQueue] saw. [outcome] is `free`, `still_busy` (the limit
/// passed) or `unknown` (the process list could not be read).
typedef LaunchQueueWait = ({String outcome, Duration waited, List<String> blockedBy});

/// The apps the simulator [udid] is starting right now, from the output of
/// `ps -Axo pid=,ppid=,command=`.
///
/// A start in progress is a process `xpcproxy_sim UIKitApplication:<bundle>...`
/// under the simulator's own `launchd_sim`; it becomes the app when it is
/// through. Other `xpcproxy_sim` processes are services. They can take minutes
/// as well, and they hold up no app.
List<String> appStartsInProgress(String ps, String udid) {
  final rows = [for (final line in ps.split('\n')) ?_row.firstMatch(line)];
  final roots = {
    for (final r in rows)
      if (r[3]!.contains('launchd_sim ') && r[3]!.contains('/$udid/')) r[1]!,
  };
  return [
    for (final r in rows)
      if (roots.contains(r[2])) ?_appStart.firstMatch(r[3]!)?[1],
  ];
}

final _row = RegExp(r'^\s*(\d+)\s+(\d+)\s+(.+)$');
final _appStart = RegExp(r'xpcproxy_sim UIKitApplication:([^\s\[]+)');

/// Waits until [udid] is starting no app any more, at most [limit].
///
/// It is no verdict and never throws: the launch that follows keeps its own
/// ceiling, so an app that does not start fails as before.
Future<LaunchQueueWait> awaitLaunchQueue({
  required String udid,
  required ProcessRunner run,
  required void Function(String line) log,
  Duration limit = launchQueueLimit,
  Duration poll = const Duration(seconds: 5),
}) async {
  final watch = Stopwatch()..start();
  final blockedBy = <String>{};
  LaunchQueueWait done(String outcome) {
    final by = blockedBy.isEmpty ? '' : ', waited for ${blockedBy.join(', ')}';
    log('launch queue: $outcome after ${watch.elapsedMilliseconds} ms$by');
    return (outcome: outcome, waited: watch.elapsed, blockedBy: blockedBy.toList());
  }

  while (true) {
    try {
      final ps = await run('ps', ['-Axo', 'pid=,ppid=,command='], timeout: _lookTimeout);
      if (ps.exitCode != 0) return done('unknown');
      final starting = appStartsInProgress(ps.stdout.toString(), udid);
      if (starting.isEmpty) return done('free');
      blockedBy.addAll(starting);
    } on Exception catch (e) {
      log('launch queue: the process list could not be read ($e)');
      return done('unknown');
    }
    if (watch.elapsed + poll > limit) return done('still_busy');
    await Future<void>.delayed(poll);
  }
}

/// The line for the report, or null when there was nothing worth reading: the
/// queue was free at once, or could not be looked at.
String? launchQueueNotice(LaunchQueueWait wait) {
  if (wait.blockedBy.isEmpty) return null;
  final by = wait.blockedBy.join(', ');
  return wait.outcome == 'free'
      ? 'The simulator was still starting $by. The runner waited ${wait.waited.inMilliseconds} ms before it launched the app.'
      : 'The simulator was still starting $by after ${wait.waited.inMilliseconds} ms (${wait.outcome}). '
            'The runner launched the app anyway.';
}
