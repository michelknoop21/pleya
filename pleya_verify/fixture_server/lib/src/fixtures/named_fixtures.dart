import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../jellyfin_fake_server.dart';
import '../pleya_fake_server.dart';
import '../seerr_fake_server.dart';
import '../tautulli_fake_server.dart';
import 'deterministic_png.dart';
import 'studio_art.dart';

part 'detail_fixtures.dart';

/// The named fixtures Pleya Verify scenarios seed by name (`seed {fixture}`
/// in the control plane — see `FixtureHttpServer`). Unknown names are the
/// caller's problem, not this function's: it returns `false` rather than
/// throwing, so the control-plane route can answer 400.
///
/// A `catalog.*` branch replaces the *catalog* only
/// ([PleyaFakeServer.resetCatalog]), never the whole server: seeding after
/// `sign_in` is a legal scenario order and must not invalidate the session
/// that step just created. A `seerr.*`/`activity.*` branch seeds [seerr]/
/// [tautulli] instead, and never touches [server] — a scenario that needs
/// more than one issues one `seed:` step per fixture name, and [seerr]/
/// [tautulli] are `null` for a run that never needs them.
bool applyNamedFixture(
  PleyaFakeServer server,
  String name, {
  SeerrFakeServer? seerr,
  TautulliFakeServer? tautulli,
  JellyfinFakeServer? jellyfin,
}) {
  switch (name) {
    case 'catalog.shows.v1':
      _applyCatalogShowsV1(server);
      return true;
    case 'catalog.continue-watching.v1':
      _applyCatalogMixedV1(server);
      final episode = server.items.values.firstWhere((item) => item['kind'] == 'episode');
      server.hubs['continue_watching']!
        ..clear()
        ..add(episode['id'] as String);
      return true;
    case 'catalog.mixed.v1':
      _applyCatalogMixedV1(server);
      return true;
    case 'catalog.hero-artwork.v1':
      _applyCatalogHeroArtworkV1(server);
      return true;
    case 'catalog.long-rails.v1':
      _applyCatalogLongRailsV1(server);
      return true;
    case 'catalog.long-grid.v1':
      _applyCatalogLongGrid(server, fixture: 'catalog.long-grid.v1', count: 18);
      return true;
    case 'catalog.long-grid.v2':
      _applyCatalogLongGrid(server, fixture: 'catalog.long-grid.v2', count: 19);
      return true;
    case 'catalog.alphabet-500.v1':
      _applyCatalogAlphabet500V1(server);
      return true;
    case 'catalog.hero-recent.v1':
      server.resetCatalog();
      if (jellyfin != null) _applyCatalogHeroRecentV1(jellyfin);
      return jellyfin != null;
    case 'catalog.scores.v1':
      server.resetCatalog();
      if (jellyfin != null) _applyCatalogScoresV1(jellyfin);
      return true;
    case 'catalog.delete.v1':
      if (jellyfin == null) return false;
      _applyCatalogDeleteV1(server, jellyfin);
      return true;
    case 'catalog.seasons.v1':
      _applyCatalogSeasonsV1(server);
      return true;
    case 'unified.artwork.a.v1':
      _applyUnifiedPair(server, side: 'a', artworkFallback: true);
      return true;
    case 'unified.artwork.b.v1':
      _applyUnifiedPair(server, side: 'b', artworkFallback: true);
      return true;
    case 'unified.pair.a.v1':
      _applyUnifiedPair(server, side: 'a');
      return true;
    case 'unified.pair.b.v1':
      _applyUnifiedPair(server, side: 'b');
      return true;
    case 'catalog.empty.v1':
      server.resetCatalog();
      return true;
    case 'catalog.studio-art.v1':
      _applyCatalogStudioArtV1(server);
      return true;
    case 'catalog.detail-movie.v1':
      _applyCatalogDetailMovieV1(server);
      return true;
    case 'catalog.detail-series.v1':
      _applyCatalogDetailSeriesV1(server);
      return true;
    case 'catalog.detail-series.no-stills.v1':
      _applyCatalogDetailSeriesV1(server, withoutLateStills: true);
      return true;
    case 'watchlist.studio.v1':
      return _applyWatchlistStudioV1(server);
    case 'seerr.requests.v1':
      if (seerr == null) return false;
      _applySeerrRequestsV1(seerr);
      return true;
    case 'seerr.issues.v1':
      if (seerr == null) return false;
      _applySeerrRequestsManageV1(seerr);
      seerr.issues.add({
        'id': 42,
        'status': 1,
        'issueType': 2,
        'createdBy': {'id': 2, 'displayName': 'Robin'},
        'media': {'mediaType': 'movie', 'tmdbId': 202},
        'comments': [
          {
            'id': 1,
            'message': 'Het geluid loopt achter op het beeld.',
            'user': {'id': 2, 'displayName': 'Robin'},
          },
        ],
      });
      return true;
    case 'seerr.requests.manage.v1':
      if (seerr == null) return false;
      _applySeerrRequestsManageV1(seerr);
      return true;
    case 'seerr.detail.4k.v1':
      if (seerr == null) return false;
      _applySeerrDetailV1(seerr, fourK: true);
      return true;
    case 'seerr.detail.hd-only.v1':
      if (seerr == null) return false;
      _applySeerrDetailV1(seerr, fourK: false);
      return true;
    case 'seerr.requester.4k-default.v1':
      if (seerr == null) return false;
      _applySeerrRequesterV1(seerr, fourK: true, listReadable: true);
      return true;
    case 'seerr.requester.no-4k-default.v1':
      if (seerr == null) return false;
      _applySeerrRequesterV1(seerr, fourK: false, listReadable: true);
      return true;
    case 'seerr.requester.list-unknown.v1':
      if (seerr == null) return false;
      _applySeerrRequesterV1(seerr, fourK: true, listReadable: false);
      return true;
    case 'seerr.search.v1':
      if (seerr == null) return false;
      _applySeerrSearchV1(seerr);
      return true;
    case 'memory.sync.v1':
      server.usersCapability = true;
      server.assistantMemoryCapability = true;
      return true;
    case 'playback.app.v1':
      server.playbackPlanCapability = true;
      server.playbackQualityCapability = true;
      server.playbackAudioSelectionCapability = true;
      server.embeddedSubtitlesCapability = true;
      server.playbackSubtitlesCapability = true;
      server.planDeliveryMode = 'transcode';
      for (final item in server.items.values) {
        for (final version in item['versions'] as List) {
          final id = '${version['id']}-sidecar';
          version['subtitle_streams'] = [
            {
              'id': id,
              'format': 'srt',
              'is_external': true,
              'is_forced': false,
              'is_hearing_impaired': false,
              'language': 'eng',
              'title': 'Pleya sidecar',
              'url': '/pleya/v1/subtitles/$id',
            },
          ];
          final embeddedId = '${version['id']}-embedded';
          (version['subtitle_streams'] as List).add({
            'id': embeddedId,
            'index': 2,
            'format': 'srt',
            'is_external': false,
            'is_forced': false,
            'is_hearing_impaired': false,
            'is_default': false,
            'language': 'eng',
            'title': 'Pleya embedded',
          });
          server.subtitleFiles[id] = '1\n00:00:00,000 --> 00:01:59,000\nPleya sidecar\n';
          server.subtitleFiles[embeddedId] = '1\n00:00:00,000 --> 00:01:59,000\nPleya embedded\n';
        }
      }
      server.planVersionId =
          ((server.items.values.firstWhere((item) => item['kind'] == 'movie')['versions'] as List).first as Map)['id']
              as String;
      return true;
    case 'playback.start-position.v1':
      // On top of playback.app.v1: every film resumes at 70 s, and a plan that
      // asks for it starts its stream at the segment holding 70 s (60.186 s).
      server.playbackStartPositionCapability = true;
      for (final item in server.items.values.where((item) => item['kind'] == 'movie')) {
        item['user_state'] = {
          'position_ms': 70000,
          'watched': false,
          'play_count': 0,
          'updated_at': server.clock.now.toIso8601String(),
        };
      }
      return true;
    case 'playback.device-limit.v1':
      // Two other devices watch on this account and the server allows two.
      server.streamSessionEndCapability = true;
      server.streamSessionDeviceLimit = 2;
      return true;
    case 'personal.app.v1':
    case 'personal.favorites.v1':
      server.personalCapability = true;
      server.usersCapability = true;
      if (name == 'personal.favorites.v1') {
        server.favoriteIds.addAll(
          server.items.values.where((item) => item['kind'] == 'movie').take(2).map((item) => item['id'] as String),
        );
      }
      return true;
    case 'server.owner.v1':
      server.usersCapability = true;
      return true;
    case 'server.scan-schedule.v1':
      // The owner, and a periodic scan planned on the first library: the scan
      // question shows it (DEC-210, drie servergaten). Stacks on a catalog.
      server.usersCapability = true;
      server.scanScheduleCapability = true;
      for (final (index, library) in server.libraries.indexed) {
        library['next_scan_at'] = index == 0
            ? server.clock.now.add(const Duration(minutes: 95)).toUtc().toIso8601String()
            : null;
      }
      return true;
    case 'server.admin-jobs.v1':
      // The owner and one failed job to restart. Fixed timestamps, as everywhere
      // in a fixture: the restart's end counts once the watch has seen the job run.
      server.usersCapability = true;
      server.adminJobs
        ..clear()
        ..add({
          'id': 'job-failed-1',
          'kind': 'scan_library',
          'state': 'failed',
          'created_at': server.clock.now.subtract(const Duration(hours: 1)).toIso8601String(),
          'finished_at': server.clock.now.subtract(const Duration(minutes: 59)).toIso8601String(),
          'last_error': 'Disk error',
          'attempts': 1,
          'max_attempts': 3,
          'run_at': server.clock.now.subtract(const Duration(hours: 1)).toIso8601String(),
          'cancel_requested_at': null,
        });
      return true;
    case 'activity.active-session.v1':
      if (tautulli == null) return false;
      _applyActivityActiveSessionV1(tautulli);
      return true;
    default:
      return false;
  }
}

/// A deterministic id for one fixture's content: same `(fixture, kind,
/// slug)` in, same id out, every run. Not meant to be human-readable —
/// that's what `title` is for — only stable and collision-resistant across
/// the fixtures' own (fixture, kind, slug) namespace.
String fixtureItemId(String fixture, String kind, String slug) =>
    sha256.convert(utf8.encode('$fixture/$kind/$slug')).toString().substring(0, 16);

/// [fixtureItemId], plus a note in [PleyaFakeServer.seededIds] under
/// `"<kind>/<slug>"`.
///
/// Every id a fixture mints goes through here, so a scenario can name the
/// season it wants to add an episode to by its readable slug instead of a
/// hash it has no way to know. `/__verify/state` publishes the map.
String _mintId(PleyaFakeServer server, String fixture, String kind, String slug) {
  final id = fixtureItemId(fixture, kind, slug);
  server.seededIds['$kind/$slug'] = id;
  return id;
}

/// Registers a small, deterministic-but-distinguishable poster for [itemId]
/// (color derived from `sha256(itemId)`) and returns the poster id to pass
/// as `addItem`'s `posterId` — the item's own id doubles as its artwork id,
/// there is no reason for the fixture to invent a second one.
String _registerArtwork(PleyaFakeServer server, String itemId) {
  final digest = sha256.convert(utf8.encode(itemId)).bytes;
  server.artworkById[itemId] = solidColorPng(width: 32, height: 32, r: digest[0], g: digest[1], b: digest[2]);
  return itemId;
}

/// "Testserie" — one library, one show, one season, ten episodes
/// (S01E01..S01E10). The base fixture for `media-detail.episode-refresh`
/// (see the Pleya Verify plan's [C4]): opens with `child_count: 10`, and
/// `POST /__verify/add_episode` grows it to 11 without needing a second
/// fixture.
void _applyCatalogShowsV1(PleyaFakeServer server) {
  const fixture = 'catalog.shows.v1';
  server.resetCatalog();

  final libraryId = _mintId(server, fixture, 'library', 'shows');
  server.addLibrary(id: libraryId, title: 'Shows', kind: 'shows', itemCount: 1);

  final showId = _mintId(server, fixture, 'show', 'testserie');
  server.addItem(
    id: showId,
    kind: 'show',
    title: 'Testserie',
    libraryId: libraryId,
    year: 2026,
    childCount: 1,
    episodeCount: 10,
    posterId: _registerArtwork(server, showId),
  );

  final seasonId = _mintId(server, fixture, 'season', 'testserie-s01');
  server.addItem(
    id: seasonId,
    kind: 'season',
    title: 'Season 1',
    parentId: showId,
    index: 1,
    childCount: 10,
    episodeCount: 10,
    posterId: _registerArtwork(server, seasonId),
  );

  final episodeSlugs = List.generate(10, (i) => 'testserie-s01e${(i + 1).toString().padLeft(2, '0')}')..sort();
  for (final slug in episodeSlugs) {
    final match = RegExp(r'e(\d+)$').firstMatch(slug)!;
    final episodeIndex = int.parse(match.group(1)!);
    final episodeId = _mintId(server, fixture, 'episode', slug);
    server.addItem(
      id: episodeId,
      kind: 'episode',
      title: 'S01E${episodeIndex.toString().padLeft(2, '0')}',
      parentId: seasonId,
      index: episodeIndex,
      durationMs: 1500000 + episodeIndex * 1000,
      posterId: _registerArtwork(server, episodeId),
    );
  }
  // Home's first rail, so a TV scenario reaches the show from Home. Since LIB7
  // Bibliotheken on TV is source management and no longer opens a grid, which
  // was the only other way in (VER8).
  server.hubs['recently_added']!.add(showId);
}

/// A mix of both library kinds — three movies, one show with one season and
/// three episodes — plus non-empty `recently_added`/`continue_watching`
/// hubs, for scenarios (`discover.layout`) that need more than one
/// content shape on screen at once.
void _applyCatalogMixedV1(PleyaFakeServer server) {
  const fixture = 'catalog.mixed.v1';
  server.resetCatalog();

  final moviesLibraryId = _mintId(server, fixture, 'library', 'movies');
  server.addLibrary(id: moviesLibraryId, title: 'Movies', kind: 'movies', itemCount: 3);

  final movieSlugs = ['aurora', 'basalt', 'cascade']..sort();
  final movieIds = <String>[];
  for (final slug in movieSlugs) {
    final movieId = _mintId(server, fixture, 'movie', slug);
    movieIds.add(movieId);
    server.addItem(
      id: movieId,
      kind: 'movie',
      title: slug[0].toUpperCase() + slug.substring(1),
      libraryId: moviesLibraryId,
      year: 2020 + movieIds.length,
      durationMs: 5400000 + movieIds.length * 60000,
      posterId: _registerArtwork(server, movieId),
    );
  }

  final showsLibraryId = _mintId(server, fixture, 'library', 'shows');
  server.addLibrary(id: showsLibraryId, title: 'Shows', kind: 'shows', itemCount: 1);

  final showId = _mintId(server, fixture, 'show', 'driftwood');
  server.addItem(
    id: showId,
    kind: 'show',
    title: 'Driftwood',
    libraryId: showsLibraryId,
    year: 2024,
    childCount: 1,
    episodeCount: 3,
    posterId: _registerArtwork(server, showId),
  );
  final seasonId = _mintId(server, fixture, 'season', 'driftwood-s01');
  server.addItem(
    id: seasonId,
    kind: 'season',
    title: 'Season 1',
    parentId: showId,
    index: 1,
    childCount: 3,
    episodeCount: 3,
    posterId: _registerArtwork(server, seasonId),
  );
  final episodeIds = <String>[];
  final episodeSlugs = List.generate(3, (i) => 'driftwood-s01e${i + 1}')..sort();
  for (final slug in episodeSlugs) {
    final match = RegExp(r'e(\d+)$').firstMatch(slug)!;
    final episodeIndex = int.parse(match.group(1)!);
    final episodeId = _mintId(server, fixture, 'episode', slug);
    episodeIds.add(episodeId);
    server.addItem(
      id: episodeId,
      kind: 'episode',
      title: 'S01E$episodeIndex',
      parentId: seasonId,
      index: episodeIndex,
      durationMs: 1400000 + episodeIndex * 1000,
      posterId: _registerArtwork(server, episodeId),
    );
  }

  server.hubs['recently_added']!.addAll([...movieIds, showId]);
  server.hubs['continue_watching']!.add(movieIds.first);
}

/// Five films whose backdrops differ only in the two things the Home hero has
/// to cope with: the source aspect ratio, and where the subject sits inside it.
///
/// Built for the hero artwork audit. `catalog.mixed.v1` cannot do this job at
/// all: every artwork it registers is a 32x32 flat square, which renders the
/// same however hard the hero crops it, so no crop is visible and none is
/// measurable. These use [calibrationPng] instead, so each screenshot carries
/// its own ruler.
///
/// The five cases, in carousel order:
///
/// | slug      | source | AR   | subject   |
/// |-----------|--------|------|-----------|
/// | wide      | 3840x1600 | 2.40 | centre |
/// | standard  | 1920x1080 | 1.78 | centre |
/// | narrow    | 1600x1080 | 1.48 | centre |
/// | left      | 1920x1080 | 1.78 | left, low |
/// | right     | 1920x1080 | 1.78 | right, high |
///
/// `standard` is the common Plex case and `wide` the cinematic one; `narrow`
/// stands in for artwork that is closer to 3:2 than to 16:9. The last two hold
/// the aspect ratio still and move only the subject, so a framing verdict
/// cannot be confused with a ratio verdict.
void _applyCatalogHeroArtworkV1(PleyaFakeServer server) {
  const fixture = 'catalog.hero-artwork.v1';
  server.resetCatalog();

  final libraryId = _mintId(server, fixture, 'library', 'movies');
  server.addLibrary(id: libraryId, title: 'Movies', kind: 'movies', itemCount: 5);

  const cases = <({String slug, String title, int w, int h, double sx, double sy, int r, int g, int b})>[
    (slug: 'wide', title: 'Wide 2.40', w: 3840, h: 1600, sx: 0.5, sy: 0.5, r: 40, g: 60, b: 90),
    (slug: 'standard', title: 'Standard 1.78', w: 1920, h: 1080, sx: 0.5, sy: 0.5, r: 90, g: 50, b: 40),
    (slug: 'narrow', title: 'Narrow 1.48', w: 1600, h: 1080, sx: 0.5, sy: 0.5, r: 40, g: 80, b: 50),
    (slug: 'subject-left', title: 'Subject Left Low', w: 1920, h: 1080, sx: 0.22, sy: 0.72, r: 80, g: 70, b: 30),
    (slug: 'subject-right', title: 'Subject Right High', w: 1920, h: 1080, sx: 0.78, sy: 0.28, r: 70, g: 40, b: 80),
  ];

  final ids = <String>[];
  for (final c in cases) {
    final id = _mintId(server, fixture, 'movie', c.slug);
    ids.add(id);
    // Poster and backdrop are separate artworks on a real item, and the hero
    // only draws the backdrop sharp, so the fixture has to carry both or the
    // audit measures the poster-fill fallback instead of the thing it is for.
    final backdropId = '$id-backdrop';
    // Registered as resizable as well, so the served pixels follow the
    // requested width and an upscale factor becomes a measurement rather than
    // an inference from the URL.
    server.resizableArtwork[backdropId] = (width) => calibrationPng(
      width: width,
      height: (width * c.h / c.w).round().clamp(16, 4096),
      r: c.r,
      g: c.g,
      b: c.b,
      subjectX: c.sx,
      subjectY: c.sy,
    );
    server.artworkById[backdropId] = calibrationPng(
      width: c.w,
      height: c.h,
      r: c.r,
      g: c.g,
      b: c.b,
      subjectX: c.sx,
      subjectY: c.sy,
    );
    // A plain 2:3 poster, so the rails stay honest and the hero's choice
    // between backdrop and poster stays a real choice.
    server.artworkById[id] = calibrationPng(width: 600, height: 900, r: c.r, g: c.g, b: c.b);
    server.addItem(
      id: id,
      kind: 'movie',
      title: c.title,
      libraryId: libraryId,
      year: 2020 + ids.length,
      durationMs: 5400000 + ids.length * 60000,
      posterId: id,
      backdropId: backdropId,
    );
  }

  server.hubs['recently_added']!.addAll(ids);
  server.hubs['continue_watching']!.add(ids.first);
}

/// Six Blender open movies with a real 2:3 poster and a 16:9 backdrop each
/// ([studioArtFilms]), for the A-24b screenshots of Instellingen and Mijn
/// Pleya next to their northstars. Fills `recently_added` with all six and
/// `continue_watching` with the first two, which is what the iPhone Studio
/// header, the TV settings preview and Home read.
///
/// Leaves the kijklijst empty: that is `watchlist.studio.v1`, seeded on top,
/// so the path without a kijklijst stays testable with this same catalog.
void _applyCatalogStudioArtV1(PleyaFakeServer server) {
  const fixture = 'catalog.studio-art.v1';
  server.resetCatalog();

  final libraryId = _mintId(server, fixture, 'library', 'movies');
  server.addLibrary(id: libraryId, title: 'Films', kind: 'movies', itemCount: studioArtFilms.length);

  final ids = <String>[];
  for (final film in studioArtFilms) {
    final id = _mintId(server, fixture, 'movie', film.slug);
    ids.add(id);
    final backdropId = '$id-backdrop';
    server.artworkById[id] = studioArtBytes(film.poster);
    server.artworkById[backdropId] = studioArtBytes(film.backdrop);
    server.addItem(
      id: id,
      kind: 'movie',
      title: film.title,
      libraryId: libraryId,
      year: film.year,
      durationMs: 600000 + ids.length * 60000,
      posterId: id,
      backdropId: backdropId,
    );
  }

  server.hubs['recently_added']!.addAll(ids);
  server.hubs['continue_watching']!.addAll(ids.take(2));
}

/// The kijklijst for `catalog.studio-art.v1`: four of its films, newest
/// first, served at `/verify/watchlist` for the app's Pleya Verify watchlist
/// source. Needs that catalog seeded first (it names the films by the ids the
/// catalog minted) and returns `false` without it, so the control plane
/// answers 400 instead of seeding a list that points nowhere.
bool _applyWatchlistStudioV1(PleyaFakeServer server) {
  const slugs = ['spring', 'charge', 'tears-of-steel', 'coffee-run'];
  final ids = [for (final slug in slugs) server.seededIds['movie/$slug']];
  if (ids.any((id) => id == null)) return false;
  server.verifyWatchlistIds
    ..clear()
    ..addAll(ids.cast<String>());
  return true;
}

/// Twelve movies in `recently_added`, the hub the movies landing's first rail
/// (`discover.rail[0]`) draws on (`PleyaFakeServer.hubs`'s insertion order
/// puts it first, and it is the only hub every one of these fixtures fills).
/// Every other named fixture tops out at three or four items per hub, which
/// is enough tiles to fill a row but not enough for a row to ever need to
/// scroll — see VER4 in `docs/tvos-fysieke-correctieronde.md`.
void _applyCatalogLongRailsV1(PleyaFakeServer server) {
  const fixture = 'catalog.long-rails.v1';
  server.resetCatalog();

  final libraryId = _mintId(server, fixture, 'library', 'movies');
  server.addLibrary(id: libraryId, title: 'Movies', kind: 'movies', itemCount: 12);

  final movieSlugs = List.generate(12, (i) => 'longrail-${(i + 1).toString().padLeft(2, '0')}')..sort();
  final ids = <String>[];
  for (final slug in movieSlugs) {
    final movieId = _mintId(server, fixture, 'movie', slug);
    ids.add(movieId);
    server.addItem(
      id: movieId,
      kind: 'movie',
      title: slug,
      libraryId: libraryId,
      year: 2010 + ids.length,
      durationMs: 5400000 + ids.length * 60000,
      posterId: _registerArtwork(server, movieId),
    );
  }

  server.hubs['recently_added']!.addAll(ids);
}

/// Movies in one library, so a catalogue grid is taller than the screen and
/// can scroll. Kept under one catalogue page (twenty groups) so no load-more
/// round-trip runs mid-scroll. Every other fixture has three or four movies.
///
/// - `catalog.long-grid.v1`: eighteen, for the mobile catalogue (A-06: the
///   top menu folds away on scroll) and the TV catalogue's three rows of six.
/// - `catalog.long-grid.v2`: nineteen, four TV rows (the last one short), so
///   the folded TV page scrolls a row in both directions (A-06b, build 394).
void _applyCatalogLongGrid(PleyaFakeServer server, {required String fixture, required int count}) {
  server.resetCatalog();

  final libraryId = _mintId(server, fixture, 'library', 'movies');
  server.addLibrary(id: libraryId, title: 'Movies', kind: 'movies', itemCount: count);

  final ids = <String>[];
  for (var i = 1; i <= count; i++) {
    final slug = 'longgrid-${i.toString().padLeft(2, '0')}';
    final movieId = _mintId(server, fixture, 'movie', slug);
    ids.add(movieId);
    server.addItem(
      id: movieId,
      kind: 'movie',
      title: slug,
      libraryId: libraryId,
      year: 2000 + i,
      durationMs: 5400000 + i * 60000,
      posterId: _registerArtwork(server, movieId),
    );
  }

  server.hubs['recently_added']!.addAll(ids);
}

/// Five hundred films for the full-bleed catalog (A-06c): enough pages that
/// Spring naar has to load on, and enough cards to measure a press on. Twenty
/// titles per letter from A to Y, so the letters are evenly spread and Z has no
/// title at all: that is the letter that lands on what comes past it.
void _applyCatalogAlphabet500V1(PleyaFakeServer server) {
  const fixture = 'catalog.alphabet-500.v1';
  const count = 500;
  const perLetter = 20;
  server.resetCatalog();

  final libraryId = _mintId(server, fixture, 'library', 'movies');
  server.addLibrary(id: libraryId, title: 'Movies', kind: 'movies', itemCount: count);

  final ids = <String>[];
  for (var i = 0; i < count; i++) {
    final letter = String.fromCharCode(0x41 + i ~/ perLetter);
    final slug = '$letter ${(i % perLetter + 1).toString().padLeft(2, '0')}';
    final movieId = _mintId(server, fixture, 'movie', slug);
    ids.add(movieId);
    server.addItem(
      id: movieId,
      kind: 'movie',
      title: slug,
      libraryId: libraryId,
      year: 1950 + i % 75,
      durationMs: 5400000,
      posterId: _registerArtwork(server, movieId),
    );
  }

  server.hubs['recently_added']!.addAll(ids.take(20));
}

/// A Jellyfin library for the score sorts (A-06c): the top of `03.png`, then
/// titles without a score, so a scenario sees them sink in both directions.
/// Three films released inside the 90-day window of DEC-097, on the one fake
/// backend whose protocol carries a release date, so Home's hero pool fills
/// through the real mapper and aggregation and rotates over more than one slide.
void _applyCatalogHeroRecentV1(JellyfinFakeServer jellyfin) {
  jellyfin.reset();
  jellyfin.movies.addAll(const [
    JellyfinFakeMovie(id: 'hr-01', title: 'Northern Crossing', year: 2026, releasedDaysAgo: 10),
    JellyfinFakeMovie(id: 'hr-02', title: 'Salt Harbour', year: 2026, releasedDaysAgo: 30),
    JellyfinFakeMovie(id: 'hr-03', title: 'The Long Thaw', year: 2026, releasedDaysAgo: 60),
  ]);
}

void _applyCatalogScoresV1(JellyfinFakeServer jellyfin) {
  jellyfin.reset();
  jellyfin.movies.addAll(const [
    JellyfinFakeMovie(id: 'sc-01', title: 'The Alabama Solution', year: 2025, criticRating: 100, communityRating: 8.1),
    JellyfinFakeMovie(id: 'sc-02', title: 'Wasteman', year: 2025, criticRating: 100, communityRating: 7.4),
    JellyfinFakeMovie(
      id: 'sc-03',
      title: 'How to Train Your Dragon',
      year: 2010,
      criticRating: 99,
      communityRating: 8.1,
    ),
    JellyfinFakeMovie(id: 'sc-04', title: 'Inside Out', year: 2015, criticRating: 98, communityRating: 8.1),
    JellyfinFakeMovie(
      id: 'sc-05',
      title: 'Mission: Impossible - Fallout',
      year: 2018,
      criticRating: 98,
      communityRating: 7.7,
    ),
    JellyfinFakeMovie(id: 'sc-06', title: 'Catch Me If You Can', year: 2002, criticRating: 96, communityRating: 8.1),
    JellyfinFakeMovie(id: 'sc-07', title: 'Ratatouille', year: 2007, criticRating: 96, communityRating: 7.8),
    JellyfinFakeMovie(id: 'sc-08', title: 'Top Gun: Maverick', year: 2022, criticRating: 96, communityRating: 8.2),
    JellyfinFakeMovie(id: 'sc-09', title: 'Project Hail Mary', year: 2026, criticRating: 95, communityRating: 8.4),
    JellyfinFakeMovie(id: 'sc-10', title: 'The Invite', year: 2026, criticRating: 58, communityRating: 6.2),
    JellyfinFakeMovie(id: 'sc-11', title: 'A Film Without Critics', year: 2024, communityRating: 5.5),
    JellyfinFakeMovie(id: 'sc-12', title: 'B Film Without Scores', year: 2024),
  ]);
}

/// Delete from server in Alle films and Alle series. The Jellyfin user is an
/// administrator, so the app offers the delete there. Arrival is also on the
/// Pleya fixture under the same TMDB number, so its card carries two sources
/// and the delete row has to name the one server it removes from; Pleya Server
/// has no delete, so that copy is never offered.
void _applyCatalogDeleteV1(PleyaFakeServer server, JellyfinFakeServer jellyfin) {
  const fixture = 'catalog.delete.v1';
  server.resetCatalog();
  final libraryId = _mintId(server, fixture, 'library', 'movies');
  server.addLibrary(id: libraryId, title: 'Films', kind: 'movies', itemCount: 1);
  final arrivalId = _mintId(server, fixture, 'movie', 'arrival');
  server.addItem(
    id: arrivalId,
    kind: 'movie',
    title: 'Arrival',
    libraryId: libraryId,
    year: 2016,
    durationMs: 6960000,
    posterId: _registerArtwork(server, arrivalId),
    externalIds: {'tmdb': 329865},
  );

  jellyfin.reset();
  jellyfin.administrator = true;
  jellyfin.movies.addAll(const [
    JellyfinFakeMovie(id: 'del-arrival', title: 'Arrival', year: 2016, tmdbId: 329865),
    JellyfinFakeMovie(id: 'del-dune', title: 'Dune', year: 2021, tmdbId: 438631),
    JellyfinFakeMovie(id: 'del-paddington', title: 'Paddington 2', year: 2017, tmdbId: 346648),
  ]);
  jellyfin.shows.addAll(const [
    JellyfinFakeMovie(id: 'del-shrinking', title: 'Shrinking', year: 2023, tmdbId: 136311, type: 'Series'),
    JellyfinFakeMovie(id: 'del-slow-horses', title: 'Slow Horses', year: 2022, tmdbId: 95480, type: 'Series'),
  ]);
}

/// One show with four seasons of three episodes each, for the TV series
/// detail's season chips (MOC-10, DET4). Every other fixture's show has one
/// season, and the chip row only appears from two up; four gives the ring
/// room to walk over at least three chips and still have one left over.
void _applyCatalogSeasonsV1(PleyaFakeServer server) {
  const fixture = 'catalog.seasons.v1';
  server.resetCatalog();

  final libraryId = _mintId(server, fixture, 'library', 'shows');
  server.addLibrary(id: libraryId, title: 'Shows', kind: 'shows', itemCount: 1);

  final showId = _mintId(server, fixture, 'show', 'harbor');
  server.addItem(
    id: showId,
    kind: 'show',
    title: 'Harbor',
    libraryId: libraryId,
    year: 2022,
    childCount: 4,
    episodeCount: 14,
    posterId: _registerArtwork(server, showId),
  );

  // Season n has n + 1 episodes, so an episode rail that failed to swap on a
  // chip change still reports the previous season's count and the scenario
  // goes red.
  for (var season = 1; season <= 4; season++) {
    final episodes = season + 1;
    final seasonId = _mintId(server, fixture, 'season', 'harbor-s0$season');
    server.addItem(
      id: seasonId,
      kind: 'season',
      title: 'Season $season',
      parentId: showId,
      index: season,
      childCount: episodes,
      episodeCount: episodes,
      posterId: _registerArtwork(server, seasonId),
    );
    for (var episode = 1; episode <= episodes; episode++) {
      final episodeId = _mintId(server, fixture, 'episode', 'harbor-s0${season}e$episode');
      server.addItem(
        id: episodeId,
        kind: 'episode',
        title: 'S0${season}E$episode',
        parentId: seasonId,
        index: episode,
        durationMs: 1400000 + episode * 1000,
        posterId: _registerArtwork(server, episodeId),
      );
    }
  }

  server.hubs['recently_added']!.add(showId);
}

/// Five requests across four `SeerrRequestStatus` values (pending, approved,
/// declined, completed) for "Alle aanvragen", plus a handful of titles in
/// each of the five discover buckets `SeerrDiscoverScreen` fetches (trending,
/// movies, tv, upcoming movies, upcoming tv) for "Ontdekken". A request's
/// `media` object never carries title/year/poster — [SeerrFakeServer.addRequest]
/// seeds those into `/movie/{id}`/`/tv/{id}` instead — so this fixture only
/// displays correctly when `SeerrClient.hydrateRequests`'s round-trip
/// actually fires, the same as production.
/// Three requests for the management scenarios: a pending series with a
/// stored target and three of its five seasons (the one an edit can change), a
/// pending film by someone else, and an approved film that offers nothing.
/// Separate from `seerr.requests.v1` so the scenarios that count on that
/// fixture's five rows keep counting five.
void _applySeerrRequestsManageV1(SeerrFakeServer seerr) {
  seerr.reset();
  seerr.addRequest(
    id: 1,
    mediaType: 'tv',
    tmdbId: 201,
    title: 'Fjord Line',
    year: 2024,
    seasons: const [3, 4, 5],
    seasonCount: 5,
    serverId: 0,
    profileId: 1,
    rootFolder: '/media',
  );
  seerr.addRequest(
    id: 2,
    mediaType: 'movie',
    tmdbId: 202,
    title: 'Gantry Road',
    year: 2023,
    requestedByName: 'verify-guest',
    requestedById: 2,
  );
  seerr.addRequest(id: 3, mediaType: 'movie', tmdbId: 203, title: 'Harbor Light', year: 2022, status: 2);
}

/// One film Seerr reports as available in HD and not asked for in 4K
/// (`status` 5, `status4k` 1), the only title on Aanvragen, so the first card
/// a remote or a finger reaches is this one. [fourK] decides whether Radarr
/// and Sonarr list a 4K instance beside the HD one: with it the title page
/// offers "In 4K aanvragen" (REQ-DETAIL-4K), without it the same title, the
/// same admin and the same statuses must not.
void _applySeerrDetailV1(SeerrFakeServer seerr, {required bool fourK}) {
  seerr.reset();
  seerr.fourKServers = fourK;
  seerr.addTitle(
    mediaType: 'movie',
    tmdbId: 301,
    title: 'Glacier Run',
    year: 2024,
    overview: 'A courier crosses the ice field before the thaw.',
    status: 5,
    status4k: 1,
  );
  for (final bucket in const ['trending', 'movies']) {
    seerr.addDiscoverItem(bucket, tmdbId: 301, mediaType: 'movie', title: 'Glacier Run', year: 2024);
  }
}

/// One film nobody has asked for, seen by a requester who holds REQUEST and
/// REQUEST_4K and no manage right (REQ-FORM-4K-DEFAULT). A requester sends no
/// server with the request, so whether the form may offer 4K, and whether HD
/// may go out, hangs on what the instance list says: [fourK] decides if a
/// default 4K instance exists, [listReadable] false makes the list answer
/// 403, so the form cannot know. That 403 is a stand-in for an unreadable
/// list, not something a stock Seerr sends a requester.
void _applySeerrRequesterV1(SeerrFakeServer seerr, {required bool fourK, required bool listReadable}) {
  seerr.reset();
  seerr.userPermissions = 32 | 1024;
  seerr.fourKServers = fourK;
  seerr.serviceListForbidden = !listReadable;
  seerr.addTitle(
    mediaType: 'movie',
    tmdbId: 311,
    title: 'Frost Line',
    year: 2025,
    overview: 'A survey crew races the first freeze.',
  );
  for (final bucket in const ['trending', 'movies']) {
    seerr.addDiscoverItem(bucket, tmdbId: 311, mediaType: 'movie', title: 'Frost Line', year: 2025);
  }
}

/// Two titles the requests server finds for the query "as", the query
/// `tvos.search.results` already uses against `catalog.mixed.v1` (Basalt and
/// Cascade in the library). Neither is in the library, so the band "Via
/// aanvragen" is the only place they can show up (REQ-SEARCH-SETTLE).
void _applySeerrSearchV1(SeerrFakeServer seerr) {
  seerr.reset();
  seerr.addSearchItem(tmdbId: 401, mediaType: 'movie', title: 'Ashfall', year: 2023);
  seerr.addSearchItem(tmdbId: 402, mediaType: 'tv', title: 'Glass Harbor', year: 2022);
  seerr.addTitle(mediaType: 'movie', tmdbId: 401, title: 'Ashfall', year: 2023);
  seerr.addTitle(mediaType: 'tv', tmdbId: 402, title: 'Glass Harbor', year: 2022);
}

void _applySeerrRequestsV1(SeerrFakeServer seerr) {
  seerr.reset();

  const requests = <({int id, String type, int tmdbId, String title, int year, int status})>[
    (id: 1, type: 'movie', tmdbId: 101, title: 'Aurora Drift', year: 2024, status: 1),
    (id: 2, type: 'tv', tmdbId: 102, title: 'Basalt Coast', year: 2023, status: 2),
    (id: 3, type: 'movie', tmdbId: 103, title: 'Cascade Point', year: 2022, status: 3),
    (id: 4, type: 'tv', tmdbId: 104, title: 'Driftwood Bay', year: 2021, status: 5),
    (id: 5, type: 'movie', tmdbId: 105, title: 'Ember Field', year: 2025, status: 1),
  ];
  for (final r in requests) {
    seerr.addRequest(id: r.id, mediaType: r.type, tmdbId: r.tmdbId, title: r.title, year: r.year, status: r.status);
  }

  const buckets = <(String bucket, String type)>[
    ('trending', 'movie'),
    ('movies', 'movie'),
    ('tv', 'tv'),
    ('movies-upcoming', 'movie'),
    ('tv-upcoming', 'tv'),
  ];
  var tmdbId = 2000;
  for (final (bucket, type) in buckets) {
    for (var i = 1; i <= 6; i++) {
      tmdbId++;
      seerr.addDiscoverItem(
        bucket,
        tmdbId: tmdbId,
        mediaType: type,
        title: '${bucket[0].toUpperCase()}${bucket.substring(1)} title $i',
        year: 2020 + i,
      );
    }
  }
}

/// One active session for ACT1 (`docs/tvos-fysieke-correctieronde.md`):
/// `NowWatchingProvider.isAvailable` only needs a paired Tautulli client and
/// an owned server (`lib/providers/now_watching_provider.dart:86`,
/// `profile_session_screen.dart:200-202`) — neither check is Plex-specific,
/// so a Tautulli-only fixture is enough to prove the Activiteit surface
/// renders real session data. `artworkClient` still resolves to null (it
/// needs a real Plex client to turn Tautulli's Plex-shaped thumb paths into a
/// URL), so the session card falls back to a placeholder; that is accepted,
/// not a gap this fixture tries to close.
///
/// `ratingKey` is explicit rather than left to `addSession`'s default so a
/// scenario can assert on it directly: the goal for Activiteit is a session a
/// viewer can actually act on, not just one that renders, and
/// `WatchSession.ratingKey` is what a tap on the card navigates with.
void _applyActivityActiveSessionV1(TautulliFakeServer tautulli) {
  tautulli.reset();
  tautulli.addSession(
    sessionKey: '1',
    ratingKey: 'verify-aurora-drift',
    user: 'verify-viewer',
    title: 'Aurora Drift',
    mediaType: 'movie',
  );
}

/// One half of a two-server unified scenario (DEC-192). Side `a` and side `b`
/// both hold Severance under the same TMDB number, but with another title and
/// year, so only identity can fold them into one card; each side also holds a
/// Battlestar Galactica with its own number (the 1978 series and the 2004
/// remake), which must stay two cards. Every episode has a playable version.
///
/// Both sides also hold one film under the same TMDB number, started on both
/// and in `continue_watching`: Verder kijken shows it as one card with two
/// sources (`tvos.unified.continue-watching-one-card`).
void _applyUnifiedPair(PleyaFakeServer server, {required String side, bool artworkFallback = false}) {
  final fixture = 'unified.pair.$side.v1';
  server.resetCatalog();
  // Side B is attached with `connections_seed`, never through /auth/setup. A
  // server that still offers setup reads as signed out to the app, so B is a
  // server whose owner already exists.
  if (side == 'b') server.setupRequired = false;

  final libraryId = _mintId(server, fixture, 'library', 'shows');
  server.addLibrary(id: libraryId, title: side == 'a' ? 'Series' : 'Series NAS', kind: 'shows', itemCount: 2);

  final severance = (title: side == 'a' ? 'Severance' : 'Severance (Ontslagen)', year: side == 'a' ? 2022 : 2021);
  final bsg = (year: side == 'a' ? 1978 : 2004, tmdb: side == 'a' ? 1 : 71);

  final showId = _mintId(server, fixture, 'show', 'severance');
  server.addItem(
    id: showId,
    kind: 'show',
    title: severance.title,
    libraryId: libraryId,
    year: severance.year,
    childCount: 1,
    episodeCount: 2,
    posterId: artworkFallback && side == 'a' ? null : _registerArtwork(server, showId),
    genres: artworkFallback && side == 'a' ? ['Drama'] : null,
    externalIds: {'tmdb': 95396},
  );
  final seasonId = _mintId(server, fixture, 'season', 'severance-s01');
  server.addItem(id: seasonId, kind: 'season', title: 'Season 1', parentId: showId, index: 1, childCount: 2);
  for (var episode = 1; episode <= 2; episode++) {
    final episodeId = _mintId(server, fixture, 'episode', 'severance-s01e0$episode');
    server.addItem(
      id: episodeId,
      kind: 'episode',
      title: 'Episode $episode',
      parentId: seasonId,
      index: episode,
      durationMs: 3000000,
    );
  }

  final bsgId = _mintId(server, fixture, 'show', 'bsg');
  server.addItem(
    id: bsgId,
    kind: 'show',
    title: 'Battlestar Galactica',
    libraryId: libraryId,
    year: bsg.year,
    childCount: 0,
    episodeCount: 0,
    posterId: _registerArtwork(server, bsgId),
    externalIds: {'tmdb': bsg.tmdb},
  );

  final filmsLibraryId = _mintId(server, fixture, 'library', 'movies');
  server.addLibrary(id: filmsLibraryId, title: side == 'a' ? 'Films' : 'Films NAS', kind: 'movies', itemCount: 1);
  final filmId = _mintId(server, fixture, 'movie', 'tidewater');
  server.addItem(
    id: filmId,
    kind: 'movie',
    title: 'Tidewater',
    libraryId: filmsLibraryId,
    year: 2023,
    durationMs: 5400000,
    posterId: _registerArtwork(server, filmId),
    externalIds: {'tmdb': 1100099},
    userState: {
      'position_ms': side == 'a' ? 1800000 : 1200000,
      'watched': false,
      'play_count': 0,
      'updated_at': side == 'a' ? '2026-11-08T20:00:00Z' : '2026-11-07T20:00:00Z',
    },
  );
  server.hubs['continue_watching']!.add(filmId);
}
