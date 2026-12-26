/// One title across its sources: which concrete item a play starts, what
/// follows it, and which copies hear about it (DEC-205 "Eén titel over servers
/// heen"). Runs on plain [MediaItem]s and fake clients, no widget tree.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/media/episode_collection.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/services/unified_catalog/source_episode_index.dart';
import 'package:pleya/services/unified_catalog/unified_title_playback.dart';

class _Client implements MediaServerClient {
  _Client(
    this.episodes, {
    this.seasons = const [],
    this.failing = false,
    this.hangs = false,
    this.ids,
    this.failsIdsOnce = false,
  });

  final List<MediaItem> episodes;
  final List<MediaItem> seasons;
  final bool failing;
  final bool hangs;
  final ExternalIds? ids;
  bool failsIdsOnce;
  int reads = 0;

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async {
    if (failsIdsOnce) {
      failsIdsOnce = false;
      throw StateError('no answer');
    }
    return ids ?? (throw StateError('no numbers'));
  }

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async {
    reads++;
    if (hangs) return Completer<List<MediaItem>>().future;
    if (failing) throw StateError('server down');
    return episodes;
  }

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async {
    if (failing) throw StateError('server down');
    return seasons;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _hour = 60 * 60 * 1000;

MediaItem _show(String server, {String id = 'show', String? library}) => MediaItem(
  id: '$id-$server',
  backend: MediaBackend.plex,
  kind: MediaKind.show,
  title: 'Severance',
  serverId: server,
  serverName: server,
  libraryId: library,
);

MediaItem _movie(String server, {int? viewOffsetMs, int? durationMs, int? lastViewedAt}) => MediaItem(
  id: 'film-$server',
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: 'Sintel',
  serverId: server,
  serverName: server,
  durationMs: durationMs ?? 2 * _hour,
  viewOffsetMs: viewOffsetMs,
  lastViewedAt: lastViewedAt,
);

MediaItem _episode(
  String server,
  int season,
  int episode, {
  int? viewOffsetMs,
  int? lastViewedAt,
  int? viewCount,
  int? durationMs,
}) => MediaItem(
  id: 'ep-$server-$season-$episode',
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  title: 'S${season}E$episode',
  grandparentId: 'show-$server',
  parentIndex: season,
  index: episode,
  durationMs: durationMs ?? _hour,
  viewOffsetMs: viewOffsetMs,
  lastViewedAt: lastViewedAt,
  viewCount: viewCount,
);

const _sameTitle = ExternalIds(tmdb: 1);

UnifiedMediaRouteContext _route(
  List<MediaItem> items, {
  required String chosen,
  String? page,
  ExternalIds Function(MediaItem item) idsOf = _alwaysSameTitle,
}) {
  final sources = [for (final item in items) UnifiedMediaSource.fromItem(item, externalIds: idsOf(item))];
  final keys = [for (final s in sources) s.sourceKey];
  final chosenKey = keys.firstWhere((k) => k.startsWith('$chosen:'));
  return UnifiedMediaRouteContext(
    groupId: 'g',
    identity: CanonicalMediaIdentity.show(title: 'Severance'),
    sourceKey: chosenKey,
    pageSourceKey: page == null ? chosenKey : keys.firstWhere((k) => k.startsWith('$page:')),
    titleSources: sources,
    availableSourceKeys: keys,
    coverage: SourceCoverageState.none,
    intent: UnifiedActivationIntent.details,
  );
}

ExternalIds _alwaysSameTitle(MediaItem _) => _sameTitle;

UnifiedTitlePlayback _title(
  List<MediaItem> items, {
  required String chosen,
  String? page,
  Map<String, _Client> clients = const {},
  Set<String> offline = const {},
  Set<String> authRejected = const {},
  Set<String> hiddenServers = const {},
  Set<String> hiddenLibraries = const {},
  Set<String> someoneElses = const {},
  Set<String> inDoubt = const {},
  ExternalIds Function(MediaItem item) idsOf = _alwaysSameTitle,
  bool restricted = false,
  MediaItem Function(MediaItem)? fresh,
  Duration secondaryWait = const Duration(seconds: 3),
}) {
  final route = _route(items, chosen: chosen, page: page, idsOf: idsOf);
  final chosenFirst = [
    ...route.titleSources.where((s) => s.sourceKey == route.sourceKey),
    ...route.titleSources.where((s) => s.sourceKey != route.sourceKey),
  ];
  return UnifiedTitlePlayback(
    routeContext: route,
    sources: chosenFirst,
    secondaryWait: secondaryWait,
    gate: UnifiedSourceGate(
      clientFor: (id) => clients[id.value],
      isOnline: (id) => !offline.contains(id.value),
      isAuthRejected: (id) => authRejected.contains(id.value),
      isVisible: (id) => !hiddenServers.contains(id.value),
      isOwn: (id) => !someoneElses.contains(id.value),
      hiddenLibraryKeys: () => hiddenLibraries,
      isRestrictedProfile: () async => restricted,
      fresh: fresh,
      mayStay: (item) => !inDoubt.contains(item.serverId),
    ),
  );
}

void main() {
  group('a copy on a server that does not say whether its library is hidden', () {
    final page = _episode('page', 1, 1).copyWith(serverId: 'page');
    UnifiedTitlePlayback series(Set<String> inDoubt, {String chosen = 'page'}) => _title(
      [_show('page'), _show('other')],
      chosen: chosen,
      page: 'page',
      inDoubt: inDoubt,
      clients: {
        'page': _Client([_episode('page', 1, 1)]),
        'other': _Client([_episode('other', 1, 1, viewOffsetMs: 600000, lastViewedAt: 1000), _episode('other', 1, 2)]),
      },
    );

    test('adds no episode and no position to the others', () async {
      expect((await series({}).targetFor(page)).carriedResume, const Duration(minutes: 10));
      expect((await series({}).neighbourOf(page, forward: true))?.serverId, 'other');

      expect((await series({'other'}).targetFor(page)).carriedResume, isNull);
      expect(await series({'other'}).neighbourOf(page, forward: true), isNull);
    });

    test('still plays, and goes on to the next episode, when it is the chosen one', () async {
      final target = await series({'other'}, chosen: 'other').targetFor(page);
      expect(target.item.globalKey, 'other:ep-other-1-1');
    });

    test('goes on to the next episode when it is the one playing', () async {
      final playing = _episode('other', 1, 1).copyWith(serverId: 'other');
      expect((await series({'other'}).neighbourOf(playing, forward: true))?.globalKey, 'other:ep-other-1-2');
    });
  });

  test('a copy whose own item names no library is judged by the one its source is in', () {
    MediaItem? judged;
    final gate = UnifiedSourceGate(
      clientFor: (_) => null,
      isOnline: (_) => true,
      isAuthRejected: (_) => false,
      isVisible: (_) => true,
      isOwn: (_) => true,
      hiddenLibraryKeys: () => const {},
      isRestrictedProfile: () async => false,
      mayStay: (item) {
        judged = item;
        return true;
      },
    );
    final item = _movie('b');
    final source = UnifiedMediaSource(
      sourceKey: item.globalKey,
      item: item,
      serverId: ServerId('b'),
      serverName: 'b',
      backend: item.backend,
      libraryId: 'main',
    );
    expect(gate.isInDoubt(source), isFalse);
    expect(judged?.libraryId, 'main');
  });

  test('the copy of the page hears about a play of the chosen one, also in doubt', () async {
    final title = _title([_movie('a'), _movie('b')], chosen: 'b', page: 'a', inDoubt: {'a'});
    expect((await title.copiesOf(_movie('b'))).map((c) => c.globalKey), ['a:film-a']);
  });

  test('a page whose own copy is in a library now hidden still starts the chosen one', () {
    final page = _movie('a').copyWith(libraryId: 'kids');
    final title = _title([page, _movie('b')], chosen: 'b', page: 'a', hiddenLibraries: {'a:kids'});
    expect(title.movieTarget(page).item.globalKey, 'b:film-b');
  });

  test('the position of a film does not come from a server or library the profile hides, unless it was chosen', () {
    final page = _movie('a');
    final other = _movie('b', viewOffsetMs: _hour, lastViewedAt: 1000).copyWith(libraryId: 'kids');
    Duration? carried({Set<String> servers = const {}, Set<String> libraries = const {}}) => _title(
      [page, other],
      chosen: 'a',
      hiddenServers: servers,
      hiddenLibraries: libraries,
    ).movieTarget(page).carriedResume;
    expect(carried(), const Duration(hours: 1));
    expect(carried(servers: {'b'}), isNull);
    expect(carried(libraries: {'b:kids'}), isNull);

    final chosen = _title([page, other], chosen: 'b', page: 'a', hiddenLibraries: {'b:kids'}).movieTarget(page);
    expect(chosen.item.globalKey, 'b:film-b');
  });

  group('which item a play of an episode starts', () {
    test('the episode on the page plays from the chosen server, matched on its numbers', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 2, 3)]),
          'chosen': _Client([_episode('chosen', 2, 3), _episode('chosen', 2, 4)]),
        },
      );

      final target = await title.targetFor(_episode('page', 2, 3).copyWith(serverId: 'page'));

      expect(target.item.globalKey, 'chosen:ep-chosen-2-3');
    });

    test('an episode the chosen server lacks plays from a server that has it, without asking', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 2, 3)]),
          'chosen': _Client([_episode('chosen', 2, 4)]),
        },
      );

      final target = await title.targetFor(_episode('page', 2, 3).copyWith(serverId: 'page'));

      expect(target.item.serverId, 'page');
    });

    test('the page copy comes before a third server', () async {
      final title = _title(
        [_show('page'), _show('chosen'), _show('third')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1)]),
          'chosen': _Client(const []),
          'third': _Client([_episode('third', 1, 1)]),
        },
      );

      final target = await title.targetFor(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(target.item.serverId, 'page');
    });

    test('a third server fills in when the page\'s server has gone', () async {
      final title = _title(
        [_show('page'), _show('chosen'), _show('third')],
        chosen: 'chosen',
        page: 'page',
        offline: {'page'},
        clients: {
          'page': _Client([_episode('page', 1, 1)]),
          'chosen': _Client(const []),
          'third': _Client([_episode('third', 1, 1)]),
        },
      );

      final target = await title.targetFor(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(target.item.serverId, 'third');
    });

    test('the position of another source carries over when the runtimes match', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1, viewOffsetMs: 600000, lastViewedAt: 2000)]),
          'chosen': _Client([_episode('chosen', 1, 1)]),
        },
      );

      final target = await title.targetFor(_episode('page', 1, 1, viewOffsetMs: 600000).copyWith(serverId: 'page'));

      expect(target.item.serverId, 'chosen');
      expect(target.carriedResume, const Duration(milliseconds: 600000));
    });

    test('a position does not cross to an episode of a very different length', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1, viewOffsetMs: 600000, lastViewedAt: 2000)]),
          'chosen': _Client([_episode('chosen', 1, 1, durationMs: 2 * _hour)]),
        },
      );

      final target = await title.targetFor(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(target.carriedResume, isNull);
    });

    test('two rows with one code name nothing, so that server does not count as having it', () async {
      final doubled = [_episode('chosen', 1, 1), _episode('chosen', 1, 1).copyWith(id: 'other-cut')];
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1)]),
          'chosen': _Client(doubled),
        },
      );

      final target = await title.targetFor(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(target.item.serverId, 'page');
    });

    test('an episode without numbers stays where it is', () async {
      final client = _Client(const []);
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {'chosen': client},
      );
      final unnumbered = MediaItem(
        id: 'loose',
        backend: MediaBackend.plex,
        kind: MediaKind.episode,
        grandparentId: 'show-page',
        serverId: 'page',
      );

      final target = await title.targetFor(unnumbered);

      expect(target.item, same(unnumbered));
      expect(client.reads, 0);
    });

    test('an episode of another series on the same page is left alone', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {'chosen': _Client(const [])},
      );
      final other = _episode('page', 1, 1).copyWith(serverId: 'page', grandparentId: 'another-show');

      expect(title.holds(other), isFalse);
      expect((await title.targetFor(other)).item, same(other));
    });
  });

  group('rights travel with every read', () {
    test('a server with an auth error is not asked', () async {
      final rejected = _Client([_episode('chosen', 1, 1)]);
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        authRejected: {'chosen'},
        clients: {
          'page': _Client([_episode('page', 1, 1)]),
          'chosen': rejected,
        },
      );

      final target = await title.targetFor(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(rejected.reads, 0);
      expect(target.item.serverId, 'page');
    });

    test('a hidden library does not fill a gap', () async {
      final hiddenSource = _Client([_episode('third', 1, 1)]);
      final title = _title(
        [_show('page'), _show('chosen'), _show('third', library: 'kids')],
        chosen: 'chosen',
        page: 'page',
        hiddenLibraries: {'third:kids'},
        clients: {'page': _Client(const []), 'chosen': _Client(const []), 'third': hiddenSource},
      );

      await title.targetFor(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(hiddenSource.reads, 0);
    });

    test('a server hidden from the profile does not fill a gap', () async {
      final hiddenSource = _Client([_episode('third', 1, 1)]);
      final title = _title(
        [_show('page'), _show('chosen'), _show('third')],
        chosen: 'chosen',
        page: 'page',
        hiddenServers: {'third'},
        clients: {'page': _Client(const []), 'chosen': _Client(const []), 'third': hiddenSource},
      );

      await title.targetFor(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(hiddenSource.reads, 0);
    });

    test('a children\'s profile does not reach a third server for a missing episode', () async {
      final third = _Client([_episode('third', 1, 2)]);
      final title = _title(
        [_show('page'), _show('chosen'), _show('third')],
        chosen: 'chosen',
        page: 'page',
        restricted: true,
        clients: {
          'page': _Client([_episode('page', 1, 1)]),
          'chosen': _Client([_episode('chosen', 1, 1)]),
          'third': third,
        },
      );

      final next = await title.neighbourOf(_episode('chosen', 1, 1).copyWith(serverId: 'chosen'), forward: true);

      expect(third.reads, 0);
      expect(next, isNull);
    });

    test('a children\'s profile does not reach a third server through a group item either', () async {
      final mine = _episode('chosen', 1, 1).copyWith(serverId: 'chosen');
      final title = _title(
        [mine, _episode('third', 1, 1).copyWith(serverId: 'third')],
        chosen: 'chosen',
        page: 'chosen',
        offline: {'chosen'},
        restricted: true,
        clients: {'chosen': _Client(const []), 'third': _Client(const [])},
      );

      final target = await title.targetFor(mine);

      expect(target.item.serverId, 'chosen', reason: 'it fails on its own server, it does not move to the third');
    });

    test('a restriction that cannot be read counts as a restriction', () async {
      final third = _Client(const []);
      final route = _route([_show('page'), _show('chosen'), _show('third')], chosen: 'chosen', page: 'page');
      final title = UnifiedTitlePlayback(
        routeContext: route,
        sources: route.titleSources,
        gate: UnifiedSourceGate(
          clientFor: (id) => id.value == 'third' ? third : _Client(const []),
          isOnline: (_) => true,
          isAuthRejected: (_) => false,
          isVisible: (_) => true,
          isOwn: (_) => true,
          hiddenLibraryKeys: () => const {},
          isRestrictedProfile: () async => throw StateError('no profile'),
        ),
      );

      await title.targetFor(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(third.reads, 0);
    });
  });

  group('a slow or failing second server', () {
    test('does not hold up a play', () async {
      final title = _title(
        [_show('chosen'), _show('slow')],
        chosen: 'chosen',
        secondaryWait: Duration.zero,
        clients: {
          'chosen': _Client([_episode('chosen', 1, 1)]),
          'slow': _Client(const [], hangs: true),
        },
      );

      final target = await title
          .targetFor(_episode('chosen', 1, 1).copyWith(serverId: 'chosen'))
          .timeout(const Duration(seconds: 1));

      expect(target.item.serverId, 'chosen');
    });

    test('a failed read is asked again next time, a good one is not', () async {
      final failing = _Client(const [], failing: true);
      final good = _Client([_episode('chosen', 1, 1)]);
      final title = _title(
        [_show('chosen'), _show('bad')],
        chosen: 'chosen',
        clients: {'chosen': good, 'bad': failing},
      );
      final episode = _episode('chosen', 1, 1).copyWith(serverId: 'chosen');

      await title.targetFor(episode);
      await pumpEventQueue();
      await title.targetFor(episode);

      expect(failing.reads, 2);
      expect(good.reads, 1);
    });
  });

  group('the next episode', () {
    MediaItem on(String server, int season, int episode) =>
        _episode(server, season, episode).copyWith(serverId: server);

    test('the queue of the chosen server decides while it has the episode', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2)]),
          'chosen': _Client([_episode('chosen', 1, 1), _episode('chosen', 1, 2)]),
        },
      );
      final queued = on('chosen', 1, 2);

      final next = await title.neighbourOf(on('chosen', 1, 1), forward: true, queued: queued);

      expect(next?.globalKey, queued.globalKey);
    });

    test('a gap on the chosen server is filled from another source', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2), _episode('page', 1, 3)]),
          'chosen': _Client([_episode('chosen', 1, 1), _episode('chosen', 1, 3)]),
        },
      );

      final next = await title.neighbourOf(on('chosen', 1, 1), forward: true, queued: on('chosen', 1, 3));

      expect(next?.globalKey, 'page:ep-page-1-2');
    });

    test('after a borrowed episode the play returns to the chosen server', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2), _episode('page', 1, 3)]),
          'chosen': _Client([_episode('chosen', 1, 1), _episode('chosen', 1, 3)]),
        },
      );

      final next = await title.neighbourOf(on('page', 1, 2), forward: true, queued: on('page', 1, 3));

      expect(next?.serverId, 'chosen');
      expect(next?.index, 3);
    });

    test('the end of the chosen server is not the end of the series', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 2, 1)]),
          'chosen': _Client([_episode('chosen', 1, 1)]),
        },
      );

      final next = await title.neighbourOf(on('chosen', 1, 1), forward: true);

      expect(next?.globalKey, 'page:ep-page-2-1');
    });

    test('the position of the next episode on another source travels along', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2, viewOffsetMs: 90000, lastViewedAt: 2000)]),
          'chosen': _Client([_episode('chosen', 1, 1), _episode('chosen', 1, 2)]),
        },
      );

      final next = await title.neighbourOf(on('chosen', 1, 1), forward: true, queued: on('chosen', 1, 2));

      expect(next?.serverId, 'chosen');
      expect(next?.viewOffsetMs, 90000);
    });

    test('another server\'s Special is not a gap', () async {
      // Aired between the two: by date alone it would be next.
      MediaItem aired(MediaItem episode, String date) => episode.copyWith(originallyAvailableAt: date);
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([
            aired(_episode('page', 1, 1), '2022-02-01'),
            aired(_episode('page', 0, 1), '2022-02-02'),
            aired(_episode('page', 1, 2), '2022-02-03'),
          ]),
          'chosen': _Client([
            aired(_episode('chosen', 1, 1), '2022-02-01'),
            aired(_episode('chosen', 1, 2), '2022-02-03'),
          ]),
        },
      );
      final queued = on('chosen', 1, 2);

      final next = await title.neighbourOf(on('chosen', 1, 1), forward: true, queued: queued);

      expect(next?.globalKey, queued.globalKey);
    });

    test('a queue that stopped on another server does not answer for a borrowed episode', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 4), _episode('page', 1, 5)]),
          'chosen': _Client([_episode('chosen', 1, 4)]),
        },
      );

      final next = await title.neighbourOf(on('page', 1, 5), forward: true, queued: on('chosen', 1, 4));

      expect(next, isNull, reason: 'E5 is the last one anywhere, and the queue stands behind it');
    });

    test('a queue on another server says nothing, also when no list answers', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {'page': _Client(const [], failing: true), 'chosen': _Client(const [], failing: true)},
      );

      final next = await title.neighbourOf(on('page', 1, 5), forward: true, queued: on('chosen', 1, 7));

      expect(next, isNull);
    });

    test('the queue goes by the numbers: an episode aired earlier than the one before it is not skipped', () async {
      MediaItem aired(MediaItem episode, String date) => episode.copyWith(originallyAvailableAt: date);
      final episodes = [
        aired(_episode('chosen', 1, 3), '2022-01-29'),
        aired(_episode('chosen', 1, 4), '2022-01-22'),
        aired(_episode('chosen', 1, 5), '2022-02-05'),
      ];
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {'page': _Client(const []), 'chosen': _Client(episodes)},
      );
      MediaItem on(int number) => episodes.firstWhere((e) => e.index == number).copyWith(serverId: 'chosen');

      final next = await title.neighbourOf(on(3), forward: true, queued: on(4));
      final previous = await title.neighbourOf(on(4), forward: false, queued: on(3));

      expect(next?.index, 4);
      expect(previous?.index, 3);
    });

    test('without a queue the merged order goes by the numbers too', () async {
      MediaItem aired(MediaItem episode, String date) => episode.copyWith(originallyAvailableAt: date);
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([aired(_episode('page', 1, 3), '2022-01-29'), aired(_episode('page', 1, 4), '2022-01-22')]),
          'chosen': _Client(const []),
        },
      );

      final next = await title.neighbourOf(
        aired(_episode('page', 1, 3), '2022-01-29').copyWith(serverId: 'page'),
        forward: true,
      );

      expect(next?.index, 4);
    });

    test('a Special in the queue stays the queue\'s own business', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 2), _episode('page', 1, 3)]),
          'chosen': _Client([_episode('chosen', 0, 1), _episode('chosen', 1, 2), _episode('chosen', 1, 3)]),
        },
      );
      final special = on('chosen', 0, 1);

      expect(
        (await title.neighbourOf(on('chosen', 1, 2), forward: true, queued: special))?.globalKey,
        special.globalKey,
      );
    });

    test('a queue in air-date order plays every episode, also one dated before its predecessor', () async {
      List<MediaItem> episodes(String server) => [
        for (final (number, date) in const [
          (1, '2020-01-01'),
          (2, '2020-01-08'),
          (3, '2020-01-29'),
          (4, '2020-01-22'),
          (5, '2020-02-05'),
        ])
          on(server, 1, number).copyWith(originallyAvailableAt: date),
      ];
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {'page': _Client(episodes('page')), 'chosen': _Client(episodes('chosen'))},
      );
      final queue = episodes('chosen')..sort(compareEpisodesByWatchOrder);

      final walked = <int?>[queue.first.index];
      var current = queue.first;
      for (var i = 0; i < queue.length - 1; i++) {
        final at = queue.indexWhere((e) => e.id == current.id);
        final next = await title.neighbourOf(current, forward: true, queued: queue[at + 1]);
        walked.add(next?.index);
        current = next!;
      }

      expect(walked, [1, 2, 4, 3, 5]);
    });

    test('two rows with one number follow the queue both ways', () async {
      final first = on('chosen', 1, 2);
      final second = first.copyWith(id: 'ep-chosen-1-2-b');
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 3)]),
          'chosen': _Client([_episode('chosen', 1, 1), first, second, _episode('chosen', 1, 3)]),
        },
      );

      expect((await title.neighbourOf(first, forward: true, queued: second))?.id, second.id);
      expect((await title.neighbourOf(second, forward: false, queued: first))?.id, first.id);
    });

    test('a queue pointing the wrong way is not followed', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2), _episode('page', 1, 3)]),
          'chosen': _Client([_episode('chosen', 1, 1), _episode('chosen', 1, 2), _episode('chosen', 1, 3)]),
        },
      );

      final previous = await title.neighbourOf(on('chosen', 1, 2), forward: false, queued: on('chosen', 1, 3));

      expect(previous?.index, 1);
    });

    test('the previous episode comes from the merged order too', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2)]),
          'chosen': _Client([_episode('chosen', 1, 2)]),
        },
      );

      final previous = await title.neighbourOf(on('chosen', 1, 2), forward: false);

      expect(previous?.globalKey, 'page:ep-page-1-1');
    });
  });

  group('where a series continues', () {
    test('a source further along moves the page on', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2), _episode('page', 1, 3)]),
          'chosen': _Client([
            _episode('chosen', 1, 1, viewCount: 1),
            _episode('chosen', 1, 2, viewOffsetMs: 600000, lastViewedAt: 2000),
          ]),
        },
      );

      final onDeck = await title.onDeckAcross(_episode('page', 1, 1).copyWith(serverId: 'page'));

      expect(onDeck?.globalKey, 'page:ep-page-1-2');
    });

    test('the next episode after the last one watched anywhere', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2), _episode('page', 1, 3)]),
          'chosen': _Client([_episode('chosen', 1, 1, viewCount: 1), _episode('chosen', 1, 2, viewCount: 1)]),
        },
      );

      final onDeck = await title.onDeckAcross(null);

      expect(onDeck?.globalKey, 'page:ep-page-1-3');
    });

    test('an episode in progress on the page\'s own source stays: the viewer may be rewatching', () async {
      final watched = [for (var e = 2; e <= 10; e++) _episode('page', 1, e, viewCount: 1, lastViewedAt: 1000)];
      final rewatch = _episode('page', 1, 1, viewOffsetMs: 600000, lastViewedAt: 5000, viewCount: 1);
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([rewatch, ...watched, _episode('page', 1, 11)]),
          'chosen': _Client([_episode('chosen', 1, 1)]),
        },
      );
      final own = rewatch.copyWith(serverId: 'page');

      expect(await title.onDeckAcross(own), same(own));
    });

    test('another source that is provably newer moves past an episode in progress', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([
            _episode('page', 1, 1, viewOffsetMs: 600000, lastViewedAt: 1000),
            _episode('page', 1, 2),
            _episode('page', 1, 3),
          ]),
          'chosen': _Client([_episode('chosen', 1, 2, viewCount: 1, lastViewedAt: 1000 + 3600)]),
        },
      );
      final own = _episode('page', 1, 1, viewOffsetMs: 600000, lastViewedAt: 1000).copyWith(serverId: 'page');

      final onDeck = await title.onDeckAcross(own);

      expect(onDeck?.globalKey, 'page:ep-page-1-3');
    });

    test('a position inside the clock margin proves nothing', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([
            _episode('page', 1, 1, viewOffsetMs: 600000, lastViewedAt: 1000),
            _episode('page', 1, 2),
            _episode('page', 1, 3),
          ]),
          'chosen': _Client([_episode('chosen', 1, 2, viewCount: 1, lastViewedAt: 1010)]),
        },
      );
      final own = _episode('page', 1, 1, viewOffsetMs: 600000, lastViewedAt: 1000).copyWith(serverId: 'page');

      expect(await title.onDeckAcross(own), same(own));
    });

    test('the page\'s own answer stands when it is further', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 4)]),
          'chosen': _Client([_episode('chosen', 1, 1, viewCount: 1)]),
        },
      );
      final own = _episode('page', 1, 4).copyWith(serverId: 'page');

      expect(await title.onDeckAcross(own), same(own));
    });

    test('an own episode with under a minute left loses to a source further along', () async {
      // Device log zvu4o: the page's source sits 30 s before the end of E3,
      // never marked watched; another source is in the middle of E5.
      final credits = _episode('page', 1, 3, viewOffsetMs: _hour - 30000, lastViewedAt: 9000);
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([
            _episode('page', 1, 1, viewCount: 1),
            _episode('page', 1, 2, viewCount: 1),
            credits,
            _episode('page', 1, 4),
            _episode('page', 1, 5),
          ]),
          'chosen': _Client([
            _episode('chosen', 1, 4, viewCount: 1, lastViewedAt: 1000),
            _episode('chosen', 1, 5, viewOffsetMs: _hour - 14 * 60000, lastViewedAt: 1000),
          ]),
        },
      );

      final onDeck = await title.onDeckAcross(credits.copyWith(serverId: 'page'));

      expect(onDeck?.globalKey, 'page:ep-page-1-5');
    });

    test('an episode with under a minute left counts as done for the next one', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1), _episode('page', 1, 2), _episode('page', 1, 3)]),
          'chosen': _Client([
            _episode('chosen', 1, 1, viewCount: 1),
            _episode('chosen', 1, 2, viewOffsetMs: _hour - 20000, lastViewedAt: 2000),
          ]),
        },
      );

      final onDeck = await title.onDeckAcross(null);

      expect(onDeck?.globalKey, 'page:ep-page-1-3');
    });

    test('nothing started anywhere leaves the page alone', () async {
      final title = _title(
        [_show('page'), _show('chosen')],
        chosen: 'chosen',
        page: 'page',
        clients: {
          'page': _Client([_episode('page', 1, 1)]),
          'chosen': _Client([_episode('chosen', 1, 1)]),
        },
      );

      expect(await title.onDeckAcross(null), isNull);
    });
  });

  group('the copies a write goes to', () {
    test('a film reaches every other source', () async {
      final title = _title([_movie('a'), _movie('b'), _movie('c')], chosen: 'a');

      final copies = await title.copiesOf(_movie('a'));

      expect(copies.map((c) => c.serverId), ['b', 'c']);
    });

    test('an episode reaches its copy on every other source, the list of a server now offline included', () async {
      final clients = {
        'chosen': _Client([_episode('chosen', 1, 1)]),
        'other': _Client([_episode('other', 1, 1)]),
      };
      final offline = <String>{};
      final title = _title([_show('chosen'), _show('other')], chosen: 'chosen', clients: clients, offline: offline);
      await title.prime();
      offline.add('other');

      final copies = await title.copiesOf(_episode('chosen', 1, 1).copyWith(serverId: 'chosen'));

      expect(copies.map((c) => c.globalKey), ['other:ep-other-1-1']);
    });

    test('a rejected token and a hidden library get no write', () async {
      final title = _title(
        [_movie('a'), _movie('b').copyWith(libraryId: 'kids'), _movie('c')],
        chosen: 'a',
        authRejected: {'c'},
        hiddenLibraries: {'b:kids'},
      );

      expect(await title.copiesOf(_movie('a')), isEmpty);
    });

    group('a write needs proof, not a shared title and year', () {
      const none = ExternalIds();

      test('no numbers on either side: no write', () async {
        final title = _title([_movie('a'), _movie('b')], chosen: 'a', idsOf: (_) => none);

        expect(await title.copiesOf(_movie('a')), isEmpty);
      });

      test('two different numbers: no write', () async {
        final title = _title(
          [_movie('a'), _movie('b')],
          chosen: 'a',
          idsOf: (item) => ExternalIds(tmdb: item.serverId == 'a' ? 1 : 2),
        );

        expect(await title.copiesOf(_movie('a')), isEmpty);
      });

      test('a number a server gives when asked proves it', () async {
        final title = _title(
          [_movie('a'), _movie('b')],
          chosen: 'a',
          idsOf: (_) => none,
          clients: {
            'a': _Client(const [], ids: _sameTitle),
            'b': _Client(const [], ids: _sameTitle),
          },
        );

        expect((await title.copiesOf(_movie('a'))).map((c) => c.serverId), ['b']);
      });

      test('a server that failed to answer is asked again next time', () async {
        final flaky = _Client(const [], ids: _sameTitle, failsIdsOnce: true);
        final title = _title(
          [_movie('a'), _movie('b')],
          chosen: 'a',
          idsOf: (_) => none,
          clients: {
            'a': _Client(const [], ids: _sameTitle),
            'b': flaky,
          },
        );

        expect(await title.copiesOf(_movie('a')), isEmpty);
        expect((await title.copiesOf(_movie('a'))).map((c) => c.serverId), ['b']);
      });

      test('the numbers of a list answer count without asking', () async {
        Map<String, Object?> carried = {
          'Guid': [
            {'id': 'tmdb://1'},
          ],
        };
        final title = _title(
          [_movie('a').copyWith(raw: carried), _movie('b').copyWith(raw: carried)],
          chosen: 'a',
          idsOf: (_) => none,
        );

        expect((await title.copiesOf(_movie('a'))).map((c) => c.serverId), ['b']);
      });

      test('a guid both carry proves it, a local one does not', () async {
        Future<List<MediaItem>> copiesWith(String guid) => _title(
          [_movie('a').copyWith(guid: guid), _movie('b').copyWith(guid: guid)],
          chosen: 'a',
          idsOf: (_) => none,
        ).copiesOf(_movie('a').copyWith(guid: guid));

        expect((await copiesWith('plex://movie/1')).map((c) => c.serverId), ['b']);
        expect(await copiesWith('local://1'), isEmpty);
      });

      test('a server that is down is not asked: without numbers it gets no row', () async {
        final other = _Client(const [], ids: _sameTitle);
        final title = _title(
          [_movie('a'), _movie('b')],
          chosen: 'a',
          idsOf: (_) => none,
          offline: {'b'},
          clients: {
            'a': _Client(const [], ids: _sameTitle),
            'b': other,
          },
        );

        expect(await title.copiesOf(_movie('a')), isEmpty);
      });

      test('an episode counts on the numbers of its series', () async {
        final title = _title(
          [_show('chosen'), _show('other')],
          chosen: 'chosen',
          idsOf: (item) => ExternalIds(tvdb: item.serverId == 'chosen' ? 1 : 2),
          clients: {
            'chosen': _Client([_episode('chosen', 1, 1)]),
            'other': _Client([_episode('other', 1, 1)]),
          },
        );

        expect(await title.copiesOf(_episode('chosen', 1, 1).copyWith(serverId: 'chosen')), isEmpty);
      });
    });

    test('a server someone else runs is no write target, and still plays', () async {
      final title = _title(
        [_movie('mine'), _movie('friend')],
        chosen: 'friend',
        page: 'mine',
        someoneElses: {'friend'},
      );

      expect(await title.copiesOf(_movie('mine')), isEmpty);
      expect(title.movieTarget(_movie('mine')).item.serverId, 'friend');
    });

    test('a Special has no copy: two servers number them differently', () async {
      final title = _title(
        [_show('chosen'), _show('other')],
        chosen: 'chosen',
        clients: {
          'chosen': _Client([_episode('chosen', 0, 5)]),
          'other': _Client([_episode('other', 0, 5)]),
        },
      );

      expect(await title.copiesOf(_episode('chosen', 0, 5).copyWith(serverId: 'chosen')), isEmpty);
    });

    test('a Specials season has no copy either', () async {
      final season = MediaItem(id: 'specials', backend: MediaBackend.plex, kind: MediaKind.season, index: 0);
      final title = _title(
        [_show('chosen'), _show('other')],
        chosen: 'chosen',
        clients: {
          'chosen': _Client([_episode('chosen', 0, 1)]),
          'other': _Client([_episode('other', 0, 1)], seasons: [season]),
        },
      );

      final mine = season.copyWith(id: 'mine', serverId: 'chosen', parentId: 'show-chosen');

      expect(await title.copiesOf(mine), isEmpty);
    });

    MediaItem season(int number) =>
        MediaItem(id: 's$number', backend: MediaBackend.plex, kind: MediaKind.season, index: number);

    test('a series reaches the seasons both servers hold and no others', () async {
      final title = _title(
        [_show('chosen'), _show('other')],
        chosen: 'chosen',
        clients: {
          'chosen': _Client(
            [
              for (final n in [0, 1, 2]) _episode('chosen', n, 1),
            ],
            seasons: [season(0), season(1), season(2)],
          ),
          'other': _Client(
            [
              for (final n in [0, 1, 2, 3]) _episode('other', n, 1),
            ],
            seasons: [season(0), season(1), season(2), season(3)],
          ),
        },
      );

      final copies = await title.copiesOf(_show('chosen'));

      expect(copies.map((c) => c.globalKey), ['other:s1', 'other:s2']);
    });

    test('a side that does not answer leaves the series alone', () async {
      final title = _title(
        [_show('chosen'), _show('other')],
        chosen: 'chosen',
        clients: {
          'chosen': _Client(const [], seasons: [season(1)], failing: true),
          'other': _Client(const [], seasons: [season(1)]),
        },
      );

      expect(await title.copiesOf(_show('chosen')), isEmpty);
    });

    test('a season is found by its number', () async {
      final season = MediaItem(id: 'season-1', backend: MediaBackend.plex, kind: MediaKind.season, index: 1);
      final title = _title(
        [_show('chosen'), _show('other')],
        chosen: 'chosen',
        clients: {
          'chosen': _Client([_episode('chosen', 1, 1)]),
          'other': _Client([_episode('other', 1, 1)], seasons: [season]),
        },
      );
      final mine = season.copyWith(id: 'mine', serverId: 'chosen', parentId: 'show-chosen');

      final copies = await title.copiesOf(mine);

      expect(copies.single.globalKey, 'other:season-1');
    });
  });

  group('a film', () {
    test('the chosen source plays, with the live position of the session', () {
      final title = _title(
        [_movie('page', viewOffsetMs: 40 * 60000, lastViewedAt: 1000), _movie('chosen')],
        chosen: 'chosen',
        page: 'page',
        fresh: (item) => item.serverId == 'page' ? item.copyWith(viewOffsetMs: 50 * 60000) : item,
      );

      final target = title.movieTarget(_movie('page', viewOffsetMs: 40 * 60000, lastViewedAt: 1000));

      expect(target.item.serverId, 'chosen');
      expect(target.carriedResume, const Duration(minutes: 50));
    });

    test('a different film on the page is left alone', () {
      final title = _title([_movie('page'), _movie('chosen')], chosen: 'chosen', page: 'page');
      final other = _movie('page').copyWith(id: 'other');

      expect(title.movieTarget(other).item, same(other));
    });
  });

  test('a list holds each number once and answers for nothing else', () {
    final list = SourceEpisodes([_episode('a', 1, 1), _episode('a', 1, 2)]);

    expect(list.at((season: 1, episode: 2))?.index, 2);
    expect(list.at((season: 3, episode: 1)), isNull);
  });
}
