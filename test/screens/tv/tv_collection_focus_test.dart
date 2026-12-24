/// The collection page with only a remote, in the real TV shell on both TV
/// canvases (A-27 AN-6c): from the buttons into the grid and back, the title
/// that was opened, and the states without titles.
///
/// Android TV still opens the old page (the gate moves in AN-6d), so its half
/// drives [TvCollectionScreen] itself and guards the old page separately.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/navigation/tv/tv_content_route_registry.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/collection_detail_screen.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/screens/tv/tv_collection_screen.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/media_navigation_helper.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/focusable_media_card.dart';
import 'package:pleya/widgets/tv/tv_catalog_empty_state.dart';
import 'package:pleya/widgets/tv/tv_collection_item_card.dart';
import 'package:pleya/widgets/tv/tv_panel_primitives.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/media_menu_harness.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/tv_main_screen_harness.dart';

const _tvs = [
  (name: 'Apple TV', apple: true, size: Size(1038, 584)),
  (name: 'Android TV', apple: false, size: Size(960, 540)),
];

final _collection = MediaItem(
  id: 'col-1',
  backend: MediaBackend.plex,
  kind: MediaKind.collection,
  title: 'Voorbeeldcollectie',
  serverId: 'server-1',
);

MediaItem _film(int i) => MediaItem(
  id: 'film-$i',
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: 'Film $i',
  serverId: 'server-1',
  year: 2000 + i % 20,
);

class _CollectionClient extends MenuFakeClient {
  _CollectionClient(int count) : films = [for (var i = 0; i < count; i++) _film(i)];

  final List<MediaItem> films;
  bool offline = false;

  /// How long a page takes, so the loading state is really drawn.
  Duration latency = Duration.zero;

  @override
  Future<LibraryPage<MediaItem>> fetchCollectionPage(
    String collectionId, {
    int? start,
    int? size,
    AbortController? abort,
    String? libraryId,
    String? libraryTitle,
  }) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (offline) throw Exception('server unreachable');
    return LibraryPage(items: films.skip(start ?? 0).take(size ?? films.length).toList(), totalCount: films.length);
  }

  @override
  Future<MediaItem?> fetchItem(String id) async => films.where((f) => f.id == id).firstOrNull;
}

/// [TvCollectionScreen] with an owner's three buttons and a removable list.
class _Host extends StatefulWidget {
  const _Host({required this.count, this.failed = false});

  final int count;
  final bool failed;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late final List<MediaItem> items = [
    if (!widget.failed)
      for (var i = 0; i < widget.count; i++) _film(i),
  ];
  late bool failed = widget.failed;
  final log = <String>[];

  @override
  Widget build(BuildContext context) => TvCollectionScreen(
    collection: _collection,
    items: items,
    totalSize: items.length,
    isLoading: false,
    isLoadingMore: false,
    errorMessage: failed ? 'server unreachable' : null,
    client: null,
    backendLabel: 'Plex',
    onRetry: () => setState(() {
      failed = false;
      items.addAll([for (var i = 0; i < widget.count; i++) _film(i)]);
    }),
    onLoadMore: () {},
    onPlay: () => log.add('play'),
    onShuffle: () => log.add('shuffle'),
    onDelete: () => log.add('delete'),
    onSelectItem: (item) => log.add('open ${item.title}'),
    onRemoveItem: (item) => setState(() => items.remove(item)),
  );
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

  bool get onRetry => _focus?.findAncestorWidgetOfExactType<TvCatalogEmptyState>() != null;

  bool get onBar => shell.shell.navFocusScope.hasFocus;

  List<String> get log => tester.state<_HostState>(find.byType(_Host)).log;

  void openHost(int count, {bool failed = false}) => unawaited(
    openTvContentRoute(
      id: 'tvCollection_test',
      builder: (_) => _Host(count: count, failed: failed),
    ),
  );

  /// The way every surface of the app opens a collection.
  void openReal() => unawaited(navigateToMediaItem(tester.element(find.byType(TvRootShell)), _collection));
}

Future<_Rig> _shell(WidgetTester tester, Size size, {int titles = 0, double textScale = 1}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final shell = await pumpTvMainScreen(tester, size: size);
  final client = _CollectionClient(titles);
  Provider.of<MultiServerProvider>(
    tester.element(find.byType(TvRootShell)),
    listen: false,
  ).serverManager.debugRegisterClientForTesting(client);
  final rig = _Rig(tester, shell, client);
  shell.shell.onFocusContent(restorePreviousFocus: false);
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

      for (final textScale in [1.0, 1.3]) {
        testWidgets('Omlaag vanaf elke knop komt in het raster, Omhoog terug (tekst $textScale)', (tester) async {
          final rig = await _shell(tester, tv.size, textScale: textScale);
          rig.openHost(12);
          await rig.settle();
          expect(rig.button, t.common.play);
          for (final (rights, label) in [(0, t.common.play), (1, t.common.shuffle), (2, t.common.delete)]) {
            for (var i = 0; i < rights; i++) {
              await rig.press(LogicalKeyboardKey.arrowRight);
            }
            expect(rig.button, label);
            await rig.press(LogicalKeyboardKey.arrowDown);
            expect(rig.title, 'Film 0', reason: 'Omlaag vanaf $label');
            await rig.press(LogicalKeyboardKey.arrowUp);
            expect(rig.button, t.common.play);
          }
          await rig.press(LogicalKeyboardKey.select);
          expect(rig.log, ['play']);
          await rig.press(LogicalKeyboardKey.arrowUp);
          expect(rig.onBar, isTrue);
          await rig.shell.dispose(tester);
        });
      }

      testWidgets('Omlaag komt terug op de titel waar je was; OK en Terug werken', (tester) async {
        final rig = await _shell(tester, tv.size);
        rig.openHost(12);
        await rig.settle();
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.press(LogicalKeyboardKey.arrowRight);
        await rig.press(LogicalKeyboardKey.arrowRight);
        expect(rig.title, 'Film 2');
        final card = tester.getRect(find.widgetWithText(TvCollectionItemCard, 'Film 2'));
        expect(card.top, lessThan(tv.size.height));
        await rig.press(LogicalKeyboardKey.arrowUp);
        await rig.press(LogicalKeyboardKey.arrowDown);
        expect(rig.title, 'Film 2');
        await rig.press(LogicalKeyboardKey.select);
        expect(rig.log, ['open Film 2']);
        await rig.press(LogicalKeyboardKey.escape);
        expect(find.byType(TvCollectionScreen), findsNothing);
        await rig.shell.dispose(tester);
      });

      testWidgets('een titel: OK ingedrukt verwijdert, de focus gaat naar Afspelen', (tester) async {
        final rig = await _shell(tester, tv.size);
        rig.openHost(1);
        await rig.settle();
        await rig.press(LogicalKeyboardKey.arrowDown);
        expect(rig.title, 'Film 0');
        await rig.press(LogicalKeyboardKey.arrowDown);
        expect(rig.title, 'Film 0');
        await rig.holdSelect();
        expect(find.byType(TvCollectionItemCard), findsNothing);
        expect(rig.button, t.common.play);
        await rig.press(LogicalKeyboardKey.arrowDown);
        expect(rig.button, t.common.play, reason: 'onder de knoppen staat niets meer');
        await rig.press(LogicalKeyboardKey.arrowUp);
        expect(rig.onBar, isTrue);
        await rig.shell.dispose(tester);
      });

      testWidgets('lange lijst: Omlaag loopt door tot de laatste rij', (tester) async {
        final rig = await _shell(tester, tv.size);
        rig.openHost(120);
        await rig.settle();
        for (var i = 0; i < 30; i++) {
          await rig.press(LogicalKeyboardKey.arrowDown);
          expect(rig.title, isNotNull, reason: 'druk $i');
        }
        expect(int.parse(rig.title!.split(' ').last), greaterThan(110));
        for (var i = 0; i < 30 && rig.button == null; i++) {
          await rig.press(LogicalKeyboardKey.arrowUp);
        }
        expect(rig.button, t.common.play);
        await rig.shell.dispose(tester);
      });

      testWidgets('laden mislukt: Omlaag bereikt Opnieuw, Omhoog gaat terug, OK laadt', (tester) async {
        final rig = await _shell(tester, tv.size);
        rig.openHost(6, failed: true);
        await rig.settle();
        for (var i = 0; i < 2; i++) {
          await rig.press(LogicalKeyboardKey.arrowDown);
          expect(rig.onRetry, isTrue);
          await rig.press(LogicalKeyboardKey.arrowUp);
          expect(rig.button, t.common.play);
          expect(rig.onRetry, isFalse);
        }
        await rig.press(LogicalKeyboardKey.arrowDown);
        await rig.press(LogicalKeyboardKey.select);
        expect(rig.title ?? rig.button, isNotNull, reason: 'na laden staat de focus ergens');
        await rig.press(LogicalKeyboardKey.arrowDown);
        expect(rig.title, isNotNull);
        await rig.shell.dispose(tester);
      });
    });
  }

  group('via de app', () {
    setUp(() async {
      resetSharedPreferencesForTest();
      SettingsService.resetForTesting();
      await SettingsService.getInstance();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        (_) async => null,
      );
      TvDetectionService.debugSetTVOverride(true);
    });
    tearDown(() {
      TvDetectionService.debugSetAppleTVOverride(null);
      TvDetectionService.debugSetTVOverride(null);
    });

    testWidgets('Apple TV: een titel openen en Terug zet de focus op dezelfde titel', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      final rig = await _shell(tester, _tvs[0].size, titles: 12);
      rig.openReal();
      await rig.settle();
      expect(rig.button, t.common.play);
      await rig.press(LogicalKeyboardKey.arrowDown);
      await rig.press(LogicalKeyboardKey.arrowRight);
      expect(rig.title, 'Film 1');
      await rig.press(LogicalKeyboardKey.select);
      expect(find.byType(MediaDetailScreen), findsOneWidget);
      await rig.press(LogicalKeyboardKey.escape);
      expect(find.byType(MediaDetailScreen), findsNothing);
      expect(rig.title, 'Film 1');
      await rig.press(LogicalKeyboardKey.escape);
      expect(find.byType(CollectionDetailScreen), findsNothing);
      await rig.shell.dispose(tester);
    });

    for (final tv in _tvs) {
      for (final ms in [0, 100, 300, 1000]) {
        testWidgets('${tv.name}, antwoord na $ms ms: er heeft iets de focus en de titels zijn te bereiken', (
          tester,
        ) async {
          TvDetectionService.debugSetAppleTVOverride(tv.apple);
          final rig = await _shell(tester, tv.size, titles: 12);
          rig.client.latency = Duration(milliseconds: ms);
          rig.openReal();
          await rig.settle();
          await tester.pump(Duration(milliseconds: ms));
          await rig.settle();
          String? title() =>
              rig.title ??
              switch (rig._focus?.findAncestorWidgetOfExactType<FocusableMediaCard>()?.item) {
                final MediaItem item => item.title,
                _ => null,
              };
          if (tv.apple) expect(rig.button, t.common.play);
          if (title() == null) await rig.press(LogicalKeyboardKey.arrowDown);
          expect(title(), 'Film 0');
          await rig.press(LogicalKeyboardKey.select);
          expect(find.byType(MediaDetailScreen), findsOneWidget);
          await rig.shell.dispose(tester);
        });
      }
    }

    testWidgets('Apple TV: Opnieuw proberen, eerst weer mislukt en dan geladen, houdt de bediening', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      final rig = await _shell(tester, _tvs[0].size, titles: 12);
      rig.client
        ..offline = true
        ..latency = const Duration(milliseconds: 200);
      rig.openReal();
      await rig.settle();
      expect(rig.button, t.common.play);
      await rig.press(LogicalKeyboardKey.arrowDown);
      expect(rig.onRetry, isTrue);
      await rig.press(LogicalKeyboardKey.select);
      expect(rig.onRetry || rig.button != null, isTrue, reason: 'weer mislukt: de focus staat op een knop');
      if (!rig.onRetry) await rig.press(LogicalKeyboardKey.arrowDown);
      expect(rig.onRetry, isTrue);
      rig.client.offline = false;
      await rig.press(LogicalKeyboardKey.select);
      expect(rig.title ?? rig.button, isNotNull, reason: 'geladen: de focus staat ergens');
      await rig.press(LogicalKeyboardKey.arrowDown);
      expect(rig.title, isNotNull);
      await rig.shell.dispose(tester);
    });

    testWidgets('Android TV houdt het oude scherm: knoppen, raster, titel en Terug', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(false);
      final rig = await _shell(tester, _tvs[1].size, titles: 12);
      String? title() {
        final item = rig._focus?.findAncestorWidgetOfExactType<FocusableMediaCard>()?.item;
        return item is MediaItem ? item.title : null;
      }

      rig.openReal();
      await rig.settle();
      expect(find.byType(TvCollectionScreen), findsNothing);
      expect(title(), 'Film 0');
      await rig.press(LogicalKeyboardKey.arrowUp);
      expect(title(), isNull);
      await rig.press(LogicalKeyboardKey.arrowDown);
      expect(title(), 'Film 0');
      await rig.press(LogicalKeyboardKey.arrowRight);
      await rig.press(LogicalKeyboardKey.select);
      expect(find.byType(MediaDetailScreen), findsOneWidget);
      await rig.press(LogicalKeyboardKey.escape);
      expect(find.byType(MediaDetailScreen), findsNothing);
      // The old page comes back on its buttons; Down is the title again.
      await rig.press(LogicalKeyboardKey.arrowDown);
      expect(title(), 'Film 1');
      await rig.shell.dispose(tester);
    });
  });
}
