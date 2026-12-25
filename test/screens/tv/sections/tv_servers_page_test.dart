/// SYS-1e: Mijn Pleya ▸ Servers stays inside the TV shell.
///
/// Same defect as SYS-1d and the "Over" ▸ Licenties tile: `TvServersPage` is
/// mounted through `tvMyPleyaNestedRoute`, which has no `Navigator` of its
/// own, so a bare `Navigator.push` from either "Add connection" or "Pleya
/// Share" resolves to the profile navigator above the shell and draws over
/// `TvTopNavigation` entirely.
///
/// Pumped against the production `TvRootShell` and `TvTopNavigation`, the same
/// harness `tv_libraries_screen_test.dart` uses for the SYS-1d fix.
library;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/focus_memory_tracker.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/navigation/tv/tv_content_focus_authority.dart';
import 'package:pleya/navigation/tv/tv_content_route_registry.dart';
import 'package:pleya/navigation/tv/tv_destination.dart';
import 'package:pleya/navigation/tv/tv_navigation_coordinator.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/screens/profile/pin_entry_dialog.dart';
import 'package:pleya/screens/settings/add_connection_screen.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/settings/add_pleya_server_screen.dart';
import 'package:pleya/screens/tv/sections/tv_servers_page.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/tv/tv_top_navigation.dart';

import '../../../test_helpers/prefs.dart';

/// A registry whose stream is an ordinary one — see `connections_section_test`
/// for why: a drift query stream needs a real event loop `testWidgets`'s
/// fake-async zone never turns.
class _SeededRegistry extends ConnectionRegistry {
  _SeededRegistry(super.db, this._seed);

  final List<Connection> _seed;

  @override
  Stream<List<Connection>> watchConnections() => Stream<List<Connection>>.value(_seed);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => LocaleSettings.setLocaleSync(AppLocale.en));

  group('SYS-1e: opening a server action from Servers keeps the TV shell mounted', () {
    late AppDatabase db;
    late ActiveProfileProvider activeProfile;
    late PlexHomeService plexHome;
    late MultiServerManager manager;
    late MultiServerProvider multiServer;
    late TvNavigationCoordinator coordinator;
    late FocusMemoryTracker navNodes;
    late FocusScopeNode navScope;
    late FocusScopeNode contentScope;

    setUp(() async {
      resetSharedPreferencesForTest();
      db = AppDatabase.forTesting(NativeDatabase.memory());
      final connections = ConnectionRegistry(db);
      final profileConnections = ProfileConnectionRegistry(db);
      final storage = await StorageService.getInstance();
      plexHome = PlexHomeService(
        connections: connections,
        profileConnections: profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => const [],
      );
      activeProfile = ActiveProfileProvider(
        registry: ProfileRegistry(db),
        plexHome: plexHome,
        connections: connections,
        storage: storage,
      );
      manager = MultiServerManager();
      multiServer = MultiServerProvider(manager, DataAggregationService(manager));
      coordinator = TvNavigationCoordinator()..updateConditions(const TvNavConditions(hasLiveTv: false));
      navNodes = FocusMemoryTracker(debugLabelPrefix: 'sys1eNav');
      navScope = FocusScopeNode(debugLabel: 'nav');
      contentScope = FocusScopeNode(debugLabel: 'content');
    });

    tearDown(() async {
      multiServer.dispose();
      await activeProfile.resetForTesting();
      activeProfile.dispose();
      await plexHome.dispose();
      await db.close();
      coordinator.dispose();
      navNodes.dispose();
      navScope.dispose();
      contentScope.dispose();
    });

    Future<Object?> pushViaRegistry(TvNestedRoute route) {
      final destination = coordinator.active;
      return coordinator.pushNested(destination, route).result;
    }

    Future<void> pumpInShell(WidgetTester tester, {List<Connection> seed = const []}) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final registry = _SeededRegistry(db, seed);
      tvContentRouteRegistry.attach(pushViaRegistry);
      addTearDown(() => tvContentRouteRegistry.detach(pushViaRegistry));

      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              Provider<ConnectionRegistry>.value(value: registry),
              Provider<ProfileConnectionRegistry>.value(value: ProfileConnectionRegistry(db)),
              Provider<ProfileRegistry>.value(value: ProfileRegistry(db)),
              ChangeNotifierProvider<ActiveProfileProvider>.value(value: activeProfile),
              ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: monoTheme(dark: true),
              home: InputModeTracker(
                child: TvRootShell(
                  coordinator: coordinator,
                  contentFocus: TvContentFocusAuthority(),
                  navNodes: navNodes,
                  navFocusScope: navScope,
                  contentFocusScope: contentScope,
                  isNavFocused: false,
                  profile: null,
                  onSelectDestination: (_) {},
                  onFocusDestination: coordinator.activate,
                  onFocusContent: ({bool restorePreviousFocus = true}) {},
                  onFocusNav: () {},
                  onOpenProfiles: () {},
                  onOverlaySheetOpenChanged: (_) {},
                  onKeyEvent: (_) => KeyEventResult.ignored,
                  selectLibrary: null,
                  openSettings: null,
                  dismissNestedRoute: ([_]) {},
                  child: const TvServersPage(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    Future<void> activateByLabel(WidgetTester tester, String label) async {
      final focus = Focus.maybeOf(tester.element(find.text(label)), scopeOk: true)!;
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
    }

    testWidgets('opening Add connection keeps the TV shell mounted', (tester) async {
      await pumpInShell(tester);

      await activateByLabel(tester, t.connections.addConnection);

      // Hoofdstuk 33's shared shell is binding on all eight references; a
      // kale Navigator.push draws a new route over TvRootShell entirely and
      // takes the bar with it, which is exactly SYS-1's symptom.
      expect(find.byType(TvTopNavigation), findsOneWidget);
    });

    testWidgets('Add connection asks the PIN of a protected profile first', (tester) async {
      await tester.runAsync(() async {
        final profiles = ProfileRegistry(db);
        final kid = Profile.local(
          id: 'local-kid',
          displayName: 'Kid',
          pinHash: computePinHash('1234'),
          createdAt: DateTime(2026),
        );
        await profiles.upsert(kid);
        await activeProfile.initialize();
        await activeProfile.activate(kid, pin: '1234');
      });
      await pumpInShell(tester);
      final focus = Focus.maybeOf(tester.element(find.text(t.connections.addConnection)), scopeOk: true)!;
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(find.byType(AddConnectionScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('opening Pleya Share keeps the TV shell mounted', (tester) async {
      await pumpInShell(tester);

      await activateByLabel(tester, t.pleyaShare.hostTitle);

      expect(find.byType(TvTopNavigation), findsOneWidget);
    });

    /// Whether the primary focus sits on the control that draws [label]. A
    /// button's own inner `Focus` is not the node the remote lands on.
    bool focusIsOn(Finder label) {
      final focused = FocusManager.instance.primaryFocus!.context!;
      return find.descendant(of: find.byElementPredicate((e) => e == focused), matching: label).evaluate().isNotEmpty;
    }

    // TVUX-56: a tile that reads as identity and status used to go straight
    // to the remove confirmation on Select.
    final server = PleyaServerConnection(
      id: 'pleya-1',
      baseUrl: 'http://nas.home.lan:8832',
      serverId: 'srv-1',
      serverName: 'Zolder',
      userName: 'michel',
      refreshToken: 'secret-refresh-token',
      createdAt: DateTime(2026, 10, 8),
    );
    // Binds [connection] to a server that rejects its sign-in, the state the
    // Apple TV was in on every launch (log es123).
    Future<void> bindRejected(WidgetTester tester, PleyaServerConnection connection) async {
      manager.debugPleyaServerHttpClientFactory = () => MockClient((_) async => http.Response('', 401));
      await tester.runAsync(() => manager.addPleyaServerConnection(connection));
      manager.debugMarkAuthErrorForTesting(ServerId(connection.serverId));
      expect(manager.isBoundPleyaConnection(connection), isTrue);
    }

    final folder = LocalFolderConnection(
      id: 'local-1',
      directoryUri: '/media/films',
      displayName: 'Films',
      createdAt: DateTime(2026, 10, 8),
    );

    testWidgets('Select on a Pleya Server tile opens its status, not the disconnect confirmation', (tester) async {
      await pumpInShell(tester, seed: [server]);

      await activateByLabel(tester, 'Zolder');

      expect(find.text(t.connections.disconnectServerConfirm(name: 'Zolder')), findsNothing);
      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.text('Zolder')), findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.textContaining(t.common.offline)), findsOneWidget);
      expect(find.textContaining('secret-refresh-token'), findsNothing);
      // Close holds the focus; disconnecting is the other, explicit button.
      expect(focusIsOn(find.descendant(of: dialog, matching: find.text(t.common.close))), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(focusIsOn(find.text('Zolder')), isTrue);
    });

    testWidgets('a rejected sign-in offers signing in again, focused, with server and account filled in', (
      tester,
    ) async {
      await bindRejected(tester, server);
      await pumpInShell(tester, seed: [server]);

      await activateByLabel(tester, 'Zolder');

      final dialog = find.byType(AlertDialog);
      expect(find.descendant(of: dialog, matching: find.textContaining(t.connections.reauthRequired)), findsOneWidget);
      // The way back in holds the focus; disconnecting stays the explicit other button.
      expect(focusIsOn(find.descendant(of: dialog, matching: find.text(t.connections.signInAgain))), isTrue);
      expect(find.descendant(of: dialog, matching: find.text(t.connections.disconnectServer)), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(AddPleyaServerScreen), findsOneWidget);
      expect(find.byType(TvTopNavigation), findsOneWidget, reason: 'the shell stays mounted');
      expect(find.widgetWithText(TextField, 'http://nas.home.lan:8832'), findsOneWidget);
      expect(find.textContaining('secret-refresh-token'), findsNothing);
      final screen = tester.widget<AddPleyaServerScreen>(find.byType(AddPleyaServerScreen));
      expect(screen.reauthConnection?.userName, 'michel');
      // The screen probes the server on its own; let that request run out.
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('a second account on the rejected server gets no sign-in button of its own', (tester) async {
      // The rejection is kept per server and was measured on the bound
      // account. Offering the button on the other row would sign that account
      // in under the active profile.
      final other = PleyaServerConnection(
        id: 'pleya-2',
        baseUrl: 'http://nas.home.lan:8832',
        serverId: 'srv-1',
        serverName: 'Kelder',
        userName: 'gast',
        refreshToken: 'other-refresh-token',
        createdAt: DateTime(2026, 10, 9),
      );
      await bindRejected(tester, server);
      await pumpInShell(tester, seed: [server, other]);

      await activateByLabel(tester, 'Kelder');

      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.text(t.connections.signInAgain)), findsNothing);
      expect(find.descendant(of: dialog, matching: find.textContaining(t.connections.reauthRequired)), findsNothing);
    });

    testWidgets('a server whose sign-in works offers no sign-in button', (tester) async {
      await pumpInShell(tester, seed: [server]);

      await activateByLabel(tester, 'Zolder');

      expect(
        find.descendant(of: find.byType(AlertDialog), matching: find.text(t.connections.signInAgain)),
        findsNothing,
      );
    });

    testWidgets('disconnecting from the status surface still asks the existing confirmation', (tester) async {
      await pumpInShell(tester, seed: [server]);

      await activateByLabel(tester, 'Zolder');
      await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.text(t.connections.disconnectServer)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(t.connections.disconnectServerConfirm(name: 'Zolder')), findsOneWidget);
    });

    testWidgets('Select on a local source opens its status, with remove behind the same confirmation', (tester) async {
      await pumpInShell(tester, seed: [folder]);

      await activateByLabel(tester, 'Films');

      expect(find.text(t.connections.removeSourceConfirm(name: 'Films')), findsNothing);
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text(t.connections.removeSource)));
      await tester.pumpAndSettle();

      expect(find.text(t.connections.removeSourceConfirm(name: 'Films')), findsOneWidget);
    });
  });
}
