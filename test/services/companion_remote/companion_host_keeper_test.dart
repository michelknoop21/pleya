import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/companion_remote/companion_host_keeper.dart';

// Build 470: the Apple TV started its host once at launch. A start that failed
// then (Pleya Server not bound yet) left Pleya Fly dead until a restart.
void main() {
  test('a failed start is retried until the host runs', () {
    fakeAsync((async) {
      var running = false;
      var starts = 0;
      final keeper = CompanionHostKeeper(
        wanted: () async => true,
        isRunning: () => running,
        start: () async {
          starts++;
          if (starts == 3) running = true;
          return running;
        },
      );
      keeper.ensure();
      async.flushMicrotasks();
      expect(starts, 1);
      async.elapse(const Duration(seconds: 5));
      expect(starts, 2);
      async.elapse(const Duration(seconds: 15));
      expect(starts, 3);
      expect(running, isTrue);
      async.elapse(const Duration(minutes: 5));
      expect(starts, 3, reason: 'a running host is left alone');
      keeper.dispose();
    });
  });

  test('after the quick retries the watchdog keeps trying', () {
    fakeAsync((async) {
      var starts = 0;
      final keeper = CompanionHostKeeper(
        wanted: () async => true,
        isRunning: () => false,
        start: () async {
          starts++;
          return false;
        },
      );
      keeper.ensure();
      async.elapse(const Duration(seconds: 51));
      expect(starts, 4, reason: 'the first try and three quick retries');
      async.elapse(const Duration(minutes: 3));
      expect(starts, greaterThanOrEqualTo(7));
      keeper.dispose();
    });
  });

  test('a host that stopped later comes back through the watchdog', () {
    fakeAsync((async) {
      var running = false;
      var starts = 0;
      final keeper = CompanionHostKeeper(
        wanted: () async => true,
        isRunning: () => running,
        start: () async {
          starts++;
          return running = true;
        },
      );
      keeper.ensure();
      async.flushMicrotasks();
      expect(starts, 1);
      running = false; // a profile switch replaced the provider
      async.elapse(const Duration(seconds: 61));
      expect(starts, 2);
      keeper.dispose();
    });
  });

  test('a stale host is stopped and started again', () {
    fakeAsync((async) {
      var running = true;
      var stale = true;
      var stops = 0;
      var starts = 0;
      final keeper = CompanionHostKeeper(
        wanted: () async => true,
        isRunning: () => running,
        isStale: () async => stale,
        stop: () async {
          stops++;
          running = false;
        },
        start: () async {
          starts++;
          stale = false;
          return running = true;
        },
      );
      keeper.ensure();
      async.flushMicrotasks();
      expect((stops, starts), (1, 1));
      async.elapse(const Duration(minutes: 2));
      expect((stops, starts), (1, 1), reason: 'a reachable host is left alone');
      keeper.dispose();
    });
  });

  // The lifecycle starts the phone's host on resume too; the start that came
  // second reports false while the host runs. That is not a failure.
  test('a start that reports false while the host runs is not retried', () {
    fakeAsync((async) {
      var running = false;
      var starts = 0;
      final keeper = CompanionHostKeeper(
        wanted: () async => true,
        isRunning: () => running,
        start: () async {
          starts++;
          running = true; // someone else started it
          return false;
        },
      );
      keeper.ensure();
      async.elapse(const Duration(seconds: 50));
      expect(starts, 1);
      keeper.dispose();
    });
  });

  // A host that started with a Pleya Server account still unbound announces
  // only the other accounts; the upkeep hook rebuilds the identities.
  test('a healthy host gets its upkeep on every check, a stopped one does not', () {
    fakeAsync((async) {
      var running = true;
      var refreshes = 0;
      final keeper = CompanionHostKeeper(
        wanted: () async => true,
        isRunning: () => running,
        start: () async => running = true,
        refresh: () async => refreshes++,
      );
      keeper.ensure();
      async.flushMicrotasks();
      expect(refreshes, 1);
      async.elapse(const Duration(seconds: 61));
      expect(refreshes, 2);
      running = false;
      async.elapse(const Duration(seconds: 60));
      expect(refreshes, 2, reason: 'a start, not upkeep');
      keeper.dispose();
    });
  });

  test('a stop that declines leaves the host alone: no start, no retry', () {
    fakeAsync((async) {
      var starts = 0;
      final keeper = CompanionHostKeeper(
        wanted: () async => true,
        isRunning: () => true,
        isStale: () async => true,
        stop: () async {}, // a device connected meanwhile
        start: () async {
          starts++;
          return false;
        },
      );
      keeper.ensure();
      async.elapse(const Duration(seconds: 50));
      expect(starts, 0);
      keeper.dispose();
    });
  });

  test('nothing starts while the host is not wanted, and nothing after dispose', () {
    fakeAsync((async) {
      var wanted = false;
      var starts = 0;
      final keeper = CompanionHostKeeper(
        wanted: () async => wanted,
        isRunning: () => false,
        start: () async {
          starts++;
          return false;
        },
      );
      keeper.ensure();
      async.elapse(const Duration(minutes: 3));
      expect(starts, 0);
      wanted = true;
      async.elapse(const Duration(seconds: 61));
      expect(starts, greaterThan(0));
      keeper.dispose();
      final before = starts;
      async.elapse(const Duration(minutes: 5));
      expect(starts, before);
    });
  });
}
