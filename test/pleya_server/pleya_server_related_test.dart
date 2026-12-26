/// The titles around a title on a Pleya Server (C-08, S28.6 and S28.8): the
/// titles of one person and related ones, only where the server offers them,
/// and never one of a library the profile hides.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/models/pleya_server/pleya_wire_library.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/pleya_server_mappers.dart';
import 'package:pleya/services/recommendations/library_visibility.dart';

import 'pleya_fake_server.dart';

class _Failing extends http.BaseClient {
  _Failing(this._inner, this._fails);
  final http.Client _inner;
  final bool Function(Uri url) _fails;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      _fails(request.url) ? http.StreamedResponse(const Stream.empty(), 503) : _inner.send(request);
}

Map<String, dynamic> _person(String name, int? number, {String role = 'actor'}) => {
  'name': name,
  'role': role,
  'character': role == 'actor' ? 'Rol' : null,
  if (number != null) 'external_ids': {'tmdb': number},
};

/// Two visible libraries and one that a profile may hide, with an actor in all
/// three. `mist` is the title whose page is open.
PleyaFakeServer _server({bool offered = true, int pageSizeCap = 100}) {
  final fake = PleyaFakeServer(pageSizeCap: pageSizeCap)
    ..filtersCapability = true
    ..relatedItemsCapability = offered
    ..personItemsCapability = offered
    ..addLibrary(id: 'films', title: 'Films', kind: 'movies')
    ..addLibrary(id: 'series', title: 'Series', kind: 'shows')
    ..addLibrary(id: 'kast', title: 'Kast', kind: 'movies');
  for (final (id, library) in [
    ('mist', 'films'),
    ('haven', 'films'),
    ('wad', 'series'),
    ('zolder', 'kast'),
    ('los', 'films'),
  ]) {
    fake.addItem(
      id: id,
      kind: library == 'series' ? 'show' : 'movie',
      title: 'Titel $id',
      libraryId: library,
      year: 2020,
    )['people'] = [
      if (id != 'los') _person('Noor Zand', 71),
      _person('Zonder Nummer', null),
    ];
  }
  fake.relatedIds['mist'] = ['zolder', 'haven'];
  return fake;
}

void main() {
  Future<PleyaServerClient> clientOf(PleyaFakeServer fake, {bool Function(Uri url)? fails}) async {
    final client = PleyaServerClient.create(
      fake.connection(),
      httpClientFactory: fails == null ? fake.asHttpClient : () => _Failing(fake.asHttpClient(), fails),
    );
    addTearDown(client.close);
    await client.refreshCapabilities();
    return client;
  }

  group('what the server offers', () {
    test('an actor gets the number that opens their page, someone without one does not', () async {
      final client = await clientOf(_server());
      final roles = (await client.fetchItem('mist'))!.roles!;
      expect([for (final role in roles) (role.tag, role.id)], [('Noor Zand', 'tmdb:71'), ('Zonder Nummer', null)]);
    });

    test('the contract example: the number is on the actor only, never on the film', () {
      final wire = PleyaItem.fromJson(
        jsonDecode(File('docs/pleya-protocol/v1/examples/item_movie_with_provider_facts.json').readAsStringSync())
            as Map<String, dynamic>,
      );
      final film = PleyaServerMappers.mediaItem(wire, serverId: 'srv-p', personPages: true);
      expect(film.roles!.single.id, 'tmdb:6384');
      final stored = film.toJson()..remove('roles');
      expect(jsonEncode(stored), isNot(contains('6384')));
    });

    test('a number the route does not take is no number', () async {
      final fake = _server();
      fake.items['mist']!['people'] = [
        _person('Te Groot', 1000000000),
        _person('Nul', 0),
        {..._person('Tekst', null), 'external_ids': 'tmdb:5'},
        _person('Goed', 999999999),
      ];
      final roles = (await (await clientOf(fake)).fetchItem('mist'))!.roles!;
      expect([for (final role in roles) role.id], [null, null, null, 'tmdb:999999999']);
    });

    test("a person's number is not a number of the title", () async {
      final fake = _server();
      final item = (await (await clientOf(fake)).fetchItem('mist'))!;
      final ids = await (await clientOf(fake)).fetchExternalIds('mist');
      expect(ids.tmdb, isNull);
      expect(item.guid ?? '', isNot(contains('71')));
    });

    test('the films and series of a person, by title, with the count', () async {
      final client = await clientOf(_server());
      final page = await client.fetchPersonMediaPage('tmdb:71', start: 0, size: 200);
      expect([for (final item in page.items) item.id], ['haven', 'mist', 'wad', 'zolder']);
      expect(page.totalCount, 4);
      expect((await client.fetchPersonMediaPage('tmdb:999')).items, isEmpty);
    });

    test('a server with small pages is read to the end, and the count is right on the first page', () async {
      final fake = _server(pageSizeCap: 3);
      final client = await clientOf(fake);
      final first = await client.fetchPersonMediaPage('tmdb:71', start: 0, size: 2);
      expect([for (final item in first.items) item.id], ['haven', 'mist']);
      expect(first.totalCount, 4);
      final rest = await client.fetchPersonMediaPage('tmdb:71', start: 2, size: 2);
      expect([for (final item in rest.items) item.id], ['wad', 'zolder']);
      expect(rest.offset, 2);
    });

    test('related titles are one row, and no row without any', () async {
      final client = await clientOf(_server());
      final hub = (await client.fetchRelatedHubs('mist')).single;
      expect([for (final item in hub.items) item.id], ['haven', 'zolder']);
      expect((hub.type, hub.more, hub.size), ('movie', false, 2));
      expect(await client.fetchRelatedHubs('haven'), isEmpty);
    });

    test('no answer is an error, not an empty list', () async {
      final client = await clientOf(
        _server(),
        fails: (url) => url.path.contains('/people/') || url.path.endsWith('/related'),
      );
      await expectLater(client.fetchPersonMediaPage('tmdb:71'), throwsStateError);
      await expectLater(client.fetchRelatedHubs('mist'), throwsStateError);
    });

    test('Home keeps its seeds: the related titles are for the page', () async {
      expect((await clientOf(_server())).capabilities.relatedHubs, isFalse);
    });
  });

  test('a server that does not offer it is not asked, and nobody has a page', () async {
    final fake = _server(offered: false);
    final client = await clientOf(fake);
    expect([for (final role in (await client.fetchItem('mist'))!.roles!) role.id], [null, null]);
    fake.requests.clear();
    final page = await client.fetchPersonMediaPage('tmdb:71');
    expect(page.items, isEmpty);
    expect(page.totalCount, 0);
    expect(await client.fetchPersonMedia('tmdb:71'), isEmpty);
    expect(await client.fetchRelatedHubs('mist'), isEmpty);
    expect(fake.requests, isEmpty);
  });

  group('a profile that hides a library', () {
    const hidden = {'srv-1:kast'};

    Future<(PleyaServerClient, DataAggregationService, ProfileLibraryFilter)> profile(
      PleyaFakeServer fake, {
      bool Function(Uri url)? fails,
      Set<String> hides = hidden,
    }) async {
      final client = await clientOf(fake, fails: fails);
      final manager = MultiServerManager()..debugRegisterClientForTesting(client);
      addTearDown(manager.dispose);
      final filter = await ProfileLibraryListings().filter([client], () async => hides);
      return (client, DataAggregationService(manager), filter);
    }

    test("sees none of its titles on a person's page, and all others", () async {
      final (client, service, filter) = await profile(_server());
      final items = await fetchAdmittedPersonMedia(
        client,
        'tmdb:71',
        filter,
        placed: (items) => service.admittedTitles(client, items, filter),
      );
      expect(
        [for (final item in items) (item.id, item.libraryId)],
        [('haven', 'films'), ('mist', 'films'), ('wad', null)],
        reason: 'the hidden library holds films only, so a series needs no place',
      );
    });

    test('nor among the related titles', () async {
      final (client, service, filter) = await profile(_server());
      final hub = (await client.fetchRelatedHubs('mist')).single;
      expect([for (final item in await service.admittedTitles(client, hub.items, filter)) item.id], ['haven']);
    });

    test('a title no library names stays out', () async {
      final fake = _server();
      fake.libraryItems['films']!.remove('haven');
      final (client, service, filter) = await profile(fake);
      final hub = (await client.fetchRelatedHubs('mist')).single;
      expect(await service.admittedTitles(client, hub.items, filter), isEmpty);
    });

    test('and one that nothing can place', () async {
      final (client, _, filter) = await profile(_server());
      final items = await fetchAdmittedPersonMedia(client, 'tmdb:71', filter);
      expect([for (final item in items) item.id], ['wad'], reason: 'the hidden library holds films only');
    });

    test('no answer from the libraries is an error, not an empty page', () async {
      final (client, service, filter) = await profile(
        _server(),
        fails: (url) => RegExp(r'/libraries/[^/]+/items').hasMatch(url.path),
        hides: const {'srv-1:kast', 'srv-1:series'},
      );
      final all = await client.fetchPersonMedia('tmdb:71');
      await expectLater(service.admittedTitles(client, all, filter), throwsStateError);
    });

    test('one that hides nothing costs no request about libraries', () async {
      final fake = _server();
      final (client, service, filter) = await profile(fake, hides: const {});
      fake.requests.clear();
      final items = await fetchAdmittedPersonMedia(
        client,
        'tmdb:71',
        filter,
        placed: (items) => service.admittedTitles(client, items, filter),
      );
      expect(items, hasLength(4));
      expect(fake.requests.where((path) => path.contains('/libraries')), isEmpty);
    });
  });
}
