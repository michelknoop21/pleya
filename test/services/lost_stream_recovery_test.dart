import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/lost_stream_recovery.dart';
import 'package:pleya/services/playback_initialization_types.dart';

class _Lease implements PlaybackStreamLease {
  bool gone = false;
  final List<bool> playing = [];

  @override
  void Function()? onLost;

  @override
  void setPlaying(bool playing) => this.playing.add(playing);

  @override
  Future<bool> check() async {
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

  setUp(() {
    failure = null;
    postponed = false;
    reopened = [];
    gaveUp = [];
    lease = _Lease();
    recovery = LostStreamRecovery(
      reopen: (at) async {
        reopened.add(at);
        if (failure case final error?) throw error;
        if (postponed) return LostStreamReopen.postponed;
        recovery.attach(lease = _Lease(), playing: true);
        return LostStreamReopen.reopened;
      },
      giveUp: gaveUp.add,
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

  test('a failed reopen stops with the reason, and the button tries again', () {
    fakeAsync((time) {
      failure = PlaybackDeviceLimitException(2);
      lease.lose();
      time.flushMicrotasks();
      expect(gaveUp, [failure]);

      recovery.retry();
      time.flushMicrotasks();
      expect(reopened, hasLength(2));
      expect(gaveUp, hasLength(2));

      failure = null;
      recovery.retry();
      time.flushMicrotasks();
      expect(reopened, hasLength(3));
      expect(gaveUp, hasLength(2));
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
    expect(await recovery.check(), isFalse);
    recovery.setPlaying(false);
    lease.gone = true;
    expect(await recovery.check(), isTrue);
    expect(reopened, hasLength(1));

    recovery.attach(null, playing: true);
    expect(await recovery.check(), isFalse, reason: 'every other backend');
  });
}
