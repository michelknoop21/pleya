/// What a play of one title does across its sources (DEC-205 "Eén titel over
/// servers heen", hoofdstuk 13.2 and 15 of docs/tvos-unified-experience.md).
///
/// The page keeps the main source. Which concrete item a play starts, where it
/// starts, what follows it and which other copies hear about it is answered
/// here, so the page and the player cannot answer differently. Hoofdstuk 4.1
/// still holds: nothing here merges two sources into one [MediaItem], and
/// every answer is one concrete item on one server.
library;

import 'dart:async';

import '../../media/episode_collection.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_item_types.dart';
import '../../media/unified/unified_media_source.dart';
import '../../media/unified/unified_route_context.dart';
import '../../media/unified/unified_watch_state.dart';
import '../../media/watch_progress.dart';
import '../../utils/app_logger.dart';
import 'source_episode_index.dart';
import 'unified_copy_proof.dart';
import 'source_resolver.dart';
import 'unified_source_gate.dart';

export 'unified_source_gate.dart';

/// Less left than this and [UnifiedTitlePlayback.onDeckAcross] reads an
/// episode as watched: a server can keep a position in the credits without
/// ever marking the episode watched (device log zvu4o).
const nearlyFinishedRemaining = Duration(minutes: 1);

/// The concrete item a play starts, and where, when the position lives on
/// another source than the one that plays.
class UnifiedPlayTarget {
  const UnifiedPlayTarget(this.item, {this.carriedResume, this.chosenSilent = false});

  final MediaItem item;
  final Duration? carriedResume;

  /// The chosen server could have been read and gave no answer about its
  /// episodes, so [item] is what is left without it.
  final bool chosenSilent;
}

class UnifiedTitlePlayback {
  UnifiedTitlePlayback({
    required this.routeContext,
    required List<UnifiedMediaSource> sources,
    required this.gate,
    SourceEpisodeIndex? index,
    this.secondaryWait = const Duration(seconds: 3),
    this.identityProven = false,
  }) : sources = List.unmodifiable(sources),
       index = index ?? SourceEpisodeIndex(),
       _proof = UnifiedCopyProof((id) => gate.isOnline(id) ? gate.clientFor(id) : null);

  /// The route this play came from, so a nested page keeps the chosen source.
  final UnifiedMediaRouteContext routeContext;

  /// Chosen source first, then the fallback order of hoofdstuk 4.7.
  final List<UnifiedMediaSource> sources;
  final UnifiedSourceGate gate;
  final SourceEpisodeIndex index;

  /// Every source got here on a guid or provider number, as a lookup finds them.
  /// A title from a card may be one on title and year alone.
  final bool identityProven;
  final UnifiedCopyProof _proof;
  final Duration secondaryWait;

  String get chosenSourceKey => routeContext.sourceKey;

  /// The same title after the viewer picked another source. The episode lists
  /// stay: they do not depend on the choice.
  UnifiedTitlePlayback withRoute(UnifiedMediaRouteContext route) => UnifiedTitlePlayback(
    routeContext: route,
    sources: route.titleSources.isEmpty ? sources : route.titleSources,
    gate: gate,
    index: index,
    secondaryWait: secondaryWait,
  );

  /// Whether [item] is this title, or a season or episode of it. A related
  /// title, trailer or extra on the same page is not.
  bool holds(MediaItem item) => switch (item.kind) {
    MediaKind.movie || MediaKind.show => sources.any((s) => s.sourceKey == item.globalKey),
    MediaKind.episode => sources.any(
      (s) =>
          s.serverId.value == item.serverId && (seriesIdOf(s) == item.grandparentId || s.sourceKey == item.globalKey),
    ),
    MediaKind.season => sources.any((s) => s.serverId.value == item.serverId && seriesIdOf(s) == seriesIdOfItem(item)),
    _ => false,
  };

  /// The route for a page of [item] below this title's own page.
  UnifiedMediaRouteContext? routeFor(MediaItem item) =>
      (item.isSeason || item.isEpisode) && holds(item) ? routeContext : null;

  /// Whether [source] counts next to the one that plays. The chosen source and
  /// the one of the page always do: not knowing where they are stops no play.
  bool _counts(UnifiedMediaSource source) =>
      source.sourceKey == chosenSourceKey || source.sourceKey == routeContext.pageSourceKey || !gate.isInDoubt(source);

  /// Reads every source's episode list ahead of a play, so a source that goes
  /// away during it can still be addressed by the queue.
  Future<void> prime() async {
    if (sources.any((s) => seriesIdOf(s) != null)) await _episodeLists(await _sourcesFor(null));
  }

  /// Forgets the episode lists: a play changed their watch state.
  void invalidate() => index.invalidate();

  /// The film a play of the page's [requested] item starts. Answered without a
  /// request, so the play button can draw it. A film stays on the chosen
  /// source: hoofdstuk 15 forbids a silent fallback to another edition.
  UnifiedPlayTarget movieTarget(MediaItem requested) {
    final copies = {
      for (final s in sources)
        if (s.item.isMovie &&
            (s.sourceKey == chosenSourceKey || s.sourceKey == requested.globalKey || (gate.isInView(s) && _counts(s))))
          s.sourceKey: gate.freshen(s.item),
    };
    final chosen = copies[chosenSourceKey];
    if (chosen == null || !copies.containsKey(requested.globalKey)) return UnifiedPlayTarget(requested);
    return UnifiedPlayTarget(chosen, carriedResume: _carried(copies, chosen));
  }

  /// The concrete item a play of [requested] starts: the chosen source's copy,
  /// else the next source that has it (besluit 2, no notice). A source this
  /// profile may not read is not asked, chosen or not.
  Future<UnifiedPlayTarget> targetFor(MediaItem requested) async {
    if (requested.isMovie) return movieTarget(requested);
    final coordinate = episodeCoordinateOf(requested);
    if (coordinate == null || !holds(requested)) return UnifiedPlayTarget(requested);

    final allowed = await _sourcesFor(requested);
    final lists = await _episodeLists(allowed, like: _ownSource(requested)?.sourceKey, item: requested);
    final copies = _copiesAt(coordinate, allowed, lists, requested);
    // The item on the page is a copy too, also when its list did not answer.
    if (_mayPlayFrom(requested)) copies.putIfAbsent(requested.globalKey, () => gate.freshen(requested));
    final target = copies.values.firstOrNull ?? requested;
    final chosen = allowed.where((s) => s.sourceKey == chosenSourceKey).firstOrNull;
    return UnifiedPlayTarget(
      target,
      carriedResume: _carried(copies, target),
      chosenSilent: chosen != null && seriesIdOf(chosen) != null && index.loaded(chosen) == null,
    );
  }

  /// The episode after or before [current]. The queue of the server that plays
  /// decides ([queued] is its answer), unless that server is not the chosen
  /// one or lacks the next coordinate: then the merged order of all sources
  /// does, and a play falls back to the chosen source as soon as it can.
  ///
  /// A queue only speaks for its own server, and from the item it stands on.
  /// A borrowed episode is not in the chosen server's queue, so that queue
  /// still answers from its last own episode: that answer is dropped.
  Future<MediaItem?> neighbourOf(MediaItem current, {required bool forward, MediaItem? queued}) async {
    final coordinate = episodeCoordinateOf(current);
    final own = _queuedFor(current, queued, forward: forward);
    if (coordinate == null || !holds(current)) return own;

    final allowed = await _sourcesFor(current);
    final lists = await _episodeLists(allowed, like: _ownSource(current)?.sourceKey, item: current);
    // The numbering of the server that plays counts: it is where [current] is.
    final ownList = lists[_ownSource(current)?.sourceKey];
    final numbering = ownList ?? SourceEpisodes([current]);
    final merged = <EpisodeCoordinate, MediaItem>{};
    final fitting = <SourceEpisodes>[];
    for (final list in lists.values) {
      final here = list.at(coordinate);
      // Without that server's list, one that has another episode here is on
      // another numbering, and what follows on it does not follow [current].
      if (ownList == null &&
          here != null &&
          SourceEpisodes.match(current, null, here, list) == EpisodeMatch.different) {
        continue;
      }
      fitting.add(list);
    }
    for (final episode in _inOneOrder(numbering, fitting)) {
      merged.putIfAbsent(episodeCoordinateOf(episode)!, () => episode);
    }
    if (!merged.containsKey(coordinate)) return own;

    // A Special only follows a Special: which ones a queue interleaves is the
    // server's own order, and another server's Special is not a gap.
    final inSpecials = isSpecialSeasonNumber(coordinate.season);
    final ordered =
        merged.entries
            .where((e) => e.key == coordinate || inSpecials || !isSpecialSeasonNumber(e.key.season))
            .map((e) => e.value)
            .toList()
          ..sort(inSpecials ? compareEpisodesByWatchOrder : _compareEpisodes);
    final at = ordered.indexWhere((e) => episodeCoordinateOf(e) == coordinate);
    final neighbourAt = forward ? at + 1 : at - 1;
    final neighbour = neighbourAt < 0 || neighbourAt >= ordered.length ? null : ordered[neighbourAt];

    final chosen = sources.where((s) => s.sourceKey == chosenSourceKey).firstOrNull;
    final playsChosen = current.serverId == chosen?.serverId.value;
    final chosenList = lists[chosenSourceKey];
    final gap = neighbour != null && chosenList != null && chosenList.at(episodeCoordinateOf(neighbour)!) == null;
    final pick = own != null && playsChosen && !gap ? own : neighbour ?? own;
    if (pick == null) return null;

    final pickAt = episodeCoordinateOf(pick);
    if (pickAt == null) return pick;
    final carried = _carried(_copiesAt(pickAt, allowed, lists, pick), pick);
    return carried == null ? pick : pick.copyWith(viewOffsetMs: carried.inMilliseconds);
  }

  /// The episodes of [lists] that fit the numbering of [leading], and that of
  /// every list before them: [leading] can be a server without dates or
  /// numbers, which two servers that contradict each other both fit.
  static List<MediaItem> _inOneOrder(SourceEpisodes leading, Iterable<SourceEpisodes> lists) {
    final before = <SourceEpisodes>[];
    final fitting = <MediaItem>[];
    for (final list in lists) {
      if (identical(list, leading)) {
        fitting.addAll(list.all);
        continue;
      }
      var episodes = list.beside(leading).toList();
      for (final other in before) {
        final beside = {for (final e in list.beside(other)) e.id};
        // Which Specials fit is up to [leading] alone.
        episodes = [...episodes.where((e) => isSpecialSeasonNumber(e.parentIndex) || beside.contains(e.id))];
      }
      before.add(list);
      fitting.addAll(episodes);
    }
    return fitting;
  }

  /// The [copies] of [like] that can all be one episode, in their own order. A
  /// copy proven on a number or a date goes first, then one that is the same
  /// file, then the source order: [like] can be a row without dates or
  /// numbers, which two different episodes both fit.
  static List<ListedCopy> _coherent(
    MediaItem like,
    SourceEpisodes? own,
    List<ListedCopy> copies, {
    bool proven = false,
  }) {
    // 0: proven, 1: the same file, 2: unknown, null: different.
    final ranks = [
      for (final c in copies)
        if (c.item.globalKey == like.globalKey ||
            SourceEpisodes.matchOnProof(like, own, c.item, c.list) == EpisodeMatch.same)
          0
        else
          switch (SourceEpisodes.match(like, own, c.item, c.list)) {
            EpisodeMatch.same => 1,
            EpisodeMatch.unknown => 2,
            EpisodeMatch.different => null,
          },
    ];
    final kept = <int>{};
    for (final rank in [0, 1, if (!proven) 2]) {
      for (final (i, copy) in copies.indexed) {
        if (ranks[i] != rank) continue;
        final fits = kept.every(
          (k) => SourceEpisodes.match(copies[k].item, copies[k].list, copy.item, copy.list) != EpisodeMatch.different,
        );
        if (fits) kept.add(i);
      }
    }
    return [
      for (final (i, copy) in copies.indexed)
        if (kept.contains(i)) copy,
    ];
  }

  MediaItem? _queuedFor(MediaItem current, MediaItem? queued, {required bool forward}) {
    if (queued == null) return null;
    final server = queued.serverId;
    if (server != null && server != current.serverId) return null;
    final from = episodeCoordinateOf(current);
    final to = episodeCoordinateOf(queued);
    // Where a Special falls is the queue's own business.
    if (from == null || to == null || isSpecialSeasonNumber(from.season) || isSpecialSeasonNumber(to.season)) {
      return queued;
    }
    // Plex queues by number, Jellyfin and Emby by air date: either way forward
    // is a real step. The air date compare also breaks a tie on one number.
    final byNumber = _compareNumbers(to, from);
    final byWatchOrder = compareEpisodesByWatchOrder(queued, current);
    final follows = forward ? byNumber > 0 || byWatchOrder > 0 : byNumber < 0 || byWatchOrder < 0;
    return follows ? queued : null;
  }

  /// Season, then episode. Not the air date: two servers can disagree on one.
  static int _compareNumbers(EpisodeCoordinate a, EpisodeCoordinate b) =>
      a.season != b.season ? a.season.compareTo(b.season) : a.episode.compareTo(b.episode);

  static int _compareEpisodes(MediaItem a, MediaItem b) {
    final first = episodeCoordinateOf(a);
    final second = episodeCoordinateOf(b);
    return first == null || second == null ? compareEpisodesByWatchOrder(a, b) : _compareNumbers(first, second);
  }

  /// Whether [key], a queue's context, is this series on one of its sources.
  /// Series ids differ per server, so the id of the playing item says nothing.
  bool isSeriesKey(String key) => sources.any((s) => seriesIdOf(s) == key);

  /// The episode this series continues at across its sources, given the one
  /// the page's own source reports. A source further along wins: watching on
  /// one server moves the series on all of them. An episode in progress on the
  /// page's own source stays, the viewer may be rewatching, unless another
  /// source proves it is newer. Returns the page's own copy when it has one,
  /// so the page keeps talking about its own source.
  Future<MediaItem?> onDeckAcross(MediaItem? onDeck) async {
    final lists = await _episodeLists(await _sourcesFor(null), like: routeContext.pageSourceKey, item: onDeck);
    if (lists.isEmpty) return onDeck;

    final byCoordinate = <EpisodeCoordinate, Map<String, MediaItem>>{};
    final page = lists[routeContext.pageSourceKey] ?? (onDeck == null ? lists.values.first : SourceEpisodes([onDeck]));
    for (final episode in _inOneOrder(page, lists.values)) {
      (byCoordinate[episodeCoordinateOf(episode)!] ??= {})[episode.globalKey] = gate.freshen(episode);
    }
    final rows = byCoordinate.values.where((copies) => !isSpecialSeasonNumber(copies.values.first.parentIndex)).toList()
      ..sort((a, b) => _compareEpisodes(a.values.first, b.values.first));
    final states = [
      for (final row in rows) selectRepresentativeWatchState({for (final e in row.entries) e.key: _settled(e.value)}),
    ];
    final lastStarted = states.lastIndexWhere((s) => s.hasActiveProgress);
    final lastDone = states.lastIndexWhere((s) => s.isWatched && !s.hasActiveProgress);

    final int acrossAt;
    final int provenAt;
    if (lastStarted > lastDone) {
      acrossAt = provenAt = lastStarted;
    } else if (lastDone == -1 || lastDone + 1 >= rows.length) {
      return onDeck;
    } else {
      acrossAt = lastDone + 1;
      provenAt = lastDone;
    }
    final across = rows[acrossAt].values.first;
    if (onDeck != null) {
      if (_compareEpisodes(onDeck, across) >= 0) return onDeck;
      final own = _settled(gate.freshen(onDeck));
      if (own.hasActiveProgress && !_provablyNewer(states[provenAt], own)) {
        return onDeck;
      }
    }
    return lists[routeContext.pageSourceKey]?.at(episodeCoordinateOf(across)!) ?? across;
  }

  /// [item] as finished when less than [nearlyFinishedRemaining] is left: a
  /// position in the credits that the server never marked watched is not a
  /// place to resume, and must not hold the series back on its episode.
  static MediaItem _settled(MediaItem item) {
    final duration = item.durationMs;
    final offset = item.viewOffsetMs;
    if (!item.hasActiveProgress || duration! - offset! >= nearlyFinishedRemaining.inMilliseconds) return item;
    return item.copyWith(viewOffsetMs: 0, viewCount: (item.viewCount ?? 0) < 1 ? 1 : item.viewCount);
  }

  /// Whether [state] happened after [item], by more than two clocks can
  /// disagree on. A missing timestamp proves nothing.
  bool _provablyNewer(UnifiedWatchState state, MediaItem item) {
    final at = state.lastViewedAt;
    final own = item.lastViewedAt;
    return at != null && own != null && at - own > watchStateReliabilityMargin.inSeconds;
  }

  /// [item] on every other source this profile may write to: the targets of a
  /// watch-state write (besluit 3). Never the item itself. A series comes back
  /// as its seasons, and only those both sides hold: marking A's series must
  /// not mark seasons on B that the viewer never saw there. Specials are left
  /// out: two servers number them differently, and a write would hit whichever
  /// episode shares the number.
  ///
  /// [reached] is what the same mark reaches along another way. What
  /// contradicts it is left out, and the copies found here join it.
  Future<List<MediaItem>> copiesOf(MediaItem item, {List<ListedCopy>? reached}) async {
    final group = reached ?? [];
    final targets = await _provenTargets(item);
    final copies = switch (item.kind) {
      MediaKind.movie => [
        for (final s in targets)
          if (s.item.kind == item.kind) s.item,
      ],
      MediaKind.show => await _showCopies(item, targets, group),
      MediaKind.episode => await _episodeCopies(item, targets, group),
      MediaKind.season => await _seasonCopies(item, targets, group),
      _ => const <MediaItem>[],
    };
    return [
      for (final copy in copies)
        if (copy.globalKey != item.globalKey) gate.freshen(copy),
    ];
  }

  Future<List<UnifiedMediaSource>> _provenTargets(MediaItem item) async {
    final writable = sources.where(gate.mayWrite).where(_counts).toList();
    if (identityProven) return writable;
    final own = _ownSource(item);
    if (own == null) return const [];
    final proven = await Future.wait(writable.map((s) => s == own ? Future.value(false) : _proof.sameTitle(own, s)));
    return [
      for (var i = 0; i < writable.length; i++)
        if (proven[i]) writable[i],
    ];
  }

  /// The source [item] came from: itself, or the series it is part of. One
  /// server can hold two series of the title, so the server alone comes last.
  UnifiedMediaSource? _ownSource(MediaItem item) {
    final seriesId = seriesIdOfItem(item);
    final onServer = sources.where((s) => s.serverId.value == item.serverId);
    return onServer.where((s) => s.sourceKey == item.globalKey).firstOrNull ??
        onServer.where((s) => seriesId != null && seriesIdOf(s) == seriesId).firstOrNull ??
        onServer.firstOrNull;
  }

  /// The [targets] that can be read and number their seasons as the source of
  /// [item] and the ones in [reached] do. They join [reached].
  Future<List<UnifiedMediaSource>> _numberedLike(
    MediaItem item,
    List<UnifiedMediaSource> targets,
    List<ListedCopy> reached,
  ) async {
    final own = _ownSource(item);
    if (own == null) return const [];
    final readable = targets.where((s) => s != own && gate.mayRead(s)).toList();
    final alike = await Future.wait(readable.map((s) => _proof.numberedAlike(own, s, index)));
    final kept = <UnifiedMediaSource>[];
    for (final (i, source) in readable.indexed) {
      if (!(alike[i] ?? false)) continue;
      // Also like the ones before it: [own] can be a list without any dates.
      final list = index.loaded(source);
      if (list == null || !reached.fitsNumbering(source.item, list)) continue;
      reached.pick(source.item, list);
      kept.add(source);
    }
    return kept;
  }

  Future<List<MediaItem>> _showCopies(
    MediaItem show,
    List<UnifiedMediaSource> targets,
    List<ListedCopy> reached,
  ) async {
    final alike = await _numberedLike(show, targets.where((s) => s.item.isShow).toList(), reached);
    final own = _ownSource(show);
    final found = await Future.wait(
      alike.map(
        (s) async => [
          for (final season in await seasonsInCommon(show, s.item, clientFor: gate.clientFor))
            ..._sharedPartOf(season, own, s, reached),
        ],
      ),
    );
    return [for (final part in found) ...part];
  }

  Future<List<MediaItem>> _episodeCopies(
    MediaItem item,
    List<UnifiedMediaSource> targets,
    List<ListedCopy> reached,
  ) async {
    final coordinate = episodeCoordinateOf(item);
    if (coordinate == null || isSpecialSeasonNumber(coordinate.season)) return const [];
    Future<SourceEpisodes?> listOf(UnifiedMediaSource source) async =>
        gate.mayRead(source) ? _read(source) : index.loaded(source);
    final own = _ownSource(item);
    final ownList = own == null ? Future<SourceEpisodes?>.value() : listOf(own);
    final found = await Future.wait(
      targets.map((source) async {
        final direct = episodeCoordinateOf(source.item) == coordinate ? source.item : null;
        final list = await listOf(source);
        final mine = await ownList ?? SourceEpisodes([item]);
        if (list != null && !list.numberedLike(mine)) return null;
        final copy = list?.at(coordinate) ?? direct;
        return copy == null ? null : (item: copy, list: list);
      }),
    );
    final mine = await ownList;
    final fitting = [...found.nonNulls.where((c) => reached.fitsEpisode(c.item, c.list))];
    final copies = _coherent(item, mine, fitting);
    for (final copy in copies) {
      if (copy.item.globalKey != item.globalKey) reached.pick(copy.item, copy.list);
    }
    return [for (final copy in copies) copy.item];
  }

  List<MediaItem> _sharedPartOf(
    MediaItem season,
    UnifiedMediaSource? own,
    UnifiedMediaSource source,
    List<ListedCopy> reached,
  ) => sharedPartOfSeason(
    season,
    own == null ? null : index.loaded(own),
    index.loaded(source),
    others: reached.before(source.item),
  );

  Future<List<MediaItem>> _seasonCopies(
    MediaItem item,
    List<UnifiedMediaSource> targets,
    List<ListedCopy> reached,
  ) async {
    final number = item.index;
    if (number == null || isSpecialSeasonNumber(number)) return const [];
    final own = _ownSource(item);
    final alike = await _numberedLike(item, targets, reached);
    final found = await Future.wait(
      alike.map((source) async {
        final seriesId = seriesIdOf(source);
        if (seriesId == null) return const <MediaItem>[];
        try {
          final seasons = await gate.clientFor(source.serverId)?.fetchChildren(seriesId);
          final match = seasons?.where((s) => s.isSeason && s.index == number).firstOrNull;
          if (match == null) return const <MediaItem>[];
          return _sharedPartOf(match.copyWith(serverId: source.serverId.value), own, source, reached);
        } catch (e) {
          appLogger.d('Seasons of ${source.sourceKey} could not be read', error: e);
          return const <MediaItem>[];
        }
      }),
    );
    return [for (final part in found) ...part];
  }

  Future<SourceEpisodes?> _read(UnifiedMediaSource source) {
    final client = gate.clientFor(source.serverId);
    return client == null ? Future.value(index.loaded(source)) : index.of(source, client);
  }

  Future<bool> _restricted() async {
    try {
      return await gate.isRestrictedProfile();
    } catch (e) {
      appLogger.w('Could not read the profile restriction; treating it as restricted', error: e);
      return true;
    }
  }

  /// The sources a play may use, chosen source first. A children's profile
  /// keeps to the chosen source, the page's source and the server of
  /// [requested]: a third server may hold what those hide from this profile.
  Future<List<UnifiedMediaSource>> _sourcesFor(MediaItem? requested) async {
    final restricted = await _restricted();
    final own = requested == null ? null : _ownSource(requested);
    return sources.where(gate.mayRead).where((s) => s == own || _counts(s)).where((s) {
      if (!restricted) return true;
      return s.sourceKey == chosenSourceKey ||
          s.sourceKey == routeContext.pageSourceKey ||
          s.serverId.value == requested?.serverId;
    }).toList();
  }

  /// The lists of [allowed], keyed by source. A source other than the chosen
  /// one gets [secondaryWait]: the play must not stand still on a server it may
  /// not even need. Its list keeps loading for the next read.
  ///
  /// With [like] only the lists that number their episodes as that source does,
  /// or as [item] alone when that source has no list: on any other list the number of
  /// an episode names a different one.
  Future<Map<String, SourceEpisodes>> _episodeLists(
    List<UnifiedMediaSource> allowed, {
    String? like,
    MediaItem? item,
  }) async {
    final read = await Future.wait(
      allowed.map((source) {
        final list = _read(source);
        return source.sourceKey == chosenSourceKey
            ? list
            : list.timeout(secondaryWait, onTimeout: () => index.loaded(source));
      }),
    );
    final hidden = gate.hiddenLibraryKeys();
    final lists = <String, SourceEpisodes>{};
    for (var i = 0; i < allowed.length; i++) {
      final list = read[i];
      if (list == null) continue;
      final source = allowed[i];
      final visible = visibleMatchesFromServer(list.all.toList(), source.serverId, hidden);
      lists[source.sourceKey] = visible.length == list.all.length ? list : SourceEpisodes(visible);
    }
    if (like == null) return lists;
    final kept = [
      ?lists[like] ?? (item == null ? null : SourceEpisodes([item])),
    ];
    lists.removeWhere((_, list) {
      if (kept.contains(list)) return false;
      if (!kept.every(list.numberedLike)) return true;
      kept.add(list);
      return false;
    });
    return lists;
  }

  bool _mayPlayFrom(MediaItem item) => sources.where((s) => s.serverId.value == item.serverId).any(gate.mayRead);

  /// The copies of [like] at [coordinate] in fallback order, keyed by their own
  /// key. The item of an episode group out of Verder kijken counts when its
  /// list did not answer. A row that is another episode is no copy, and a
  /// Special only is one on proof: servers number those differently.
  Map<String, MediaItem> _copiesAt(
    EpisodeCoordinate coordinate,
    List<UnifiedMediaSource> allowed,
    Map<String, SourceEpisodes> lists,
    MediaItem like,
  ) {
    final found = <ListedCopy>[];
    for (final source in allowed) {
      final direct = episodeCoordinateOf(source.item) == coordinate ? source.item : null;
      final list = lists[source.sourceKey];
      final copy = list?.at(coordinate) ?? direct;
      if (copy != null) found.add((item: copy, list: list));
    }
    final own = lists[_ownSource(like)?.sourceKey];
    final copies = {
      for (final copy in _coherent(like, own, found, proven: isSpecialSeasonNumber(coordinate.season)))
        copy.item.globalKey: gate.freshen(copy.item),
    };
    return copies;
  }

  Duration? _carried(Map<String, MediaItem> copies, MediaItem target) {
    if (copies.length < 2) return null;
    final state = selectRepresentativeWatchState(copies, preferredSourceKey: target.globalKey);
    return resumeCarriedBetween(copies, state, target.globalKey);
  }
}
