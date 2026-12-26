import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/recommendations/candidate_pool.dart';
import 'package:pleya/services/recommendations/library_visibility.dart';
import 'package:pleya/utils/media_server_http_client.dart';

import '../pleya_server/pleya_fake_server.dart';

MediaLibrary _library(String id, [MediaKind kind = MediaKind.movie]) =>
    MediaLibrary(id: id, backend: MediaBackend.jellyfin, title: id, kind: kind, serverId: 'srv');

class _Client implements LibraryScopedClient {
  List<MediaLibrary> libraries = [_library('main')];
  FutureOr<Set<String>> Function(Set<String> ids) says = (ids) => ids;
  final asked = <Set<String>>[];
  List<MediaItem> recent = const [];

  @override
  ServerId get serverId => ServerId('srv');

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => libraries;

  @override
  Future<List<MediaItem>> fetchRecentlyAdded({int limit = 20}) async => recent;

  @override
  Future<LibraryPage<MediaItem>> fetchLibraryPagedContent(
    String libraryId, {
    required LibraryQuery query,
    MediaKind? libraryKind,
    AbortController? abort,
  }) async => LibraryPage(items: const [], totalCount: 0, offset: query.offset);

  @override
  Future<Set<String>> missingLibraries(Set<String> libraryIds) async {
    asked.add(libraryIds);
    return says(libraryIds);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('a server says which libraries are not there', () {
    http.Response json(Object? body, [int status = 200]) =>
        http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
    http.Response items(Iterable<String> ids, {String type = 'CollectionFolder'}) => json({
      'Items': [
        for (final id in ids) {'Id': id, 'Name': id, 'Type': type},
      ],
    });

    Future<Set<String>> ask(bool emby, http.Response Function(Uri url) answer) {
      final client = JellyfinClient.forTesting(
        connection: JellyfinConnection(
          id: 'srv/u',
          baseUrl: 'https://srv.example.com',
          serverName: 'Home',
          serverMachineId: 'srv',
          userId: 'u',
          userName: 'user',
          accessToken: 'token',
          deviceId: 'device',
          createdAt: DateTime(2026),
          isEmby: emby,
        ),
        httpClient: MockClient((request) async => answer(request.url)),
      );
      addTearDown(client.close);
      return client.missingLibraries({'kids', 'old'});
    }

    Future<Set<String>> jellyfin({
      List<String> views = const ['main'],
      String type = 'CollectionFolder',
      List<String> byId = const ['main'],
      int status = 200,
    }) => ask(false, (url) {
      if (url.path == '/Users/u/Views') {
        expect(url.queryParameters['includeHidden'], 'true');
        return items(views, type: type);
      }
      expect(url.path, '/Items');
      final wanted = url.queryParameters['Ids']!.split(',');
      return status == 200 ? items(byId.where(wanted.contains)) : json({}, status);
    });

    test('Jellyfin: only what neither the list nor the search by id has', () async {
      expect(await jellyfin(), {'kids', 'old'});
      expect(await jellyfin(views: ['main', 'kids']), {'old'}, reason: 'still in the list');
      expect(await jellyfin(byId: ['main', 'kids']), {'old'}, reason: 'grouped, so only found by id');
      expect(await jellyfin(views: ['main', 'kids', 'old'], status: 500), isEmpty, reason: 'nothing left to ask');
    });

    test('Jellyfin: no proof is no answer', () async {
      await expectLater(jellyfin(views: const []), throwsA(anything));
      await expectLater(jellyfin(byId: const []), throwsA(anything), reason: 'it does not find any library by id');
      await expectLater(jellyfin(type: 'UserView'), throwsA(anything), reason: 'none to compare with');
      await expectLater(jellyfin(status: 500), throwsA(anything));
      await expectLater(ask(false, (_) => json({}, 500)), throwsA(anything));
    });

    test('Emby: what is not in the list and has no page', () async {
      Future<Set<String>> emby(int status, {List<String> views = const ['main']}) => ask(
        true,
        (url) => url.path.endsWith('/Views')
            ? items(views)
            : json({'Id': url.pathSegments.last}, url.path.endsWith('/old') ? 404 : status),
      );
      expect(await emby(404), {'kids', 'old'});
      expect(await emby(200), {'old'});
      expect(await emby(500, views: ['main', 'kids']), {'old'});
      await expectLater(emby(500), throwsA(anything));
      await expectLater(emby(404, views: const []), throwsA(anything));
    });

    test('Pleya Server: what its list does not have, of any kind', () async {
      final fake = PleyaFakeServer()
        ..addLibrary(id: 'main', title: 'main', kind: 'movies')
        ..addLibrary(id: 'kids', title: 'kids', kind: 'something-new');
      final client = PleyaServerClient.create(fake.connection(), httpClientFactory: fake.asHttpClient);
      addTearDown(client.close);
      expect([for (final l in await client.fetchLibraries()) l.id], ['main']);
      expect(await client.missingLibraries({'kids', 'old'}), {'old'});
    });

    test('Pleya Server: an error or an answer without its list is no proof', () async {
      final answers = {
        'an error with an empty list': json({'items': <Object>[]}, 500),
        'not found': json({'items': <Object>[]}, 404),
        'no list': json(<String, Object>{}),
        'a page of something else': http.Response('<html></html>', 200, headers: {'content-type': 'text/html'}),
        'a library it cannot read': json({
          'items': [
            {'title': 'kids'},
          ],
        }),
      };
      for (final MapEntry(key: what, value: answer) in answers.entries) {
        final fake = PleyaFakeServer();
        final inner = fake.asHttpClient();
        final client = PleyaServerClient.create(
          fake.connection(),
          httpClientFactory: () => MockClient(
            (request) async => request.url.path.endsWith('/libraries')
                ? answer
                : http.Response.fromStream(
                    await inner.send(
                      http.Request(request.method, request.url)
                        ..headers.addAll(request.headers)
                        ..bodyBytes = request.bodyBytes,
                    ),
                  ),
          ),
        );
        await expectLater(client.missingLibraries({'kids'}), throwsA(anything), reason: what);
        client.close();
      }
    });
  });

  group('the filter', () {
    MediaItem film(String? library, [String id = 'x']) =>
        MediaItem(id: id, backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv', libraryId: library);
    late _Client client;
    late ProfileLibraryListings listings;
    setUp(() {
      client = _Client();
      listings = ProfileLibraryListings();
    });
    tearDown(() => MissingLibraries.now = DateTime.now);
    Future<ProfileLibraryFilter> filter([Set<String> hidden = const {'srv:kids'}]) =>
        listings.filter([client], () async => hidden);

    test('does not count a choice about a library that is gone, except for a title that names it', () async {
      final seen = await filter();
      expect(seen.admits(film('folder')), isTrue);
      expect(seen.admits(film(null)), isTrue);
      expect(seen.admits(film('kids')), isFalse);
      expect(seen.librariesToAsk('srv'), isNull);
      expect(seen.hiddenKeys, {'srv:kids'}, reason: 'the choice itself stays');
      expect(client.asked, [
        {'kids'},
      ]);
    });

    test('counts it when the library is there, and when the server cannot tell', () async {
      client.says = (_) => {};
      expect((await filter()).admits(film('folder')), isFalse);
      client = _Client()..says = (_) => throw StateError('busy');
      listings = ProfileLibraryListings();
      expect((await filter()).admits(film('folder')), isFalse);
    });

    test('asks again a minute after there was no answer, and not before', () async {
      var time = DateTime(2026);
      MissingLibraries.now = () => time;
      client.says = (_) => throw StateError('busy');
      await filter();
      client.says = (ids) => ids;
      time = time.add(const Duration(seconds: 50));
      expect((await filter()).admits(film('folder')), isFalse);
      expect(client.asked, hasLength(1));
      time = time.add(const Duration(seconds: 20));
      expect((await filter()).admits(film('folder')), isTrue);
      expect(client.asked, hasLength(2));
    });

    test('the pool of the personal rows asks again too', () async {
      var time = DateTime(2026);
      MissingLibraries.now = () => time;
      final pool = CandidatePool(clock: () => time.millisecondsSinceEpoch, hiddenLibraryKeys: () async => {'srv:kids'});
      client.recent = [film(null)];
      expect(
        [
          for (final i in await pool.candidates([client])) i.id,
        ],
        ['x'],
      );
      client.says = (_) => {};
      time = time.add(const Duration(minutes: 16));
      expect(await pool.candidates([client]), isEmpty);
    });

    test('the pool sees a choice made while it asks', () async {
      var time = DateTime(2026);
      MissingLibraries.now = () => time;
      final hidden = {'srv:kids'};
      final pool = CandidatePool(clock: () => time.millisecondsSinceEpoch, hiddenLibraryKeys: () async => {...hidden});
      client.recent = [film('main')];
      expect(await pool.candidates([client]), hasLength(1));
      client.says = (ids) {
        hidden.add('srv:main');
        return ids;
      };
      time = time.add(const Duration(minutes: 16));
      expect(await pool.candidates([client]), isEmpty);
    });

    test('counts every other choice next to one that is gone', () async {
      client.says = (ids) => ids.where((id) => id != 'other').toSet();
      expect((await filter({'srv:kids', 'srv:other'})).admits(film('folder')), isFalse);
      client.libraries = [_library('main'), _library('films')];
      expect((await filter({'srv:kids', 'srv:films'})).admits(film('folder')), isFalse);
    });

    test('counts a film library no list names next to a music library that is named', () async {
      client
        ..libraries = [_library('main'), _library('music', MediaKind.artist)]
        ..says = (_) => {};
      expect((await filter({'srv:music', 'srv:kids'})).admits(film('folder')), isFalse);
      expect((await filter({'srv:music'})).admits(film('folder')), isTrue);
    });

    test('counts it again as soon as the library is back', () async {
      expect((await filter()).admits(film('folder')), isTrue);
      client.libraries = [_library('main'), _library('kids')];
      listings.invalidate();
      expect((await filter()).admits(film('folder')), isFalse);
    });

    test('asks only for a hidden library the list does not name', () async {
      await filter({});
      await filter({'other:kids'});
      client.libraries = [_library('main'), _library('kids')];
      await filter();
      expect(client.asked, isEmpty);
      client.libraries = const [];
      listings.invalidate();
      expect((await filter()).admits(film('folder')), isFalse, reason: 'an empty list says nothing');
      expect(client.asked, isEmpty);
    });

    test('asks once for a while, over every list', () async {
      var time = DateTime(2026);
      MissingLibraries.now = () => time;
      await Future.wait([
        filter(),
        ProfileLibraryListings().filter([client], () async => {'srv:kids'}),
      ]);
      time = time.add(const Duration(minutes: 14));
      await filter();
      expect(client.asked, hasLength(1));
      time = time.add(const Duration(minutes: 2));
      client.says = (_) => {};
      expect((await filter()).admits(film('folder')), isFalse);
      expect(client.asked, hasLength(2));
    });

    test('does not wait long for the answer', () {
      fakeAsync((async) {
        client.says = (_) => Completer<Set<String>>().future;
        ProfileLibraryFilter? seen;
        unawaited(filter().then((f) => seen = f));
        async.elapse(const Duration(milliseconds: 3100));
        expect(seen!.admits(film('folder')), isFalse);
        seen = null;
        unawaited(filter().then((f) => seen = f));
        async.flushMicrotasks();
        expect(seen!.admits(film('folder')), isFalse, reason: 'and not again right after');
      });
    });
  });
}
