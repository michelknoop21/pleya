import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../automation/automation_ids.dart';
import '../focus/dpad_navigator.dart';
import '../i18n/strings.g.dart';
import '../media/media_item.dart';
import '../screens/profile/profile_switch_screen.dart';
import 'dialogs.dart';
import 'media_server_timeouts.dart';
import 'platform_detector.dart';

/// One start's patience with a server that has to say where the viewer was
/// (DEC-233).
///
/// After [MediaServerTimeouts.playbackStartQuestion] without an answer it asks
/// the viewer: keep waiting, or play from what this device knows. The five
/// seconds are the start's, across every request passed to [answerTo]. The
/// question leaves by itself when the start goes on, so a late answer still
/// wins as long as the viewer has not chosen. A server that answers in time
/// costs a start nothing: there is no request, frame or wait extra.
///
/// Only the viewer starts without the server: a request that fails is made
/// again, within the five seconds unnoticed, after them with the question back.
///
/// It is for a viewer who is there. The app going to the background ends it, so
/// nothing plays unseen or is still coming on the return, and on TV so does
/// Menu, next to what that does on the page. So does another page: the viewer
/// who opens one, or changes tabs, is no longer waiting for this title (V29).
///
/// It also keeps starts apart: of two titles picked shortly after each other
/// only the last one plays, live TV included, and a version picked from a menu
/// is not lost to an ordinary start of the same title. See [claim].
class PlaybackStartWait {
  PlaybackStartWait(this._context, {this.message, this.onKeepWaiting, this.onAsk});

  final BuildContext _context;

  /// What Play now costs, in the question. Null: a newer position.
  final String? message;

  /// The viewer keeps waiting: the moment to show that it does.
  final VoidCallback? onKeepWaiting;

  /// The question comes, also again: what [onKeepWaiting] showed must make room.
  final VoidCallback? onAsk;
  final _left = Completer<void>();
  Timer? _patience;
  AppLifecycleListener? _lifecycle;
  NavigatorState? _navigator;
  Route<bool>? _question;
  bool _asked = false;
  bool _playNow = false;
  bool _ended = false;

  /// The page the start was pressed on, when that was the page in front.
  PageRoute<Object?>? _page;

  /// False once that page is hidden behind another tab or a page of the shell.
  ValueListenable<bool>? _inFront;

  static PlaybackStartWait? _latest;
  String? _title;
  VoidCallback? _onSuperseded;
  bool _superseded = false;
  bool _pushed = false;

  /// Makes this the one start that may open a player, and gives up the one
  /// before it: [onSuperseded] of that start runs at once, and it reads
  /// [cancelled] from then on.
  ///
  /// False when the start before it stays the one: its player is on its way to
  /// the screen, or it is for the same [item] and this one is [ordinary]: Play
  /// and nothing else. That asks for nothing the first does not give, while the
  /// first may carry a version, a quality or a place the viewer picked. A start
  /// that is not ordinary (a download, a picked version, from the beginning, a
  /// handoff from the phone) says something itself, so it always takes over.
  bool claim({required MediaItem item, required bool ordinary, VoidCallback? onSuperseded}) {
    final previous = _latest;
    if (previous != null && (previous._pushed || (ordinary && previous._title == item.globalKey))) return false;
    _latest = this;
    _title = item.globalKey;
    _onSuperseded = onSuperseded;
    previous?._supersede();
    return true;
  }

  /// Gives up a start that is still waiting, for a player that takes no part in
  /// [claim] because it replaces the one on screen.
  static void withdraw() {
    final waiting = _latest;
    if (waiting == null || waiting._pushed) return;
    _latest = null;
    waiting._supersede();
  }

  /// Gives up a start whose screen is gone, a profile switch for one: it can no
  /// longer open a player, so it must not hold its title either.
  static void withdrawGone() {
    if (_latest case final waiting? when !waiting._context.mounted) withdraw();
  }

  void _supersede() {
    _superseded = true;
    end();
    if (!_left.isCompleted) _left.complete();
    _onSuperseded?.call();
  }

  /// This start pushed its player. Follow with [release] once that is built.
  void pushed() => _pushed = true;

  /// This start no longer stands in the way of another.
  void release() {
    if (identical(_latest, this)) _latest = null;
  }

  /// The viewer chose to start without the server.
  bool get playNow => _playNow;

  /// The viewer backed out of the question or picked something else, or who is
  /// watching is being asked: no player.
  bool get cancelled => _superseded || (_left.isCompleted && !_playNow) || ProfileSwitchScreen.gateOpen.value;

  /// The viewer stops the wait: no player.
  void cancel() {
    end();
    if (!_left.isCompleted) _left.complete();
  }

  /// What [request] answers, or null once [playNow] or [cancelled]. After an
  /// error [request] runs again. [silent] says that an answer is none, for a
  /// request that does not throw. [canDoWithout] says that this start loses
  /// nothing without the server: until the question was asked, an error is then
  /// the caller's and a silent answer counts.
  Future<T?> answerTo<T>(
    Future<T> Function() request, {
    bool Function(T answer)? silent,
    required Future<bool> Function() canDoWithout,
  }) async {
    _watch();
    while (true) {
      // A server that refuses at once is not asked more often than this.
      final pace = Completer<void>();
      var timer = Timer(MediaServerTimeouts.playbackStartQuestion, pace.complete);
      try {
        try {
          final answer = await _orLeft(request());
          if (_leftThePage()) return null;
          if (answer == null || silent == null || !silent(answer)) return answer;
          if (!_asked && await canDoWithout()) return answer;
        } catch (_) {
          if (_leftThePage()) return null;
          if (!_asked && await canDoWithout()) rethrow;
        }
        if (_left.isCompleted || !_context.mounted) return null;
        if (_asked) {
          _ask();
        } else {
          timer.cancel();
          timer = Timer(MediaServerTimeouts.playbackStartRetry, pace.complete);
        }
        await Future.any([pace.future, _left.future]);
        if (_left.isCompleted || !_context.mounted) return null;
      } finally {
        timer.cancel();
      }
    }
  }

  void _watch() {
    if (_patience != null || _ended) return;
    _patience = Timer.periodic(MediaServerTimeouts.playbackStartQuestion, (_) {
      if (!_context.mounted || _elsewhere) return cancel();
      if (!_asked) _ask();
    });
    _watchPage();
    // Not on inactive: the control center, a call that rings and another window
    // in front of this one leave the viewer where he was.
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (_isAway(state)) cancel();
      },
    );
    ProfileSwitchScreen.gateOpen.addListener(_onProfileGate);
    if (PlatformDetector.isTV()) HardwareKeyboard.instance.addHandler(_onKey);
  }

  /// Remembers where the viewer stood. Only a page that was in front can be
  /// left: a start from under a sheet or from a hidden tab is none of this.
  void _watchPage() {
    if (!_context.mounted) return;
    final route = ModalRoute.of(_context);
    if (route is PageRoute<Object?> && route.isCurrent) _page = route;
    final inFront = TickerMode.getNotifier(_context);
    if (!inFront.value) return;
    _inFront = inFront..addListener(_onInFront);
  }

  void _onInFront() {
    // Later: the shell is building the page that takes its place.
    if (!(_inFront?.value ?? true)) scheduleMicrotask(cancel);
  }

  /// The viewer is on another page than the one of this start: another tab or
  /// a page of the shell over it, or another page route in front. A dialog, a
  /// sheet or a menu is not a page, and neither is the question itself.
  ///
  /// A page that covers this one takes it out of sight, which ends the start
  /// at once. Only the top route is looked at, so a page that does not cover
  /// it with a dialog on top goes unseen; none can be reached that way today.
  bool get _elsewhere {
    if (!(_inFront?.value ?? true)) return true;
    final page = _page;
    if (page == null || page.isCurrent || !_context.mounted) return false;
    Route<Object?>? top;
    Navigator.of(_context).popUntil((route) {
      top = route;
      return true;
    });
    return top is PageRoute<Object?> && !identical(top, page);
  }

  /// True when this start is over, also because the viewer is found
  /// [_elsewhere] now that the server answers.
  bool _leftThePage() {
    if (!_left.isCompleted && _elsewhere) cancel();
    return _left.isCompleted;
  }

  /// Which profile comes next is a choice, and this start was the last one's.
  void _onProfileGate() {
    // Later: the chooser is on its way in, and the navigator busy with it.
    if (ProfileSwitchScreen.gateOpen.value) scheduleMicrotask(cancel);
  }

  static bool _isAway(AppLifecycleState? state) =>
      state == AppLifecycleState.hidden || state == AppLifecycleState.paused;

  /// Never claims the key: the page or the question handles it as always.
  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent && event.logicalKey.isBackKey && _question == null) cancel();
    return false;
  }

  Future<T?> _orLeft<T>(Future<T> request) {
    final answer = Completer<T?>();
    // Both stay attached after the viewer left: a late error then has a
    // listener, and a late answer changes nothing.
    unawaited(
      request.then(
        (value) {
          if (!answer.isCompleted) answer.complete(value);
        },
        onError: (Object error, StackTrace stack) {
          if (!answer.isCompleted) answer.completeError(error, stack);
        },
      ),
    );
    unawaited(
      _left.future.then((_) {
        if (!answer.isCompleted) answer.complete(null);
      }),
    );
    return answer.future;
  }

  void _ask() {
    if (_ended || _question != null || !_context.mounted) return;
    if (_elsewhere) return cancel();
    // A start that began in the background: nobody is there to answer.
    if (_isAway(WidgetsBinding.instance.lifecycleState)) return cancel();
    _asked = true;
    onAsk?.call();
    final navigator = _navigator = Navigator.of(_context);
    final question = _question = confirmDialogRoute(
      _context,
      title: t.notices.serverSilentTitle,
      message: message ?? t.notices.serverSilentBody,
      cancelText: t.notices.serverSilentKeepWaiting,
      confirmText: t.notices.serverSilentPlayNow,
      cancelAutomationId: AutomationIds.playbackStartKeepWaiting,
      confirmAutomationId: AutomationIds.playbackStartPlayNow,
    );
    unawaited(
      navigator.push(question).then((playNow) {
        // Null is Back, Menu or a tap beside the dialog, but also what the
        // route answers when [end] took it away.
        if (_ended) return;
        _question = null;
        if (playNow == false) return onKeepWaiting?.call();
        _playNow = playNow ?? false;
        if (!_left.isCompleted) _left.complete();
      }),
    );
  }

  /// The start goes on or is over: takes the question away. By reference, so
  /// it never pops what someone else opened on top.
  void end() {
    if (_ended) return;
    _ended = true;
    _patience?.cancel();
    _lifecycle?.dispose();
    ProfileSwitchScreen.gateOpen.removeListener(_onProfileGate);
    _inFront?.removeListener(_onInFront);
    HardwareKeyboard.instance.removeHandler(_onKey);
    final question = _question;
    if (question != null && question.isActive) _navigator?.removeRoute(question);
  }
}
