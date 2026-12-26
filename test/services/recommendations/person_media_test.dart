import 'dart:convert';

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
import 'package:pleya/services/recommendations/library_visibility.dart';
import 'package:pleya/utils/media_server_http_client.dart';

/// Jellyfin and Emby name the folder of a title and not its library, so the
/// page of a person asks per visible library where each title is.
class _Many implements LibraryScopedClient {
  final asked = <String>[];

  @override
  ServerId get serverId => ServerId('srv');

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => [
    for (var i = 0; i < 40; i++)
      MediaLibrary(id: 'x$i', backend: MediaBackend.jellyfin, title: 'x$i', kind: MediaKind.movie, serverId: 'srv'),
  ];

  @override
  Future<LibraryPage<MediaItem>> fetchPersonMediaPage(
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async => LibraryPage(items: [for (var i = 0; i < 40; i++) _film(i, null)], totalCount: 40);

  @override
  Future<LibraryPage<MediaItem>> fetchPersonMediaPageInLibrary(
    String libraryId,
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    asked.add(libraryId);
    return LibraryPage(items: [_film(int.parse(libraryId.substring(1)), libraryId)], totalCount: 1);
  }

  static MediaItem _film(int i, String? library) =>
      MediaItem(id: '$i', backend: MediaBackend.jellyfin, kind: MediaKind.movie, serverId: 'srv', libraryId: library);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('of very many libraries a few dozen are asked; the rest is left out', () async {
    final client = _Many();
    final filter = await ProfileLibraryListings().filter([client], () async => {'srv:x0'});
    final items = await fetchAdmittedPersonMedia(client, 'p', filter);
    expect(client.asked, hasLength(24));
    expect(items.map((i) => i.id), [for (var i = 1; i <= 24; i++) '$i']);
  });

  http.Response json(Object body) =>
      http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});

  /// 500 titles, in the server's order: two in the visible libraries, then one
  /// in the hidden one.
  String libraryOf(int i) => const ['main', 'tv', 'kids'][i % 3];

  JellyfinClient server({required bool emby, required List<Uri> asked, String? failing}) {
    final client = JellyfinClient.forTesting(
      connection: JellyfinConnection(
        id: 'srv/user-1',
        baseUrl: 'https://jf.example.com',
        serverName: 'Home',
        serverMachineId: 'srv',
        userId: 'user-1',
        userName: 'user',
        accessToken: 'token',
        deviceId: 'device',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        isEmby: emby,
      ),
      httpClient: MockClient((req) async {
        asked.add(req.url);
        if (req.url.path == '/Users/user-1/Views') {
          return json({
            'Items': [
              {'Id': 'main', 'Name': 'main', 'CollectionType': 'movies'},
              {'Id': 'tv', 'Name': 'tv', 'CollectionType': 'tvshows'},
              {'Id': 'kids', 'Name': 'kids', 'CollectionType': 'movies'},
              {'Id': 'songs', 'Name': 'songs', 'CollectionType': 'music'},
            ],
          });
        }
        final query = req.url.queryParameters;
        final parent = query['ParentId'];
        if (parent != null && parent == failing) return http.Response('busy', 500);
        final titles = [
          for (var i = 0; i < 500; i++)
            if (parent == null || libraryOf(i) == parent)
              {'Id': '$i', 'Name': '$i', 'Type': i % 3 == 1 ? 'Series' : 'Movie', 'ParentId': 'folder-$i'},
        ];
        return json({
          'Items': titles.skip(int.parse(query['StartIndex']!)).take(int.parse(query['Limit']!)).toList(),
          'TotalRecordCount': titles.length,
        });
      }),
    );
    addTearDown(client.close);
    return client;
  }

  for (final emby in [false, true]) {
    test('${emby ? 'Emby' : 'Jellyfin'}: all visible titles, in the order of the server', () async {
      final asked = <Uri>[];
      final client = server(emby: emby, asked: asked);
      final filter = await ProfileLibraryListings().filter([client], () async => {'srv:kids'});
      final items = await fetchAdmittedPersonMedia(client, 'p', filter);
      expect(items.map((i) => i.id), [
        for (var i = 0; i < 500; i++)
          if (i % 3 != 2) '$i',
      ]);
      expect({for (final i in items) i.libraryId}, {'main', 'tv'});
      expect({for (final u in asked) u.queryParameters['ParentId']}..remove(null), {
        'main',
        'tv',
      }, reason: 'neither the hidden library nor music');
    });
  }

  test('hiding music asks nothing extra', () async {
    final asked = <Uri>[];
    final client = server(emby: false, asked: asked);
    final filter = await ProfileLibraryListings().filter([client], () async => {'srv:songs'});
    expect(await fetchAdmittedPersonMedia(client, 'p', filter), hasLength(500));
    expect(asked.where((u) => u.queryParameters.containsKey('ParentId')), isEmpty);
  });

  test('a library that does not answer is an error, not a shorter page', () async {
    final client = server(emby: false, asked: [], failing: 'tv');
    final filter = await ProfileLibraryListings().filter([client], () async => {'srv:kids'});
    await expectLater(fetchAdmittedPersonMedia(client, 'p', filter), throwsA(anything));
  });
}
