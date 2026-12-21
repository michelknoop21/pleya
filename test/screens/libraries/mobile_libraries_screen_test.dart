/// The iPhone "Bibliotheken" picker (northstar 15). Same split as
/// `tv_libraries_screen_test.dart` documents for TV: the shared
/// `LibrariesScreen` this replaces on the phone always auto-selected a
/// library and showed its content directly — this screen's own negative
/// control is that it shows a card grid instead, with no library
/// auto-selected.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:pleya/automation/automation_ids.dart';
import 'package:pleya/automation/automation_registry.dart';
import 'package:pleya/automation/automation_screen.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/mixins/refreshable.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/screens/libraries/libraries_screen.dart';
import 'package:pleya/screens/libraries/mobile_libraries_screen.dart';
import 'package:pleya/screens/settings/library_visibility_screen.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';

const bool _verifyOn = bool.fromEnvironment('PLEYA_VERIFY');
const String _skipReason = 'run with --dart-define=PLEYA_VERIFY=true';

MediaLibrary _lib(
  String id, {
  required ServerId serverId,
  String? serverName,
  MediaKind kind = MediaKind.movie,
  MediaBackend backend = MediaBackend.plex,
  String title = 'L',
}) => MediaLibrary(id: id, backend: backend, title: title, kind: kind, serverId: serverId, serverName: serverName);

void main() {
  late LibrariesProvider libraries;
  late HiddenLibrariesProvider hidden;
  late int backTaps;
  late List<String> selected;

  setUp(() {
    resetSharedPreferencesForTest();
    backTaps = 0;
    selected = [];
  });

  tearDown(() {
    libraries.dispose();
    hidden.dispose();
  });

  Future<void> pump(WidgetTester tester, List<MediaLibrary> fixture, {Size size = const Size(393, 852)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Same singleton-race avoidance `tv_libraries_screen_test.dart` documents:
    // resolve `StorageService` once, sequentially, before the providers that
    // touch it concurrently.
    await tester.runAsync(() async {
      await StorageService.getInstance();
      await SettingsService.getInstance();
      libraries = LibrariesProvider();
      hidden = HiddenLibrariesProvider();
      await libraries.updateLibraryOrder(fixture);
    });

    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<LibrariesProvider>.value(value: libraries),
            ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hidden),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: monoTheme(dark: true),
            home: MobileLibrariesScreen(onBack: () => backTaps++, onLibrarySelected: selected.add),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final filmsNas = _lib('m1', serverId: ServerId('nas'), serverName: 'NAS', title: 'Films 4K');
  final seriesNas = _lib('s1', serverId: ServerId('nas'), serverName: 'NAS', kind: MediaKind.show, title: 'Series 4K');
  final moviesJelly = _lib(
    'm2',
    serverId: ServerId('jelly'),
    serverName: 'Jellyfin thuis',
    backend: MediaBackend.jellyfin,
    title: 'Movies',
  );

  testWidgets('shows a card per visible library and no auto-selected content', (tester) async {
    await pump(tester, [filmsNas, seriesNas]);

    expect(find.text('Films 4K'), findsOneWidget);
    expect(find.text('Series 4K'), findsOneWidget);
    // Northstar 15 is a picker: no `LibrariesScreen` tab content underneath.
    expect(find.byType(LibrariesScreen), findsNothing);
  });

  testWidgets('one server draws no filter chips', (tester) async {
    await pump(tester, [filmsNas, seriesNas]);

    expect(find.text(t.libraries.all), findsNothing);
  });

  testWidgets('two servers draw filter chips and filtering hides the other server', (tester) async {
    await pump(tester, [filmsNas, moviesJelly]);

    expect(find.text(t.libraries.all), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'NAS'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Jellyfin thuis'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Jellyfin thuis'));
    await tester.pumpAndSettle();

    expect(find.text('Movies'), findsOneWidget);
    expect(find.text('Films 4K'), findsNothing);
  });

  testWidgets('hidden libraries stay off the grid', (tester) async {
    await pump(tester, [filmsNas, seriesNas]);
    await tester.runAsync(() => hidden.hideLibrary(seriesNas.globalKey));
    await tester.pumpAndSettle();

    expect(find.text('Films 4K'), findsOneWidget);
    expect(find.text('Series 4K'), findsNothing);
  });

  testWidgets('Bewerken opens library visibility management', (tester) async {
    await pump(tester, [filmsNas]);

    await tester.tap(find.text(t.common.edit));
    await tester.pumpAndSettle();

    expect(find.byType(LibraryVisibilityScreen), findsOneWidget);
  });

  testWidgets('the back button reaches My Pleya', (tester) async {
    await pump(tester, [filmsNas]);

    // The Dense Library header draws its own back arrow, not a BackButton.
    await tester.tap(find.byIcon(Symbols.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(backTaps, 1);
  });

  testWidgets('Dense Library header: the library count sits beside the title in one 48 pt row (A-06)', (tester) async {
    // Wide enough for the test font, which draws every glyph a full em wide.
    await pump(tester, [filmsNas, seriesNas], size: const Size(800, 852));

    final title = tester.getRect(find.text(t.libraries.title));
    final count = tester.getRect(find.text(t.tvMyPleya.libraryCount(count: 2)));
    expect((count.center.dy - title.center.dy).abs(), lessThan(8), reason: 'count beside the title: $title $count');
    expect(count.left, greaterThan(title.right));
    expect(count.right, lessThanOrEqualTo(tester.getRect(find.text(t.common.edit)).left));
    expect(tester.getRect(find.byType(AppBar)).height, 48);
  });

  testWidgets('Dense Library header: the title is never cut for the count', (tester) async {
    await pump(tester, [filmsNas, seriesNas]);

    expect(tester.renderObject<RenderParagraph>(find.text(t.libraries.title)).didExceedMaxLines, isFalse);
    expect(find.text(t.tvMyPleya.libraryCount(count: 2)), findsNothing);
  });

  testWidgets('tapping a card persists the selection and opens the shared library content', (tester) async {
    await pump(tester, [filmsNas, seriesNas]);

    // Not `pumpAndSettle`: the real `LibrariesScreen` this pushes into runs its
    // own focus-memory and retry timers that never quiesce in a bare test
    // harness (it is not this screen's job to fake that whole surface). The
    // tap handler's `StorageService` round trip runs detached from the tap
    // gesture itself, so a couple of plain pumps — not settle — give it room
    // to finish before the push is asserted.
    await tester.tap(find.text('Series 4K'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(LibrariesScreen), findsOneWidget);
    // The phone asks for its own look; `LibrariesScreen` alone never takes it.
    expect(tester.widget<LibrariesScreen>(find.byType(LibrariesScreen)).phoneLook, isTrue);
    // `MainScreen` owns the host and this route is pushed beside it. Without one
    // of its own, sort, filter and the pencil are dead buttons (CAT9).
    expect(OverlaySheetController.maybeOf(tester.element(find.byType(LibrariesScreen))), isNotNull);
    final storage = await StorageService.getInstance();
    expect(storage.getSelectedLibraryKey(), seriesNas.globalKey);
  });

  // Issue #112, punt 2 (A-03). De snelkiezer in Mijn Pleya komt via
  // `MainScreen._selectLibrary` binnen. Op de telefoon is de bibliothekentab
  // deze picker en niet `LibrariesScreen`, dus de keuze kwam bij niemand aan.
  // Negatieve controle: zonder `LibraryLoadable` op deze state faalt de cast
  // hieronder, en zonder de aanroep opent er geen bibliotheekpagina.
  group('de snelkiezer opent de gekozen bibliotheek zoals een tik op de kaart', () {
    testWidgets('loadLibraryByKey bewaart de keuze, meldt haar en opent de bibliotheekpagina', (tester) async {
      await pump(tester, [filmsNas, seriesNas]);

      final loadable = tester.state(find.byType(MobileLibrariesScreen)) as LibraryLoadable;
      loadable.loadLibraryByKey(seriesNas.globalKey);
      // Geen `pumpAndSettle`, om dezelfde reden als bij de tik op een kaart.
      // Anders dan een tik draait deze aanroep niet in een gebaar dat de
      // testomgeving afwacht: de opslagronde en de push lopen los, dus pomp
      // tot de route er staat, met een harde grens.
      for (var i = 0; i < 20 && find.byType(LibrariesScreen).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.byType(LibrariesScreen), findsOneWidget);
      expect(tester.widget<LibrariesScreen>(find.byType(LibrariesScreen)).phoneLook, isTrue);
      final storage = await StorageService.getInstance();
      expect(storage.getSelectedLibraryKey(), seriesNas.globalKey);
      // De keuze wordt gemeld, en daarna nog eens door de geopende pagina bij
      // het laden; MainScreen negeert een gelijke sleutel. Alleen deze sleutel.
      expect(selected, isNotEmpty);
      expect(selected.toSet(), {seriesNas.globalKey});
      // Een latere wissel op de bibliotheekpagina meldt zich ook bij MainScreen.
      // Negatieve controle: zonder doorgifte is dit veld null.
      expect(tester.widget<LibrariesScreen>(find.byType(LibrariesScreen)).onLibrarySelected, isNotNull);
    });

    testWidgets('een onbekende sleutel opent niets en bewaart niets', (tester) async {
      await pump(tester, [filmsNas, seriesNas]);

      final loadable = tester.state(find.byType(MobileLibrariesScreen)) as LibraryLoadable;
      loadable.loadLibraryByKey('weg:bestaat-niet');
      await tester.pump();
      await tester.pump();

      expect(find.byType(LibrariesScreen), findsNothing);
      final storage = await StorageService.getInstance();
      expect(storage.getSelectedLibraryKey(), isNull);
      expect(selected, isEmpty);
    });

    testWidgets('een tik op een kaart meldt de keuze ook, zodat de snelkiezer haar kan aanvinken', (tester) async {
      await pump(tester, [filmsNas, seriesNas]);

      await tester.tap(find.text('Series 4K'));
      await tester.pump();
      await tester.pump();

      expect(selected, [seriesNas.globalKey]);
    });
  });

  group('de picker draagt de automation ids die het northstar-scenario nodig heeft', () {
    testWidgets('screen.library_picker wordt ready, en elke kaart is als node te vinden', (tester) async {
      await pump(tester, [filmsNas, seriesNas]);

      final screens = AutomationScreenRegistry.instance.snapshot();
      final screen = screens.firstWhere(
        (s) => s['id'] == AutomationIds.screenLibraryPicker,
        orElse: () => throw StateError('screen.library_picker ontbreekt op de mobiele Bibliotheken-picker'),
      );
      expect(screen['ready'], isTrue);

      final declared = (AutomationRegistry.instance.snapshot()['declared'] as List).cast<Map<String, Object?>>();
      for (var index = 0; index < 2; index++) {
        declared.firstWhere(
          (n) => n['id'] == '${AutomationIds.libraryPickerCard}[$index]',
          orElse: () => throw StateError('library.picker.card[$index] ontbreekt op de picker'),
        );
      }
    });
  }, skip: _verifyOn ? false : _skipReason);
}
