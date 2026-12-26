import 'dart:async';

import '../../media/ids.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_library.dart';
import '../../media/media_server_client.dart';
import '../../utils/app_logger.dart';
import '../../utils/global_key_utils.dart';
import '../unified_catalog/source_resolver.dart' show visibleMatchesFromServer;
import 'library_visibility.dart';

/// What a profile may see of a list. [complete] is false when a library did not
/// say in time whether it holds a title that was left out; [answered] when none
/// did.
typedef VisibleTitles = ({List<MediaItem> items, bool complete, bool answered});

/// The part of a list of the given server that the active profile may see.
typedef VisibleTitlesOf = Future<VisibleTitles> Function(MediaServerClient client, List<MediaItem> items);

/// Finds out which library the titles of a whole-server list are in, for the
/// backends whose lists do not say so ([LibraryScopedClient]).
///
/// The list itself is fetched as for anyone else. Only on a server where the
/// profile hides a library that can hold such a title are the visible ones
/// asked which of them they have. A title none of them claims stays out.
///
/// What a library said is remembered, so a list that is fetched again and again
/// costs nothing extra, and a library that is slow or silent does not take the
/// titles it placed before off the screen.
class TitlePlaces {
  TitlePlaces({DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// How long a list that has something to show waits for the libraries.
  static const Duration patience = Duration(seconds: 3);

  /// And one that would otherwise be empty.
  static const Duration patienceWhenEmpty = Duration(seconds: 8);

  static const Duration _fresh = Duration(minutes: 15);
  static const int _mostKept = 5000;

  final DateTime Function() _now;

  /// Per title: the library that holds it, or null when none of [asked] did.
  final Map<String, ({String? libraryId, Set<String> asked, DateTime at})> _places = {};

  /// Takes over the places of [items] that were shown before, as a fallback for
  /// libraries that do not answer. They are asked about again.
  void remember(Iterable<MediaItem> items) {
    for (final item in items) {
      final (:serverId, :libraryId) = (serverId: item.serverId, libraryId: item.libraryId);
      if (serverId == null || libraryId == null) continue;
      _places.putIfAbsent(
        _keyOf(serverId, _titleOf(item).id),
        () => (libraryId: libraryId, asked: const {}, at: DateTime.fromMillisecondsSinceEpoch(0)),
      );
    }
  }

  /// The part of [items], all listed by [client], that [filter] lets this
  /// profile see, in the same order.
  ///
  /// [onLate] is called when a title that was left out is placed after all,
  /// once the wait was over. Throws when the server's libraries are unknown.
  Future<VisibleTitles> visible(
    MediaServerClient client,
    List<MediaItem> items,
    ProfileLibraryFilter filter, {
    Duration patience = patience,
    void Function()? onLate,
  }) async {
    final serverId = client.serverId.toString();
    if (hiddenKeysOf(serverId, filter.hiddenKeys).isEmpty) return (items: items, complete: true, answered: true);
    if (client is! LibraryScopedClient) {
      return (
        items: visibleMatchesFromServer(items, client.serverId, filter.hiddenKeys),
        complete: true,
        answered: true,
      );
    }
    final own = [for (final item in items) item.serverId == serverId ? item : item.copyWith(serverId: serverId)];
    final libraries = {for (final library in filter.visibleLibraries(serverId)) library.id: library};
    final allIds = libraries.keys.toSet();
    final now = _now();

    String? placeOf(MediaItem item) {
      final id = _places[_keyOf(serverId, _titleOf(item).id)]?.libraryId;
      return libraries.containsKey(id) ? id : null;
    }

    List<MediaItem> admitted() => [
      for (final item in own)
        if (filter.admits(item))
          item
        else if (!filter.isInHiddenLibrary(item))
          if (placeOf(item) case final id?) item.copyWith(libraryId: id, libraryTitle: libraries[id]!.title),
    ];

    final open = <String, LibraryTitle>{};
    for (final item in own) {
      if (filter.admits(item) || filter.isInHiddenLibrary(item)) continue;
      final title = _titleOf(item);
      final known = _places[_keyOf(serverId, title.id)];
      final settled =
          known != null &&
          now.difference(known.at) < _fresh &&
          (known.libraryId == null ? known.asked.containsAll(allIds) : libraries.containsKey(known.libraryId));
      if (!settled) open[title.id] = title;
    }
    if (open.isEmpty) return (items: admitted(), complete: true, answered: true);

    final silent = <String>{};
    final asked = [
      for (final library in libraries.values)
        if (open.values.any((title) => filter.canHold(library, title.kind))) library,
    ];
    if (asked.length > kMostLibrariesAsked) {
      appLogger.w('Placing titles: asking $kMostLibrariesAsked of ${asked.length} libraries on $serverId');
      silent.addAll(asked.skip(kMostLibrariesAsked).map((library) => library.id));
    }
    var answers = 0;
    var waiting = true;
    var late = false;
    Future<void> ask(MediaLibrary library) async {
      final titles = [
        for (final title in open.values)
          if (filter.canHold(library, title.kind)) title,
      ];
      if (titles.isEmpty) return;
      try {
        final held = await client.titlesInLibrary(library, titles);
        answers++;
        for (final id in held) {
          if (open.remove(id) == null) continue;
          _keep(_keyOf(serverId, id), libraryId: library.id, asked: const {});
          late |= !waiting;
        }
      } catch (e, st) {
        silent.add(library.id);
        appLogger.w('Placing titles failed for ${library.globalKey}', error: e, stackTrace: st);
      }
    }

    final done = askPerLibrary(asked.take(kMostLibrariesAsked).toList(), ask).then((_) {
      for (final title in open.values) {
        if (silent.any((id) => filter.canHold(libraries[id]!, title.kind))) continue;
        _keep(_keyOf(serverId, title.id), libraryId: null, asked: allIds);
      }
      return true;
    });
    var inTime = await done.timeout(patience, onTimeout: () => false);
    if (!inTime && patienceWhenEmpty > patience && admitted().isEmpty) {
      inTime = await done.timeout(patienceWhenEmpty - patience, onTimeout: () => false);
    }
    waiting = false;
    if (!inTime && onLate != null) {
      unawaited(
        done.then((_) {
          if (late) onLate();
        }),
      );
    }
    return (
      items: admitted(),
      complete: open.isEmpty || (inTime && silent.isEmpty),
      answered: open.isEmpty || answers > 0,
    );
  }

  void _keep(String key, {required String? libraryId, required Set<String> asked}) {
    if (_places.length >= _mostKept) _places.clear();
    _places[key] = (libraryId: libraryId, asked: asked, at: _now());
  }

  static String _keyOf(String serverId, String id) => buildGlobalKey(ServerId(serverId), id);

  /// What to look for: a season or an episode is where its series is.
  static LibraryTitle _titleOf(MediaItem item) => switch (item.kind) {
    MediaKind.episode when item.grandparentId != null => (id: item.grandparentId!, kind: MediaKind.show, year: null),
    MediaKind.season when item.parentId != null => (id: item.parentId!, kind: MediaKind.show, year: null),
    _ => (id: item.id, kind: item.kind, year: item.kind == MediaKind.episode ? null : item.year),
  };
}
