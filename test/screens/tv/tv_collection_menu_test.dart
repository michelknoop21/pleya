/// AN-6d (DEC-230): Collectie on both TVs through the route the app opens it
/// with: the title menu on a held Select, the buttons, and what the page still
/// says and does now that Android TV gets the new one.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/server_administration.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/screens/tv/tv_collection_screen.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/content_utils.dart';
import 'package:pleya/utils/deletion_notifier.dart';
import 'package:pleya/utils/media_navigation_helper.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:pleya/widgets/app_menu.dart';
import 'package:pleya/widgets/new_content_badge.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:pleya/widgets/optimized_media_image.dart';
import 'package:pleya/widgets/tv/tv_catalog_card.dart';
import 'package:pleya/widgets/tv/tv_catalog_card_grid.dart';
import 'package:pleya/widgets/tv/tv_collection_item_card.dart';
import 'package:pleya/widgets/tv/tv_panel_primitives.dart';
import 'package:pleya/widgets/tv/tv_top_navigation.dart';
import 'package:pleya/widgets/unwatched_count_badge.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/media_menu_harness.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/tv_main_screen_harness.dart';

const _tvs = [
  (name: 'Apple TV', apple: true, size: Size(1038, 584)),
  (name: 'Android TV', apple: false, size: Size(960, 540)),
];

MediaItem _collection({Map<String, dynamic>? raw, String? summary}) => MediaItem(
  id: 'col-1',
  backend: MediaBackend.plex,
  kind: MediaKind.collection,
  title: 'Voorbeeldcollectie',
  summary: summary,
  serverId: 'server-1',
  raw: raw,
);

MediaItem _film(int i) => MediaItem(
  id: 'film-$i',
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: 'Film $i',
  serverId: 'server-1',
  year: 2000 + i % 20,
);

/// Ten episodes of which three were seen, added yesterday.
MediaItem _newShow() => MediaItem(
  id: 'show-0',
  backend: MediaBackend.plex,
  kind: MediaKind.show,
  title: 'Serie nieuw',
  serverId: 'server-1',
  addedAt: DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch ~/ 1000,
  leafCount: 10,
  viewedLeafCount: 3,
);

MediaItem _episode() => MediaItem(
  id: 'ep-1',
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  title: 'De aflevering',
  grandparentTitle: 'Serie oud',
  parentIndex: 2,
  index: 5,
  serverId: 'server-1',
);

MediaItem _nested() => MediaItem(
  id: 'col-2',
  backend: MediaBackend.jellyfin,
  kind: MediaKind.collection,
  title: 'Binnenste',
  serverId: 'server-1',
  childCount: 3,
);

class _CollectionClient extends MenuFakeClient implements MediaDeletionGate {
  _CollectionClient(int count) : films = [for (var i = 0; i < count; i++) _film(i)];

  final List<MediaItem> films;
  final removed = <String>[];
  final deleted = <String>[];
  int pages = 0;

  @override
  bool get supportsMediaDeletion => true;

  @override
  String thumbnailUrl(String? path, {int? width, int? height}) => '';

  /// Holds back every page after the first until completed.
  Completer<void>? nextPageGate;

  /// Holds back the answer to a removal the server already did.
  Completer<void>? removeGate;

  /// How many pages after the first still fail, and whether every page does.
  int failNextPages = 0;
  bool offline = false;

  @override
  Future<LibraryPage<MediaItem>> fetchCollectionPage(
    String collectionId, {
    int? start,
    int? size,
    AbortController? abort,
    String? libraryId,
    String? libraryTitle,
  }) async {
    pages++;
    final from = start ?? 0;
    if (offline || (from > 0 && failNextPages-- > 0)) throw Exception('server unreachable');
    final page = LibraryPage(items: films.skip(from).take(size ?? films.length).toList(), totalCount: films.length);
    if (from > 0) await nextPageGate?.future;
    return page;
  }

  /// Reports the mark the way every real client does.
  @override
  Future<void> markWatched(MediaItem item) async => WatchStateNotifier().notifyWatched(item: item);

  @override
  Future<MediaItem?> fetchItem(String id) async => films.where((f) => f.id == id).firstOrNull;

  @override
  Future<bool> removeFromCollection({required String collectionId, required MediaItem item}) async {
    removed.add(item.id);
    films.removeWhere((f) => f.id == item.id);
    await removeGate?.future;
    return true;
  }

  @override
  Future<bool> deleteCollection(MediaItem collection) async {
    deleted.add(collection.id);
    films.removeWhere((f) => f.id == collection.id);
    return true;
  }

  @override
  Future<bool> deleteMediaItem(MediaItem item) async {
    deleted.add(item.id);
    films.removeWhere((f) => f.id == item.id);
    return true;
  }
}

class _Rig {
  _Rig(this.tester, this.shell, this.client);

  final WidgetTester tester;
  final TvMainScreenHarness shell;
  final _CollectionClient client;

  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> press(LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await settle();
  }

  Future<void> holdSelect() async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await settle();
  }

  BuildContext? get _focus => FocusManager.instance.primaryFocus?.context;

  String? get title => _focus?.findAncestorWidgetOfExactType<TvCollectionItemCard>()?.item.title;

  String? get button => _focus?.findAncestorWidgetOfExactType<TvPanelButton>()?.label;

  bool get onBar => shell.shell.navFocusScope.hasFocus;

  List<String> get buttons => [for (final b in tester.widgetList<TvPanelButton>(find.byType(TvPanelButton))) b.label];

  /// What the grid shows and what the page says there is.
  List<String> get ids => tester.widget<TvCatalogCardGrid>(find.byType(TvCatalogCardGrid)).itemIds;
  int get total => tester.widget<TvCollectionScreen>(find.byType(TvCollectionScreen)).totalSize;

  List<String?> get rows => [
    for (final e in tester.widgetList<AppMenuItemTile<String>>(find.byType(AppMenuItemTile<String>))) e.item.label,
  ];

  DownloadProvider get downloads => Provider.of(tester.element(find.byType(TvRootShell)), listen: false);

  /// The row [label] of the open menu, reached with Down and pressed.
  Future<void> choose(String label) async {
    for (var i = 0; i < 20; i++) {
      if (_focus?.findAncestorWidgetOfExactType<AppMenuItemTile<String>>()?.item.label == label) break;
      await press(LogicalKeyboardKey.arrowDown);
    }
    await press(LogicalKeyboardKey.select);
  }

  /// Presses the second button of the open confirmation; it opens on Annuleren.
  Future<void> confirm() async {
    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.select);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle();
  }

  Future<void> addSyncRule() => tester.runAsync(
    () => downloads.createSyncRule(
      serverId: ServerId('server-1'),
      ratingKey: 'col-1',
      targetType: ContentTypes.collection,
      episodeCount: 0,
    ),
  );

  /// Where the heading above the titles stands: high while the header is
  /// folded, low while it is open.
  double get heading => tester.getTopLeft(find.text(t.collections.inThisCollection)).dy;

  /// The card with the focus.
  Finder get card => find.byWidgetPredicate((w) => w is TvCollectionItemCard && w.item.title == title);

  Future<void> dispose() async {
    // The snackbar's own timer.
    await tester.pump(const Duration(seconds: 6));
    await shell.dispose(tester);
  }
}

Future<_Rig> _open(
  WidgetTester tester, {
  required Size size,
  required int titles,
  double textScale = 1,
  bool owner = true,
  Map<String, dynamic>? raw,
  void Function(List<MediaItem> films)? edit,
  bool syncRule = false,
  String? summary,
  bool offline = false,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final manager = MenuAuthorityManager()..canManage = owner;
  final shell = await pumpTvMainScreen(
    tester,
    size: size,
    serverManager: manager,
    // A Scaffold gives the text its app font, for a test that measures.
    builder: (_, child) => Scaffold(body: child),
  );
  final client = _CollectionClient(titles);
  edit?.call(client.films);
  client.offline = offline;
  manager.debugRegisterClientForTesting(client);
  final rig = _Rig(tester, shell, client);
  shell.shell.onFocusContent(restorePreviousFocus: false);
  await rig.settle();
  if (syncRule) await rig.addSyncRule();
  unawaited(navigateToMediaItem(tester.element(find.byType(TvRootShell)), _collection(raw: raw, summary: summary)));
  await rig.settle();
  return rig;
}

void main() {
  setUpAll(() => LocaleSettings.setLocaleSync(AppLocale.en));

  for (final tv in _tvs) {
    group('Collectie op ${tv.name}', () {
      setUp(() async {
        resetSharedPreferencesForTest();
        SettingsService.resetForTesting();
        await SettingsService.getInstance();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('window_manager'),
          (_) async => null,
        );
        TvDetectionService.debugSetAppleTVOverride(tv.apple);
        TvDetectionService.debugSetTVOverride(true);
      });
      tearDown(() {
        TvDetectionService.debugSetAppleTVOverride(null);
        TvDetectionService.debugSetTVOverride(null);
      });

      for (final scale in [1.0, 1.3]) {
        testWidgets('OK ingedrukt houden opent het volledige titelmenu, Terug sluit het (tekst $scale)', (
          tester,
        ) async {
          final rig = await _open(tester, size: tv.size, titles: 12, textScale: scale);
          expect(rig.button, t.common.play);
          await rig.press(LogicalKeyboardKey.arrowDown);
          await rig.press(LogicalKeyboardKey.arrowRight);
          expect(rig.title, 'Film 1');
          await rig.holdSelect();
          expect(
            rig.rows,
            containsAll([
              t.mediaMenu.markAsWatched,
              t.mediaMenu.rate,
              t.collections.removeFromCollection,
              t.mediaMenu.fileInfo,
              t.common.addTo,
              t.mediaMenu.deleteFromServer,
            ]),
          );
          expect(rig.rows.contains(t.downloads.downloadNow), !tv.apple);
          expect(find.byType(MediaDetailScreen), findsNothing);
          await rig.press(LogicalKeyboardKey.escape);
          expect(rig.rows, isEmpty);
          expect(rig.title, 'Film 1');
          await rig.press(LogicalKeyboardKey.select);
          expect(find.byType(MediaDetailScreen), findsOneWidget);
          await rig.press(LogicalKeyboardKey.escape);
          expect(rig.title, 'Film 1');
          await rig.dispose();
        });
      }

      testWidgets('zonder beheerrecht: menu zonder verwijderen, geen knop Verwijderen', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 3, owner: false);
        expect(rig.buttons, isNot(contains(t.common.delete)));
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.holdSelect();
        expect(rig.rows, contains(t.mediaMenu.markAsWatched));
        expect(rig.rows, isNot(contains(t.collections.removeFromCollection)));
        expect(rig.rows, isNot(contains(t.mediaMenu.deleteFromServer)));
        await rig.press(LogicalKeyboardKey.escape);
        await rig.dispose();
      });

      testWidgets('collectie van een ander: de beheerder kan er niets uit halen', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 3, raw: const {'is_owner': false});
        expect(rig.buttons, isNot(contains(t.common.delete)));
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.holdSelect();
        expect(rig.rows, contains(t.mediaMenu.markAsWatched));
        expect(rig.rows, isNot(contains(t.collections.removeFromCollection)));
        await rig.press(LogicalKeyboardKey.escape);
        await rig.dispose();
      });

      testWidgets('gekeken zetten in het menu verandert de kaart en laat de focus staan', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 12);
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.press(LogicalKeyboardKey.arrowRight);
        expect(find.byType(TvCatalogWatchedBadge), findsNothing);
        await rig.holdSelect();
        await rig.choose(t.mediaMenu.markAsWatched);
        expect(find.byType(TvCatalogWatchedBadge), findsOneWidget);
        expect(rig.title, 'Film 1');
        await rig.dispose();
      });

      for (final (count, at, next) in [(12, 1, 'Film 2'), (12, 0, 'Film 1'), (1, 0, null)]) {
        testWidgets('Verwijderen uit collectie, titel $at van $count: kaart weg, focus op de buurtitel of Afspelen', (
          tester,
        ) async {
          final rig = await _open(tester, size: tv.size, titles: count);
          await rig.press(LogicalKeyboardKey.arrowDown);
          for (var i = 0; i < at; i++) {
            await rig.press(LogicalKeyboardKey.arrowRight);
          }
          final pages = rig.client.pages;
          await rig.holdSelect();
          await rig.choose(t.collections.removeFromCollection);
          expect(rig.client.removed, isEmpty, reason: 'eerst de bevestiging');
          await rig.confirm();
          expect(rig.client.removed, ['film-$at']);
          expect(rig.client.pages, pages, reason: 'de lijst wordt niet opnieuw geladen');
          expect(find.widgetWithText(TvCollectionItemCard, 'Film $at'), findsNothing);
          if (next != null) {
            expect(rig.title, next);
          } else {
            expect(rig.button, t.common.play);
            await rig.press(LogicalKeyboardKey.arrowUp);
            expect(rig.onBar, isTrue);
          }
          await rig.dispose();
        });
      }

      testWidgets('Verwijderen van server haalt de kaart weg', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 12);
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.holdSelect();
        await rig.choose(t.mediaMenu.deleteFromServer);
        expect(rig.client.deleted, isEmpty, reason: 'eerst de bevestiging');
        await rig.confirm();
        expect(rig.client.deleted, ['film-0']);
        expect(find.widgetWithText(TvCollectionItemCard, 'Film 0'), findsNothing);
        expect(rig.title, 'Film 1');
        await rig.dispose();
      });

      for (final fromServer in [false, true]) {
        testWidgets('titel weg ${fromServer ? 'van de server' : 'uit de collectie'} terwijl de volgende pagina laadt', (
          tester,
        ) async {
          final rig = await _open(tester, size: tv.size, titles: 230);
          rig.client.nextPageGate = Completer<void>();
          final pages = rig.client.pages;
          for (var i = 0; i < 50 && rig.client.pages == pages; i++) {
            await rig.press(LogicalKeyboardKey.arrowDown);
          }
          expect(rig.client.pages, greaterThan(pages), reason: 'de volgende pagina is onderweg');
          final gone = rig.title!;
          final film = rig.client.films.firstWhere((f) => f.title == gone);
          if (fromServer) {
            await tester.runAsync(() => rig.client.deleteMediaItem(film));
            DeletionNotifier().notifyDeletedItem(item: film);
            await rig.settle();
          } else {
            await rig.holdSelect();
            await rig.choose(t.collections.removeFromCollection);
            await rig.confirm();
            expect(rig.client.removed, [film.id]);
          }
          rig.client.nextPageGate!.complete();
          rig.client.nextPageGate = null;
          await rig.settle();
          expect(tester.takeException(), isNull);
          expect(rig.title, isNotNull);
          for (var i = 0; i < 12; i++) {
            await rig.press(LogicalKeyboardKey.arrowDown);
            expect(rig.title, isNotNull, reason: 'druk $i');
          }
          expect(int.parse(rig.title!.split(' ').last), greaterThan(220));
          final grid = tester.widget<TvCatalogCardGrid>(find.byType(TvCatalogCardGrid));
          expect(grid.itemIds, hasLength(229));
          expect(grid.itemIds.toSet(), hasLength(229));
          expect(grid.itemIds, isNot(contains(film.id)));
          await rig.dispose();
        });
      }

      testWidgets('verwijderen: de volgende pagina komt eerder binnen dan het antwoord, er mist geen titel', (
        tester,
      ) async {
        final rig = await _open(tester, size: tv.size, titles: 230);
        await rig.press(LogicalKeyboardKey.arrowDown);
        rig.client.nextPageGate = Completer<void>();
        while (rig.client.pages == 1) {
          rig.client.removeGate = Completer<void>();
          final index = rig.ids.indexOf('film-${rig.title!.split(' ').last}');
          // The row before the one that asks for the next page.
          if (index >= 168) break;
          await rig.press(LogicalKeyboardKey.arrowDown);
        }
        expect(rig.client.pages, 1);
        await rig.holdSelect();
        await rig.choose(t.collections.removeFromCollection);
        await rig.confirm();
        expect(rig.client.removed, hasLength(1));
        while (rig.client.pages == 1) {
          await rig.press(LogicalKeyboardKey.arrowDown);
        }
        rig.client.nextPageGate!.complete();
        rig.client.nextPageGate = null;
        await rig.settle();
        expect(rig.total, 229, reason: 'de pagina kent de verwijdering al');
        final focused = rig.title;
        rig.client.removeGate!.complete();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await rig.settle();
        expect(rig.title, focused, reason: 'opnieuw lezen verplaatst de focus niet');
        for (var i = 0; i < 15; i++) {
          await rig.press(LogicalKeyboardKey.arrowDown);
        }
        expect(rig.ids, [for (final film in rig.client.films) film.id]);
        expect(rig.total, 229);
        await rig.dispose();
      });

      testWidgets('201 titels, de tweede pagina mislukt en dan gaat er een weg: de laatste komt alsnog', (
        tester,
      ) async {
        final rig = await _open(tester, size: tv.size, titles: 201);
        rig.client.failNextPages = 100;
        for (var i = 0; i < 45; i++) {
          await rig.press(LogicalKeyboardKey.arrowDown);
        }
        expect(rig.ids, hasLength(200));
        await rig.holdSelect();
        await rig.choose(t.collections.removeFromCollection);
        await rig.confirm();
        rig.client.failNextPages = 0;
        await tester.pump(const Duration(seconds: 20));
        await rig.settle();
        expect(rig.ids, [for (final film in rig.client.films) film.id]);
        expect(rig.total, 200);
        expect(tester.widget<TvCollectionScreen>(find.byType(TvCollectionScreen)).isLoadingMore, isFalse);
        expect(rig.title, isNotNull);
        await rig.dispose();
      });

      for (final own in [false, true]) {
        testWidgets('geneste collectie weg via ${own ? 'haar eigen pagina' : 'het titelmenu'}: kaart en telling mee', (
          tester,
        ) async {
          final rig = await _open(tester, size: tv.size, titles: 6, edit: (films) => films[1] = _nested());
          await rig.press(LogicalKeyboardKey.arrowDown);
          await rig.press(LogicalKeyboardKey.arrowRight);
          expect(rig.title, 'Binnenste');
          if (own) {
            await rig.press(LogicalKeyboardKey.select);
            for (var i = 0; i < 6 && rig.button != t.common.delete; i++) {
              await rig.press(LogicalKeyboardKey.arrowRight);
            }
            expect(rig.button, t.common.delete);
            await rig.press(LogicalKeyboardKey.select);
          } else {
            await rig.holdSelect();
            await rig.choose(t.common.delete);
          }
          expect(rig.client.deleted, isEmpty, reason: 'eerst de bevestiging');
          await rig.confirm();
          expect(rig.client.deleted, ['col-2']);
          expect(rig.ids, ['film-0', 'film-2', 'film-3', 'film-4', 'film-5']);
          expect(rig.total, 5);
          expect(rig.title, 'Film 2');
          await rig.dispose();
        });
      }

      for (final scale in [1.0, 1.3]) {
        testWidgets('laden mislukt: Opnieuw proberen staat helemaal in beeld (tekst $scale)', (tester) async {
          await tester.runAsync(() async {
            await loadAppFontsForGoldens();
            await LocaleSettings.setLocale(AppLocale.nl);
          });
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
          final rig = await _open(tester, size: tv.size, titles: 12, offline: true, textScale: scale);
          await rig.press(LogicalKeyboardKey.arrowDown);
          expect(rig.button, t.common.retry);
          final retry = tester.getRect(find.widgetWithText(TvPanelButton, t.common.retry));
          expect(retry.bottom, lessThanOrEqualTo(tv.size.height));
          rig.client.offline = false;
          await rig.press(LogicalKeyboardKey.select);
          expect(rig.ids, hasLength(12));
          await rig.dispose();
        });
      }

      testWidgets('bekeken en opnieuw begonnen: ${tv.apple ? 'vinkje en balk, ongewijzigd' : 'alleen de balk'}', (
        tester,
      ) async {
        final rig = await _open(
          tester,
          size: tv.size,
          titles: 3,
          edit: (films) {
            films[0] = films[0].copyWith(viewCount: 1, viewOffsetMs: 300000, durationMs: 1000000);
            films[1] = films[1].copyWith(viewCount: 1);
          },
        );
        final cards = find.byType(TvCollectionItemCard);
        Finder check(int i) => find.descendant(of: cards.at(i), matching: find.byType(TvCatalogWatchedBadge));
        TvCatalogCard card(int i) => tester.widget<TvCatalogCard>(find.byType(TvCatalogCard).at(i));
        expect(check(0), tv.apple ? findsOneWidget : findsNothing);
        expect(card(0).progressFraction, 0.3);
        expect(check(1), findsOneWidget);
        expect(card(1).progressFraction, isNull);
        await rig.dispose();
      });

      testWidgets('seizoen half gezien: ${tv.apple ? 'geen balk, ongewijzigd' : 'balk met het geziene deel'}', (
        tester,
      ) async {
        final rig = await _open(
          tester,
          size: tv.size,
          titles: 3,
          edit: (films) => films[0] = MediaItem(
            id: 'season-0',
            backend: MediaBackend.plex,
            kind: MediaKind.season,
            title: 'Seizoen 1',
            serverId: 'server-1',
            leafCount: 10,
            viewedLeafCount: 4,
          ),
        );
        expect(tester.widget<TvCatalogCard>(find.byType(TvCatalogCard).first).progressFraction, tv.apple ? null : 0.4);
        await rig.dispose();
      });

      testWidgets(
        'posterkeuze en spoilerbescherming voor een aflevering ${tv.apple ? 'ongewijzigd' : 'als voorheen'}',
        (tester) async {
          final settings = await SettingsService.getInstance();
          final rig = await _open(
            tester,
            size: tv.size,
            titles: 3,
            edit: (films) => films[0] = _episode().copyWith(
              thumbPath: '/aflevering',
              parentThumbPath: '/seizoen',
              grandparentThumbPath: '/serie',
            ),
          );
          final first = find.byType(TvCollectionItemCard).first;
          String? poster() => tester
              .widget<OptimizedMediaImage>(find.descendant(of: first, matching: find.byType(OptimizedMediaImage)))
              .imagePath;
          final blur = find.descendant(of: first, matching: find.byType(ImageFiltered));
          for (final (mode, path) in [
            (EpisodePosterMode.seriesPoster, '/serie'),
            (EpisodePosterMode.seasonPoster, '/seizoen'),
            (EpisodePosterMode.episodeThumbnail, '/aflevering'),
          ]) {
            await settings.write(SettingsService.episodePosterMode, mode);
            await rig.settle();
            expect(poster(), tv.apple ? '/aflevering' : path);
            expect(blur, findsNothing);
          }
          await settings.write(SettingsService.hideSpoilers, true);
          await rig.settle();
          expect(blur, tv.apple ? findsNothing : findsOneWidget);
          await rig.dispose();
        },
      );

      for (final scale in [1.0, 1.3]) {
        for (final rule in [false, true]) {
          testWidgets('knoppen ${rule ? 'met' : 'zonder'} synchronisatieregel, alle te bereiken (tekst $scale)', (
            tester,
          ) async {
            final rig = await _open(tester, size: tv.size, titles: 12, syncRule: rule, textScale: scale);
            final expected = [
              t.common.play,
              t.common.shuffle,
              if (!tv.apple && !rule) t.downloads.downloadNow,
              if (!tv.apple && rule) ...[t.downloads.manageSyncRule, t.downloads.removeSyncRule],
              t.common.delete,
            ];
            expect(rig.buttons, expected);
            for (final label in expected) {
              expect(rig.button, label);
              await rig.press(LogicalKeyboardKey.arrowDown);
              expect(rig.title, 'Film 0', reason: 'Omlaag vanaf $label');
              await rig.press(LogicalKeyboardKey.arrowUp);
              expect(rig.button, t.common.play);
              await rig.press(LogicalKeyboardKey.arrowUp);
              expect(rig.onBar, isTrue);
              await rig.press(LogicalKeyboardKey.arrowDown);
              expect(rig.button, t.common.play);
              final next = expected.indexOf(label) + 1;
              for (var i = 0; i < next && next < expected.length; i++) {
                await rig.press(LogicalKeyboardKey.arrowRight);
              }
            }
            for (var i = 1; i < expected.length; i++) {
              await rig.press(LogicalKeyboardKey.arrowRight);
            }
            for (final label in expected.reversed) {
              expect(rig.button, label);
              final rect = tester.getRect(find.widgetWithText(TvPanelButton, label));
              expect(rect.right, lessThanOrEqualTo(tv.size.width));
              expect(rect.top, greaterThan(0));
              await rig.press(LogicalKeyboardKey.arrowLeft);
            }
            expect(tester.takeException(), isNull);
            await rig.dispose();
          });
        }
      }

      for (final scale in [1.0, 1.3]) {
        testWidgets('de naam blijft onder de balk, met samenvatting en alle knoppen in het Nederlands (tekst $scale)', (
          tester,
        ) async {
          await tester.runAsync(() async {
            await loadAppFontsForGoldens();
            await LocaleSettings.setLocale(AppLocale.nl);
          });
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
          final rig = await _open(
            tester,
            size: tv.size,
            titles: 12,
            syncRule: true,
            textScale: scale,
            summary: 'Een samenvatting die lang genoeg is om over twee regels te lopen. ' * 3,
          );
          expect(rig.buttons.last, 'Verwijderen');
          expect(rig.buttons, hasLength(tv.apple ? 3 : 5));
          final bar = tester.getRect(find.byType(TvTopNavigation)).bottom;
          // A capital starts about a fifth below the top of its line box.
          final name = tester.getRect(find.text('Voorbeeldcollectie'));
          expect(name.top + name.height * 0.2, greaterThanOrEqualTo(bar));
          await rig.dispose();
        });
      }

      for (final scale in [1.0, 1.3]) {
        for (final full in [false, if (!tv.apple) true]) {
          testWidgets('kop dicht: de kaart met focus staat in elke rij heel in beeld '
              '(tekst $scale${full ? ', Volledige tv-kaarten' : ''})', (tester) async {
            final settings = SettingsService.instanceOrNull!;
            await settings.write(SettingsService.tvFullCardLayout, full);
            await tester.runAsync(() async {
              await loadAppFontsForGoldens();
              await LocaleSettings.setLocale(AppLocale.nl);
            });
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
            final rig = await _open(
              tester,
              size: tv.size,
              titles: 28,
              textScale: scale,
              // A name of two lines, a card without a second line, and rows to go.
              edit: (films) {
                films[0] = _newShow();
                films[7] = films[7].copyWith(title: 'Titel op twee regels');
              },
            );
            final seen = <String>{};
            double? place;
            Future<void> check() async {
              final name = rig.title!;
              seen.add(name);
              final heading = tester.getRect(find.text(t.collections.inThisCollection));
              // The grid cuts off what falls below it.
              final edge = math.min(tv.size.height, tester.getRect(find.byType(TvCatalogCardGrid)).bottom);
              final ring = tester.getRect(find.descendant(of: rig.card, matching: find.byKey(tvCatalogPosterKey)));
              expect(ring.top, greaterThan(heading.bottom), reason: '$name: bovenrand');
              // The same place in every row, nothing of the row above it.
              expect(ring.top, moreOrLessEquals(place ??= ring.top, epsilon: 0.5), reason: '$name: plek');
              expect(ring.bottom, lessThanOrEqualTo(edge), reason: '$name: onderrand');
              if (full) return;
              for (final text in tester.widgetList<Text>(find.descendant(of: rig.card, matching: find.byType(Text)))) {
                final line = find.descendant(of: rig.card, matching: find.byWidget(text));
                expect(tester.getRect(line).bottom, lessThanOrEqualTo(edge), reason: '$name: ${text.data}');
              }
              final title = find.descendant(of: rig.card, matching: find.text(name));
              final paragraph = tester.renderObject<RenderParagraph>(
                find.descendant(of: title, matching: find.byType(RichText)),
              );
              // Two lines get the height of two lines, never half of one.
              expect(
                paragraph.getMaxIntrinsicHeight(paragraph.size.width),
                lessThanOrEqualTo(paragraph.size.height + 0.5),
              );
            }

            await rig.press(LogicalKeyboardKey.arrowDown);
            await check();
            await rig.press(LogicalKeyboardKey.arrowRight);
            await check();
            for (var row = 1; row < 5; row++) {
              await rig.press(LogicalKeyboardKey.arrowDown);
              await check();
            }
            expect(seen, containsAll(['Serie nieuw', 'Film 1', 'Titel op twee regels', 'Film 25']));
            for (var row = 3; row >= 0; row--) {
              await rig.press(LogicalKeyboardKey.arrowUp);
              await check();
            }
            expect(rig.title, 'Film 1');
            await settings.write(SettingsService.tvFullCardLayout, false);
            await rig.dispose();
          });
        }

        testWidgets('kop dicht: de naam van de collectie blijft onder de balk (tekst $scale)', (tester) async {
          await tester.runAsync(() async {
            await loadAppFontsForGoldens();
            await LocaleSettings.setLocale(AppLocale.nl);
          });
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
          final rig = await _open(tester, size: tv.size, titles: 12, textScale: scale);
          await rig.press(LogicalKeyboardKey.arrowDown);
          final bar = tester.getRect(find.byType(TvTopNavigation)).bottom;
          final name = tester.getRect(find.text('Voorbeeldcollectie').last);
          final origin = tester.getRect(find.textContaining('COLLECTIE').last);
          expect(origin.top, greaterThanOrEqualTo(bar));
          expect(origin.bottom, lessThanOrEqualTo(name.top));
          expect(name.bottom, lessThan(rig.heading));
          await rig.dispose();
        });
      }

      testWidgets('de kop gaat dicht bij de titels en open bij de knoppen, de focus is nooit weg', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 12);
        final open = rig.heading;
        final width = tester.getSize(find.byKey(tvCatalogPosterKey).first).width;
        Future<void> step(LogicalKeyboardKey key) async {
          await tester.sendKeyEvent(key);
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            expect(rig.title ?? rig.button, isNotNull);
          }
        }

        await step(LogicalKeyboardKey.arrowDown);
        expect(rig.title, 'Film 0');
        final folded = rig.heading;
        expect(folded, lessThan(open - 100));
        await step(LogicalKeyboardKey.arrowRight);
        await step(LogicalKeyboardKey.arrowDown);
        expect(rig.heading, folded);
        await step(LogicalKeyboardKey.arrowUp);
        // The cards keep their size, whatever the header does.
        expect(tester.getSize(find.byKey(tvCatalogPosterKey).last).width, width);
        await step(LogicalKeyboardKey.arrowUp);
        expect(rig.button, t.common.play);
        expect(rig.heading, open);
        await step(LogicalKeyboardKey.arrowRight);
        expect(rig.button, t.common.shuffle);
        await step(LogicalKeyboardKey.arrowDown);
        expect(rig.title, 'Film 1');
        expect(rig.heading, folded);
        await rig.dispose();
      });

      testWidgets('Omlaag en Omhoog vlak na elkaar: kop en focus eindigen bij elkaar', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 12);
        final open = rig.heading;
        for (final last in [LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowDown]) {
          for (var i = 0; i < 5; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await tester.pump(const Duration(milliseconds: 40));
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
            await tester.pump(const Duration(milliseconds: 40));
          }
          if (last == LogicalKeyboardKey.arrowDown) await tester.sendKeyEvent(last);
          await rig.settle();
          final onButton = last == LogicalKeyboardKey.arrowUp;
          expect(rig.button, onButton ? t.common.play : null);
          expect(rig.title, onButton ? null : 'Film 0');
          expect(rig.heading, onButton ? open : lessThan(open - 100));
        }
        await rig.dispose();
      });

      testWidgets('de kop schuift rustig, en springt als iemand minder beweging wil', (tester) async {
        final settings = SettingsService.instanceOrNull!;
        final rig = await _open(tester, size: tv.size, titles: 12);
        final open = rig.heading;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final halfway = rig.heading;
        await rig.settle();
        final folded = rig.heading;
        expect(halfway, inExclusiveRange(folded, open));

        await rig.press(LogicalKeyboardKey.arrowUp);
        await settings.write(SettingsService.tvReduceMotion, true);
        await rig.settle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        await tester.pump();
        expect(rig.heading, folded);
        expect(find.text('Voorbeeldcollectie'), findsNWidgets(2));
        await settings.write(SettingsService.tvReduceMotion, false);
        await rig.dispose();
      });

      testWidgets('titelmenu en titelpagina: de kop blijft dicht en de focus komt terug', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 28);
        for (final key in [LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowRight]) {
          await rig.press(key);
        }
        final folded = rig.heading;
        expect(rig.title, 'Film 7');
        await rig.holdSelect();
        expect(rig.rows, isNotEmpty);
        expect(rig.heading, folded);
        await rig.press(LogicalKeyboardKey.escape);
        expect(rig.title, 'Film 7');
        expect(rig.heading, folded);
        await rig.press(LogicalKeyboardKey.select);
        expect(find.byType(MediaDetailScreen), findsOneWidget);
        await rig.press(LogicalKeyboardKey.escape);
        expect(find.byType(MediaDetailScreen), findsNothing);
        expect(rig.title, 'Film 7');
        expect(rig.heading, folded);
        await rig.dispose();
      });

      testWidgets('de laatste titel weg: de kop gaat open en de focus staat op Afspelen', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 1);
        final open = rig.heading;
        await rig.press(LogicalKeyboardKey.arrowDown);
        expect(rig.heading, lessThan(open - 100));
        await rig.holdSelect();
        await rig.choose(t.collections.removeFromCollection);
        await rig.confirm();
        expect(rig.button, t.common.play);
        expect(rig.heading, open);
        expect(tester.getRect(find.text(t.collections.empty)).bottom, lessThanOrEqualTo(tv.size.height));
        await rig.dispose();
      });

      testWidgets('muziek in de collectie: OK zegt dat het niet kan, de focus blijft', (tester) async {
        final rig = await _open(
          tester,
          size: tv.size,
          titles: 3,
          edit: (films) => films[1] = MediaItem(
            id: 'album-1',
            backend: MediaBackend.plex,
            kind: MediaKind.album,
            title: 'Album',
            serverId: 'server-1',
          ),
        );
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.press(LogicalKeyboardKey.arrowRight);
        await rig.press(LogicalKeyboardKey.select);
        expect(noticeController.visible.map((entry) => entry.notice.title), contains(t.messages.musicNotSupported));
        expect(rig.title, 'Album');
        await rig.dispose();
      });

      testWidgets('kaart: markeringen, aflevering en voorleeslabel ${tv.apple ? 'ongewijzigd' : 'als voorheen'}', (
        tester,
      ) async {
        final settings = await SettingsService.getInstance();
        final rig = await _open(
          tester,
          size: tv.size,
          titles: 4,
          edit: (films) {
            films[0] = _newShow();
            films[1] = _episode();
            films[2] = PlexMediaItem(
              id: 'film-2',
              kind: MediaKind.movie,
              title: 'Film 2',
              year: 2002,
              serverId: 'server-1',
              editionTitle: 'Lange versie',
            );
          },
        );
        for (final full in [false, true]) {
          await settings.write(SettingsService.tvFullCardLayout, full);
          await rig.settle();
          final dots = find.byType(NewContentDot).evaluate().where((e) => e.size!.width > 0);
          expect(dots.length, tv.apple ? 0 : 1);
          final count = find.widgetWithText(UnwatchedCountBadge, '7');
          expect(count, tv.apple ? findsNothing : findsOneWidget);
          final position = find.widgetWithText(TvCatalogArtworkBadge, '1');
          expect(position, findsOneWidget);
          if (!tv.apple) {
            final dot = tester.getRect(find.byWidget(dots.single.widget));
            expect(dot.overlaps(tester.getRect(count)), isFalse);
            expect(dot.overlaps(tester.getRect(position)), isFalse);
          }
        }
        await settings.write(SettingsService.showUnwatchedCount, false);
        await rig.settle();
        expect(find.byType(UnwatchedCountBadge), findsNothing);
        TvCatalogCard card(int i) => tester.widget<TvCatalogCard>(find.byType(TvCatalogCard).at(i));
        expect(card(0).semanticLabel, tv.apple ? 'Serie nieuw' : 'Serie nieuw, TV show, unwatched');
        expect(card(1).semanticLabel, tv.apple ? 'Serie oud' : 'Serie oud, S2 E5, unwatched');
        expect(card(1).meta.trim(), tv.apple ? '' : 'S2 E5 · De aflevering');
        expect(card(2).meta, tv.apple ? '2002' : '2002 · Lange versie');
        expect(card(3).meta, '2003');
        await settings.write(SettingsService.showEpisodeNumberOnCards, false);
        await rig.settle();
        expect(card(1).meta.trim(), tv.apple ? '' : 'S2 · De aflevering');
        await rig.dispose();
      });

      testWidgets('Volledige tv-kaarten: ${tv.apple ? 'ongewijzigd' : 'alleen beeld, ook na omzetten'}', (
        tester,
      ) async {
        final settings = await SettingsService.getInstance();
        await settings.write(SettingsService.tvFullCardLayout, true);
        final rig = await _open(tester, size: tv.size, titles: 12);
        final titles = find.descendant(of: find.byType(TvCatalogCard), matching: find.text('Film 0'));
        expect(titles, tv.apple ? findsOneWidget : findsNothing);
        if (!tv.apple) {
          final card = tester.getSize(find.byType(TvCollectionItemCard).at(1));
          final grid = tester.widget<TvCatalogCardGrid>(find.byType(TvCatalogCardGrid));
          expect(grid.cardHeight(card.width), closeTo(card.height, 0.5));
        }
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.press(LogicalKeyboardKey.arrowRight);
        expect(rig.title, 'Film 1');
        await rig.holdSelect();
        expect(rig.rows, contains(t.mediaMenu.markAsWatched));
        await rig.press(LogicalKeyboardKey.escape);
        await settings.write(SettingsService.tvFullCardLayout, false);
        await rig.settle();
        expect(titles, findsOneWidget);
        expect(rig.title, 'Film 1', reason: 'omzetten verplaatst de focus niet');
        await rig.dispose();
      });

      if (!tv.apple) {
        testWidgets('synchronisatieregel verwijderen: de knop wordt Downloaden en de focus staat op een knop', (
          tester,
        ) async {
          final rig = await _open(tester, size: tv.size, titles: 12, syncRule: true);
          for (var i = 0; i < 3; i++) {
            await rig.press(LogicalKeyboardKey.arrowRight);
          }
          expect(rig.button, t.downloads.removeSyncRule);
          await rig.press(LogicalKeyboardKey.select);
          await rig.confirm();
          expect(rig.downloads.syncRules, isEmpty);
          expect(rig.buttons, contains(t.downloads.downloadNow));
          expect(rig.button, isNotNull);
          await rig.press(LogicalKeyboardKey.arrowDown);
          expect(rig.title, 'Film 0');
          await rig.dispose();
        });

        testWidgets('er komt een synchronisatieregel bij terwijl de focus op Downloaden staat: focus op een knop', (
          tester,
        ) async {
          final rig = await _open(tester, size: tv.size, titles: 12);
          await rig.press(LogicalKeyboardKey.arrowRight);
          await rig.press(LogicalKeyboardKey.arrowRight);
          expect(rig.button, t.downloads.downloadNow);
          await rig.addSyncRule();
          await rig.settle();
          expect(rig.buttons, isNot(contains(t.downloads.downloadNow)));
          expect(rig.button, isNotNull);
          await rig.press(LogicalKeyboardKey.arrowDown);
          expect(rig.title, 'Film 0');
          await rig.dispose();
        });

        testWidgets('Downloaden opent de keuze voor de hele collectie, Terug brengt je op de knop', (tester) async {
          final rig = await _open(tester, size: tv.size, titles: 3);
          await rig.press(LogicalKeyboardKey.arrowRight);
          await rig.press(LogicalKeyboardKey.arrowRight);
          expect(rig.button, t.downloads.downloadNow);
          await rig.press(LogicalKeyboardKey.select);
          await rig.settle();
          expect(rig.button, isNull, reason: 'de keuze ligt erbovenop');
          await rig.press(LogicalKeyboardKey.escape);
          expect(rig.button, t.downloads.downloadNow);
          await rig.dispose();
        });
      }
    });
  }
}
