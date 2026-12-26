import 'dart:io';

import 'package:pleya_verify_runner/src/driver/bounded_process.dart';
import 'package:pleya_verify_runner/src/driver/simulator_launch_queue.dart';
import 'package:test/test.dart';

const udid = '9BCEBB3C-0C28-41F3-AB47-A863C2F4A483';
const otherUdid = 'A3615395-EDA9-4A60-982A-D428BCC5719B';

String root(int pid, String udid) =>
    '$pid     1 launchd_sim /Users/runner/Library/Developer/CoreSimulator/Devices/$udid/data/var/run/launchd_bootstrap.plist';

/// Rows as `ps` printed them on `macos-26` on 26 December 2026, during a launch
/// that was killed on its four minutes.
final stuck =
    '''
    1     0 /sbin/launchd
${root(20707, udid)}
20887 20880 /Applications/Xcode.app/Contents/Developer/usr/bin/simctl launch $udid nl.michelknoop.pleya.verify
21011 20707 xpcproxy_sim com.apple.parsecd
21620 20707 xpcproxy_sim UIKitApplication:com.apple.Spotlight[6c12][rb-legacy]
''';

/// The same simulator once Spotlight is through: the process is the app now,
/// and services are still starting.
final through =
    '''
    1     0 /sbin/launchd
${root(20707, udid)}
21011 20707 xpcproxy_sim com.apple.parsecd
21620 20707 /Library/Developer/CoreSimulator/Volumes/iOS/Applications/Spotlight.app/Spotlight
''';

/// A `ps` that gives [answers] one by one; the last one repeats.
class FakePs {
  FakePs(this.answers);
  final List<Object> answers;
  int looks = 0;

  Future<ProcessResult> run(String executable, List<String> args, {Duration timeout = defaultProcessTimeout}) async {
    expect(executable, 'ps');
    final answer = answers[looks < answers.length ? looks : answers.length - 1];
    looks++;
    return switch (answer) {
      final String out => ProcessResult(1, 0, out, ''),
      final int exit => ProcessResult(1, exit, '', 'ps: failed'),
      _ => throw ProcessTimeoutException(executable: executable, arguments: args, timeout: timeout),
    };
  }
}

void main() {
  Future<LaunchQueueWait> waitOn(FakePs ps, List<String> log, {Duration limit = const Duration(seconds: 5)}) =>
      awaitLaunchQueue(udid: udid, run: ps.run, log: log.add, limit: limit, poll: const Duration(milliseconds: 10));

  test('an app start in progress is recognised, a service and a running app are not', () {
    expect(appStartsInProgress(stuck, udid), ['com.apple.Spotlight']);
    expect(appStartsInProgress(through, udid), isEmpty);
    expect(appStartsInProgress('', udid), isEmpty);
  });

  test('another simulator on the same Mac holds nothing up', () {
    expect(appStartsInProgress(stuck, otherUdid), isEmpty);
    expect(appStartsInProgress('$stuck${root(300, otherUdid)}\n', otherUdid), isEmpty);
  });

  test('a free queue costs one look and gives no notice', () async {
    final ps = FakePs([through]);
    final log = <String>[];
    final wait = await waitOn(ps, log);
    expect(wait.outcome, 'free');
    expect(ps.looks, 1);
    expect(log.single, startsWith('launch queue: free'));
    expect(launchQueueNotice(wait), isNull);
  });

  test('it waits until the start is through and says for which app', () async {
    final ps = FakePs([stuck, stuck, stuck, through]);
    final log = <String>[];
    final wait = await waitOn(ps, log);
    expect(wait.outcome, 'free');
    expect(ps.looks, 4);
    expect(wait.waited, greaterThanOrEqualTo(const Duration(milliseconds: 30)));
    expect(log.single, contains('com.apple.Spotlight'));
    expect(launchQueueNotice(wait), allOf(contains('com.apple.Spotlight'), contains('waited')));
  });

  test('a start that never gets through ends at the limit, and the notice says so', () async {
    final ps = FakePs([stuck]);
    final wait = await waitOn(ps, [], limit: const Duration(milliseconds: 100));
    expect(wait.outcome, 'still_busy');
    expect(wait.waited, lessThan(const Duration(seconds: 2)));
    expect(launchQueueNotice(wait), contains('launched the app anyway'));
  });

  test('a process list that fails or does not answer ends the wait at once', () async {
    for (final answer in <Object>[1, #timeout]) {
      final ps = FakePs([answer]);
      final wait = await waitOn(ps, []);
      expect(wait.outcome, 'unknown');
      expect(ps.looks, 1);
      expect(launchQueueNotice(wait), isNull);
    }
  });
}
