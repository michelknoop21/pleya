/// AN-6a (DEC-230): Persoon on both TVs, driven with the remote inside the
/// shipped shell ([pumpTvMainScreen]): opening, the grid, Select, a held
/// Select, Back, and where the focus is afterwards.
library;

import 'dart:async';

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
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/server_administration.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/actor_media_screen.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/screens/tv/tv_person_screen.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/deletion_notifier.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:pleya/widgets/app_menu.dart';
import 'package:pleya/widgets/new_content_badge.dart';
import 'package:pleya/widgets/tv/tv_catalog_card.dart';
import 'package:pleya/widgets/tv/tv_catalog_card_grid.dart';
import 'package:pleya/widgets/tv/tv_catalog_empty_state.dart';
import 'package:pleya/widgets/tv/tv_person_credit_card.dart';
import 'package:pleya/widgets/unwatched_count_badge.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/media_menu_harness.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/tv_main_screen_harness.dart';

const _tvs = [
  (name: 'Apple TV', apple: true, size: Size(1038, 584)),
  (name: 'Android TV', apple: false, size: Size(960, 540)),
];

MediaItem _film(int i, {bool watched = false}) => MediaItem(
  id: 'film-$i',
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: 'Film $i',
  serverId: 'server-1',
  year: 2000 + i % 20,
  viewCount: watched ? 1 : 0,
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

class _PersonClient extends MenuFakeClient implements MediaDeletionGate {
  _PersonClient(int count) : films = [for (var i = 0; i < count; i++) _film(i)];

  final List<MediaItem> films;

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => [
    for (final id in ['main', 'kids'])
      MediaLibrary(id: id, backend: MediaBackend.plex, title: id, kind: MediaKind.movie, serverId: 'server-1'),
  ];

  final deleted = <String>[];

  @override
  bool get supportsMediaDeletion => true;

  /// How long a page takes to arrive.
  Duration latency = Duration.zero;

  /// Every fetch fails while this is set.
  bool offline = false;

  /// Holds back every page after the first until it completes.
  Completer<void>? nextPageGate;

  @override
  Future<LibraryPage<MediaItem>> fetchPersonMediaPage(
    String personId, {
    int? start,
    int? size,
    AbortController? abort,
  }) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) throw Exception('server unreachable');
    final from = start ?? 0;
    final page = LibraryPage(items: films.skip(from).take(size ?? films.length).toList(), totalCount: films.length);
    if (from > 0) await nextPageGate?.future;
    return page;
  }

  /// Reports the mark the way every real client does.
  @override
  Future<void> markWatched(MediaItem item) async => WatchStateNotifier().notifyWatched(item: item);

  /// Answers the state from before a mark: a mark that waits for its server.
  @override
  Future<MediaItem?> fetchItem(String id) async => films.where((f) => f.id == id).firstOrNull;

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
  final _PersonClient client;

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

  /// The title whose card holds the remote, or null.
  String? get focusedTitle {
    final context = FocusManager.instance.primaryFocus?.context;
    return context?.findAncestorWidgetOfExactType<TvPersonCreditCard>()?.item.title;
  }

  bool get onBar => shell.shell.navFocusScope.hasFocus;

  Finder row(String label) => find.descendant(of: find.byType(AppMenuItemTile<String>), matching: find.text(label));

  /// Down in the open menu until [label] has the focus, then Select.
  Future<void> choose(String label) async {
    for (var i = 0; i < 20; i++) {
      final tile = FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<AppMenuItemTile<String>>();
      if (tile?.item.label == label) break;
      await press(LogicalKeyboardKey.arrowDown);
    }
    await press(LogicalKeyboardKey.select);
  }
}

void _openPerson(String id) => unawaited(
  openTvPersonRoute(
    serverId: 'server-1',
    personId: id,
    build: (key) => ActorMediaScreen(
      key: key,
      actorName: 'Robin Voorbeeld',
      personId: id,
      characterName: 'de schipper',
      serverId: 'server-1',
      backend: MediaBackend.plex,
    ),
  ),
);

Future<_Rig> _open(
  WidgetTester tester, {
  required Size size,
  required int titles,
  double textScale = 1,
  bool offline = false,
  Duration latency = Duration.zero,
  MediaItem? first,
  bool hideEveryOther = false,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final shell = await pumpTvMainScreen(tester, size: size);
  final client = _PersonClient(titles)
    ..offline = offline
    ..latency = latency;
  if (first != null) client.films[0] = first;
  final servers = Provider.of<MultiServerProvider>(tester.element(find.byType(TvRootShell)), listen: false);
  servers.serverManager.debugRegisterClientForTesting(client);
  // An owner, so the menu offers the delete.
  servers.serverManager.debugMarkAdministeredForTesting(ServerId('server-1'));
  if (hideEveryOther) {
    for (final (i, film) in client.films.indexed) {
      client.films[i] = film.copyWith(libraryId: i.isEven ? 'kids' : 'main');
    }
    final hidden = Provider.of<HiddenLibrariesProvider>(tester.element(find.byType(TvRootShell)), listen: false);
    await tester.runAsync(() => hidden.hideLibrary('server-1:kids'));
  }
  final rig = _Rig(tester, shell, client);
  // Into the page first, as a viewer who opens a person from a cast row is.
  shell.shell.onFocusContent(restorePreviousFocus: false);
  await rig.settle();
  _openPerson('p1');
  await rig.settle();
  return rig;
}

void main() {
  setUpAll(() => LocaleSettings.setLocaleSync(AppLocale.en));

  for (final tv in _tvs) {
    group('Persoon op ${tv.name}', () {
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

      testWidgets('een verborgen bibliotheek staat er niet tussen, en het aantal klopt', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 450, hideEveryOther: true);
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
          await rig.settle();
        }
        final page = tester.widget<TvPersonScreen>(find.byType(TvPersonScreen));
        expect(page.totalSize, 225);
        expect(page.items.map((i) => i.id), [for (var i = 1; i < 450; i += 2) 'film-$i']);
        expect(rig.focusedTitle, 'Film 1');
        await rig.shell.dispose(tester);
      });

      for (final textScale in [1.0, 1.3]) {
        testWidgets('van openen het raster in, rond, en terug naar de balk (tekst $textScale)', (tester) async {
          final rig = await _open(tester, size: tv.size, titles: 40, textScale: textScale);
          expect(tester.takeException(), isNull);
          expect(find.byType(TvPersonScreen), findsOneWidget);
          expect(rig.focusedTitle, 'Film 0', reason: 'de eerste titel heeft de focus zonder een druk');

          await rig.press(LogicalKeyboardKey.arrowRight);
          expect(rig.focusedTitle, 'Film 1');
          await rig.press(LogicalKeyboardKey.arrowDown);
          final below = rig.focusedTitle;
          expect(below, isNot('Film 1'));
          expect(below, isNotNull);
          await rig.press(LogicalKeyboardKey.arrowUp);
          expect(rig.focusedTitle, 'Film 1');
          await rig.press(LogicalKeyboardKey.arrowLeft);
          expect(rig.focusedTitle, 'Film 0');

          await rig.press(LogicalKeyboardKey.arrowUp);
          expect(rig.onBar, isTrue, reason: 'Omhoog vanaf de bovenste rij gaat naar de balk');
          await rig.press(LogicalKeyboardKey.arrowDown);
          expect(rig.focusedTitle, 'Film 0', reason: 'Omlaag komt terug op dezelfde titel');
          await rig.shell.dispose(tester);
        });

        testWidgets('OK ingedrukt houden opent het titelmenu, Terug sluit het (tekst $textScale)', (tester) async {
          final rig = await _open(tester, size: tv.size, titles: 40, textScale: textScale);
          await rig.press(LogicalKeyboardKey.arrowDown);
          await rig.press(LogicalKeyboardKey.arrowRight);
          final title = rig.focusedTitle;
          await rig.holdSelect();

          expect(rig.row(t.mediaMenu.markAsWatched), findsOneWidget);
          expect(rig.row(t.mediaMenu.rate), findsOneWidget);
          expect(rig.row(t.mediaMenu.fileInfo), findsOneWidget);
          expect(rig.row(t.common.addTo), findsOneWidget);
          expect(rig.row(t.downloads.downloadNow), tv.apple ? findsNothing : findsOneWidget);
          expect(find.byType(MediaDetailScreen), findsNothing, reason: 'de lange druk is geen gewone druk');
          expect(tester.takeException(), isNull);

          await rig.press(LogicalKeyboardKey.escape);
          expect(find.byType(AppMenuItemTile<String>), findsNothing);
          expect(find.byType(TvPersonScreen), findsOneWidget, reason: 'Terug sluit alleen het menu');
          expect(rig.focusedTitle, title);
          await rig.press(LogicalKeyboardKey.arrowLeft);
          expect(rig.focusedTitle, isNot(title), reason: 'de pijlen werken weer');
          await rig.shell.dispose(tester);
        });
      }

      testWidgets('gekeken zetten in het menu verandert de kaart en laat de focus staan', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 12);
        await rig.press(LogicalKeyboardKey.arrowRight);
        expect(find.byType(TvCatalogWatchedBadge), findsNothing);
        await rig.holdSelect();
        rig.client.films[1] = rig.client.films[1].copyWith(title: 'Film 1 herlezen');
        await rig.choose(t.mediaMenu.markAsWatched);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await rig.settle();
        expect(find.byType(TvCatalogWatchedBadge), findsOneWidget);
        expect(rig.focusedTitle, 'Film 1 herlezen', reason: 'de titel is opnieuw gelezen');
        // The notice that confirms the mark hides itself.
        await tester.pump(const Duration(seconds: 4));
        await rig.shell.dispose(tester);
      });

      testWidgets('een titel openen en Terug zet de focus op dezelfde titel', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 40);
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.press(LogicalKeyboardKey.arrowRight);
        final title = rig.focusedTitle;
        await rig.press(LogicalKeyboardKey.select);
        expect(find.byType(MediaDetailScreen), findsOneWidget);
        expect(rig.focusedTitle, isNull);
        await rig.press(LogicalKeyboardKey.escape);
        expect(find.byType(MediaDetailScreen), findsNothing);
        expect(rig.focusedTitle, title);
        await rig.shell.dispose(tester);
      });

      testWidgets('persoon, titel, persoon, titel: elke Terug zet de focus op de titel die openging', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 40);
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.press(LogicalKeyboardKey.arrowRight);
        final first = rig.focusedTitle;
        await rig.press(LogicalKeyboardKey.select);
        _openPerson('p2');
        await rig.settle();
        expect(rig.focusedTitle, 'Film 0');
        await rig.press(LogicalKeyboardKey.arrowRight);
        await rig.press(LogicalKeyboardKey.arrowRight);
        await rig.press(LogicalKeyboardKey.select);
        expect(rig.focusedTitle, isNull);
        await rig.press(LogicalKeyboardKey.escape);
        expect(rig.focusedTitle, 'Film 2');
        await rig.press(LogicalKeyboardKey.escape);
        await rig.press(LogicalKeyboardKey.escape);
        expect(rig.focusedTitle, first);
        await rig.shell.dispose(tester);
      });

      testWidgets('lege lijst: geen dode knop, Terug sluit het scherm', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 0);
        expect(find.text(t.discover.noContentAvailable), findsOneWidget);
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.press(LogicalKeyboardKey.arrowUp);
        expect(rig.onBar, isTrue, reason: 'Omhoog komt ook zonder titels bij de balk');
        await rig.press(LogicalKeyboardKey.escape);
        expect(find.byType(TvPersonScreen), findsNothing);
        await rig.shell.dispose(tester);
      });

      testWidgets('lege lijst: Terug werkt meteen, zonder eerst een pijl', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 0);
        await rig.press(LogicalKeyboardKey.escape);
        expect(find.byType(TvPersonScreen), findsNothing);
        await rig.shell.dispose(tester);
      });

      testWidgets('verwijderen terwijl de volgende pagina laadt laat geen gat achter', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 230);
        rig.client.nextPageGate = Completer<void>();
        TvPersonScreen screen() => tester.widget(find.byType(TvPersonScreen));
        for (var i = 0; i < 60 && !screen().isLoadingMore; i++) {
          await rig.press(LogicalKeyboardKey.arrowDown);
        }
        expect(screen().isLoadingMore, isTrue);
        final gone = rig.focusedTitle!;
        final film = rig.client.films.firstWhere((f) => f.title == gone);
        await tester.runAsync(() => rig.client.deleteMediaItem(film));
        DeletionNotifier().notifyDeletedItem(item: film);
        await rig.settle();
        rig.client.nextPageGate!.complete();
        rig.client.nextPageGate = null;
        await rig.settle();
        expect(tester.takeException(), isNull);
        expect(rig.focusedTitle, isNot(gone));
        for (var i = 0; i < 20; i++) {
          await rig.press(LogicalKeyboardKey.arrowDown);
        }
        expect(tester.takeException(), isNull);
        final items = screen().items;
        expect(items, hasLength(229));
        expect(items.map((i) => i.id).toSet(), hasLength(229));
        await rig.shell.dispose(tester);
      });

      for (final ms in [0, 100, 300, 1000]) {
        testWidgets('antwoord na $ms ms: de eerste titel heeft de focus en OK opent hem', (tester) async {
          final rig = await _open(
            tester,
            size: tv.size,
            titles: 12,
            latency: Duration(milliseconds: ms),
          );
          await rig.settle();
          expect(rig.focusedTitle, 'Film 0');
          await rig.press(LogicalKeyboardKey.select);
          expect(find.byType(MediaDetailScreen), findsOneWidget);
          await rig.shell.dispose(tester);
        });
      }

      testWidgets('traag: wie al op de balk staat, blijft daar als de titels komen', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 12, latency: const Duration(seconds: 2));
        await rig.press(LogicalKeyboardKey.arrowUp);
        expect(rig.onBar, isTrue);
        await tester.pump(const Duration(seconds: 2));
        await rig.settle();
        expect(find.byType(TvPersonCreditCard), findsWidgets);
        expect(rig.onBar, isTrue);
        await rig.press(LogicalKeyboardKey.arrowDown);
        expect(rig.focusedTitle, 'Film 0');
        await rig.shell.dispose(tester);
      });

      testWidgets('verwijderen via het menu haalt de titel weg, met focus op de buurtitel', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 12);
        await rig.press(LogicalKeyboardKey.arrowRight);
        await rig.holdSelect();
        await rig.choose(t.mediaMenu.deleteFromServer);
        expect(rig.client.deleted, isEmpty, reason: 'eerst de bevestiging');
        // The dialog starts on Annuleren; the delete is one step to the right.
        await rig.press(LogicalKeyboardKey.arrowRight);
        await rig.press(LogicalKeyboardKey.select);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await rig.settle();
        expect(rig.client.deleted, ['film-1']);
        expect(find.widgetWithText(TvPersonCreditCard, 'Film 1'), findsNothing);
        expect(rig.focusedTitle, 'Film 2');
        await tester.pump(const Duration(seconds: 5));
        await rig.shell.dispose(tester);
      });

      testWidgets('menu bij tekstgrootte 1,3: elke regel staat er heel', (tester) async {
        await tester.runAsync(() async {
          final inter = FontLoader('Inter');
          for (final weight in ['Regular', 'Medium', 'Bold']) {
            inter.addFont(rootBundle.load('assets/fonts/Inter-$weight.otf'));
          }
          await inter.load();
        });
        final rig = await _open(tester, size: tv.size, titles: 12, textScale: 1.3);
        // Dutch from here on only: the shell has no Scaffold here, so its top
        // bar is drawn in the wide test font and would not fit.
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
        await rig.holdSelect();
        expect(rig.row('Markeer als gekeken'), findsOneWidget);
        final rows = find.descendant(of: find.byType(AppMenuItemTile<String>), matching: find.byType(RichText));
        for (final row in rows.evaluate()) {
          final paragraph = row.renderObject! as RenderParagraph;
          expect(paragraph.didExceedMaxLines, isFalse, reason: paragraph.text.toPlainText());
        }
        await rig.press(LogicalKeyboardKey.escape);
        await rig.shell.dispose(tester);
      });

      testWidgets(
        'nieuwe serie: badge, aantal ongezien en voorleeslabel ${tv.apple ? 'ongewijzigd' : 'als voorheen'}',
        (tester) async {
          final settings = await SettingsService.getInstance();
          final rig = await _open(tester, size: tv.size, titles: 3, first: _newShow());
          final kept = tv.apple ? findsNothing : findsOneWidget;
          for (final full in [false, true]) {
            await settings.write(SettingsService.tvFullCardLayout, full);
            await rig.settle();
            final dots = find.byType(NewContentDot).evaluate().where((e) => e.size!.width > 0);
            expect(dots.length, tv.apple ? 0 : 1);
            final count = find.widgetWithText(UnwatchedCountBadge, '7');
            expect(count, kept);
            if (!tv.apple) {
              final dot = tester.getRect(find.byWidget(dots.single.widget));
              expect(dot.overlaps(tester.getRect(count)), isFalse);
            }
          }
          await settings.write(SettingsService.showUnwatchedCount, false);
          await rig.settle();
          expect(find.byType(UnwatchedCountBadge), findsNothing);
          String label(int i) => tester.widget<TvCatalogCard>(find.byType(TvCatalogCard).at(i)).semanticLabel!;
          expect(label(0), tv.apple ? 'Serie nieuw' : 'Serie nieuw, TV show, unwatched');
          expect(label(1), tv.apple ? 'Film 1' : 'Film 1, movie, unwatched');
          await rig.shell.dispose(tester);
        },
      );

      testWidgets('laden mislukt: Opnieuw heeft de focus, haalt de balk, en laadt de titels', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 12, offline: true);
        bool onRetry() =>
            FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvCatalogEmptyState>() != null;
        expect(onRetry(), isTrue);
        await rig.press(LogicalKeyboardKey.arrowUp);
        expect(rig.onBar, isTrue);
        await rig.press(LogicalKeyboardKey.arrowDown);
        expect(onRetry(), isTrue);
        rig.client.offline = false;
        await rig.press(LogicalKeyboardKey.select);
        expect(rig.focusedTitle, 'Film 0');
        await rig.shell.dispose(tester);
      });

      testWidgets('een enkele titel: alle pijlen, OK en het menu', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 1);
        expect(rig.focusedTitle, 'Film 0');
        for (final key in [LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowLeft]) {
          await rig.press(key);
          expect(rig.focusedTitle, 'Film 0', reason: key.debugName);
        }
        await rig.holdSelect();
        expect(rig.row(t.mediaMenu.markAsWatched), findsOneWidget);
        await rig.press(LogicalKeyboardKey.escape);
        expect(rig.focusedTitle, 'Film 0');
        await rig.shell.dispose(tester);
      });

      testWidgets('lange lijst: Omlaag loopt door voorbij de eerste pagina en blijft in beeld', (tester) async {
        final rig = await _open(tester, size: tv.size, titles: 230);
        String? last;
        for (var i = 0; i < 80; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 250));
          final now = rig.focusedTitle;
          expect(now, isNotNull, reason: 'druk $i na $last');
          last = now;
        }
        expect(int.parse(last!.split(' ').last), greaterThan(220));
        final card = tester.getRect(find.widgetWithText(TvPersonCreditCard, last));
        expect(card.bottom, lessThanOrEqualTo(tv.size.height + 0.5));
        await rig.holdSelect();
        expect(rig.row(t.mediaMenu.markAsWatched), findsOneWidget);
        await rig.press(LogicalKeyboardKey.escape);
        expect(rig.focusedTitle, last);
        await rig.shell.dispose(tester);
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
          // The grid scrolls and keeps room for the focused card by this height.
          final card = tester.getSize(find.byType(TvPersonCreditCard).at(1));
          final grid = tester.widget<TvCatalogCardGrid>(find.byType(TvCatalogCardGrid));
          expect(grid.cardHeight(card.width), closeTo(card.height, 0.5));
        }
        expect(rig.focusedTitle, 'Film 0');
        await rig.press(LogicalKeyboardKey.arrowRight);
        await rig.press(LogicalKeyboardKey.arrowDown);
        final title = rig.focusedTitle;
        expect(title, isNotNull);
        await rig.holdSelect();
        expect(rig.row(t.mediaMenu.markAsWatched), findsOneWidget);
        await rig.press(LogicalKeyboardKey.escape);

        await settings.write(SettingsService.tvFullCardLayout, false);
        await rig.settle();
        expect(titles, findsOneWidget);
        expect(rig.focusedTitle, title, reason: 'omzetten verplaatst de focus niet');
        await rig.shell.dispose(tester);
      });

      for (final (count, at, expected) in [(12, 1, 'Film 2'), (1, 0, null)]) {
        testWidgets('verwijderen van de server haalt de kaart weg, met $count titels', (tester) async {
          final rig = await _open(tester, size: tv.size, titles: count);
          for (var i = 0; i < at; i++) {
            await rig.press(LogicalKeyboardKey.arrowRight);
          }
          final title = rig.focusedTitle!;
          await tester.runAsync(() => rig.client.deleteMediaItem(rig.client.films[at]));
          DeletionNotifier().notifyDeletedItem(item: _film(at));
          await rig.settle();
          expect(find.widgetWithText(TvPersonCreditCard, title), findsNothing);
          expect(rig.focusedTitle, expected);
          if (expected == null) {
            await rig.press(LogicalKeyboardKey.arrowUp);
            expect(rig.onBar, isTrue, reason: 'ook zonder titels is de balk bereikbaar');
          }
          await rig.shell.dispose(tester);
        });
      }
    });
  }
}
