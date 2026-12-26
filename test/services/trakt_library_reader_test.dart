import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/models/trakt/trakt_title.dart';
import 'package:pleya/services/trackers/tracker_exceptions.dart';
import 'package:pleya/services/trackers/tracker_session.dart';
import 'package:pleya/services/trakt/trakt_client.dart';
import 'package:pleya/services/trakt/trakt_library_reader.dart';
import 'package:pleya/services/trakt/trakt_watched_identities.dart';

TrackerSession _session() {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return TrackerSession(
    accessToken: 'at',
    refreshToken: 'rt',
    expiresAt: now + 3600,
    scope: 'public',
    createdAt: now,
    username: 'alice',
  );
}

Map<String, Object?> _movie(
  String title,
  int year, {
  String? imdb,
  int? tmdb,
  String at = '2026-01-01T00:00:00.000Z',
}) => {
  'plays': 1,
  'last_watched_at': at,
  'movie': {
    'title': title,
    'year': year,
    'ids': {'trakt': 1, 'slug': 'x', 'imdb': imdb, 'tmdb': tmdb},
  },
};

Map<String, Object?> _show(String title, int year, {int? tvdb, String at = '2026-01-01T00:00:00.000Z'}) => {
  'listed_at': at,
  'type': 'show',
  'show': {
    'title': title,
    'year': year,
    'ids': {'trakt': 2, 'tvdb': tvdb},
  },
};

TraktClient _client(Future<http.Response> Function(http.Request) handler) =>
    TraktClient(_session(), onSessionInvalidated: () {}, httpClient: MockClient(handler));

void main() {
  group('TraktClient list reads', () {
    test('watched series are asked without the season tree', () async {
      final paths = <String>[];
      final client = _client((r) async {
        paths.add(r.url.toString());
        return http.Response('[]', 200);
      });
      await client.getWatched(shows: true);
      await client.getWatched(shows: false);
      expect(paths[0], endsWith('/sync/watched/shows?extended=noseasons&page=1&limit=250'));
      expect(paths[1], contains('/sync/watched/movies?page=1&limit=250'));
      client.dispose();
    });

    test('entries without a title or ids are skipped, the rest is read', () async {
      final client = _client(
        (r) async => http.Response(
          json.encode([
            _movie('Dune', 2021, imdb: 'tt1160419', tmdb: 438631),
            {
              'movie': {'title': '', 'ids': {}},
            },
            {
              'movie': {'title': 'No ids'},
            },
            'junk',
          ]),
          200,
        ),
      );
      final titles = await client.getWatched(shows: false);
      expect(titles.map((t) => t.title), ['Dune']);
      expect(titles.single.ids.tmdb, 438631);
      client.dispose();
    });

    test('a 200 that is not a list throws instead of reading as an empty list', () async {
      final client = _client((r) async => http.Response('<html>blocked</html>', 200));
      await expectLater(client.getWatched(shows: false), throwsA(isA<TrackerApiException>()));
      await expectLater(client.getWatchlist(shows: true), throwsA(isA<TrackerApiException>()));
      await expectLater(client.getRatings('movies'), throwsA(isA<TrackerApiException>()));
      client.dispose();
    });

    test('the watchlist is read newest first with a limit', () async {
      late Uri uri;
      final client = _client((r) async {
        uri = r.url;
        return http.Response('[]', 200);
      });
      await client.getWatchlist(shows: false, limit: 20);
      expect(uri.path, '/sync/watchlist/movies/added/desc');
      expect(uri.queryParameters['limit'], '20');
      client.dispose();
    });
  });

  group('TraktClient reads every page', () {
    /// Trakt as documented: [cap] is the page size it lowers the asked limit
    /// to, and the headers carry the counts.
    Future<http.Response> Function(http.Request) trakt(
      int total, {
      int cap = 250,
      List<int>? pages,
      http.Response? Function(int page)? on,
    }) => (r) async {
      final page = int.parse(r.url.queryParameters['page'] ?? '1');
      final asked = int.parse(r.url.queryParameters['limit'] ?? '100');
      final size = asked < cap ? asked : cap;
      pages?.add(page);
      final override = on?.call(page);
      if (override != null) return override;
      return http.Response(
        json.encode([
          for (var i = (page - 1) * size; i < page * size && i < total; i++)
            {..._movie('T$i', 2000, tmdb: i + 1), 'rating': 7},
        ]),
        200,
        headers: {
          'x-pagination-page': '$page',
          'x-pagination-limit': '$size',
          'x-pagination-page-count': '${(total / size).ceil()}',
          'x-pagination-item-count': '$total',
        },
      );
    };

    for (final (total, cap, expected) in [
      (0, 250, [1]),
      (101, 250, [1]),
      (101, 100, [1, 2]),
      (250, 250, [1]),
      (251, 250, [1, 2]),
      (251, 100, [1, 2, 3]),
    ]) {
      test('$total items at a page size of $cap', () async {
        final watched = <int>[];
        final ratings = <int>[];
        final a = _client(trakt(total, cap: cap, pages: watched));
        final b = _client(trakt(total, cap: cap, pages: ratings));
        expect({for (final t in await a.getWatched(shows: false)) t.ids.tmdb}, {for (var i = 1; i <= total; i++) i});
        expect(await b.getRatings('movies'), hasLength(total));
        expect(watched, expected);
        expect(ratings, expected);
        a.dispose();
        b.dispose();
      });
    }

    for (final (name, broken) in [
      ('a server error', http.Response('boom', 500)),
      ('a rate limit', http.Response('', 429, headers: {'retry-after': '10'})),
      ('a block page', http.Response('<html>', 200)),
      (
        'an empty page',
        http.Response('[]', 200, headers: {'x-pagination-page-count': '3', 'x-pagination-item-count': '600'}),
      ),
    ]) {
      test('$name halfway throws and asks no further page', () async {
        final pages = <int>[];
        final client = _client(trakt(600, pages: pages, on: (page) => page == 2 ? broken : null));
        await expectLater(client.getWatched(shows: false), throwsA(isA<Exception>()));
        await expectLater(client.getRatings('movies'), throwsA(isA<Exception>()));
        expect(pages, [1, 2, 1, 2]);
        client.dispose();
      });
    }

    test('an older total on an earlier page does not make a complete list unreadable', () async {
      final whole = trakt(501);
      final client = _client((r) async {
        final res = await whole(r);
        if (r.url.queryParameters['page'] == '3') return res;
        return http.Response(res.body, 200, headers: {...res.headers, 'x-pagination-item-count': '498'});
      });
      expect(await client.getRatings('movies'), hasLength(501));
      client.dispose();
    });

    test('fewer entries than the last page counts is not a complete list', () async {
      for (final (total, headers) in [
        (1, {'x-pagination-page-count': '1', 'x-pagination-item-count': '900'}),
        (251, {'x-pagination-item-count': '252'}),
      ]) {
        final part = trakt(total);
        final client = _client((r) async {
          final res = await part(r);
          return http.Response(res.body, 200, headers: {...res.headers, ...headers});
        });
        await expectLater(client.getRatings('movies'), throwsA(isA<TrackerApiException>()));
        client.dispose();
      }
    });

    test('a page count beyond the ceiling stops after the first page', () async {
      final pages = <int>[];
      final client = _client(trakt(1000000, pages: pages));
      await expectLater(client.getRatings('movies'), throwsA(isA<TrackerApiException>()));
      expect(pages, [1]);
      client.dispose();
    });

    test('a route that ignores the parameters is read once, without duplicates', () async {
      final whole = json.encode([for (var i = 1; i <= 251; i++) _movie('T$i', 2000, tmdb: i)]);
      final client = _client((r) async => http.Response(whole, 200));
      expect(await client.getRatings('movies'), hasLength(251));
      client.dispose();
    });

    test('pages without headers are read until one is empty, and not forever', () async {
      var asked = 0;
      var last = 3;
      final client = _client((r) async {
        asked++;
        final page = int.parse(r.url.queryParameters['page']!);
        return http.Response(json.encode(page > last ? [] : [_movie('T$page', 2000, tmdb: page)]), 200);
      });
      expect(await client.getRatings('movies'), hasLength(3));
      expect(asked, 4);
      asked = 0;
      last = 1 << 30;
      await expectLater(client.getRatings('movies'), throwsA(isA<TrackerApiException>()));
      expect(asked, 100);
      client.dispose();
    });

    test('the reader keeps its last good list when a later page fails', () async {
      var failing = false;
      var clock = DateTime(2026, 12, 22, 12);
      final client = _client(trakt(251, on: (page) => failing && page == 2 ? http.Response('boom', 500) : null));
      final reader = TraktLibraryReader(clientOf: () => client, userOf: () => 'u1', now: () => clock);
      expect((await reader.seen(expectUser: 'u1'))!.movies, hasLength(251));
      failing = true;
      clock = clock.add(const Duration(minutes: 20));
      expect((await reader.seen(expectUser: 'u1'))!.movies, hasLength(251));
      reader.reset();
      expect(await reader.seen(expectUser: 'u1'), isNull);
      client.dispose();
    });
  });

  group('TraktLibraryReader', () {
    late int calls;
    late bool failing;
    late TraktClient? client;
    late String user;
    late DateTime clock;
    late TraktLibraryReader reader;

    setUp(() {
      calls = 0;
      failing = false;
      user = 'u1';
      clock = DateTime(2026, 10, 11, 12);
      client = _client((r) async {
        calls++;
        if (failing) return http.Response('boom', 500);
        return http.Response(
          json.encode([_movie('Dune', 2021, imdb: 'tt1160419')]),
          200,
          headers: {'x-pagination-page-count': '1', 'x-pagination-item-count': '1'},
        );
      });
      reader = TraktLibraryReader(clientOf: () => client, userOf: () => user, now: () => clock);
    });

    test('a second read inside the ttl makes no request', () async {
      await reader.seen(expectUser: 'u1');
      final after = calls;
      final again = await reader.seen(expectUser: 'u1');
      expect(calls, after);
      expect(again!.movies.single.title, 'Dune');
    });

    test('simultaneous reads share one request', () async {
      final a = reader.seen(expectUser: 'u1');
      final b = reader.seen(expectUser: 'u1');
      await Future.wait([a, b]);
      expect(calls, 2); // movies + shows, once
    });

    test('another profile than the one bound gets nothing', () async {
      expect(await reader.seen(expectUser: 'someone-else'), isNull);
      expect(await reader.watchlist(expectUser: 'someone-else'), isNull);
      expect(calls, 0);
    });

    test('no client gives nothing and does not throw', () async {
      client = null;
      expect(await reader.seen(expectUser: 'u1'), isNull);
    });

    test('a failing read is not cached as an empty list and is not retried at once', () async {
      failing = true;
      expect(await reader.seen(expectUser: 'u1'), isNull);
      final after = calls;
      expect(await reader.seen(expectUser: 'u1'), isNull);
      expect(calls, after, reason: 'backoff');

      failing = false;
      clock = clock.add(TraktLibraryReader.failureBackoff + const Duration(seconds: 1));
      expect((await reader.seen(expectUser: 'u1'))!.movies, isNotEmpty);
    });

    test('the last good list is used while Trakt fails, until it is too old', () async {
      await reader.seen(expectUser: 'u1');
      failing = true;
      clock = clock.add(TraktLibraryReader.ttl + const Duration(minutes: 1));
      expect((await reader.seen(expectUser: 'u1'))!.movies.single.title, 'Dune');

      clock = clock.add(TraktLibraryReader.staleFor + const Duration(minutes: 1));
      expect(await reader.seen(expectUser: 'u1'), isNull);
    });

    test('reset drops the cache and a read in flight does not land in the new one', () async {
      final gate = Completer<void>();
      client = _client((r) async {
        await gate.future;
        return http.Response(json.encode([_movie('Old', 2000, imdb: 'tt0000001')]), 200);
      });
      final inFlight = reader.seen(expectUser: 'u1');
      reader.reset();
      gate.complete();
      expect(await inFlight, isNull);

      client = _client((r) async => http.Response(json.encode([_movie('New', 2001, imdb: 'tt0000002')]), 200));
      expect((await reader.seen(expectUser: 'u1'))!.movies.single.title, 'New');
    });

    test('a download that outlasts the wait is still kept when it arrives', () async {
      final gate = Completer<void>();
      client = _client((r) async {
        await gate.future;
        return http.Response(json.encode([_movie('Dune', 2021, imdb: 'tt1160419')]), 200);
      });
      final slow = TraktLibraryReader(
        clientOf: () => client,
        userOf: () => user,
        now: () => clock,
        timeout: const Duration(milliseconds: 30),
      );
      expect(await slow.seen(expectUser: 'u1'), isNull, reason: 'the wait is cut off');

      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      // No clock advance and no new download: the answer comes from the cache.
      expect((await slow.seen(expectUser: 'u1'))!.movies.single.title, 'Dune');
    });

    test('the watchlist keeps up to the limit of each kind', () async {
      client = _client((r) async {
        final shows = r.url.path.contains('/shows');
        return http.Response(
          json.encode([
            for (var i = 0; i < 3; i++)
              shows
                  ? {
                      'listed_at': '2026-01-0${i + 1}T00:00:00.000Z',
                      'show': {
                        'title': 'S$i',
                        'year': 2020,
                        'ids': {'tvdb': i + 1},
                      },
                    }
                  : {
                      'listed_at': '2026-02-0${i + 1}T00:00:00.000Z',
                      'movie': {
                        'title': 'M$i',
                        'year': 2020,
                        'ids': {'tmdb': i + 1},
                      },
                    },
          ]),
          200,
        );
      });
      final list = await reader.watchlist(expectUser: 'u1', limit: 3);
      expect(list, hasLength(6));
      expect(list!.first.title, 'M2', reason: 'newest first');
    });

    test('a reset during a wait leaves the next profile out of backoff', () async {
      final gate = Completer<void>();
      client = _client((r) async {
        await gate.future;
        return http.Response('[]', 200);
      });
      final slow = TraktLibraryReader(
        clientOf: () => client,
        userOf: () => user,
        now: () => clock,
        timeout: const Duration(milliseconds: 40),
      );
      final waiting = slow.seen(expectUser: 'u1');
      slow.reset();
      expect(await waiting, isNull);

      client = _client((r) async => http.Response(json.encode([_movie('Dune', 2021, imdb: 'tt1160419')]), 200));
      expect((await slow.seen(expectUser: 'u1'))!.movies.single.title, 'Dune');
      gate.complete();
    });

    test('a second caller during a long download does not wait again', () async {
      final gate = Completer<void>();
      var requests = 0;
      var failFirst = true;
      client = _client((r) async {
        requests++;
        if (failFirst) return http.Response('boom', 500);
        await gate.future;
        return http.Response('[]', 200);
      });
      final slow = TraktLibraryReader(
        clientOf: () => client,
        userOf: () => user,
        now: () => clock,
        timeout: const Duration(milliseconds: 40),
      );
      // An old failure is on the slot; the new download then starts later.
      expect(await slow.seen(expectUser: 'u1'), isNull);
      failFirst = false;
      clock = clock.add(TraktLibraryReader.failureBackoff + const Duration(seconds: 1));
      expect(await slow.seen(expectUser: 'u1'), isNull);
      final before = requests;
      final sw = Stopwatch()..start();
      expect(await slow.seen(expectUser: 'u1'), isNull);
      expect(sw.elapsedMilliseconds, lessThan(30), reason: 'in backoff, not joined');
      expect(requests, before);
      gate.complete();
    });

    test('a read that hangs is cut off', () async {
      client = _client((r) => Completer<http.Response>().future);
      final slow = TraktLibraryReader(
        clientOf: () => client,
        userOf: () => user,
        timeout: const Duration(milliseconds: 50),
      );
      expect(await slow.seen(expectUser: 'u1'), isNull);
    });
  });

  group('traktWatchedIdentities', () {
    TraktTitle title(String t, int y, {String? imdb, int? tmdb, bool show = false}) => TraktTitle.fromEntry(
      show ? _show(t, y) : _movie(t, y, imdb: imdb, tmdb: tmdb),
      isShow: show,
    )!;

    test('a film carries imdb and tmdb tokens in the log schema, plus title and year', () {
      final seen = TraktSeen(movies: [title('Dune', 2021, imdb: 'TT1160419', tmdb: 438631)]);
      final id = traktWatchedIdentities(seen).single;
      expect(id.tokens, containsAll(['movie:imdb:tt1160419', 'movie:tmdb:438631']));
      expect(id.title, 'Dune');
      expect(id.year, 2021);
      expect(id.show, isFalse);
    });

    test('series are seen but never completed', () {
      final seen = TraktSeen(
        movies: [title('Dune', 2021, imdb: 'tt1160419')],
        shows: [title('Severance', 2022, show: true)],
      );
      expect(traktWatchedIdentities(seen).map((i) => i.show), [false, true]);
      expect(traktWatchedIdentities(seen, completedOnly: true).map((i) => i.show), [false]);
    });
  });
}
