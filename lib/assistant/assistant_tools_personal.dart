part of 'assistant_tools.dart';

// The asker's own watching: "a tip for me", "what did I watch". watch_stats
// covers everyone on the servers under their server account names, which need
// not match the profile; this reads the profile's own log (DEC-132) plus
// linked Tautulli history, restricted to its proven Plex account id.

/// Wired in by the UI layer from the profile session. Each function answers
/// for the active profile only and empty when personalization is off.
class AssistantPersonalServices {
  const AssistantPersonalServices({
    required this.userName,
    required this.recent,
    required this.everSeen,
    this.everSeenIdentities = _noIdentities,
    this.everCompleted,
    this.everCompletedIdentities,
    this.seenIncludesTrakt = _never,
    this.seenTraktUnavailable = _never,
    required this.taste,
    required this.picks,
    required this.libraryFilter,
  });

  /// The profile's display name, for the system prompt.
  final String userName;

  /// Newest titles this profile watched, newest first.
  final Future<List<RecommendationSeed>> Function() recent;

  /// Global keys of every title in this profile's log, not just the newest few
  /// of [recent]: a title seen months ago is still seen. The log keeps a year.
  final Future<Set<String>> Function() everSeen;

  /// The same titles with the identity written next to them, so a copy on
  /// another server, or of a server that is gone, still counts as seen.
  final Future<List<WatchedIdentity>> Function() everSeenIdentities;

  /// The same, finished plays only: a film stopped half-way is in [everSeen]
  /// (it is a taste signal) but is not "watched". Null falls back to [everSeen].
  final Future<Set<String>> Function()? everCompleted;
  final Future<List<WatchedIdentity>> Function()? everCompletedIdentities;

  /// Whether "seen" counted titles the asker watched on Trakt in this ask.
  final bool Function() seenIncludesTrakt;

  /// Trakt is linked but could not be read, so "seen" did not count it.
  final bool Function() seenTraktUnavailable;
  final Future<AffinityVector> Function() taste;

  /// Home's personal rows, built from [clients].
  final Future<List<MediaHub>> Function(List<MediaServerClient> clients) picks;

  /// Which titles of these servers the profile may see.
  final Future<ProfileLibraryFilter> Function(List<MediaServerClient> clients) libraryFilter;
}

Future<List<WatchedIdentity>> _noIdentities() async => const [];

bool _never() => false;

const _recentShown = 8;
const _picksShown = 12;
const _picksShownConstrained = 6;

final List<AssistantTool> _personalTools = [
  AssistantTool(
    name: 'my_watching',
    description:
        'The user\'s own watching on this Pleya profile, for anything about "I", "me" or "my": what they watched '
        'lately (only the newest titles of the last weeks, see watched_recently_window_days; never say it is all they watched), what they like (genres, actors, directors) and Pleya\'s personal picks for them from their own '
        'libraries, each with the row it comes from ("Because you watched ..."). Use it for a tip for the user or '
        'a question about their history. watch_stats is everyone on the servers under server account names. '
        'Also reads linked Tautulli history for the proven Plex account in server_history. Prefer that source '
        'for the requested period; the local list alone never proves nothing was watched. Report unavailable, '
        'disabled, unsupported_filter or partial sources. For account_unknown ask the user to select/link their Plex account '
        'in Pleya; never guess from names '
        'or substitute household history. Empty local lists can also mean personalization is off. picks are a few tips, not the unwatched titles of the library and not a count of them: for those use search_catalog with unwatched. Pass kind when the '
        'user asks for films or for series only, and exclude_kids when they want kids titles left out (a shared '
        'account); the lists and the cards then hold only what fits.',
    risk: AssistantToolRisk.read,
    properties: const {
      'days': {'type': 'integer', 'minimum': 1, 'maximum': 31},
      'kind': {
        'type': 'string',
        'enum': ['movie', 'show'],
      },
      'exclude_kids': {'type': 'boolean'},
    },
    needsServer: false,
    serves: (ctx, _) => ctx.personal != null,
    run: (ctx, _, args) async {
      final personal = ctx.personal ?? (throw const AssistantToolError('personal_unavailable'));
      // The run's constraints (from the prompt) widened by what the model passed.
      final c = ctx.recommend = ctx.recommend.merge(
        AssistantRecommendConstraints(
          kind: switch (args['kind']) {
            'movie' => MediaKind.movie,
            'show' => MediaKind.show,
            _ => null,
          },
          excludeKids: args['exclude_kids'] == true,
        ),
      );
      final clients = {for (final id in ctx.userServers) id: ?ctx.userClient(id)};
      final (seeds, everSeen, identities, taste, hubs) = await (
        personal.recent(),
        personal.everSeen(),
        personal.everSeenIdentities(),
        personal.taste(),
        personal.picks(clients.values.toList()),
      ).wait;

      // What this profile may see of the servers its history names.
      final filter = await personal.libraryFilter(clients.values.toList());
      final watched = await Future.wait([
        for (final seed in seeds.take(_recentShown))
          if (parseGlobalKey(seed.globalKey) case final key? when clients[key.serverId] != null)
            clients[key.serverId]!
                .fetchItem(key.ratingKey)
                .then<({Map<String, Object?> title, bool shown})?>(
                  (item) => item?.title == null || (c.excludeKids && AssistantRecommendConstraints.isKids(item!))
                      ? null
                      : (
                          title: {
                            'title': clipText(
                              item!.kind == MediaKind.episode ? item.grandparentTitle ?? item.title : item.title,
                            ),
                            'kind': (item.kind.isShowRelated ? MediaKind.show : item.kind).name,
                            if (item.year != null && item.kind != MediaKind.episode) 'year': item.year,
                            'finished': seed.completed,
                          },
                          shown: filter.admits(item),
                        ),
                )
                .catchError((Object _) => null),
      ]);

      final watchedList = [
        for (final w in watched.nonNulls)
          if (w.shown) w.title,
      ];
      final serverHistory = await _myTautulliHistory(ctx, args, c, filter);
      // Another server's copy of a watched title is as seen as this one.
      // A watched episode without a series key carries no year, and no year
      // matches any: the kind tells the series from a film of the same name.
      // Not only the shown ones: watched is watched, wherever it was.
      final seenTitles = {
        for (final (title: w, shown: _) in watched.nonNulls)
          (assistantTitleKey(w['title'] as String), w['year'] as int?, w['kind'] as String),
      };
      final log = _SeenLog(everSeen, identities);
      bool seenBefore(MediaItem item) =>
          _dropSeenItem(ctx, log, item) ||
          c.excludeWatched &&
              (log.logged(item) ||
                  seenTitles.any(
                    (s) =>
                        s.$1 == assistantTitleKey(item.title ?? '') &&
                        (s.$3 == MediaKind.show.name) == item.kind.isShowRelated &&
                        (s.$2 == null || item.year == null || s.$2 == item.year),
                  ));
      final limit = c.active ? _picksShownConstrained : _picksShown;
      final picks = <MediaItem>[];
      final rows = <Map<String, Object?>>[];
      final seen = <String>{};
      // The same title from two servers is one tip, not two cards.
      final seenTitle = <(String, int?, bool)>{};
      for (final hub in hubs) {
        final titles = <Map<String, Object?>>[];
        for (final item in hub.items) {
          final serverId = item.serverId;
          if (serverId == null || picks.length >= limit || !c.admitsSuggestion(item) || seenBefore(item)) continue;
          if (!seen.add(item.globalKey)) continue;
          final titleKey = assistantTitleKey(item.title ?? '');
          // Two year-less titles of one name need not be one film.
          if (titleKey.isNotEmpty &&
              item.year != null &&
              !seenTitle.add((titleKey, item.year, item.kind.isShowRelated))) {
            continue;
          }
          ctx.showItem(ServerId(serverId), item.id);
          picks.add(item);
          titles.add({
            'item_id': item.id,
            'server_id': serverId,
            'title': clipText(item.title),
            if (item.year != null) 'year': item.year,
            'kind': item.kind.name,
          });
        }
        if (titles.isNotEmpty) rows.add({'row': clipText(hub.title), 'titles': titles});
      }

      // ponytail: the affinity vector itself still counts kids titles; a vector
      // without them only if this falls short in practice.
      List<String> likes(String dim, int limit) => taste
          .topFeatures(dim, threshold: 0.3, limit: limit + assistantKidsTasteGenres.length)
          .where((f) => !(c.excludeKids && dim == 'genre' && assistantKidsTasteGenres.contains(f.toLowerCase())))
          .take(limit)
          .toList();
      return AssistantToolResult({
        'watched_recently': watchedList,
        // The list is the newest few of the last weeks, not the whole history: say so.
        'watched_recently_window_days': kSeedWindow.inDays,
        if (personal.seenIncludesTrakt()) 'seen_includes_trakt': true,
        if (personal.seenTraktUnavailable()) 'seen_trakt_unavailable': true,
        'server_history': serverHistory,
        'likes': {'genres': likes('genre', 4), 'actors': likes('actor', 3), 'directors': likes('director', 2)},
        'picks': rows,
      }, display: picks.isEmpty ? null : AssistantMediaGrid([for (final item in picks) (item: item, group: null)]));
    },
  ),
];

/// The paired admin source stays behind its existing rights gate. Account ids,
/// never display names, decide which rows may leave the tool.
Future<List<Map<String, Object?>>> _myTautulliHistory(
  AssistantToolContext ctx,
  Map<String, Object?> args,
  AssistantRecommendConstraints constraints,
  ProfileLibraryFilter filter,
) async {
  final days = (args['days'] is num ? (args['days'] as num).toInt() : kSeedWindow.inDays).clamp(1, 31);
  return Future.wait([
    for (final id in ctx.userServers)
      if (ctx.insights?.tautulliFor(id) case final tautulli?)
        () async {
          final source = <String, Object?>{'server': clipText(ctx.serverName(id)), 'source': 'tautulli', 'days': days};
          if (ctx.cancelled || ctx.adminClient(id) == null) return {...source, 'status': 'unavailable'};
          if (!(ctx.insights?.canReadPersonalHistory?.call(id) ?? false)) return {...source, 'status': 'disabled'};
          final account = ctx.currentUser.on(id.value, AssistantAccountProvider.plexTv).key;
          final userId = int.tryParse(account?.accountId ?? '');
          if (userId == null) return {...source, 'status': 'account_unknown'};
          // History rows have no age/genre evidence for these filters.
          if (ctx.kidsMode || constraints.excludeKids) return {...source, 'status': 'unsupported_filter'};
          try {
            final history = await _tautulliPlays(id, tautulli, days, userId: userId);
            if (ctx.cancelled ||
                ctx.adminClient(id) == null ||
                !(ctx.insights?.canReadPersonalHistory?.call(id) ?? false) ||
                !identical(ctx.insights?.tautulliFor(id), tautulli)) {
              return {...source, 'status': 'unavailable'};
            }
            final mine = [
              for (final play in history.plays)
                if (play.account == account &&
                    (constraints.kind == null ||
                        play.titleKey.startsWith('show:') == (constraints.kind == MediaKind.show)))
                  play,
            ];
            final titles = await _visiblePlays(mine, id, ctx.userClient(id), filter);
            return {
              ...source,
              'status': 'ok',
              'partial':
                  history.extra.isNotEmpty ||
                  history.plays.length > _recentShown ||
                  titles.length < min(mine.length, _recentShown),
              'titles': [
                for (final play in titles)
                  {'title': play.title, 'kind': play.titleKey.startsWith('show:') ? 'show' : 'movie'},
              ],
            };
          } catch (_) {
            return {...source, 'status': 'unavailable'};
          }
        }(),
  ]);
}

/// The newest [_recentShown] of [plays] this profile may see. A history row
/// names no library, so where the profile hides one on [server] the item itself
/// is asked; a row whose item no longer answers stays out.
Future<List<_Play>> _visiblePlays(
  List<_Play> plays,
  ServerId server,
  MediaServerClient? client,
  ProfileLibraryFilter filter,
) async {
  if (hiddenKeysOf(server.value, filter.hiddenKeys).isEmpty) return plays.take(_recentShown).toList();
  if (client == null) return const [];
  // Twice what is shown is looked at: enough to fill the list past a few
  // hidden titles, and a bound on the number of requests.
  final newest = plays.take(2 * _recentShown).toList();
  final items = await Future.wait([
    for (final play in newest)
      if (play.itemId case final id?)
        client.fetchItem(id).then<MediaItem?>((item) => item).catchError((Object _) => null)
      else
        Future<MediaItem?>.value(),
  ]);
  return [
    for (final (i, item) in items.indexed)
      if (item != null && filter.admits(item)) newest[i],
  ].take(_recentShown).toList();
}
