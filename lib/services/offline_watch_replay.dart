import '../database/app_database.dart';
import '../exceptions/media_server_exceptions.dart';
import '../media/media_backend.dart';
import '../media/media_item.dart';
import '../media/media_item_types.dart';
import '../media/media_kind.dart';
import '../media/media_server_client.dart';
import '../media/playback_report_metadata.dart';
import '../utils/app_logger.dart';
import '../utils/watch_state_notifier.dart';
import 'pleya_server_client.dart';
import 'trackers/tracker_coordinator.dart';

/// Whether a write to a copy that failed stays in the queue, for the replay and
/// for the first attempt alike. A copy that refuses or is gone will not change
/// its mind, and nobody is waiting on it: the source that played has the viewing.
///
/// A Pleya Server token round that failed is neither: on that client an auth
/// exception only comes from minting a token, so the write never went out. Which
/// kind says little: after a bare 401 the session answers as if its chain was
/// revoked. The row is scoped to this account and lands after the next sign-in.
bool copyWriteStaysQueued(MediaServerClient client, Object error) =>
    (client is PleyaServerClient && error is MediaServerAuthException) || isRetryableServerWriteFailure(error);

/// The profile, binding or queued action changed during replay.
class ReplayInterrupted implements Exception {
  const ReplayInterrupted();
}

void _requireCurrent(bool Function() isCurrent) {
  if (!isCurrent()) throw const ReplayInterrupted();
}

/// Sync a single action. Only a landed, still relevant play may reach its copies.
/// [isLatest] checks the profile and overlapping marks since the queue read.
///
/// [isCurrent] says the profile of this row is still the active one and settled.
/// A switch before a write leaves the row queued. After success, suppress
/// publication without repeating the write, except for a finished Pleya
/// viewing whose row keeps the same session across attempts.
///
/// Uses the neutral [MediaServerClient] surface so Jellyfin's
/// `/UserPlayedItems/{id}` and `/Sessions/Playing*` endpoints receive
/// the same queued state Plex's `/:/scrobble` and `/:/timeline` do.
Future<bool> replayOfflineWatchAction(
  MediaServerClient client,
  OfflineWatchProgressItem action, {
  required bool Function() isCurrent,
  required Future<bool> Function([MediaItem? completing]) isPending,
  required bool Function(MediaItem, {bool beforeSend}) isLatest,
}) async {
  _requireCurrent(isCurrent);

  if (action.actionType == OfflineActionType.mirroredProgress.id) {
    return _replayCopyProgress(client, action, isCurrent, isPending, isLatest);
  }
  if (action.actionType == OfflineActionType.mirroredWatched.id ||
      action.actionType == OfflineActionType.mirroredUnwatched.id) {
    return _replayCopyMark(client, action, isCurrent, isPending, isLatest);
  }

  // Fetch metadata so trackers (and the stop-path watch event) get enough
  // context — external ids, parent chain, library section. The plain
  // watched/unwatched replays deliberately emit no WatchStateEvent: the
  // offline provider already emitted it when the action was queued, and
  // client markWatched/markUnwatched are transport-only. Best-effort: a
  // missed metadata fetch falls back to a minimal MediaItem — the network
  // call still goes through.
  final needsRichItem =
      action.actionType == OfflineActionType.watched.id ||
      action.actionType == OfflineActionType.unwatched.id ||
      action.actionType == OfflineActionType.removedFromContinueWatching.id ||
      (action.actionType == OfflineActionType.progress.id && action.shouldMarkWatched);
  MediaItem? item;
  if (needsRichItem) {
    try {
      item = await client.fetchItem(action.ratingKey);
    } catch (_) {
      // Fall through to the synthetic item below.
    }
    if (!await isPending()) throw const ReplayInterrupted();
  }
  final resolvedItem =
      item ??
      MediaItem(id: action.ratingKey, backend: client.backend, kind: MediaKind.unknown, serverId: action.serverId);
  _requireCurrent(isCurrent);

  bool currentMark() => isLatest(resolvedItem);

  Future<bool> finishPlayback(MediaItem viewed) async {
    bool current() => isLatest(viewed);
    if (!isLatest(viewed, beforeSend: !client.marksWatchedOnPlaybackStopped)) return false;
    if (!await client.markWatchedFromPlaybackStop(viewed, isCurrent: current, isPending: isPending)) return false;
    await _scrobbleBestEffort(current, () => TrackerCoordinator.instance.markWatched(viewed, client));
    return true;
  }

  switch (action.actionType) {
    case 'watched':
      if (!isLatest(resolvedItem, beforeSend: true)) return false;
      await client.markWatched(resolvedItem);
      await _scrobbleBestEffort(currentMark, () => TrackerCoordinator.instance.markWatched(resolvedItem, client));
      break;

    case 'unwatched':
      if (!isLatest(resolvedItem, beforeSend: true)) return false;
      await client.markUnwatched(resolvedItem);
      await _scrobbleBestEffort(currentMark, () => TrackerCoordinator.instance.markUnwatched(resolvedItem, client));
      break;

    case 'removeFromContinueWatching':
      // Idempotent by construction: Plex's PUT
      // `/actions/removeFromContinueWatching` is a no-op for a rating key
      // that is already off the shelf, so a replay that races the user
      // removing it elsewhere costs one request and changes nothing. No
      // WatchStateEvent either — the surface suppressed the card when the
      // action was queued, and re-announcing it on replay would only
      // re-remove something already gone.
      //
      // A source that cannot remove server-side never gets one of these rows
      // any more (it is hidden on the device instead, DEC-144 fase 3), but a
      // row queued before that would throw `UnsupportedError` on every
      // reconnect. Drop it: there is nothing for the server to do.
      if (!client.capabilities.continueWatchingRemoval) {
        appLogger.i('Dropping queued Continue Watching removal for ${action.ratingKey}: unsupported on this server');
        return false;
      }
      await client.removeFromContinueWatching(resolvedItem);
      break;

    case 'progress':
      // Last-writer-wins guard: if another device produced newer watch state
      // (marked watched, or viewed more recently than this queued offline
      // action), replaying our stale viewOffset would clobber it. Best-effort:
      // if the state fetch fails we proceed with the replay as before.
      MediaItem? before;
      try {
        // Watched as it stands now: `viewCount` on a plain read is `play_count`
        // on Pleya Server, and that outlives a mark as unwatched.
        before = client is CopyStateClient
            ? await client.readCopyState(action.ratingKey)
            : await client.fetchItem(action.ratingKey);
      } catch (e) {
        appLogger.d('Offline progress: pre-replay state check failed (continuing)', error: e);
      }
      if (!await isPending()) throw const ReplayInterrupted();
      _requireCurrent(isCurrent);
      if (before != null) {
        final serverViewedMs = (before.lastViewedAt ?? 0) * 1000;
        final serverIsNewer =
            ((before.viewCount ?? 0) > 0 && !action.shouldMarkWatched) || serverViewedMs > action.updatedAt;
        if (serverIsNewer) {
          appLogger.i('Skipping stale offline progress for ${action.ratingKey}: server state is newer');
          return false;
        }
      }
      final viewed = resolvedItem.kind == MediaKind.unknown && before != null ? before : resolvedItem;
      if (action.shouldMarkWatched && !isLatest(viewed, beforeSend: true)) return false;
      // Push resumable progress, or a completed offline playback. Jellyfin's
      // `/Sessions/Playing/Stopped` ignores events without an open session
      // row, so non-Plex backends still get a lightweight Started call.
      if (action.viewOffset != null) {
        final duration = action.duration == null ? null : Duration(milliseconds: action.duration!);
        final position = action.shouldMarkWatched && duration != null
            ? duration
            : Duration(milliseconds: action.viewOffset!);
        if (client is PleyaServerClient) {
          return _replayOwnPleyaViewing(
            client,
            action,
            viewed,
            before,
            position,
            duration,
            isCurrent,
            isPending,
            finishPlayback,
            isLatest,
          );
        }
        // Pleya backlog must never acquire live ownership before replay.
        if (client.backend != MediaBackend.pleyaServer &&
            (!action.shouldMarkWatched || client.backend != MediaBackend.plex)) {
          try {
            await client.reportPlaybackStarted(itemId: action.ratingKey, position: position, duration: duration);
          } catch (e) {
            // Without an open session Jellyfin and Emby accept the stop and
            // keep nothing: the row would go and the position with it.
            if (client.backend != MediaBackend.plex) rethrow;
            // Plex sometimes 5xxs the start when nothing follows; treat as
            // best-effort and continue to the stop call which is the one
            // that actually persists the resume position.
            appLogger.d('Offline progress: started call failed (continuing)', error: e);
          }
          if (!await isPending(action.shouldMarkWatched ? viewed : null)) throw const ReplayInterrupted();
          _requireCurrent(isCurrent);
          if (action.shouldMarkWatched && !isLatest(viewed, beforeSend: true)) return false;
        }
        await client.reportPlaybackStopped(
          itemId: action.ratingKey,
          position: position,
          duration: duration,
          report: PlaybackReportMetadata.offlineReplay(
            recordedAt: DateTime.fromMillisecondsSinceEpoch(action.updatedAt),
          ),
        );
      }

      // If progress exceeded threshold, also mark as watched. On backends
      // that mark played from the stopped report above (Jellyfin) this only
      // emits the local watch event — an explicit markWatched would
      // double-scrobble via the Trakt plugin (#1287).
      if (action.shouldMarkWatched) {
        if (!await isPending(client.marksWatchedOnPlaybackStopped ? null : viewed)) throw const ReplayInterrupted();
        if (!isCurrent() && client.marksWatchedOnPlaybackStopped && action.viewOffset != null) return true;
        _requireCurrent(isCurrent);
        return finishPlayback(viewed);
      }
      break;
  }
  return true;
}

/// A viewing that ran offline on this Pleya Server. It goes out as a backlog, and
/// the answer says what became of it: on a title with a state the server turns a
/// backlog down with a 200 (rule 6). A finished viewing then needs a mark (rule 5),
/// which waits for a session the way a mark for a copy does. Without that mark the
/// row stays. A position has no such way in, so its row ends. Only what landed is
/// reported: answers true when it did, and trackers and copies hear of nothing else.
///
/// The read before the backlog may have failed, so a turned-down viewing reads
/// again: a state newer than this row stands, and the row ends without a word. A
/// title that says watched keeps the read from before, if there was one: the server
/// takes a finished backlog on a title only a copy set to watched, and that write
/// moves the title itself. The session comes from the row: a retry is the same
/// viewing, also in the history.
Future<bool> _replayOwnPleyaViewing(
  PleyaServerClient client,
  OfflineWatchProgressItem action,
  MediaItem item,
  MediaItem? before,
  Duration position,
  Duration? duration,
  bool Function() isCurrent,
  Future<bool> Function([MediaItem? completing]) isPending,
  Future<bool> Function(MediaItem) finishPlayback,
  bool Function(MediaItem, {bool beforeSend}) isLatest,
) async {
  final state = await client.reportOfflineViewing(
    itemId: action.ratingKey,
    position: position,
    duration: duration,
    recordedAt: DateTime.fromMillisecondsSinceEpoch(action.updatedAt),
    rowKey: '${action.id}:${action.updatedAt}',
  );
  if (state == null) throw StateError('No answer about ${action.ratingKey}');
  final landed = state.positionMs == position.inMilliseconds;
  if (!action.shouldMarkWatched) return landed;
  var viewed = item;
  if (!landed || !state.watched) {
    _requireCurrent(isCurrent);
    final copy = (state.watched ? before : null) ?? await _readCopy(client, action);
    if (!await isPending(state.watched ? null : copy)) throw const ReplayInterrupted();
    _requireCurrent(isCurrent);
    if (copy == null || _copyMovedOn(copy, action) || !isLatest(copy, beforeSend: !state.watched)) return false;
    if (!state.watched && !await client.markWatchedUnlessHeld(copy)) {
      throw StateError('${action.ratingKey} is being played elsewhere');
    }
    // A failed first read left a bare item, and a tracker cannot place that.
    if (viewed.kind == MediaKind.unknown) viewed = copy;
  }
  _requireCurrent(isCurrent);
  return finishPlayback(viewed);
}

/// The copy as its server has it now, for a row that may not write blind. Only a
/// server saying the copy is gone ends the row: null, and the caller stops.
/// Without an answer the row stays.
Future<MediaItem?> _readCopy(CopyStateClient client, OfflineWatchProgressItem action) async {
  try {
    return await client.readCopyState(action.ratingKey);
  } catch (e) {
    // Whatever went wrong, it says nothing about the copy: the refusals that
    // end a row are for a write, and a rejected token or a failed token round
    // on this read is not one.
    throw StateError('No answer about ${action.ratingKey}: $e');
  }
}

/// Someone viewed the copy after this row was written. Newest wins, so the row
/// has nothing to say any more.
bool _copyMovedOn(MediaItem copy, OfflineWatchProgressItem action) =>
    (copy.lastViewedAt ?? 0) * 1000 > action.updatedAt;

/// A mark that waited for this copy. A mark rewrites what stands there: it clears
/// a viewing on Plex, Jellyfin and Emby, and sets the position to zero on Pleya
/// Server. So it reads first, like a position does.
///
/// Only a single item can have moved on. On a season or a series Plex reports the
/// last viewing of any episode, and the row of an episode that lands just before
/// this one moves it. That says nothing about the mark, so it goes out, and like a
/// direct mark it can clear a later viewing of an episode (hoofdstuk 13.2).
Future<bool> _replayCopyMark(
  MediaServerClient client,
  OfflineWatchProgressItem action,
  bool Function() isCurrent,
  Future<bool> Function() isPending,
  bool Function(MediaItem, {bool beforeSend}) isLatest,
) async {
  if (client is! CopyStateClient) return false;
  final copy = await _readCopy(client, action);
  if (!await isPending()) throw const ReplayInterrupted();
  _requireCurrent(isCurrent);
  if (copy == null || (!copy.isSeason && !copy.isShow && _copyMovedOn(copy, action))) {
    appLogger.i('Skipping held mark for ${action.ratingKey}: the copy moved on');
    return false;
  }
  if (!isLatest(copy, beforeSend: true)) return false;
  final watched = action.actionType == OfflineActionType.mirroredWatched.id;
  if (watched) {
    await client.markWatched(copy);
  } else {
    await client.markUnwatched(copy);
  }
  // Our caller retires the row after replay. A missing or replaced row already lost its turn.
  if (await isPending() && isLatest(copy)) _announceCopy(client, copy, watched: watched);
  return true;
}

/// A viewing on another server, written to this copy. Never with the playback
/// reports: nobody is watching here (see [CopyStateClient]). The state of the
/// copy is read first, because a row can wait a long time.
Future<bool> _replayCopyProgress(
  MediaServerClient client,
  OfflineWatchProgressItem action,
  bool Function() isCurrent,
  Future<bool> Function() isPending,
  bool Function(MediaItem, {bool beforeSend}) isLatest,
) async {
  if (client is! CopyStateClient) return false;
  final finished = action.shouldMarkWatched;
  final copy = await _readCopy(client, action);
  if (!await isPending()) throw const ReplayInterrupted();
  _requireCurrent(isCurrent);
  if (copy == null || _copyHasNothingToGain(client, copy, action)) {
    appLogger.i('Skipping mirrored progress for ${action.ratingKey}: nothing to add');
    return false;
  }
  final duration = action.duration == null ? null : Duration(milliseconds: action.duration!);
  if (finished && !isLatest(copy, beforeSend: true)) return false;
  final position = finished && duration != null ? duration : Duration(milliseconds: action.viewOffset ?? 0);
  final landed = await client.writeCopyState(copy, position: position, duration: duration, watched: finished);
  if (landed) {
    // The source that played told the trackers, so this write only has to
    // reach the server. A copy event and no plain one: Trakt keys on that and
    // would count the viewing twice.
    if (finished && await isPending() && isLatest(copy)) _announceCopy(client, copy, watched: true);
    return true;
  }
  // A viewing holds the title, and what it reports is newer than this position,
  // or the server takes no position without counting a viewing. Either way the
  // row is done. A finished viewing that was held back stays: the next round ends
  // it if that viewing went on (the newest wins), and otherwise it lands.
  if (finished) throw StateError('${action.ratingKey} is being played elsewhere');
  return false;
}

bool _copyHasNothingToGain(CopyStateClient client, MediaItem copy, OfflineWatchProgressItem action) {
  if (_copyMovedOn(copy, action)) return true;
  final seen = (copy.viewCount ?? 0) > 0;
  // One viewing counts once: a stop that failed brings the same one back when
  // its own row lands, and a server's plugin would scrobble the second write. A
  // position still on the copy is a rewatch, and that one gets to finish.
  if (action.shouldMarkWatched) return seen && (copy.viewOffsetMs ?? 0) == 0;
  if (seen && !client.movesCopyWithoutViewing) return true;
  return (copy.viewOffsetMs ?? 0) >= (action.viewOffset ?? 0);
}

/// The copy changed: surfaces and the download cache hear it, and a later pull
/// finds no transition to report as a viewing of its own.
void _announceCopy(MediaServerClient client, MediaItem item, {required bool watched}) {
  WatchStateNotifier().notifyWatched(
    item: item,
    isNowWatched: watched,
    cacheServerId: client.cacheServerId,
    isCopy: true,
  );
}

/// Tracker scrobbles are best-effort: a tracker-only failure must not
/// requeue the whole action — replaying it would re-report playback to the
/// media server and double-scrobble on the next attempt.
Future<void> _scrobbleBestEffort(bool Function() isCurrent, Future<void> Function() scrobble) async {
  if (!isCurrent()) return;
  try {
    await scrobble();
  } catch (e) {
    appLogger.w('Offline sync: tracker scrobble failed (not retried)', error: e);
  }
}
