import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_filter_result.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_filter.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/services/unified_catalog/source_cursor.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/widgets/tv/tv_catalog_filter_model.dart';

/// The filter session behind every tv filter surface, without a surface.
///
/// Until F1 (22 December 2026) these behaviours were proven through the centred
/// two-zone filter panel in `tv_catalog_foundation_test.dart`. That panel is
/// gone; the side panel draws the same [TvCatalogFilterModel]. What a category
/// offers, what is left out and when a choice counts was never the panel's to
/// decide, so the cases live here now and drive the model directly: a row is
/// pressed through its `onPressed`, and "Apply" is reading [TvCatalogFilterModel.draft],
/// which is the one thing every surface hands on when the viewer applies.

/// A client that answers exactly one question: which filter values a library
/// has. That is the only method `loadUnifiedFilterOptions` calls on a non-Plex
/// client, so this is the whole seam and not a stand-in for a backend.
class _FilterValuesClient implements MediaServerClient {
  _FilterValuesClient({
    required this.genres,
    this.audioLanguages = const [],
    this.contentRatings = const [],
    this.release,
  });

  /// Null hangs forever, which is how the loading state is reached without a
  /// timer or a real network; a list resolves immediately.
  final List<String>? genres;
  final List<String> audioLanguages;
  final List<String> contentRatings;

  /// When set, the answer waits for it.
  final Completer<void>? release;

  @override
  Future<LibraryFilterResult> fetchLibraryFiltersWithValues(String libraryId) async {
    final answer = genres;
    if (answer == null) return Completer<LibraryFilterResult>().future;
    await release?.future;
    return Future.value(
      LibraryFilterResult(
        filters: const [],
        cachedValues: {
          'genre': [for (final genre in answer) MediaFilterValue(key: genre, title: genre)],
          'audioLanguage': [for (final code in audioLanguages) MediaFilterValue(key: code, title: code)],
          'contentRating': [for (final rating in contentRatings) MediaFilterValue(key: rating, title: rating)],
        },
      ),
    );
  }

  @override
  MediaBackend get backend => MediaBackend.jellyfin;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.jellyfin;

  @override
  ServerId get serverId => ServerId('nas');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TvCatalogFilterModel _model({
  required List<CatalogLibrary> libraries,
  UnifiedCatalogFilterSelection selection = UnifiedCatalogFilterSelection.empty,
  MediaServerClient? client,
}) {
  final model = TvCatalogFilterModel(
    selection: selection,
    capabilities: unifiedFilterCapabilitiesFor(libraries.map((l) => l.backend)),
    libraries: libraries,
    clientFor: (_) => client,
  );
  addTearDown(model.dispose);
  return model;
}

List<String> _labels(TvCatalogFilterModel model, TvCatalogFilterSection section) => [
  for (final row in model.rowsFor(section)) row.label,
];

/// The one row of [section] reading [label]. Looked up afresh on every call:
/// a spec is a snapshot of the draft at the moment it was built.
TvCatalogFilterRowSpec _row(TvCatalogFilterModel model, TvCatalogFilterSection section, String label) =>
    model.rowsFor(section).singleWhere((row) => row.label == label);

void main() {
  final libraries = <CatalogLibrary>[
    (
      serverId: ServerId('nas'),
      serverName: 'NAS',
      libraryId: '1',
      libraryTitle: 'Films 4K',
      backend: MediaBackend.plex,
    ),
    (
      serverId: ServerId('attic'),
      serverName: 'Zolder',
      libraryId: '2',
      libraryTitle: 'Movies',
      backend: MediaBackend.jellyfin,
    ),
  ];

  /// Plex and Jellyfin plus one backend that cannot filter at all.
  final withLocal = <CatalogLibrary>[
    ...libraries,
    (
      serverId: ServerId('shed'),
      serverName: 'Schuur',
      libraryId: '3',
      libraryTitle: 'Archief',
      backend: MediaBackend.local,
    ),
  ];

  group('the draft batches behind Apply', () {
    // Hoofdstuk 10.6's whole reason for the Apply button is that the grid must
    // not reload per remote click: a tick lands in the draft and nowhere else.
    test('a tick alone changes nothing until Apply', () {
      const selection = UnifiedCatalogFilterSelection(serverIds: {'attic'});
      final model = _model(libraries: libraries, selection: selection);
      var notified = 0;
      model.addListener(() => notified++);

      _row(model, TvCatalogFilterSection.status, t.unifiedCatalog.filters.unwatched).onPressed();
      _row(model, TvCatalogFilterSection.servers, 'NAS').onPressed();

      expect(model.draft.watchState, UnifiedWatchFilter.unwatched);
      expect(model.draft.serverIds, {'attic', 'nas'});
      expect(notified, 2, reason: 'the surface redraws its ticks from the draft');
      // What the caller passed in is what is still applied; backing out of the
      // surface discards the draft by simply not reading it.
      expect(selection.watchState, UnifiedWatchFilter.all);
      expect(selection.serverIds, {'attic'}, reason: 'a toggle must not write through the set it was given');
    });

    test('Apply returns exactly what was ticked', () {
      final model = _model(libraries: libraries);

      _row(model, TvCatalogFilterSection.servers, 'NAS').onPressed();

      expect(model.draft.serverIds, {'nas'});
      expect(model.draft.watchState, UnifiedWatchFilter.all);
      expect(model.draft.libraryKeys, isEmpty);
      expect(model.draft.genres, isEmpty);
      expect(model.activeCountFor(TvCatalogFilterSection.servers), 1);
    });

    test('a second press on a ticked row takes it out of the draft again', () {
      final model = _model(libraries: libraries);

      _row(model, TvCatalogFilterSection.servers, 'NAS').onPressed();
      expect(_row(model, TvCatalogFilterSection.servers, 'NAS').isSelected, isTrue);
      _row(model, TvCatalogFilterSection.servers, 'NAS').onPressed();

      expect(model.draft.serverIds, isEmpty);
      expect(model.draft.isEmpty, isTrue);
    });

    test('clearAll empties the draft and leaves the applied selection alone', () {
      const selection = UnifiedCatalogFilterSelection(genres: {'Comedy'}, watchState: UnifiedWatchFilter.unwatched);
      final model = _model(libraries: libraries, selection: selection);

      model.clearAll();

      expect(model.draft.isEmpty, isTrue);
      expect(selection.genres, {'Comedy'});
      expect(selection.watchState, UnifiedWatchFilter.unwatched);
    });
  });

  group('categories a backend cannot execute', () {
    // Hoofdstuk 10.4's capability rule: a backend that cannot execute a
    // refinement takes that category out altogether, and one quiet line says
    // something was left out. Greying the category and apologising under it was
    // the first build, and it is what put three dead headings in front of the
    // two categories that still worked.
    test('a backend that cannot filter omits genre, year and status, not servers', () {
      final model = _model(libraries: withLocal);

      for (final omitted in [
        TvCatalogFilterSection.genre,
        TvCatalogFilterSection.year,
        TvCatalogFilterSection.status,
      ]) {
        expect(model.availableSections, isNot(contains(omitted)), reason: '$omitted cannot be executed');
        expect(model.menuSections, isNot(contains(omitted)), reason: '$omitted cannot be executed');
      }
      expect(model.hasUnsupportedSections, isTrue, reason: 'this is what the "some unavailable" line hangs on');
      // The source categories are backend-independent — they are executed by
      // leaving a cursor out of the merge — so they stay live.
      expect(model.availableSections, [TvCatalogFilterSection.servers, TvCatalogFilterSection.libraries]);
      expect(model.menuSections, containsAll([TvCatalogFilterSection.servers, TvCatalogFilterSection.libraries]));
      expect(_labels(model, TvCatalogFilterSection.servers), contains('Schuur'));
    });

    // The other half of the rule, and the reason omitting is safe: a suppressed
    // refinement is not applied, but the user's stored choice survives the
    // round trip, so excluding the server that suppressed it brings both the
    // category and the old selection back.
    test('an omitted category keeps its stored selection through Apply', () {
      final model = _model(
        libraries: withLocal,
        selection: const UnifiedCatalogFilterSelection(genres: {'Comedy'}, watchState: UnifiedWatchFilter.unwatched),
      );

      expect(model.draft.genres, {'Comedy'}, reason: 'a suppressed refinement is not thrown away');
      expect(model.draft.watchState, UnifiedWatchFilter.unwatched);

      // And it survives a tick in a category that is still there.
      _row(model, TvCatalogFilterSection.servers, 'Schuur').onPressed();
      expect(model.draft.genres, {'Comedy'});
      expect(model.draft.watchState, UnifiedWatchFilter.unwatched);
      expect(model.draft.serverIds, {'shed'});
    });

    // Opening on a category this source set cannot execute must not leave the
    // initial focus on nothing: it falls back to the first entry, which is
    // always one of the two unconditional source categories.
    test('opening on a suppressed category falls back to the first available one', () {
      final model = _model(libraries: withLocal);

      expect(model.resolveInitialSection(TvCatalogFilterSection.genre), TvCatalogFilterSection.servers);
      expect(model.resolveInitialSection(TvCatalogFilterSection.status), TvCatalogFilterSection.servers);
      expect(model.resolveInitialSection(TvCatalogFilterSection.libraries), TvCatalogFilterSection.libraries);
    });
  });

  // J14: lege panelsecties. Een categorie die ondersteund is en tóch nul
  // waarden heeft, zodat "leeg" niet met "niet ondersteund" verward kan worden.
  // Plex plus Jellyfin is hoofdstuk 28's canonieke fixture, en die set
  // ondersteunt élke categorie.
  group('J14: empty sections', () {
    test('a supported category with no values stays, empty, and nothing apologises', () async {
      // No client at all, which is how a real fan-out that found nothing looks
      // from here.
      final model = _model(libraries: libraries);
      await model.loadOptions();

      expect(
        model.availableSections,
        contains(TvCatalogFilterSection.genre),
        reason: 'an empty value set is not the same as an unexecutable category',
      );
      expect(model.menuSections, contains(TvCatalogFilterSection.genre));
      // And it is still the one to open on: the fallback is only for a category
      // this source set cannot execute; falling back because the values happen
      // to be empty would drop the user somewhere they never asked to be.
      expect(model.resolveInitialSection(TvCatalogFilterSection.genre), TvCatalogFilterSection.genre);
      expect(model.survivingSection(TvCatalogFilterSection.genre), TvCatalogFilterSection.genre);
      expect(model.rowsFor(TvCatalogFilterSection.genre), isEmpty);
      expect(model.isLoadingOptions, isFalse, reason: 'this is "there are none", not "we have not looked yet"');
      expect(model.hasUnsupportedSections, isFalse, reason: 'nothing was left out, so nothing may apologise for it');
    });

    test('loading and no-values are different states, not one blank', () async {
      // A client that never answers holds the session in its loading state
      // with no timer.
      final loading = _model(libraries: libraries, client: _FilterValuesClient(genres: null));
      unawaited(loading.loadOptions());

      expect(loading.isLoadingOptions, isTrue, reason: 'set synchronously, before the first answer');
      expect(loading.rowsFor(TvCatalogFilterSection.genre), isEmpty);

      final empty = _model(libraries: libraries);
      await empty.loadOptions();
      expect(empty.isLoadingOptions, isFalse);
      expect(empty.rowsFor(TvCatalogFilterSection.genre), isEmpty);
    });

    test('the same category with values lists them, so the empty state is really the empty one', () async {
      final model = _model(
        libraries: libraries,
        client: _FilterValuesClient(genres: const ['Drama', 'Komedie']),
      );
      await model.loadOptions();

      expect(_labels(model, TvCatalogFilterSection.genre), ['Drama', 'Komedie']);
      expect(model.isLoadingOptions, isFalse);
    });
  });

  // Fase 1 of the search-and-filters plan: Status gains Actief bezig and, where
  // every backend can run it, Bekeken; Leeftijd is a new category; Audiotaal
  // and Leeftijd stay out until a server names a value.
  group('fase 1 filter rows', () {
    CatalogLibrary library(String server, MediaBackend backend) =>
        (serverId: ServerId(server), serverName: server, libraryId: '1', libraryTitle: 'Films', backend: backend);
    final mixed = [library('nas', MediaBackend.plex), library('attic', MediaBackend.jellyfin)];
    final jellyfinOnly = [library('attic', MediaBackend.jellyfin)];

    /// A session whose servers have answered, the way a surface has one once
    /// its values are in.
    Future<TvCatalogFilterModel> loaded({
      required List<CatalogLibrary> libraries,
      List<String> audioLanguages = const [],
      List<String> contentRatings = const [],
      UnifiedCatalogFilterSelection selection = UnifiedCatalogFilterSelection.empty,
    }) async {
      final model = _model(
        libraries: libraries,
        selection: selection,
        client: _FilterValuesClient(
          genres: const ['Drama'],
          audioLanguages: audioLanguages,
          contentRatings: contentRatings,
        ),
      );
      await model.loadOptions();
      return model;
    }

    test('Status offers Actief bezig everywhere and Bekeken only without Plex', () async {
      final withPlex = _labels(await loaded(libraries: mixed), TvCatalogFilterSection.status);
      expect(withPlex, contains(t.unifiedCatalog.filters.unwatched));
      expect(withPlex, contains(t.unifiedCatalog.filters.inProgress));
      expect(withPlex, isNot(contains(t.unifiedCatalog.filters.watched)), reason: 'Plex has no proven watched filter');

      final withoutPlex = _labels(await loaded(libraries: jellyfinOnly), TvCatalogFilterSection.status);
      expect(withoutPlex, contains(t.unifiedCatalog.filters.watched));
      expect(withoutPlex, contains(t.unifiedCatalog.filters.inProgress));
    });

    test('Actief bezig applies as the in-progress watch state', () async {
      final model = await loaded(libraries: mixed);
      _row(model, TvCatalogFilterSection.status, t.unifiedCatalog.filters.inProgress).onPressed();
      expect(model.draft.watchState, UnifiedWatchFilter.inProgress);
      expect(model.activeCountFor(TvCatalogFilterSection.status), 1);
    });

    test('no audio languages and no ratings: neither category, and no apology', () async {
      final model = await loaded(libraries: jellyfinOnly);
      for (final sections in [model.availableSections, model.menuSections]) {
        expect(sections, isNot(contains(TvCatalogFilterSection.audioLanguage)));
        expect(sections, isNot(contains(TvCatalogFilterSection.contentRating)));
      }
      expect(
        model.hasUnsupportedSections,
        isFalse,
        reason: 'nothing was withheld by a backend; there was just nothing to offer',
      );
    });

    // M4: the list used to grow under the eye when the values arrived.
    test('Audiotaal and Leeftijd hold their rows while loading, and a vanished row hands its place on', () async {
      final release = Completer<void>();
      final model = _model(
        libraries: mixed,
        client: _FilterValuesClient(genres: const ['Drama'], release: release),
      );
      final loading = model.loadOptions();

      for (final sections in [model.availableSections, model.menuSections]) {
        expect(sections, contains(TvCatalogFilterSection.audioLanguage));
        expect(sections, contains(TvCatalogFilterSection.contentRating));
      }
      expect(model.survivingSection(TvCatalogFilterSection.contentRating), TvCatalogFilterSection.contentRating);

      release.complete();
      await loading;

      for (final sections in [model.availableSections, model.menuSections]) {
        expect(sections, isNot(contains(TvCatalogFilterSection.audioLanguage)));
        expect(sections, isNot(contains(TvCatalogFilterSection.contentRating)));
      }
      expect(
        model.survivingSection(TvCatalogFilterSection.contentRating),
        TvCatalogFilterSection.year,
        reason: 'the nearest row above the one that went',
      );
    });

    test('with every value named the list is the seven categories in hoofdstuk 10.6 order', () async {
      final model = await loaded(
        libraries: mixed,
        audioLanguages: const ['eng', 'nld'],
        contentRatings: const ['12', '16', 'PG-13'],
      );
      expect(model.availableSections, [
        TvCatalogFilterSection.status,
        TvCatalogFilterSection.genre,
        TvCatalogFilterSection.audioLanguage,
        TvCatalogFilterSection.year,
        TvCatalogFilterSection.contentRating,
        TvCatalogFilterSection.servers,
        TvCatalogFilterSection.libraries,
      ]);
      expect(_labels(model, TvCatalogFilterSection.contentRating), contains('PG-13'));
      expect(_labels(model, TvCatalogFilterSection.audioLanguage), hasLength(2));
    });

    test('Leeftijd lists the server values and applies them as official ratings', () async {
      final model = await loaded(libraries: mixed, contentRatings: const ['12', 'PG-13']);
      expect(model.availableSections, contains(TvCatalogFilterSection.contentRating));
      expect(_labels(model, TvCatalogFilterSection.contentRating), unorderedEquals(['12', 'PG-13']));

      _row(model, TvCatalogFilterSection.contentRating, 'PG-13').onPressed();

      expect(model.draft.officialRatings, {'PG-13'});
    });

    // I-A: "12" was ticked with Plex (gb/12) and Jellyfin (12) online; now
    // only Jellyfin answers and names it plain `12`.
    test('a stored Leeftijd stays ticked and switches off when a server is offline', () async {
      final model = await loaded(
        libraries: jellyfinOnly,
        contentRatings: const ['12', 'PG-13'],
        selection: const UnifiedCatalogFilterSelection(officialRatings: {'12|gb/12'}),
      );
      expect(_row(model, TvCatalogFilterSection.contentRating, '12').isSelected, isTrue);

      _row(model, TvCatalogFilterSection.contentRating, '12').onPressed();

      expect(_row(model, TvCatalogFilterSection.contentRating, '12').isSelected, isFalse);
      expect(model.draft.officialRatings, isEmpty);
    });

    test('a stored Leeftijd no reachable server names keeps a row to switch it off', () async {
      final model = await loaded(
        libraries: jellyfinOnly,
        contentRatings: const ['PG-13'],
        selection: const UnifiedCatalogFilterSelection(officialRatings: {'gb/12'}),
      );
      expect(_row(model, TvCatalogFilterSection.contentRating, '12').isSelected, isTrue);

      _row(model, TvCatalogFilterSection.contentRating, '12').onPressed();

      expect(model.draft.officialRatings, isEmpty);
    });
  });
}
