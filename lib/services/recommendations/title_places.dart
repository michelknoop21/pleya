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

/// What a profile may see of a list. [complete] is false when it is not known
/// whether a title that was left out is in a visible library; [answered] when no
/// library said a thing.
typedef VisibleTitles = ({List<MediaItem> items, bool complete, bool answered});

/// Asks one library for its part of a list.
typedef AskLibrary = Future<List<MediaItem>> Function(LibraryListsClient client, MediaLibrary library);

/// The part of a list of the given server that the active profile may see;
/// `inLibrary` asks for the same list of one library.
typedef VisibleTitlesOf =
    Future<VisibleTitles> Function(MediaServerClient client, List<MediaItem> items, AskLibrary inLibrary);

/// [VisibleTitlesOf] for a choice of hidden libraries the caller holds.
typedef VisibleTitlesFor =
    Future<VisibleTitles> Function(
      MediaServerClient client,
      List<MediaItem> items,
      Set<String> hiddenLibraryKeys,
      AskLibrary inLibrary,
    );

/// Finds out which library the titles of a whole-server list are in, for the
/// backends whose lists do not say so ([LibraryScopedClient]).
///
/// The list itself is fetched as for anyone else. Only on a server where the
/// profile hides a library that can hold such a title are the visible ones
/// asked: for the same list of that library ([listed]), or where the server
/// cannot give it, which of the titles it has ([lookedUp]). A title none of
/// them claims stays out.
///
/// What a library said is remembered, so one that is slow or silent does not
/// take the titles it placed before off the screen, and what was looked up is
/// not looked up again for a while.
class TitlePlaces {
  TitlePlaces({DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// How long a list that has something to show waits for the libraries.
  static const Duration patience = Duration(seconds: 3);

  /// And one that would otherwise be empty.
  static const Duration patienceWhenEmpty = Duration(seconds: 8);

  static const Duration _fresh = Duration(minutes: 15);
  static const int _mostKept = 5000;

  final DateTime Function() _now;

  /// Per title: the library that holds it, or null when none of [asked] did;
  /// not [sure] when one of those could not tell.
  final Map<String, ({String? libraryId, Set<String> asked, bool sure, DateTime at})> _places = {};

  /// Takes over the places of [items] that were shown before, as a fallback for
  /// libraries that do not answer. They are asked about again.
  void remember(Iterable<MediaItem> items) {
    for (final item in items) {
      final (:serverId, :libraryId) = (serverId: item.serverId, libraryId: item.libraryId);
      if (serverId == null || libraryId == null) continue;
      _places.putIfAbsent(
        _keyOf(serverId, _titleOf(item).id),
        () => (libraryId: libraryId, asked: const {}, sure: true, at: DateTime.fromMillisecondsSinceEpoch(0)),
      );
    }
  }

  /// The part of [items], a list of the whole server, that [filter] lets this
  /// profile see, in the same order.
  ///
  /// Throws when the server's libraries are unknown.
  Future<VisibleTitles> visible(
    MediaServerClient client,
    List<MediaItem> items,
    ProfileLibraryFilter filter,
    AskLibrary inLibrary, {
    Duration patience = patience,
  }) async => switch (client) {
    LibraryListsClient() => listed(client, items, filter, (library) => inLibrary(client, library), patience: patience),
    LibraryLookupClient() => lookedUp(client, items, filter, patience: patience),
    _ => named(client, items, filter),
  };

  /// [visible] for a server whose titles name their library themselves.
  static VisibleTitles named(MediaServerClient client, List<MediaItem> items, ProfileLibraryFilter filter) =>
      (items: visibleMatchesFromServer(items, client.serverId, filter.hiddenKeys), complete: true, answered: true);

  /// [visible] by looking the titles up in the libraries.
  Future<VisibleTitles> lookedUp(
    LibraryLookupClient client,
    List<MediaItem> items,
    ProfileLibraryFilter filter, {
    Duration patience = patience,
  }) async {
    final serverId = client.serverId.toString();
    if (hiddenKeysOf(serverId, filter.hiddenKeys).isEmpty) return (items: items, complete: true, answered: true);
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
    bool complete() => own.every((item) {
      if (filter.admits(item) || filter.isInHiddenLibrary(item) || placeOf(item) != null) return true;
      final title = _titleOf(item);
      return !open.containsKey(title.id) && (_places[_keyOf(serverId, title.id)]?.sure ?? false);
    });
    if (open.isEmpty) return (items: admitted(), complete: complete(), answered: true);

    final silent = <String>{};
    final asked = [
      for (final library in libraries.values)
        if (open.values.any((title) => filter.canHold(library, title.kind))) library,
    ];
    if (asked.length > kMostLibrariesAsked) {
      appLogger.w('Placing titles: asking $kMostLibrariesAsked of ${asked.length} libraries on $serverId');
    }
    final unsure = <String>{
      for (final library in asked.skip(kMostLibrariesAsked))
        for (final title in open.values)
          if (filter.canHold(library, title.kind)) title.id,
    };
    // Not remembered: the next look asks for these again.
    final unanswered = <String>{};
    var answers = 0;
    Future<void> ask(MediaLibrary library) async {
      final titles = [
        for (final title in open.values)
          if (filter.canHold(library, title.kind)) title,
      ];
      if (titles.isEmpty) return;
      try {
        unsure.addAll(
          await client.titlesInLibrary(
            library,
            titles,
            found: (id) {
              if (open.remove(id) == null) return;
              answers++;
              _keep(_keyOf(serverId, id), libraryId: library.id);
            },
            unanswered: unanswered.add,
          ),
        );
        answers++;
      } catch (e, st) {
        silent.add(library.id);
        appLogger.w('Placing titles failed for ${library.globalKey}', error: e, stackTrace: st);
      }
    }

    final done = askPerLibrary(asked.take(kMostLibrariesAsked).toList(), ask).then((_) {
      bool stays(LibraryTitle title) =>
          unanswered.contains(title.id) || silent.any((id) => filter.canHold(libraries[id]!, title.kind));
      for (final title in open.values) {
        if (stays(title)) continue;
        _keep(_keyOf(serverId, title.id), libraryId: null, asked: allIds, sure: !unsure.contains(title.id));
      }
      open.removeWhere((id, title) => !stays(title));
      return true;
    });
    await _inTime(done, patience, empty: () => admitted().isEmpty);
    return (items: admitted(), complete: complete(), answered: open.isEmpty || answers > 0);
  }

  /// [visible] from the same list per library, which [inLibrary] asks for.
  ///
  /// [whole] is the list of the whole server. It gives the order, and fills in
  /// for a library that is slow or silent with the titles that were in there
  /// before. [onLate] is called when a title that was left out comes with an
  /// answer after the wait.
  Future<VisibleTitles> listed(
    LibraryScopedClient client,
    List<MediaItem> whole,
    ProfileLibraryFilter filter,
    Future<List<MediaItem>> Function(MediaLibrary library) inLibrary, {
    Duration patience = patience,
    void Function()? onLate,
  }) async {
    final serverId = client.serverId.toString();
    final own = [for (final item in whole) item.serverId == serverId ? item : item.copyWith(serverId: serverId)];
    final libraries = filter.librariesToAsk(serverId);
    if (libraries == null) return (items: own.where(filter.admits).toList(), complete: true, answered: true);

    final lists = <String, List<MediaItem>>{};
    var waiting = true;
    var late = false;
    Future<void> ask(MediaLibrary library) async {
      try {
        final items = await inLibrary(library);
        for (final item in items) {
          final key = _keyOf(serverId, _titleOf(item).id);
          // Known from before means it was on the row without this answer.
          late |= !waiting && _places[key]?.libraryId != library.id;
          _keep(key, libraryId: library.id);
        }
        lists[library.id] = items;
      } catch (e, st) {
        appLogger.w('Listing failed for ${library.globalKey}', error: e, stackTrace: st);
      }
    }

    List<MediaItem> seen() {
      final byId = {for (final library in libraries) library.id: library};
      final holder = <String, MediaLibrary>{};
      for (final library in libraries) {
        for (final item in lists[library.id] ?? const <MediaItem>[]) {
          holder.putIfAbsent(item.id, () => library);
        }
      }
      MediaItem? from(MediaItem item) {
        var library = holder[item.id];
        if (library == null) {
          if (filter.isInHiddenLibrary(item)) return null;
          if (filter.admits(item)) return item;
          library = byId[_places[_keyOf(serverId, _titleOf(item).id)]?.libraryId];
          // One that answered without it no longer has it on the list.
          if (library == null || lists.containsKey(library.id)) return null;
        }
        return item.copyWith(libraryId: library.id, libraryTitle: library.title);
      }

      final items = [for (final item in own) ?from(item)];
      // What the hidden libraries pushed off the end of the whole list. The
      // callers of a list that has an end put it in order themselves.
      final placed = {for (final item in items) item.id};
      items.addAll([
        for (final item in lists.values.expand((list) => list))
          if (placed.add(item.id)) item,
      ]);
      return items;
    }

    if (libraries.length > kMostLibrariesAsked) {
      appLogger.w('Listing: asking $kMostLibrariesAsked of ${libraries.length} libraries on $serverId');
    }
    final done = askPerLibrary(libraries.take(kMostLibrariesAsked).toList(), ask).then((_) => true);
    final inTime = await _inTime(done, patience, empty: () => seen().isEmpty);
    waiting = false;
    if (!inTime && onLate != null) {
      unawaited(
        done.then((_) {
          if (late) onLate();
        }),
      );
    }
    return (items: seen(), complete: lists.length == libraries.length, answered: libraries.isEmpty || lists.isNotEmpty);
  }

  /// Waits for [done] as long as [patience], or [patienceWhenEmpty] while there
  /// is nothing to show.
  static Future<bool> _inTime(Future<bool> done, Duration patience, {required bool Function() empty}) async {
    if (await done.timeout(patience, onTimeout: () => false)) return true;
    if (patienceWhenEmpty <= patience || !empty()) return false;
    return done.timeout(patienceWhenEmpty - patience, onTimeout: () => false);
  }

  void _keep(String key, {required String? libraryId, Set<String> asked = const {}, bool sure = true}) {
    if (_places.length >= _mostKept) _places.clear();
    _places[key] = (libraryId: libraryId, asked: asked, sure: sure, at: _now());
  }

  static String _keyOf(String serverId, String id) => buildGlobalKey(ServerId(serverId), id);

  /// What to look for: a season or an episode is where its series is. A list
  /// that does not name the series of an episode does name its season.
  static LibraryTitle _titleOf(MediaItem item) => switch (item.kind) {
    MediaKind.episode when (item.grandparentId ?? item.parentId) != null => (
      id: (item.grandparentId ?? item.parentId)!,
      kind: MediaKind.show,
      item: null,
    ),
    MediaKind.season when item.parentId != null => (id: item.parentId!, kind: MediaKind.show, item: null),
    _ => (
      id: item.id,
      kind: item.kind,
      item: item.kind == MediaKind.movie || item.kind == MediaKind.show ? item : null,
    ),
  };
}
