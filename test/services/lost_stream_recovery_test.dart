import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/lost_stream_recovery.dart';
import 'package:pleya/services/playback_initialization_types.dart';

class _Lease implements PlaybackStreamLease {
  bool gone = false;

  /// Holds the server's answer back.
  Completer<void>? answer;
  final List<bool> playing = [];

  @override
  void Function()? onLost;

  @override
  void setPlaying(bool playing) => this.playing.add(playing);

  @override
  Future<bool> check() async {
    await answer?.future;
    if (gone) onLost?.call();
    return gone;
  }

  void lose() {
    gone = true;
    onLost?.call();
  }
}

void main() {
  late _Lease lease;
  late List<Duration?> reopened;
  late List<Object?> gaveUp;
  late LostStreamRecovery recovery;
  Object? failure;
  var postponed = false;
  late int epoch;
  late bool again;
  late int left;
  late void Function()? whileOpening;

  setUp(() {
    epoch = 0;
    again = false;
    left = 0;
    whileOpening = null;
    failure = null;
    postponed = false;
    reopened = [];
    gaveUp = [];
    lease = _Lease();
    recovery = LostStreamRecovery(
      epoch: () => epoch,
      reopen: (at) async {
        reopened.add(at);
        if (failure case final error?) throw error;
        if (postponed) return LostStreamReopen.postponed;
        recovery.attach(lease = _Lease(), playing: true);
        whileOpening?.call();
        return LostStreamReopen.reopened;
      },
      giveUp: (error) async {
        gaveUp.add(error);
        return again;
      },
      leave: () => left++,
    )..attach(lease, playing: true);
  });

  tearDown(() => recovery.dispose());

  test('lost while playing: reopened once, a second loss within five minutes stops with a question', () {
    fakeAsync((time) {
      lease.lose();
      time.elapse(const Duration(minutes: 4));
      expect(reopened, [null]);
      expect(gaveUp, isEmpty);

      lease.lose();
      time.flushMicrotasks();
      expect(reopened, hasLength(1), reason: 'no second try by itself');
      expect(gaveUp, [null]);

      // Playing the rest of the buffer does not bring the question back.
      recovery.setPlaying(false);
      recovery.setPlaying(true);
      time.flushMicrotasks();
      expect(gaveUp, hasLength(1));
    });
  });

  test('after five minutes of playing it may do so again', () {
    fakeAsync((time) {
      lease.lose();
      time.elapse(const Duration(minutes: 3));
      // A pause does not count, and does not start the minutes over either.
      recovery.setPlaying(false);
      time.elapse(const Duration(hours: 1));
      recovery.setPlaying(true);
      time.elapse(const Duration(minutes: 2, seconds: 15));

      lease.lose();
      time.flushMicrotasks();
      expect(reopened, hasLength(2));
      expect(gaveUp, isEmpty);
    });
  });

  test('a paused hour is not five minutes of playing', () {
    fakeAsync((time) {
      lease.lose();
      time.flushMicrotasks();
      recovery.setPlaying(false);
      time.elapse(const Duration(hours: 1));
      recovery.setPlaying(true);

      lease.lose();
      time.flushMicrotasks();
      expect(reopened, hasLength(1));
      expect(gaveUp, hasLength(1));
    });
  });

  test('lost while paused: nothing until the viewer plays on', () {
    fakeAsync((time) {
      recovery.setPlaying(false);
      lease.lose();
      time.elapse(const Duration(hours: 1));
      expect(reopened, isEmpty);

      recovery.setPlaying(true);
      time.flushMicrotasks();
      expect(reopened, [null]);
    });
  });

  test('lost while paused: a seek reopens at its target', () {
    fakeAsync((time) {
      recovery.setPlaying(false);
      expect(recovery.seek(const Duration(minutes: 3)), isFalse, reason: 'the player seeks as always');
      lease.lose();

      expect(recovery.seek(const Duration(minutes: 7)), isTrue);
      time.flushMicrotasks();
      expect(reopened, [const Duration(minutes: 7)]);
      expect(recovery.seek(const Duration(minutes: 8)), isFalse);
    });
  });

  test('a failed reopen stops with the reason, and trying again opens it once more', () {
    fakeAsync((time) {
      failure = PlaybackDeviceLimitException(2);
      again = true;
      final asked = Completer<bool>();
      recovery = LostStreamRecovery(
        epoch: () => epoch,
        reopen: recovery.reopen,
        giveUp: (error) {
          gaveUp.add(error);
          return asked.future;
        },
        leave: () => left++,
      )..attach(lease, playing: true);
      lease.lose();
      time.flushMicrotasks();
      expect(gaveUp, [failure]);
      expect(reopened, hasLength(1), reason: 'the viewer has not answered');

      failure = null;
      asked.complete(true);
      time.flushMicrotasks();
      expect(reopened, hasLength(2));
      expect(left, 0);
    });
  });

  test('closing the question leaves the player and opens nothing', () {
    fakeAsync((time) {
      failure = PlaybackDeviceLimitException(2);
      lease.lose();
      time.flushMicrotasks();
      expect(gaveUp, hasLength(1));
      expect(left, 1);
      expect(reopened, hasLength(1));
    });
  });

  test('an answer to the question that comes after another title started does nothing', () {
    fakeAsync((time) {
      for (final answer in [false, true]) {
        failure = StateError('no');
        reopened.clear();
        final asked = Completer<bool>();
        final recovery = LostStreamRecovery(
          epoch: () => epoch,
          reopen: (at) async {
            reopened.add(at);
            throw failure!;
          },
          giveUp: (_) => asked.future,
          leave: () => left++,
        )..attach(lease = _Lease(), playing: true);
        lease.lose();
        time.flushMicrotasks();
        recovery.attach(_Lease(), playing: true);
        asked.complete(answer);
        time.flushMicrotasks();
        expect(left, 0);
        expect(reopened, hasLength(1));
        recovery.dispose();
      }
    });
  });

  test('while something else holds the player it waits, without using up the try', () {
    fakeAsync((time) {
      postponed = true;
      lease.lose();
      time.flushMicrotasks();
      expect(gaveUp, isEmpty);

      postponed = false;
      recovery.setPlaying(true);
      time.flushMicrotasks();
      expect(reopened, hasLength(2));
      expect(gaveUp, isEmpty);
    });
  });

  test('a player that failed is only taken over when the stream is gone', () async {
    var stood = 0;
    await recovery.stopped(() => stood++);
    expect(stood, 1);
    recovery.setPlaying(false);
    lease.gone = true;
    await recovery.stopped(() => stood++);
    expect(stood, 1);
    expect(reopened, hasLength(1));

    recovery.attach(null, playing: true);
    unawaited(recovery.stopped(() => stood++));
    expect(stood, 2, reason: 'every other backend, without a turn in between');
  });

  group('an answer that comes after the player went on', () {
    for (final gone in [false, true]) {
      for (final (how, goOn) in <(String, void Function())>[
        ('is choosing another title', () => epoch++),
        ('plays another stream', () => recovery.attach(_Lease(), playing: true)),
        ('plays a download', () => recovery.attach(null, playing: true)),
      ]) {
        test('does nothing when it $how, gone $gone', () async {
          var stood = 0;
          recovery.setPlaying(false);
          final asked = lease
            ..answer = Completer()
            ..gone = gone;
          final done = recovery.stopped(() => stood++);
          goOn();
          asked.answer!.complete();
          await done;
          expect(stood, 0);
          expect(reopened, isEmpty);
          expect(gaveUp, isEmpty);
        });
      }
    }
  });

  test('a new stream that goes while it is being set up ends in the question, not in silence', () {
    fakeAsync((time) {
      whileOpening = () => lease.lose();
      lease.lose();
      time.flushMicrotasks();
      expect(reopened, hasLength(1), reason: 'no loop');
      expect(gaveUp, [null]);
      expect(left, 1);
    });
  });

  test('a loss noticed again while the reopen gives way to another title asks nothing', () {
    fakeAsync((time) {
      final opening = Completer<LostStreamReopen>();
      recovery = LostStreamRecovery(
        epoch: () => epoch,
        reopen: (_) => opening.future,
        giveUp: recovery.giveUp,
        leave: recovery.leave,
      )..attach(lease, playing: true);
      lease.lose();
      recovery.setPlaying(true);
      opening.complete(LostStreamReopen.reopened);
      time.flushMicrotasks();
      expect(gaveUp, isEmpty);
    });
  });
}
