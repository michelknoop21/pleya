/// The episode scan behind Nieuwste aflevering on Plex: how long a page waits
/// for it and when a page carries on with a scan or starts a new one.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/services/plex_client/plex_episode_date_scan.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/media_server_timeouts.dart';

MediaItem _show(String id) => PlexMediaItem(id: id, kind: MediaKind.show, title: id, serverId: 'p');
MediaItem _episode(String show, int addedAt) => PlexMediaItem(
  id: '$show-$addedAt',
  kind: MediaKind.episode,
  title: 'e',
  serverId: 'p',
  grandparentId: show,
  addedAt: addedAt,
);

/// An episode stream of [episodes] newest first, read [pageSize] at a time.
/// A read waits for [gate] when one is set for its start.
class _Stream {
  _Stream(this.episodes);

  final List<MediaItem> episodes;
  final List<int> starts = [];
  final List<AbortController?> aborts = [];
  final Map<int, Completer<void>> gate = {};
  bool failNext = false;

  Future<({List<MediaItem> items, int? total})> read(int start, int size, AbortController? abort) async {
    starts.add(start);
    aborts.add(abort);
    await gate[start]?.future;
    if (failNext) {
      failNext = false;
      throw StateError('busy');
    }
    final end = (start + size).clamp(0, episodes.length);
    return (items: start >= episodes.length ? <MediaItem>[] : episodes.sublist(start, end), total: episodes.length);
  }
}

void main() {
  const base = 1765000000;

  // Show sN's newest episode is the Nth of the stream, so dating sN reads the
  // stream up to N in pages of 2.
  _Stream stream(int shows) => _Stream([for (var i = 0; i < shows; i++) _episode('s$i', base - i)]);
  PlexEpisodeDateScans scans(
    _Stream stream, {
    Duration budget = const Duration(seconds: 6),
    Duration pageDeadline = const Duration(seconds: 9),
    Duration reuseWindow = const Duration(seconds: 30),
  }) => PlexEpisodeDateScans(
    (_) => stream.read,
    budget: budget,
    pageDeadline: pageDeadline,
    reuseWindow: reuseWindow,
    pageSize: 2,
    cap: 100,
  );

  test('a slow read does not hold the page past its budget, and the next page gets what it read', () async {
    final episodes = stream(6);
    episodes.gate[2] = Completer<void>();
    final registry = scans(episodes, budget: const Duration(milliseconds: 50));

    final clock = Stopwatch()..start();
    final first = await registry.date('2', [_show('s0'), _show('s3')], offset: 0);
    expect(clock.elapsed, lessThan(const Duration(seconds: 2)));

    expect(first.map((item) => item.lastContentAddedAt), [base, null], reason: 's3 is behind the slow read');
    expect(first.map((item) => item.lastContentSortKey), [
      null,
      base - 1,
    ], reason: 's3 is no newer than the last episode read');

    episodes.gate[2]!.complete();
    final second = await registry.date('2', [_show('s3')], offset: 2);
    expect(second.single.lastContentAddedAt, base - 3);
    expect(episodes.starts, [0, 2], reason: 'the scan read on for the next page instead of starting over');
  });

  test('a page with no episode read at all goes out without a key', () async {
    final episodes = stream(6);
    episodes.gate[0] = Completer<void>();

    final page = await scans(episodes, budget: const Duration(milliseconds: 50)).date('2', [_show('s0')], offset: 0);

    expect(page.single.lastContentAddedAt, isNull);
    expect(page.single.lastContentSortKey, isNull);
    episodes.gate[0]!.complete();
  });

  test('a first page that just timed out carries on with its scan when it is asked again', () async {
    final episodes = stream(6);
    final registry = scans(episodes);
    final timedOut = AbortController()..abort(timedOut: true);

    await registry.date('2', [_show('s1')], offset: 0, abort: timedOut, run: 1);
    await registry.date('2', [_show('s1'), _show('s3')], offset: 0, run: 1);

    expect(episodes.starts, [0, 2], reason: 'no read from the top again');
  });

  test('a first page of a new catalog run starts over, even right after a timeout', () async {
    final episodes = stream(6);
    final registry = scans(episodes);
    final timedOut = AbortController()..abort(timedOut: true);

    await registry.date('2', [_show('s1')], offset: 0, abort: timedOut, run: 1);
    await registry.date('2', [_show('s1'), _show('s3')], offset: 0, run: 2);

    expect(episodes.starts, [0, 0, 2]);
  });

  test('the reuse window counts from the timeout, not from the start of the scan', () async {
    final episodes = stream(6);
    final registry = scans(episodes, reuseWindow: const Duration(milliseconds: 100));
    final abort = AbortController();

    await registry.date('2', [_show('s1')], offset: 0, abort: abort, run: 1);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    abort.abort(timedOut: true);
    await registry.date('2', [_show('s1'), _show('s3')], offset: 0, run: 1);

    expect(episodes.starts, [0, 2]);
  });

  test('the page deadline is one second inside the catalog page timeout', () {
    expect(
      PlexEpisodeDateScans((_) => stream(1).read).pageDeadline,
      MediaServerTimeouts.unifiedCatalogLibraryPage - const Duration(seconds: 1),
    );
  });

  test('a first page stopped by a refresh or a closed screen starts over', () async {
    final episodes = stream(6);
    final registry = scans(episodes);
    final closed = AbortController()..abort();

    await registry.date('2', [_show('s1')], offset: 0, abort: closed, run: 1);
    await registry.date('2', [_show('s1'), _show('s3')], offset: 0, run: 1);

    expect(episodes.starts, [0, 0, 2]);
  });

  test('a first page that timed out long ago starts over', () async {
    final episodes = stream(6);
    final registry = scans(episodes, reuseWindow: const Duration(milliseconds: 10));
    final timedOut = AbortController()..abort(timedOut: true);

    await registry.date('2', [_show('s1')], offset: 0, abort: timedOut, run: 1);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await registry.date('2', [_show('s1'), _show('s3')], offset: 0, run: 1);

    expect(episodes.starts, [0, 0, 2]);
  });

  test('a slow page fetch leaves the dates only the time left before the page deadline', () async {
    final episodes = stream(6);
    episodes.gate[0] = Completer<void>();
    final registry = scans(episodes, pageDeadline: const Duration(milliseconds: 1000));
    final fetch = Stopwatch()..start();
    await Future<void>.delayed(const Duration(milliseconds: 900));

    final page = await registry.date('2', [_show('s0')], offset: 0, elapsed: fetch.elapsed);

    expect(fetch.elapsed, lessThan(const Duration(milliseconds: 1500)), reason: 'the fetch time counts');
    expect(page.single.lastContentAddedAt, isNull);
    episodes.gate[0]!.complete();
  });

  test('a first page that did go out starts a new scan, and the old one stops reading', () async {
    final episodes = stream(8);
    final registry = scans(episodes);
    await registry.date('2', [_show('s0')], offset: 0);
    episodes.gate[2] = Completer<void>();

    final deepPage = registry.date('2', [_show('s7')], offset: 2);
    await pumpEventQueue();
    expect(episodes.starts, [0, 2]);

    final reload = registry.date('2', [_show('s0')], offset: 0);
    episodes.gate[2]!.complete();
    await Future.wait([deepPage, reload]);

    expect(episodes.starts, [0, 2, 0], reason: 'the replaced scan read no further than the read in flight');
  });

  test('every read of the scan goes out with the page abort', () async {
    final episodes = stream(6);
    final abort = AbortController();

    await scans(episodes).date('2', [_show('s3')], offset: 0, abort: abort);

    expect(episodes.aborts, [same(abort), same(abort)]);
  });

  test('page 2, asked while page 1 still reads, shares its scan', () async {
    final episodes = stream(6);
    episodes.gate[0] = Completer<void>();
    final registry = scans(episodes);

    final first = registry.date('2', [_show('s0'), _show('s1')], offset: 0);
    final second = registry.date('2', [_show('s2'), _show('s3')], offset: 2);
    episodes.gate[0]!.complete();
    final pages = await Future.wait([first, second]);

    expect(pages.expand((page) => page).map((item) => item.lastContentAddedAt), [base, base - 1, base - 2, base - 3]);
    expect(episodes.starts, [0, 2]);
  });

  test('a failed read keeps what the scan read before it', () async {
    final episodes = stream(6);
    final registry = scans(episodes);
    await registry.date('2', [_show('s0')], offset: 0);
    episodes.failNext = true;

    final page = await registry.date('2', [_show('s1'), _show('s3')], offset: 2);

    expect(page.map((item) => item.lastContentAddedAt), [base - 1, null]);
    expect(page.map((item) => item.lastContentSortKey), [null, base - 1]);
  });

  test('the stream ends on its reported length, not on a short page', () async {
    final episodes = stream(4);
    final registry = PlexEpisodeDateScans((_) => episodes.read, pageSize: 2, cap: 100);

    final page = await registry.date('2', [_show('missing')], offset: 0);

    expect(episodes.starts, [0, 2], reason: 'two full pages make the four episodes the server reported');
    expect(page.single.lastContentSortKey, isNull, reason: 'the whole stream holds no episode of it');
  });
}
