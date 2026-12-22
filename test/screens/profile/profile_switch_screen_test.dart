import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/profiles/active_profile_binder.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_avatar.dart';
import 'package:pleya/profiles/profile_connection.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/profile/add_local_profile_screen.dart';
import 'package:pleya/screens/profile/profile_switch_screen.dart';
import 'package:pleya/screens/tv/tv_profile_gate.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/app_icon.dart';
import 'package:pleya/widgets/pleya_wordmark.dart';
import 'package:pleya/widgets/profile_switching_overlay.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';

// Fase-0 baseline for Pleya Unified TV 2026 (docs/tvos-unified-experience.md
// hoofdstuk 27): this file is the existing "profile switch" behavior that
// fase 0 locks in before any unified-catalog code lands. A regression here
// is a regression against the pre-unified baseline, not a new requirement.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    resetSharedPreferencesForTest();
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  testWidgets('D-pad can focus profile actions and open the manage menu', (tester) async {
    final harness = await _Harness.create(
      profiles: [Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1))],
    );

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    expect(find.text('Owner'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'ProfileTile:local-owner');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();

    expect(FocusManager.instance.primaryFocus?.debugLabel, 'ProfileActions:local-owner');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text(t.profiles.manage), findsOneWidget);
    expect(find.text(t.profiles.delete), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('orders profiles by recent usage from storage', (tester) async {
    final harness = await _Harness.create(
      profiles: [
        Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1)),
        Profile.local(id: 'local-kids', displayName: 'Kids', createdAt: DateTime(2026, 1, 2)),
      ],
      beforeProviders: (storage) => storage.markProfileUsed('local-kids', DateTime(2026, 1, 3)),
    );

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('Kids')).dy, lessThan(tester.getTopLeft(find.text('Owner')).dy));
  });

  testWidgets('a stream that has not emitted yet shows a spinner, not "no profiles"', (tester) async {
    // `watchProfilesView` only emits once all four of its inputs have produced
    // a value. One silent input used to render as a permanent empty state.
    final harness = await _Harness.create(profileStream: const Stream<List<Profile>>.empty());

    await tester.pumpWidget(harness.build());
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(t.messages.noProfilesAvailable), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('a stream that never emits eventually reports a failure with a retry', (tester) async {
    final harness = await _Harness.create(profileStream: const Stream<List<Profile>>.empty());

    await tester.pumpWidget(harness.build());
    await tester.pump();
    await tester.pump();
    // Past the settle deadline the spinner is a dead end — under
    // `requireSelection` there is nothing to press but quit.
    await tester.pump(const Duration(seconds: 6));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(t.states.errorTitle), findsOneWidget);
    expect(find.text(t.common.retry), findsOneWidget);
  });

  testWidgets('an empty system shows the add-profile button without scrolling', (tester) async {
    final harness = await _Harness.create();

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    expect(find.text(t.messages.noProfilesAvailable), findsOneWidget);

    final button = find.text(t.profiles.addPleyaProfile);
    expect(button, findsOneWidget);
    // The button used to sit in its own sliver below a viewport-filling empty
    // state — visible only after something scrolled it up.
    final viewportHeight = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(viewportHeight));
  });

  testWidgets('the empty state scrolls instead of overflowing on a short viewport', (tester) async {
    tester.view.physicalSize = const Size(1400, 620);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final harness = await _Harness.create();

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(t.profiles.addPleyaProfile), findsOneWidget);
  });

  testWidgets('an empty stream while the provider holds profiles is an error, not an empty state', (tester) async {
    final harness = await _Harness.create(
      profiles: const [],
      providerProfiles: [Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1))],
    );

    await tester.pumpWidget(harness.build());
    // Not pumpAndSettle: the spinner animates forever, so settling would run
    // the clock past the deadline this test is about.
    await tester.pump();
    await tester.pump();

    // The two sources disagree for a moment whenever the last profile is
    // deleted, so a single frame of disagreement must not read as broken.
    expect(find.text(t.states.errorTitle), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));

    expect(find.text(t.states.errorTitle), findsOneWidget);
    expect(find.text(t.common.retry), findsOneWidget);
    expect(find.text(t.messages.noProfilesAvailable), findsNothing);
  });

  group('I9: Back in the profile picker', () {
    testWidgets('the management picker leaves on Back', (tester) async {
      final harness = await _Harness.create(
        profiles: [Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1))],
      );
      final navigatorKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(harness.buildPushed(navigatorKey: navigatorKey));
      await tester.pumpAndSettle();

      navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const ProfileSwitchScreen()));
      await tester.pumpAndSettle();
      expect(find.text('beneath'), findsNothing);

      // The picker installs no back handler of its own; FocusedScrollScaffold
      // falls through to handleBackKeyNavigation, which pops.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('beneath'), findsOneWidget, reason: 'Back leaves the picker rather than trapping the viewer');
    });

    testWidgets('the launch gate cannot be dismissed by Back', (tester) async {
      final harness = await _Harness.create(
        profiles: [Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1))],
      );

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(
        find.text(t.screens.whoIsWatching),
        findsOneWidget,
        reason: 'a gate that Back could dismiss would let someone past the profile choice',
      );
    });
  });

  group('MOC-21: the gate forks per platform', () {
    tearDown(() => TvDetectionService.debugSetAppleTVOverride(null));

    testWidgets('tvOS renders TvProfileGate, not the desktop/mobile tile', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      final harness = await _Harness.create(
        profiles: [Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1))],
      );

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.byType(TvProfileGate), findsOneWidget);
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
      expect(find.text(t.screens.manageProfiles), findsOneWidget);
    });

    // PROF1: the in-app switch on TV is the gate's composition with the
    // management picker's contract.
    testWidgets('the in-app gate on tvOS is TvProfileGate, and Back closes it', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      final harness = await _Harness.create(
        profiles: [Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1))],
      );
      final navigatorKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(harness.buildPushed(navigatorKey: navigatorKey));
      await tester.pumpAndSettle();
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const ProfileSwitchScreen(presentAsGate: true)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TvProfileGate), findsOneWidget);
      expect(find.text('beneath'), findsNothing);

      // Menu on the Siri Remote arrives as a key while the shell has the
      // passthrough off, not as a system Back.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byType(TvProfileGate), findsNothing);
      expect(find.text('beneath'), findsOneWidget, reason: 'unlike the launch gate, Menu leaves the in-app gate');
    });

    testWidgets('Profielen beheren from the in-app gate opens the management list', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      final harness = await _Harness.create(
        profiles: [Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1))],
      );
      final navigatorKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(harness.buildPushed(navigatorKey: navigatorKey));
      await tester.pumpAndSettle();
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const ProfileSwitchScreen(presentAsGate: true)),
      );
      await tester.pumpAndSettle();

      tester.widget<TvProfileGate>(find.byType(TvProfileGate)).onManageProfiles();
      await tester.pumpAndSettle();

      expect(find.text(t.screens.switchProfile), findsOneWidget, reason: 'the management list, not a second gate');
    });

    testWidgets('non-TV keeps the existing gate composition unchanged', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(false);
      final harness = await _Harness.create(
        profiles: [Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1))],
      );

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.byType(TvProfileGate), findsNothing);
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
    });
  });

  // A-09, iOS register row 16: the iPhone gate follows northstar 16 (DEC-090).
  // The iPad keeps its existing presentation (DEC-103).
  group('A-09: the iPhone gate follows northstar 16', () {
    final iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

    setUp(() => TvDetectionService.debugSetAppleTVOverride(false));
    tearDown(() => TvDetectionService.debugSetAppleTVOverride(null));

    /// Logical 402x874 at 3x reads as a phone to `PlatformDetector.isPhone`;
    /// 1194x834 at 2x reads as a tablet.
    void sizeView(WidgetTester tester, {required Size logical, required double ratio}) {
      tester.view.physicalSize = logical * ratio;
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
    }

    List<Profile> twoProfiles() => [
      Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1)),
      Profile.local(id: 'local-kid', displayName: 'Kid', pinHash: 'hash', createdAt: DateTime(2026, 1, 2)),
    ];

    testWidgets('the lockup sits above the title and the tiles are squircles', (tester) async {
      sizeView(tester, logical: const Size(402, 874), ratio: 3);
      final harness = await _Harness.create(profiles: twoProfiles());

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.byType(PleyaWordmark), findsOneWidget);
      expect(
        tester.getRect(find.byType(PleyaWordmark)).bottom,
        lessThan(tester.getRect(find.text(t.screens.whoIsWatchingPhone)).top),
      );
      final avatars = tester.widgetList<ProfileAvatar>(find.byType(ProfileAvatar)).toList();
      expect(avatars, hasLength(2));
      expect(avatars.map((a) => a.shape), everyElement(ProfileAvatarShape.roundedSquare));
    }, variant: iPhone);

    testWidgets('a PIN profile shows the small lock dot inside its tile', (tester) async {
      sizeView(tester, logical: const Size(402, 874), ratio: 3);
      final harness = await _Harness.create(profiles: twoProfiles());

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      final lock = find.byWidgetPredicate((w) => w is AppIcon && w.icon == Symbols.lock_rounded);
      expect(lock, findsOneWidget, reason: 'only Kid has a PIN');
      final tileClips = find.descendant(of: find.byType(Wrap), matching: find.byType(ClipRRect));
      expect(
        find.ancestor(of: lock, matching: tileClips),
        findsNothing,
        reason: 'the dot is not clipped by the tile',
      );
      // Northstar 16: a 22 pt dot 8 pt inside the tile's bottom-right corner,
      // not the large badge that sticks out of the corner.
      final kidTile = tester.getRect(
        find.descendant(
          of: find.ancestor(of: find.text('Kid'), matching: find.byType(Column)).first,
          matching: find.byType(ProfileAvatar),
        ),
      );
      final dot = tester.getRect(find.ancestor(of: lock, matching: find.byType(Container)).first);
      expect(dot.width, 22);
      expect(kidTile.right - dot.right, 8);
      expect(kidTile.bottom - dot.bottom, 8);
    }, variant: iPhone);

    testWidgets('the title is the short northstar line and the grid has its proportions', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));
      sizeView(tester, logical: const Size(390, 844), ratio: 3);
      final harness = await _Harness.create(profiles: twoProfiles());

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.text('Wie kijkt er?'), findsOneWidget);
      expect(find.text('Wie is er aan het kijken?'), findsNothing);
      final owner = tester.getRect(find.byType(ProfileAvatar).first);
      final kid = tester.getRect(find.byType(ProfileAvatar).last);
      final add = tester.getRect(find.descendant(of: find.byType(Wrap), matching: find.byType(CustomPaint)).last);
      expect(owner.size, const Size(124, 124));
      expect(add.size, owner.size, reason: 'Toevoegen is as large as a profile tile');
      expect(kid.left - owner.right, 26, reason: 'northstar 16 keeps 26 pt between the tiles');
      final ownerLabel = tester.widget<Text>(find.text('Owner'));
      expect(ownerLabel.style?.color, Colors.white);
    }, variant: iPhone);

    for (final dark in [true, false]) {
      testWidgets('the tile names read on the background (${dark ? 'dark' : 'light'} theme)', (tester) async {
        sizeView(tester, logical: const Size(402, 874), ratio: 3);
        final harness = await _Harness.create(profiles: twoProfiles());

        await tester.pumpWidget(harness.build(requireSelection: true, dark: dark));
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final background = monoTheme(dark: dark).scaffoldBackgroundColor;
        for (final name in ['Owner', 'Kid']) {
          final ink = tester.widget<Text>(find.text(name)).style!.color!;
          expect(_contrast(ink, background), greaterThanOrEqualTo(4.5), reason: '$name: $ink on $background');
        }
        final lettering = tester.widget<PleyaWordmark>(find.byType(PleyaWordmark)).letteringColor!;
        expect(_contrast(lettering, background), greaterThanOrEqualTo(4.5));
      }, variant: iPhone);
    }

    testWidgets('a 2x iPhone (XR, 11) gets the iPhone gate, not the iPad one (M-1)', (tester) async {
      TvDetectionService.debugSetIPhoneHardwareOverride(true);
      addTearDown(() => TvDetectionService.debugSetIPhoneHardwareOverride(null));
      sizeView(tester, logical: const Size(414, 896), ratio: 2);
      final harness = await _Harness.create(profiles: twoProfiles());

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.byType(PleyaWordmark), findsOneWidget);
      expect(find.text(t.screens.whoIsWatchingPhone), findsOneWidget);
    }, variant: iPhone);

    testWidgets('the iOS app on a Mac keeps the existing gate', (tester) async {
      TvDetectionService.debugSetIOSAppOnMacOverride(true);
      addTearDown(() => TvDetectionService.debugSetIOSAppOnMacOverride(null));
      sizeView(tester, logical: const Size(402, 874), ratio: 3);
      final harness = await _Harness.create(profiles: twoProfiles());

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.byType(PleyaWordmark), findsNothing);
      expect(find.text(t.profiles.add), findsNothing);
    }, variant: iPhone);

    testWidgets('Android phones keep the existing gate', (tester) async {
      sizeView(tester, logical: const Size(402, 874), ratio: 3);
      final harness = await _Harness.create(profiles: twoProfiles());

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
      expect(find.byType(PleyaWordmark), findsNothing);
      expect(find.text(t.profiles.add), findsNothing);
      final avatars = tester.widgetList<ProfileAvatar>(find.byType(ProfileAvatar));
      expect(avatars.map((a) => a.shape), everyElement(ProfileAvatarShape.circle));
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('choosing a profile hands that profile to the loading comp', (tester) async {
      sizeView(tester, logical: const Size(402, 874), ratio: 3);
      final harness = await _Harness.create(profiles: twoProfiles());
      final manager = MultiServerManager();
      final multiServer = MultiServerProvider(manager, DataAggregationService(manager));
      final binder = ActiveProfileBinder(
        activeProfile: harness.activeProfile,
        connections: harness.connections,
        profileConnections: harness.profileConnections,
        serverManager: manager,
        multiServerProvider: multiServer,
        pinPrompt: (_, {String? errorMessage}) async => null,
      );
      addTearDown(() {
        binder.dispose();
        multiServer.dispose();
      });

      await tester.pumpWidget(harness.build(requireSelection: true, binder: binder));
      await tester.pumpAndSettle();

      // Kid has a PIN, so the activation waits at the PIN prompt and the
      // overlay stays up behind it. Kid is not the first tile, so a picker
      // that handed over a fixed or stale profile would show 'Owner'.
      await tester.tap(find.text('Kid'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final overlay = tester.widget<ProfileSwitchingOverlay>(find.byType(ProfileSwitchingOverlay));
      expect(overlay.profile?.id, 'local-kid');
      final compAvatar = tester.widget<ProfileAvatar>(
        find.descendant(of: find.byType(ProfileSwitchingOverlay), matching: find.byType(ProfileAvatar)),
      );
      expect(compAvatar.profile?.displayName, 'Kid');
      expect(compAvatar.shape, ProfileAvatarShape.roundedSquare);
      expect(find.descendant(of: find.byType(ProfileSwitchingOverlay), matching: find.text('Kid')), findsOneWidget);
    }, variant: iPhone);

    testWidgets('the Toevoegen tile opens the add-profile flow from the launch gate', (tester) async {
      sizeView(tester, logical: const Size(402, 874), ratio: 3);
      final harness = await _Harness.create(profiles: twoProfiles());

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.text(t.profiles.add), findsOneWidget);
      await tester.tap(find.text(t.profiles.add));
      await tester.pumpAndSettle();

      expect(find.byType(AddLocalProfileScreen), findsOneWidget);
    }, variant: iPhone);

    testWidgets('the iPad keeps the circle tiles without lockup or add tile', (tester) async {
      sizeView(tester, logical: const Size(1194, 834), ratio: 2);
      final harness = await _Harness.create(profiles: twoProfiles());

      await tester.pumpWidget(harness.build(requireSelection: true));
      await tester.pumpAndSettle();

      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
      expect(find.byType(PleyaWordmark), findsNothing);
      expect(find.text(t.profiles.add), findsNothing);
      final avatars = tester.widgetList<ProfileAvatar>(find.byType(ProfileAvatar));
      expect(avatars.map((a) => a.shape), everyElement(ProfileAvatarShape.circle));
    }, variant: iPhone);
  });
}

/// Wiring shared by every picker test: an in-memory database, fake registries,
/// and the providers [ProfileSwitchScreen] reads from.
class _Harness {
  final _FakeProfileRegistry profiles;
  final _FakeConnectionRegistry connections;
  final _FakeProfileConnectionRegistry profileConnections;
  final PlexHomeService plexHome;
  final ActiveProfileProvider activeProfile;

  _Harness({
    required this.profiles,
    required this.connections,
    required this.profileConnections,
    required this.plexHome,
    required this.activeProfile,
  });

  /// [profiles] backs the picker's own stream. [providerProfiles], when given,
  /// backs [ActiveProfileProvider] from a *separate* registry so the two
  /// sources of truth can be made to disagree.
  static Future<_Harness> create({
    List<Profile> profiles = const [],
    Stream<List<Profile>>? profileStream,
    List<Profile>? providerProfiles,
    Future<void> Function(StorageService storage)? beforeProviders,
  }) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final connections = _FakeConnectionRegistry(db);
    final profileConnections = _FakeProfileConnectionRegistry(db);
    final storage = await StorageService.getInstance();
    await beforeProviders?.call(storage);

    PlexHomeService newPlexHome() => PlexHomeService(
      connections: connections,
      profileConnections: profileConnections,
      storage: storage,
      plexHomeUserFetcher: (_) async => const [],
    );

    final plexHome = newPlexHome();
    final registry = _FakeProfileRegistry(db, profiles);
    final activeProfile = providerProfiles == null
        ? ActiveProfileProvider(registry: registry, plexHome: plexHome, connections: connections, storage: storage)
        : _StubActiveProfileProvider(
            registry: registry,
            plexHome: plexHome,
            connections: connections,
            storage: storage,
            profiles: providerProfiles,
          );

    addTearDown(() async {
      activeProfile.dispose();
      await plexHome.dispose();
      await db.close();
    });

    return _Harness(
      profiles: _FakeProfileRegistry(db, profiles, watchOverride: profileStream),
      connections: connections,
      profileConnections: profileConnections,
      plexHome: plexHome,
      activeProfile: activeProfile,
    );
  }

  /// [binder] is only needed by tests that start an activation.
  Widget build({bool requireSelection = false, ActiveProfileBinder? binder, bool dark = true}) {
    return TranslationProvider(
      child: MultiProvider(
        providers: [
          Provider<ProfileRegistry>.value(value: profiles),
          Provider<ProfileConnectionRegistry>.value(value: profileConnections),
          Provider<ConnectionRegistry>.value(value: connections),
          Provider<PlexHomeService>.value(value: plexHome),
          ChangeNotifierProvider<ActiveProfileProvider>.value(value: activeProfile),
          if (binder != null) Provider<ActiveProfileBinder>.value(value: binder),
        ],
        child: MaterialApp(
          theme: monoTheme(dark: dark),
          home: ProfileSwitchScreen(requireSelection: requireSelection),
        ),
      ),
    );
  }

  /// The picker on top of something else, which is how the TV shell reaches
  /// it (I9): `AccountUiActions.openProfiles` pushes on the root navigator.
  /// The default [build] makes it the home route, where a Back has nothing to
  /// pop and so proves nothing about leaving.
  Widget buildPushed({required GlobalKey<NavigatorState> navigatorKey}) {
    return TranslationProvider(
      child: MultiProvider(
        providers: [
          Provider<ProfileRegistry>.value(value: profiles),
          Provider<ProfileConnectionRegistry>.value(value: profileConnections),
          Provider<ConnectionRegistry>.value(value: connections),
          Provider<PlexHomeService>.value(value: plexHome),
          ChangeNotifierProvider<ActiveProfileProvider>.value(value: activeProfile),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          theme: monoTheme(dark: true),
          home: const Scaffold(body: Center(child: Text('beneath'))),
        ),
      ),
    );
  }
}

/// [ActiveProfileProvider] with a fixed profile list. The picker only reads
/// `profiles` and `activeId`, and initializing the real provider would start
/// [PlexHomeService]'s hourly refresh timer for the rest of the test.
class _StubActiveProfileProvider extends ActiveProfileProvider {
  final List<Profile> _stubProfiles;

  _StubActiveProfileProvider({
    required super.registry,
    required super.plexHome,
    required super.connections,
    required super.storage,
    required List<Profile> profiles,
  }) : _stubProfiles = profiles;

  @override
  List<Profile> get profiles => _stubProfiles;
}

class _FakeProfileRegistry extends ProfileRegistry {
  final List<Profile> _profiles;
  final Stream<List<Profile>>? _watchOverride;

  _FakeProfileRegistry(super.db, this._profiles, {Stream<List<Profile>>? watchOverride})
    : _watchOverride = watchOverride;

  @override
  Stream<List<Profile>> watchProfiles() => _watchOverride ?? Stream.value(_profiles);

  @override
  Future<List<Profile>> list() async => _profiles;
}

class _FakeConnectionRegistry extends ConnectionRegistry {
  _FakeConnectionRegistry(super.db);

  @override
  Stream<List<Connection>> watchConnections() => Stream.value(const []);

  @override
  Future<List<Connection>> list() async => const [];
}

class _FakeProfileConnectionRegistry extends ProfileConnectionRegistry {
  _FakeProfileConnectionRegistry(super.db);

  @override
  Stream<List<ProfileConnection>> watchAll() => Stream.value(const []);
}

/// WCAG contrast ratio between two opaque colours.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
