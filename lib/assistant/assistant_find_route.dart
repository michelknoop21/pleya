/// find_title's route: model interpretation, then the local plot index and
/// Wikipedia, then Pleya's own identity pipeline, then library and Seerr,
/// and a single web search only when that still leaves doubt. Web answers
/// are cached per profile session; web calls still running when evidence
/// suffices or the deadline hits are aborted on the wire.
library;

import 'dart:async';

import 'package:http/http.dart' as http;

import '../media/ids.dart';
import '../media/media_backend.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../models/seerr/seerr_media.dart';
import '../services/recommendations/library_visibility.dart' show ProfileLibraryFilter;
import '../services/recommendations/title_places.dart' show VisibleTitlesFor;
import '../services/seerr/seerr_client.dart';
import '../services/unified_catalog/home_custom_row_loader.dart';
import '../services/unified_catalog/source_resolver.dart';
import '../services/pleya_server_client.dart';
import '../utils/stored_identity_trust.dart';
import '../utils/app_logger.dart';
import '../utils/external_ids.dart';
import '../utils/global_key_utils.dart';
import '../utils/media_server_http_client.dart' show AbortController;
import 'assistant_find_episodes.dart';
import 'assistant_find_match.dart';
import 'assistant_plot_index.dart';
import 'assistant_tool_context.dart';
import 'assistant_web_lookup.dart';
import 'assistant_web_search.dart';

/// How long find_title waits for its fast sources (library, plot index,
/// Seerr, Wikipedia/Wikidata, web search). A bound for showing results
/// quickly, not for the model: its calls run under
/// `AssistantProviderConfig.providerTimeout`.
const fastSearchDeadline = Duration(seconds: 8);

/// Library matches a subject question ("films about space") returns; the
/// panel shows a few cards and scrolls.
const browseLimit = 20;

class FindResult {
  const FindResult(this.matches, {this.partial = false, this.webSearched = false});
  final List<FindMatch> matches;

  /// A source did not answer before the deadline, or failed.
  final bool partial;
  final bool webSearched;
}

/// What this profile may be told about titles on one server: the libraries that
/// are kept out ([hidden]), and how to find out where a title is ([place]).
typedef AssistantLibraryChoice = ({Set<String> hidden, VisibleTitlesFor? place});

/// The [AssistantLibraryChoice] for [id]. Nothing is hidden without a catalog.
///
/// A library the app has not listed yet, new on the server or the list is still
/// loading, is an ordinary one to a profile that hides nothing here. To one that
/// does it is kept out, and leaving a title out is then no answer.
Future<AssistantLibraryChoice> assistantLibraryChoice(AssistantToolContext ctx, ServerId id) async {
  final catalog = ctx.catalog;
  final loader = catalog?.rowLoader;
  if (loader is! CatalogHomeCustomRowLoader) return (hidden: const <String>{}, place: catalog?.visibleTitles);
  await catalog?.hiddenLibrariesLoaded?.call();
  final libraries = await ctx.libraries(id);
  final chosen = loader.hiddenOn(id);
  final hidden = {
    ...chosen,
    for (final l in libraries)
      if (l.hidden || !loader.isLibraryVisible(id, l.id)) buildGlobalKey(id, l.id),
  };
  final unknown = {
    if (chosen.isNotEmpty)
      for (final l in libraries)
        if (ProfileLibraryFilter.canHoldTitles(l) && !loader.knowsLibrary(id, l.id)) buildGlobalKey(id, l.id),
  }.difference(hidden);
  final place = catalog?.visibleTitles;
  if (unknown.isEmpty || place == null) return (hidden: hidden.union(unknown), place: place);
  return (
    hidden: hidden.union(unknown),
    place: (client, items, hiddenKeys, inLibrary) async {
      final seen = await place(client, items, hiddenKeys, inLibrary);
      // By id: a library may add titles the whole list had no room for.
      final all = {for (final item in seen.items) item.id}.containsAll(items.map((item) => item.id));
      return (items: seen.items, complete: seen.complete && all, answered: seen.answered);
    },
  );
}

/// Runs the route for [q] within [budget] ([fastSearchDeadline]). Never throws; what did not answer
/// in time is left out and flagged as partial. Web calls still in flight when
/// it returns, or when the run is cancelled, are aborted; media-server and
/// Seerr calls, whose clients take no abort, are left to finish unread and
/// their late answers are dropped. No new call starts.
Future<FindResult> findTitles(
  AssistantToolContext ctx,
  FindQuery q, {
  Duration budget = fastSearchDeadline,
  Duration headStart = const Duration(milliseconds: 800),
  AssistantPlotIndexCache? plots,
  AssistantWebCache? webCache,
}) => FindRun(
  ctx,
  q,
  budget,
  plots ?? AssistantPlotIndexCache.shared,
  webCache ?? AssistantWebCache.shared,
).run(headStart);

/// Links [matches] (ids already set) to every visible library copy, and to
/// Seerr's status when they carry none, as find_title does for its own.
Future<void> assistantLinkLibrary(AssistantToolContext ctx, List<FindMatch> matches) {
  final run = FindRun(
    ctx,
    const FindQuery(),
    fastSearchDeadline,
    AssistantPlotIndexCache.shared,
    AssistantWebCache.shared,
  );
  return Future.wait([for (final m in matches) run._link(m)]).whenComplete(run._abort.abort);
}

class FindRun {
  FindRun(this.ctx, this.q, this.budget, this.plots, this.webCache);
  final AssistantToolContext ctx;
  final FindQuery q;
  final Duration budget;
  final AssistantPlotIndexCache plots;
  final AssistantWebCache webCache;
  final _clock = Stopwatch()..start();

  /// Fires when the run ends, its deadline passes or it is cancelled: every
  /// web call of the run listens to it.
  final _abort = AbortController();

  /// External ids already fetched, per library copy, for the identity resolver.
  final _knownIds = <String, ExternalIds>{};
  final matches = <FindMatch>[];
  var partial = false;
  var _webSearched = false;

  /// The model asked for a subject to browse ("films about space"), not one
  /// title to identify. More library hits, no web guesswork, and only
  /// mainstream suggestions outside the library.
  late final _browse = q.subject;

  /// Matches whose Seerr title is not popular American or Dutch
  /// ([SeerrMedia.mainstream]) in a subject question: no card unless the
  /// library has them.
  final _foreign = <FindMatch>{};

  /// Matches Seerr was searched for and did not know.
  final _seerrUnknown = <FindMatch>{};

  SeerrClient? get seerr => ctx.requests?.client();
  Duration get _left => budget - _clock.elapsed;
  bool get sufficient => matches.any((m) => m.rank == 2);

  /// The route is over (returned, out of time or cancelled): no new call
  /// starts and a late answer writes nothing into [matches].
  bool get settled => _abort.isAborted || _left <= Duration.zero || ctx.cancelled;

  /// [call] bounded by what is left of the deadline; null on any failure.
  Future<T?> attempt<T>(Future<T> Function() call) async {
    if (settled) {
      partial = true;
      return null;
    }
    try {
      // A cancel or the end of the run releases the wait at once.
      final result = await Future.any<T?>([call(), _abort.trigger.then<T?>((_) => null)]).timeout(_left);
      return settled ? null : result;
    } on http.RequestAbortedException {
      // Cancelled on purpose: enough evidence already, or the run is over.
      return null;
    } catch (e) {
      if (e is TimeoutException) _abort.abort();
      partial = true;
      appLogger.w('Assistant: find_title source failed', error: e.runtimeType);
      return null;
    }
  }

  /// The libraries Home would show this profile: visible servers, hidden
  /// libraries out. Without the catalog wiring the library side stays off
  /// rather than guessing which libraries are hidden.
  late final List<AssistantPlotSource> libraries = switch (ctx.catalog?.rowLoader) {
    final CatalogHomeCustomRowLoader loader => [
      for (final kind in const [MediaKind.movie, MediaKind.show])
        for (final l in loader.librariesFor(kind))
          if (ctx.userClient(l.serverId) case final client?) (client: client, libraryId: l.libraryId, kind: kind),
    ],
    _ => const [],
  };

  Future<FindResult> run(Duration headStart) async {
    // The ask's cancel ends the route at once, web calls included.
    unawaited(ctx.cancel?.trigger.then((_) => _abort.abort()));
    try {
      return await _run(headStart);
    } finally {
      _abort.abort();
    }
  }

  Future<FindResult> _run(Duration headStart) async {
    final series = q.series;
    final showKind = q.wantsEpisode ? MediaKind.show : q.kind;
    for (final c in q.candidates) {
      if (c.kind == MediaKind.episode && series != null) continue;
      addMatch(matches, FindMatch(c.title, year: c.year, kind: c.kind ?? showKind, sources: [FindSource.model]));
    }
    if (series != null) addMatch(matches, FindMatch(series, kind: MediaKind.show, sources: [FindSource.model]));

    // Wave 1: the own synopsis first, with a short head start; Wikipedia
    // only joins when that does not already settle it.
    final local = attempt(_local);
    await Future.any([local, Future<void>.delayed(headStart)]);
    final wikiAbort = _child();
    Future<void>? wiki;
    if (!sufficient) wiki = attempt(() => _wikipedia(wikiAbort));
    await local;
    if (sufficient) {
      wikiAbort.abort();
    } else {
      wiki ??= attempt(() => _wikipedia(wikiAbort));
    }
    await wiki;

    // Wave 2: ids through the existing pipeline, then library and Seerr.
    await _resolve(matches.toList());
    if (!sufficient && !_browse && !q.wantsEpisode) await _webFallback();
    if (q.wantsEpisode) await findEpisode(this);

    _abort.abort();
    // Outside the library only what can be requested: a web page that named
    // nothing Seerr knows, or a subject suggestion outside the mainstream, is
    // no card. Without an answer from Seerr the web page stays.
    matches.removeWhere(
      (m) =>
          m.library.isEmpty &&
          (_foreign.contains(m) ||
              (m.seerr == null && _seerrUnknown.contains(m) && m.sources.every((s) => s == FindSource.web))),
    );
    matches.sort((a, b) {
      final byRank = b.rank.compareTo(a.rank);
      if (byRank != 0) return byRank;
      final byEpisode = (b.kind == MediaKind.episode ? 1 : 0).compareTo(a.kind == MediaKind.episode ? 1 : 0);
      if (byEpisode != 0) return byEpisode;
      final byLibrary = (b.library.isNotEmpty ? 1 : 0).compareTo(a.library.isNotEmpty ? 1 : 0);
      return byLibrary != 0 ? byLibrary : b.plotScore.compareTo(a.plotScore);
    });
    return FindResult(matches.take(_browse ? browseLimit : 8).toList(), partial: partial, webSearched: _webSearched);
  }

  Future<void> _local() async {
    if (libraries.isEmpty) return;
    final index = await plots.indexFor(libraries, stop: () => ctx.cancelled);
    if (settled) return;
    final kind = q.wantsEpisode ? MediaKind.show : q.kind;
    // Filtered before the cut, so title-only hits cannot crowd out the rest.
    final hits = index
        .search(q.variants, titles: [for (final c in q.candidates) c.title], limit: index.length, kind: kind)
        .where((h) => _aboutIt(h.doc, index))
        .take(browseLimit)
        .toList();
    appLogger.d(
      'Assistant: find_title ${q.variants.length} variants ${q.variants}, ${q.candidates.length} candidates, '
      '${hits.length} plot hits',
    );
    if (hits.isEmpty) return;
    final lead = hits.length == 1 || hits[0].score >= 2 * hits[1].score;
    // Precision comes from [_aboutIt]; a subject keeps a long list down to an
    // eighth of the best score, one title to identify the top five down to half.
    // ponytail: fixed ratios; a short plot about the subject ("Life") scores
    // about a fifth of the best one, so a quarter already lost real hits.
    final floor = hits.first.score / (_browse ? 8 : 2);
    for (final (i, hit) in hits.take(_browse ? browseLimit : 5).indexed) {
      if (hit.score < floor) break;
      final item = hit.doc.item;
      final m = FindMatch(item.title ?? '', year: item.year, kind: item.kind, sources: [FindSource.libraryPlot])
        ..titles.addAll([?item.originalTitle])
        ..snippet = item.summary ?? ''
        ..plotScore = hit.score
        ..plotLead = i == 0 && lead;
      addMatch(matches, m..addLibrary([_stamp(item, hit.doc.serverId)]));
    }
  }

  /// A title word alone says nothing about what a film is about: "space"
  /// must not bring up Space Jam or Safe Space. A hit counts when a
  /// candidate names it, or when its plot, genres or cast share two search
  /// words, or one word of the first two variants: the subject itself, once
  /// per language ("space", "ruimte"). One loose word from a later phrase is
  /// not enough: "mission" from "space mission" is in every Mission:
  /// Impossible plot. Unless that word is rare in a library of some size
  /// ("spacecraft" in a handful of plots out of hundreds).
  /// ponytail: a fixed 1% share, from 200 titles up; tune it per
  /// library size if real libraries show it too loose or too strict.
  bool _aboutIt(AssistantPlotDoc doc, AssistantPlotIndex index) {
    final item = doc.item;
    final named = {for (final c in q.candidates) titleKey(c.title)}..remove('');
    if (named.contains(titleKey(item.title)) || named.contains(titleKey(item.originalTitle))) return true;
    final words = {for (final v in q.variants) ...plotTokens(v)};
    final subject = {for (final v in q.variants.take(2)) ...plotTokens(v)};
    final about = [item.summary, ...?item.genres, for (final r in (item.roles ?? const []).take(5)) r.tag];
    final shared = plotTokens(about.join(' ')).toSet().intersection(words);
    bool rare(String word) => index.length >= 200 && index.docsWith(word) * 100 <= index.length;
    // One subject word is enough to browse a topic, never to name one film.
    return shared.length >= 2 || shared.any((w) => (_browse && subject.contains(w)) || rare(w));
  }

  /// An abort that also fires with the run's own.
  AbortController _child() {
    final child = AbortController();
    _abort.trigger.then((_) => child.abort());
    return child;
  }

  String get _profile => ctx.catalog?.activeProfileId() ?? '';

  /// Wikipedia search on [lang], from the session cache when asked before.
  Future<List<WikiHit>> wikipedia(String query, String lang, [AbortController? abort]) => webCache.get(
    _profile,
    'wikipedia:$lang',
    query,
    () => ctx.web!.wikipedia(query, lang: lang, abort: abort ?? _abort),
  );

  /// The one real web search of the question; null once it was spent, when
  /// there is none, or when it failed.
  Future<List<WebSearchHit>?> searchWebOnce(String query) async {
    final search = ctx.web?.search;
    if (search == null || _webSearched || query.isEmpty || settled) return null;
    _webSearched = true;
    return attempt(
      () => webCache.get(_profile, 'web', query, () => search.search(query, maxResults: 5, abort: _abort)),
    );
  }

  Future<void> _wikipedia(AbortController abort) async {
    final web = ctx.web;
    if (web == null || q.variants.isEmpty) return;
    final searches = [
      for (final (i, lang) in web.languages.indexed)
        if (i < q.variants.length) wikipedia(q.variants[i], lang, abort),
    ];
    final found = await Future.wait(searches);
    if (settled) return;
    for (final hits in found) {
      for (final hit in hits.take(3)) {
        if (hit.kind == MediaKind.episode) continue;
        if (q.kind != null && !q.wantsEpisode && hit.kind != null && hit.kind != q.kind) continue;
        final m = FindMatch(hit.title, year: hit.year, kind: hit.kind, sources: [FindSource.wikipedia])
          ..qid = hit.qid
          ..snippet = hit.description;
        // An untyped page only counts when it names a title already in play.
        if (hit.kind == null && !matches.any((e) => e.namesSameTitle(m))) continue;
        addMatch(matches, m);
      }
    }
  }

  /// Library ids first, Seerr's search next, Wikidata only for what still
  /// has none; then every library copy and Seerr's status.
  Future<void> _resolve(List<FindMatch> todo) async {
    await Future.wait([
      for (final m in todo)
        if (m.library.isNotEmpty &&
            (!m.ids.hasAny || m.library.any((item) => item.backend == MediaBackend.pleyaServer)))
          attempt(() async {
            final item = m.library.first;
            final client = ctx.userClient(ServerId(item.serverId!));
            final isPleya = item.backend == MediaBackend.pleyaServer || client is PleyaServerClient;
            final mode = client is PleyaServerClient ? client.externalIdentitySource : null;
            final ids = isPleya && !(client is PleyaServerClient && client.usesLegacyExternalIdentity)
                ? await pleyaAppliedTitleIds(
                    item,
                    client is PleyaServerClient ? client : null,
                    identityItem: m.identityItem,
                  )
                : client == null
                ? null
                : await client.fetchExternalIds(item.id);
            if (settled ||
                !identical(ctx.userClient(ServerId(item.serverId!)), client) ||
                (client is PleyaServerClient && client.externalIdentitySource != mode)) {
              partial = true;
              m.libraryLookupIncomplete = true;
              return;
            }
            if (ids == null) return;
            _knownIds[item.globalKey] = ids;
            if (!m.externalIds.hasAny && m.seerr == null) m.ids = ids;
            if (isPleya && !ids.hasAny) {
              partial = true;
              m.libraryLookupIncomplete = true;
            }
          }),
    ]);
    final client = seerr;
    if (client != null) {
      await Future.wait([
        for (final m in todo)
          if (m.ids.tmdb == null) attempt(() async => _pickSeerr(m, (await client.search(m.title)).items)),
      ]);
    }
    final bridge = [
      for (final m in todo)
        if (!m.ids.hasAny && m.qid != null) m,
    ];
    final web = ctx.web;
    if (bridge.isNotEmpty && web != null) {
      final qids = [for (final m in bridge) m.qid!]..sort();
      final ids = await attempt(
        () => webCache.get(_profile, 'wikidata', qids.join(' '), () => web.wikidataIds(qids, abort: _abort)),
      );
      for (final m in bridge) {
        if (ids?[m.qid] case final found?) {
          m.ids = found;
          m.externalIds = found;
        }
      }
    }
    attachLooseMatches(matches);
    final live = [
      for (final m in todo)
        if (matches.contains(m)) m,
    ];
    await Future.wait([for (final m in live) _link(m)]);
    await groupLibraryMatches(
      matches,
      (serverId, targetId) async {
        final client = ctx.userClient(ServerId(serverId));
        // A disappeared client still belongs to the concrete library item.
        // Null must not turn a Pleya legacy claim into another backend's cache.
        final isPleyaItem =
            client is PleyaServerClient ||
            matches.any(
              (match) => match.library.any(
                (item) => item.serverId == serverId && item.id == targetId && item.backend == MediaBackend.pleyaServer,
              ),
            );
        final canReuseBareIds = !isPleyaItem || (client is PleyaServerClient && client.usesLegacyExternalIdentity);
        if (canReuseBareIds && _knownIds[buildGlobalKey(ServerId(serverId), targetId)] != null) {
          return _knownIds[buildGlobalKey(ServerId(serverId), targetId)]!;
        }
        if (client == null || settled) throw StateError('no lookup');
        return client.fetchExternalIds(targetId).timeout(_left);
      },
      trustStoredIdentity: (item) =>
          canTrustStoredIdentity(item, item.serverId == null ? null : ctx.userClient(ServerId(item.serverId!))),
    );
    attachLooseMatches(matches);
  }

  void _pickSeerr(FindMatch m, List<SeerrMedia> found) {
    if (settled) return;
    bool fits(SeerrMedia s) =>
        (m.kind == null || (m.kind == MediaKind.movie) == s.isMovie) &&
        (m.year == null || s.year == null || (int.parse(s.year!) - m.year!).abs() <= 1);
    final keys = {for (final t in m.titles) titleKey(t)};
    final pick =
        found.where((s) => fits(s) && keys.contains(titleKey(s.title))).firstOrNull ??
        (m.year == null ? null : found.where((s) => fits(s) && s.year == '${m.year}').firstOrNull);
    if (pick == null) {
      _seerrUnknown.add(m);
      return;
    }
    // The ids still help find a library copy; the request card needs _keep.
    if (_keep(m, pick)) m.seerr = pick;
    m
      ..ids = ExternalIds(tmdb: pick.tmdbId, imdb: m.ids.imdb, tvdb: m.ids.tvdb)
      ..externalIds = ExternalIds(tmdb: pick.tmdbId)
      ..kind ??= pick.isMovie ? MediaKind.movie : MediaKind.show
      ..year ??= int.tryParse(pick.year ?? '')
      ..sources.add(FindSource.seerr);
    if (m.snippet.isEmpty) m.snippet = pick.overview ?? '';
  }

  /// Every visible copy through findAllByIdentity, and Seerr's own status
  /// for the title, side by side.
  Future<void> _link(FindMatch m) async {
    final kind = m.kind;
    final identity = m.identity;
    final servers = {for (final l in libraries) l.client.serverId: l.client};
    final client = seerr;
    final tmdb = m.ids.tmdb;
    await Future.wait([
      if (ctx.catalog?.rowLoader case final CatalogHomeCustomRowLoader loader)
        attempt(() async {
          await ctx.catalog?.hiddenLibrariesLoaded?.call();
          if (ctx.userServers.any(loader.hidesUnlisted)) m.libraryLookupIncomplete = true;
        }),
      if (servers.isNotEmpty && kind != MediaKind.episode)
        attempt(() async {
          final choices = {for (final id in servers.keys) id: await assistantLibraryChoice(ctx, id)};
          return fanOutFindAllByIdentity(
            servers: [
              for (final MapEntry(:key, :value) in servers.entries)
                if (isIdentityEligibleBackend(value.backend)) (serverId: key, client: value, online: true),
            ],
            identity: identity,
            maxConcurrent: 3,
            hiddenLibraryKeys: {for (final choice in choices.values) ...choice.hidden},
            visibleTitles: ctx.catalog?.visibleTitles == null
                ? null
                : (client, items, hidden, inLibrary) =>
                      choices[client.serverId]!.place!(client, items, hidden, inLibrary),
            onBatch: (batch) {
              if (settled) return true;
              for (final r in batch) {
                if (!r.ok || !identical(ctx.userClient(r.serverId), servers[r.serverId])) {
                  partial = true;
                  m.libraryLookupIncomplete = true;
                  continue;
                }
                m.addLibrary([for (final item in r.matches) _stamp(item, r.serverId.value)]);
              }
              return false;
            },
          );
        }),
      if (client != null && m.seerr == null && !_foreign.contains(m) && tmdb != null && kind != null)
        attempt(() async {
          final movie = kind == MediaKind.movie;
          final detail = movie ? await client.getMovie(tmdb) : await client.getTv(tmdb);
          if (detail.isEmpty || settled) return;
          final media = SeerrMedia.fromDetail(detail, mediaType: movie ? 'movie' : 'tv');
          if (_keep(m, media)) m.seerr = media;
        }),
    ]);
  }

  /// One real web search for the whole question, only when the cheap
  /// sources left it open.
  Future<void> _webFallback() async {
    final hits = await searchWebOnce(q.variants.firstOrNull ?? '');
    if (hits == null) return;
    final fresh = <FindMatch>[];
    for (final hit in hits) {
      final text = foldText('${hit.title} ${hit.snippet}');
      for (final m in matches) {
        if (m.titles.any((t) => titleKey(t).length > 2 && text.contains(foldText(t)))) m.sources.add(FindSource.web);
      }
      // A news or company page ("Liftoff! NASA's SpaceX Crew-13 ...") names
      // no film: only a film page, a title with its year or a film site.
      if (!looksLikeFilmPage(hit)) continue;
      final parsed = webTitle(hit.title);
      if (parsed.title.isEmpty || parsed.title.length > 80 || fresh.length >= 3) continue;
      final m = FindMatch(parsed.title, year: parsed.year, kind: q.kind, sources: [FindSource.web])
        ..snippet = hit.snippet;
      if (!matches.any((e) => e.namesSameTitle(m))) fresh.add(addMatch(matches, m));
    }
    if (fresh.isNotEmpty) await _resolve(fresh);
  }

  /// Library titles and a title the user identifies are never filtered; for a
  /// subject, outside the library only popular American and Dutch titles are
  /// suggested, and a match without one is marked for removal.
  bool _keep(FindMatch m, SeerrMedia s) {
    if (!_browse || m.library.isNotEmpty || s.mainstream) return true;
    _foreign.add(m);
    return false;
  }

  MediaItem _stamp(MediaItem item, String serverId) =>
      item.serverId == serverId ? item : item.copyWith(serverId: serverId);
}
