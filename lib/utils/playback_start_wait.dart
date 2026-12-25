import 'dart:async';

import 'package:flutter/widgets.dart';

import '../automation/automation_ids.dart';
import '../i18n/strings.g.dart';
import '../media/media_item.dart';
import 'dialogs.dart';
import 'media_server_timeouts.dart';

/// One start's patience with a server that has to say where the viewer was
/// (DEC-XXX).
///
/// After [MediaServerTimeouts.playbackStartQuestion] without an answer it asks
/// the viewer: keep waiting, or play from what this device knows. The question
/// covers every request passed to [answerTo] and is asked once per start. It
/// leaves by itself when the start goes on, so a late answer still wins as
/// long as the viewer has not chosen. A server that answers in time costs a
/// start nothing: there is no request, frame or wait extra.
///
/// It also keeps starts apart: of two titles picked shortly after each other
/// only the last one plays, live TV included, and a version picked from a menu
/// is not lost to an ordinary start of the same title. See [claim].
class PlaybackStartWait {
  PlaybackStartWait(this._context);

  final BuildContext _context;
  final _left = Completer<void>();
  Timer? _patience;
  NavigatorState? _navigator;
  Route<bool>? _question;
  bool _playNow = false;
  bool _ended = false;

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

  /// The viewer backed out of the question or picked something else: no player.
  bool get cancelled => _superseded || (_left.isCompleted && !_playNow);

  /// What [request] answers, or null once [playNow] or [cancelled].
  Future<T?> answerTo<T>(Future<T> request) {
    _patience ??= Timer(MediaServerTimeouts.playbackStartQuestion, _ask);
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
    if (_ended || !_context.mounted) return;
    final navigator = _navigator = Navigator.of(_context);
    final question = _question = confirmDialogRoute(
      _context,
      title: t.notices.serverSilentTitle,
      message: t.notices.serverSilentBody,
      cancelText: t.notices.serverSilentKeepWaiting,
      confirmText: t.notices.serverSilentPlayNow,
      cancelAutomationId: AutomationIds.playbackStartKeepWaiting,
      confirmAutomationId: AutomationIds.playbackStartPlayNow,
    );
    unawaited(
      navigator.push(question).then((playNow) {
        // Null is Back, Menu or a tap beside the dialog, but also what the
        // route answers when [end] took it away.
        if (_ended || playNow == false) return;
        _playNow = playNow ?? false;
        _left.complete();
      }),
    );
  }

  /// The start goes on or is over: takes the question away. By reference, so
  /// it never pops what someone else opened on top.
  void end() {
    if (_ended) return;
    _ended = true;
    _patience?.cancel();
    final question = _question;
    if (question != null && question.isActive) _navigator?.removeRoute(question);
  }
}
