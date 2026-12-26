part of '../../pleya_server_client.dart';

/// The titles around a title: those of one person, and related ones (S28.6 and
/// S28.8). A server that does not offer a route is not asked for it, and the
/// row or page is then absent, as it was before.
///
/// Both routes only list what the account may see, and neither says which
/// library a title is in. What the profile hides on this device is the
/// caller's to leave out ([LibraryLookupClient]).
mixin _PleyaServerRelatedMethods on _PleyaServerRequests, _PleyaServerBrowseMethods {
  /// More than one person has in any library; a bound, not a page.
  static const int _mostTitlesOfPerson = 2000;

  /// All a server gives: it keeps the first twenty recommendations of a title.
  static const int _mostRelated = 20;

  Future<List<MediaItem>> fetchPersonMedia(String personId) async => (await fetchPersonMediaPage(personId)).items;

  /// [personId] is `tmdb:<n>`, as `PleyaServerMappers` puts it on a role.
  ///
  /// The server gives no total, so the list is read to its end and [start] and
  /// [size] cut from that. Nearly always that is one request.
  Future<LibraryPage<MediaItem>> fetchPersonMediaPage(
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    if (!wireCapabilities.personItems) return const LibraryPage(items: [], totalCount: 0);
    final all = await _titlesAt(
      '/people/${Uri.encodeComponent(personId)}/items',
      scope: 'person:$personId',
      limit: _mostTitlesOfPerson,
      abort: abort,
    );
    final from = start ?? 0;
    return LibraryPage(items: all.skip(from).take(size ?? all.length).toList(), totalCount: all.length, offset: from);
  }

  /// One row, under the name Jellyfin's gets. All of what there is: the order
  /// is by title, so a shorter list would not be the best of it.
  Future<List<MediaHub>> fetchRelatedHubs(String id, {int count = 10}) async {
    if (!wireCapabilities.relatedItems) return const [];
    final items = await _titlesAt(
      '/items/${Uri.encodeComponent(id)}/related',
      scope: 'related:$id',
      limit: _mostRelated,
    );
    if (items.isEmpty) return const [];
    return [
      MediaHub(
        id: 'item.$id.similar',
        identifier: 'item.$id.similar',
        title: t.discover.moreLikeThis,
        type: _hubItemsType(items),
        items: items,
        size: items.length,
        serverId: serverId.toString(),
        serverName: serverName,
      ),
    ];
  }

  /// Throws when a page does not arrive: that is not an empty list.
  Future<List<MediaItem>> _titlesAt(
    String path, {
    required String scope,
    required int limit,
    AbortController? abort,
  }) async => (await _walkPage(
    path: path,
    ledgerKey: PleyaServerCursorLedger.key(scope: scope, sort: 'title'),
    offset: 0,
    limit: limit,
    itemFilter: (_) => true,
    abort: abort,
  )).items;
}
