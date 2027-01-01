import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/widgets/watched_indicator.dart';
import 'package:provider/provider.dart';
import 'package:pleya/automation/automation_ids.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/automation/automation_registry.dart';
import 'package:pleya/automation/automation_screen.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/navigation/navigation_tabs.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_avatar.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/offline_mode_provider.dart';
import 'package:pleya/providers/seerr_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/providers/watchlist_provider.dart';
import 'package:pleya/screens/companion_remote/mobile_remote_screen.dart';
import 'package:pleya/screens/my_pleya_screen.dart';
import 'package:pleya/screens/profile/profile_switch_screen.dart';
import 'package:pleya/screens/seerr/seerr_issues_screen.dart';
import 'package:pleya/screens/seerr/seerr_requests_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/seerr/seerr_client.dart';
import 'package:pleya/services/seerr/seerr_constants.dart';
import 'package:pleya/services/seerr/seerr_session.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:pleya/theme/mono_theme.dart';

import '../test_helpers/prefs.dart';
import '../test_helpers/tv_my_pleya_conditions.dart';

/// My Pleya became the mobile home of Profiles, Settings and Sign out when the
/// avatar left the Home header. These check that all three arrived, that they
/// point at the flows that already existed, and that the identity on top is the
/// live one.
class _FakeActiveProfile extends ChangeNotifier implements ActiveProfileProvider {
  _FakeActiveProfile(this._active);

  Profile? _active;

  @override
  bool get isBinding => false;

  @override
  Profile? get active => _active;

  set activeProfile(Profile? value) {
    _active = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OfflineProvider extends ChangeNotifier implements OfflineModeProvider {
  @override
  bool get isOffline => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records pushes so a test can inspect where a row leads without mounting the
/// destination. [ProfileSwitchScreen] wants the whole profile/connection
/// provider stack; building it here would test that stack, not this screen.
class _RouteRecorder extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushed.add(route);
}

Profile _profile(String name) => Profile.local(id: name, displayName: name, createdAt: DateTime.utc(2026, 8, 17));

class _ManagerSeerr extends _IssueSeerr {
  _ManagerSeerr({this.manage = false, super.permissions});

  bool manage;

  @override
  bool get canManageRequests => manage;

  void grant() {
    manage = true;
    notifyListeners();
  }
}

class _Status {
  _Status(this.code);
  int code;
}

class _IssueSeerr extends ConfiguredSeerrDouble {
  _IssueSeerr({int issueStatus = 200, bool throwOnProbe = false, int permissions = SeerrPermission.manageIssues})
    : this._(_Status(issueStatus), throwOnProbe, permissions);

  _IssueSeerr._(this.status, bool throwOnProbe, int permissions)
    : _client = SeerrClient(
        SeerrSession(
          baseUrl: 'https://seerr.example',
          authMode: SeerrAuthMode.local,
          cookie: 'connect.sid=fixture',
          userId: 7,
          permissions: permissions,
        ),
        issueProbeTtl: Duration.zero,
        httpClient: MockClient((_) async {
          if (throwOnProbe) throw StateError('probe failed');
          return http.Response('{"results":[]}', status.code);
        }),
      );

  final SeerrClient _client;
  final _Status status;

  @override
  SeerrClient? get client => _client;
}

const bool _verifyOn = bool.fromEnvironment('PLEYA_VERIFY');
const String _skipReason = 'run with --dart-define=PLEYA_VERIFY=true';

void main() {
  late _FakeActiveProfile activeProfile;
  late List<NavigationTabId> opened;
  late _RouteRecorder routes;

  setUp(() async {
    resetSharedPreferencesForTest();
    await SettingsService.getInstance();
    opened = [];
    routes = _RouteRecorder();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    Profile? profile,
    bool offline = false,
    WatchlistProvider? watchlist,
    MultiServerProvider? servers,
    SeerrProvider? seerr,
    ThemeData? theme,
  }) async {
    activeProfile = _FakeActiveProfile(profile ?? _profile('Gideuh'));
    addTearDown(activeProfile.dispose);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: theme ?? monoTheme(dark: true),
          navigatorObservers: [routes],
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<ActiveProfileProvider>.value(value: activeProfile),
              if (offline) ChangeNotifierProvider<OfflineModeProvider>(create: (_) => _OfflineProvider()),
              if (servers != null) ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
              ChangeNotifierProvider(create: (_) => WatchStateStore()),
              if (watchlist != null) ChangeNotifierProvider<WatchlistProvider>.value(value: watchlist),
              if (seerr != null) ChangeNotifierProvider<SeerrProvider>.value(value: seerr),
            ],
            child: MyPleyaScreen(onOpenTab: opened.add),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the header names whoever is signed in, with their own avatar', (tester) async {
    await pumpScreen(tester);

    expect(find.text('Gideuh'), findsOneWidget);
    final avatar = tester.widget<ProfileAvatar>(find.byType(ProfileAvatar).first);
    expect(avatar.profile?.displayName, 'Gideuh');
    expect(avatar.size, 48);
  });

  testWidgets('switching profile updates the header without a restart', (tester) async {
    await pumpScreen(tester);

    activeProfile.activeProfile = _profile('Michel');
    await tester.pump();

    expect(find.text('Michel'), findsOneWidget);
    expect(find.text('Gideuh'), findsNothing);
  });

  testWidgets('the remaining account actions from the old header menu are here', (tester) async {
    await pumpScreen(tester);

    // Profiles lost its own row in northstar 18: the header identity is the
    // only switcher now (see "tapping the identity opens that same screen").
    expect(find.text(t.common.settings), findsOneWidget);
    expect(find.text(t.common.logout), findsOneWidget);
  });

  /// The widget the last pushed route would build. Not pumped: see
  /// [_RouteRecorder].
  Widget pushedScreen(WidgetTester tester) {
    final route = routes.pushed.last as MaterialPageRoute<dynamic>;
    return route.builder(tester.element(find.byType(MyPleyaScreen)));
  }

  testWidgets('tapping the identity opens that same screen', (tester) async {
    await pumpScreen(tester);
    routes.pushed.clear();

    await tester.tap(find.text('Gideuh'));

    expect(pushedScreen(tester), isA<ProfileSwitchScreen>());
  });

  testWidgets('Settings goes through the tab the screen already used', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text(t.common.settings));
    await tester.pump();

    // A tab switch, not a pushed route: the bar's projection lights My Pleya
    // while Settings is on screen, and a push would break that.
    expect(opened, [NavigationTabId.settings]);
  });

  testWidgets('Sign out asks first, and asking is the existing confirmation', (tester) async {
    await pumpScreen(tester);

    // The card rows above it push Logout below the fold in the test viewport.
    await tester.ensureVisible(find.text(t.common.logout));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.logout));
    await tester.pumpAndSettle();

    expect(find.text(t.messages.logoutConfirm), findsOneWidget);

    // Backing out leaves the session alone.
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    expect(find.text(t.messages.logoutConfirm), findsNothing);
    expect(find.text('Gideuh'), findsOneWidget);
  });

  testWidgets('offline the account actions stay reachable', (tester) async {
    await pumpScreen(tester, offline: true);

    expect(find.text(t.common.settings), findsOneWidget);
    expect(find.text(t.common.logout), findsOneWidget);
    // Requests is the one section that needs a live server, so its card goes.
    expect(find.text(t.seerr.title), findsNothing);
  });

  testWidgets('a profile without a picture still renders, so navigation never breaks', (tester) async {
    await pumpScreen(tester, profile: _profile('Zonder foto'));

    expect(find.byType(ProfileAvatar), findsWidgets);
    expect(find.text('Zonder foto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Seerr-meldingen entry', () {
    final ios = monoTheme(dark: true).copyWith(platform: TargetPlatform.iOS);
    tearDown(() => TvDetectionService.debugSetIOSAppOnMacOverride(null));

    testWidgets('shows on iOS handhelds', (tester) async {
      await pumpScreen(tester, seerr: _IssueSeerr(), theme: ios);
      await tester.pumpAndSettle();
      expect(find.text(t.seerrIssues.title), findsOneWidget);
    });

    testWidgets('is hidden when the server has no issue routes (Overseerr < 1.27)', (tester) async {
      await pumpScreen(tester, seerr: _IssueSeerr(issueStatus: 404), theme: ios);
      await tester.pumpAndSettle();
      expect(find.text(t.seerrIssues.title), findsNothing);
    });

    testWidgets('a late row only appends: the rows above keep their element', (tester) async {
      await pumpScreen(tester, seerr: _IssueSeerr(), theme: ios);
      final before = tester.element(find.text(t.seerr.title));
      await tester.pumpAndSettle();
      expect(find.text(t.seerrIssues.title), findsOneWidget);
      expect(identical(tester.element(find.text(t.seerr.title)), before), isTrue);
    });

    testWidgets('a transport failure on the probe keeps the row and the screen working', (tester) async {
      await pumpScreen(tester, seerr: _IssueSeerr(throwOnProbe: true), theme: ios);
      await tester.pumpAndSettle();
      expect(find.text(t.seerrIssues.title), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('resuming the app probes again, so a server that gained issue routes gets its row', (tester) async {
      final seerr = _IssueSeerr(issueStatus: 404);
      await pumpScreen(tester, seerr: seerr, theme: ios);
      await tester.pumpAndSettle();
      expect(find.text(t.seerrIssues.title), findsNothing);

      seerr.status.code = 200;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text(t.seerrIssues.title), findsOneWidget);
    });

    testWidgets('is absent in the iOS-app-on-Mac container', (tester) async {
      TvDetectionService.debugSetIOSAppOnMacOverride(true);
      await pumpScreen(tester, seerr: _IssueSeerr(), theme: ios);
      await tester.pumpAndSettle();
      expect(find.text(t.seerrIssues.title), findsNothing);
    });
  });

  // AN-6e: the two Seerr rows follow the rights on every phone and tablet, and
  // nothing else moves with them.
  group('Seerr rows per platform', () {
    ThemeData on(TargetPlatform platform) => monoTheme(dark: true).copyWith(platform: platform);
    final manage = find.text(t.pleyaNotifications.manageRequestsTitle);
    final issues = find.text(t.seerrIssues.title);
    final notifications = find.text(t.pleyaNotifications.title);

    tearDown(() {
      TvDetectionService.debugSetIOSAppOnMacOverride(null);
      TvDetectionService.debugSetTVOverride(null);
      TvDetectionService.debugSetAppleTVOverride(null);
    });

    Future<void> pumpAt(
      WidgetTester tester,
      TargetPlatform platform, {
      SeerrProvider? seerr,
      Size size = const Size(412, 2400),
      bool offline = false,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpScreen(tester, seerr: seerr ?? _ManagerSeerr(manage: true), theme: on(platform), offline: offline);
      await tester.pumpAndSettle();
    }

    for (final (name, size) in [('phone', const Size(412, 2400)), ('tablet', const Size(800, 2400))]) {
      testWidgets('Android $name: a manager gets both rows, and Aanvragen beheren opens what waits', (tester) async {
        await pumpAt(tester, TargetPlatform.android, size: size);
        expect(tester.getTopLeft(issues).dy, greaterThan(tester.getTopLeft(manage).dy));
        expect(notifications, findsNothing, reason: 'push does not exist on Android');

        routes.pushed.clear();
        await tester.tap(manage);
        expect(
          pushedScreen(tester),
          isA<SeerrRequestsScreen>().having((s) => s.reviewPending, 'reviewPending', isTrue),
        );
      });

      testWidgets('Android $name: Meldingen opens the reports of this account', (tester) async {
        final seerr = _ManagerSeerr(manage: true);
        await pumpAt(tester, TargetPlatform.android, seerr: seerr, size: size);
        routes.pushed.clear();
        await tester.tap(issues);
        expect(pushedScreen(tester), isA<SeerrIssuesScreen>().having((s) => s.client, 'client', same(seerr.client)));
      });
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('${platform.name}: a right shows its own row and no other', (tester) async {
        await pumpAt(tester, platform, seerr: _IssueSeerr(permissions: SeerrPermission.request));
        expect(manage, findsNothing);
        expect(issues, findsNothing, reason: 'a requester without issue rights');

        await pumpAt(tester, platform, seerr: _IssueSeerr(permissions: SeerrPermission.createIssues));
        expect(manage, findsNothing);
        expect(issues, findsOneWidget, reason: 'a requester who may report sees their own reports');

        await pumpAt(tester, platform, seerr: _ManagerSeerr(manage: true, permissions: SeerrPermission.manageRequests));
        expect(manage, findsOneWidget);
        expect(issues, findsNothing);
      });
    }

    testWidgets('Android: gone offline, and no Meldingen on a server without issue routes', (tester) async {
      await pumpAt(tester, TargetPlatform.android, offline: true);
      expect(manage, findsNothing);
      expect(issues, findsNothing);

      await pumpAt(tester, TargetPlatform.android, seerr: _IssueSeerr(issueStatus: 404));
      expect(issues, findsNothing);
    });

    testWidgets('iPhone and iPad keep all three rows', (tester) async {
      for (final size in [const Size(390, 2400), const Size(1024, 2400)]) {
        await pumpAt(tester, TargetPlatform.iOS, size: size);
        expect(manage, findsOneWidget);
        expect(issues, findsOneWidget);
        expect(notifications, findsOneWidget);
      }
    });

    testWidgets('the iOS app on a Mac keeps Aanvragen beheren alone', (tester) async {
      TvDetectionService.debugSetIOSAppOnMacOverride(true);
      await pumpAt(tester, TargetPlatform.iOS);
      expect(manage, findsOneWidget);
      expect(issues, findsNothing);
      expect(notifications, findsNothing);
    });

    testWidgets('desktop and both TVs get none of them', (tester) async {
      Future<void> none(TargetPlatform platform) async {
        await pumpAt(tester, platform);
        expect(manage, findsNothing);
        expect(issues, findsNothing);
        expect(notifications, findsNothing);
      }

      await none(TargetPlatform.macOS);
      await none(TargetPlatform.windows);
      await none(TargetPlatform.linux);
      TvDetectionService.debugSetTVOverride(true);
      await none(TargetPlatform.android);
      TvDetectionService.debugSetAppleTVOverride(true);
      await none(TargetPlatform.iOS);
    });
  });

  group('Notificaties entry', () {
    final ios = monoTheme(dark: true).copyWith(platform: TargetPlatform.iOS);
    tearDown(() => TvDetectionService.debugSetIOSAppOnMacOverride(null));

    testWidgets('shows on iOS handhelds, above the late Seerr-meldingen row', (tester) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpScreen(tester, seerr: _IssueSeerr(), theme: ios);
      final notifications = tester.element(find.text(t.pleyaNotifications.title));
      await tester.pumpAndSettle();
      expect(find.text(t.seerrIssues.title), findsOneWidget);
      expect(identical(tester.element(find.text(t.pleyaNotifications.title)), notifications), isTrue);
      expect(
        tester.getTopLeft(find.text(t.pleyaNotifications.title)).dy,
        lessThan(tester.getTopLeft(find.text(t.seerrIssues.title)).dy),
      );
    });

    testWidgets('a late Aanvragen beheren row appends below Notificaties', (tester) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final seerr = _ManagerSeerr();
      await pumpScreen(tester, seerr: seerr, theme: ios);
      await tester.pumpAndSettle();
      final notifications = tester.element(find.text(t.pleyaNotifications.title));
      final notificationsTop = tester.getTopLeft(find.text(t.pleyaNotifications.title)).dy;
      seerr.grant();
      await tester.pumpAndSettle();
      final manage = find.text(t.pleyaNotifications.manageRequestsTitle);
      expect(manage, findsOneWidget);
      expect(identical(tester.element(find.text(t.pleyaNotifications.title)), notifications), isTrue);
      expect(tester.getTopLeft(find.text(t.pleyaNotifications.title)).dy, notificationsTop);
      expect(tester.getTopLeft(manage).dy, greaterThan(notificationsTop));
      expect(tester.getTopLeft(find.text(t.seerrIssues.title)).dy, greaterThan(tester.getTopLeft(manage).dy));
    });

    testWidgets('is absent in the iOS-app-on-Mac container, where push does not run', (tester) async {
      TvDetectionService.debugSetIOSAppOnMacOverride(true);
      await pumpScreen(tester, seerr: _IssueSeerr(), theme: ios);
      await tester.pumpAndSettle();
      expect(find.text(t.pleyaNotifications.title), findsNothing);
    });
  });

  // AN-8 (DEC-230): a phone opens MobileHomeScreen, which has no remote button.
  // A tablet still has that button in its Home header (discover_screen_test).
  group('Companion Remote entry', () {
    final android = monoTheme(dark: true).copyWith(platform: TargetPlatform.android);
    final ios = monoTheme(dark: true).copyWith(platform: TargetPlatform.iOS);

    Future<void> pumpAt(WidgetTester tester, ThemeData theme, Size size, double ratio, {bool offline = false}) async {
      tester.view.physicalSize = size * ratio;
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      await pumpScreen(tester, theme: theme, offline: offline);
    }

    tearDown(() {
      TvDetectionService.debugSetTVOverride(null);
      TvDetectionService.debugSetIPhoneHardwareOverride(null);
    });

    for (final (name, theme, size, ratio, iPhone) in [
      ('Android phone', android, const Size(412, 915), 2.625, false),
      // The diagonal used to call this one a tablet (AN-2).
      ('Android phone at density 1.875', android, const Size(384, 853), 1.875, false),
      ('iPhone', ios, const Size(390, 844), 3.0, true),
      ('iPhone at 2x', ios, const Size(414, 896), 2.0, true),
    ]) {
      testWidgets('$name: a row below Samen kijken opens the existing remote', (tester) async {
        TvDetectionService.debugSetIPhoneHardwareOverride(iPhone);
        await pumpAt(tester, theme, size, ratio);

        final row = find.text(t.companionRemote.title);
        expect(row, findsOneWidget);
        expect(find.text(t.companionRemote.myPleyaSubtitle), findsOneWidget);
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(row).dy, greaterThan(tester.getTopLeft(find.text(t.myPleya.watchTogether)).dy));

        routes.pushed.clear();
        await tester.tap(row);
        expect(pushedScreen(tester), isA<MobileRemoteScreen>());
      });
    }

    testWidgets('offline it stays, like Samen kijken', (tester) async {
      await pumpAt(tester, android, const Size(412, 915), 2.625, offline: true);
      expect(find.text(t.companionRemote.title), findsOneWidget);
    });

    for (final (name, theme, size, ratio) in [
      ('Android tablet', android, const Size(800, 1280), 2.0),
      ('iPad', ios, const Size(1024, 1366), 2.0),
    ]) {
      testWidgets('$name: no second entry beside the one on Home', (tester) async {
        await pumpAt(tester, theme, size, ratio);
        expect(find.text(t.myPleya.watchTogether), findsOneWidget);
        expect(find.text(t.companionRemote.title), findsNothing);
      });
    }

    testWidgets('a TV gets no row: it is the receiver, not the remote', (tester) async {
      TvDetectionService.debugSetTVOverride(true);
      await pumpAt(tester, android, const Size(960, 540), 2);
      expect(find.text(t.myPleya.watchTogether), findsOneWidget);
      expect(find.text(t.companionRemote.title), findsNothing);
    });
  });

  double topOf(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

  testWidgets('A-24b Editorial: title, Jouw content and the Pleya rows in the northstar order', (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpScreen(tester, seerr: ConfiguredSeerrDouble());

    expect(find.text(t.myPleya.title), findsOneWidget);
    expect(find.text(t.settingsStudio.yourContent.toUpperCase()), findsOneWidget);
    // The old Kijklijst card is gone from Jouw content: the kijklijst is the
    // rail with "Bekijk alles" now, and only when there is one.
    expect(find.text(t.watchlist.title), findsNothing);
    final order = [
      t.libraries.title,
      t.navigation.downloads,
      t.seerr.title,
      t.tvMyPleya.groupPleya.toUpperCase(),
      t.tvMyPleya.servers,
      t.myPleya.watchTogether,
      t.settings.title,
      t.settings.about,
      t.common.logout,
    ];
    for (var i = 1; i < order.length; i++) {
      expect(
        topOf(tester, order[i]),
        greaterThan(topOf(tester, order[i - 1])),
        reason: '${order[i]} below ${order[i - 1]}',
      );
    }
  });

  testWidgets('the watchlist poster passes current state to the indicator', (tester) async {
    final entry = watchlistEntryDouble('w1');
    final item = entry.item.copyWith(serverId: 'nas');
    final watchlist = StockedWatchlistDouble(railEntries: [entry.copyWith(lastKnownMatch: item)]);
    addTearDown(watchlist.dispose);
    final manager = MultiServerManager();
    final servers = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(servers.dispose);
    await pumpScreen(tester, watchlist: watchlist, servers: servers);
    for (final watched in [true, false]) {
      WatchStateNotifier().notifyWatched(item: item, isNowWatched: watched);
      await tester.pumpAndSettle();
      expect(tester.widget<WatchedIndicator>(find.byType(WatchedIndicator)).item.isWatched, watched);
    }
  });

  testWidgets('A-24b: VoiceOver reads every Editorial row by its title and can activate it', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final watchlist = StockedWatchlistDouble(railEntries: [watchlistEntryDouble('w1')]);
    addTearDown(watchlist.dispose);
    await pumpScreen(tester, seerr: ConfiguredSeerrDouble(), watchlist: watchlist);

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is AutomationNode && widget.id == AutomationIds.myPleyaWatchlistItem && widget.instance == '0',
      ),
      findsOneWidget,
    );
    // The poster is read by its title alone; the rows add their subtitle.
    final poster = tester.getSemantics(find.bySemanticsLabel('Title w1')).getSemanticsData();
    expect(poster.hasAction(SemanticsAction.tap), isTrue, reason: 'kijklijst poster is not activatable');

    for (final title in [
      t.libraries.title,
      t.navigation.downloads,
      t.seerr.title,
      t.tvMyPleya.servers,
      t.myPleya.watchTogether,
      t.settings.title,
      t.settings.about,
      t.common.logout,
    ]) {
      final data = tester.getSemantics(find.text(title).first).getSemanticsData();
      expect(data.label, contains(title), reason: title);
      expect(data.hasAction(SemanticsAction.tap), isTrue, reason: '$title is not activatable');
    }
    semantics.dispose();
  });

  testWidgets('no kijklijst means no kijklijst heading', (tester) async {
    await pumpScreen(tester);

    expect(find.text(t.settingsStudio.yourWatchlist.toUpperCase()), findsNothing);
    expect(find.text(t.myPleya.seeAll), findsNothing);
  });

  testWidgets('an empty kijklijst keeps Bekijk alles, says it is empty, and opens the kijklijst', (tester) async {
    final watchlist = StockedWatchlistDouble();
    addTearDown(watchlist.dispose);
    await pumpScreen(tester, watchlist: watchlist);

    expect(find.text(t.settingsStudio.yourWatchlist.toUpperCase()), findsOneWidget);
    expect(find.text(t.watchlist.empty), findsOneWidget);
    await tester.tap(find.text(t.myPleya.seeAll));
    await tester.pump();
    expect(opened, [NavigationTabId.watchlist]);
  });

  testWidgets('light theme renders the same page without errors', (tester) async {
    await pumpScreen(tester, theme: monoTheme(dark: false));
    expect(find.text(t.myPleya.title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('de mobiele My Pleya draagt dezelfde automation ids als de TV-hub', () {
    testWidgets('screen.my_pleya wordt ready, en de Downloads-tegel is het als node te vinden', (tester) async {
      await pumpScreen(tester);

      final screens = AutomationScreenRegistry.instance.snapshot();
      final screen = screens.firstWhere(
        (s) => s['id'] == AutomationIds.screenMyPleya,
        orElse: () => throw StateError('screen.my_pleya ontbreekt op de mobiele My Pleya'),
      );
      expect(screen['ready'], isTrue);

      // Downloads is de enige structurele tegel deze harness altijd toont
      // (`showDownloads: true` is hardcoded, ongeacht providers): Watchlist,
      // Aanvragen en Activiteit hangen af van providers die hier niet
      // geregistreerd zijn.
      final declared = (AutomationRegistry.instance.snapshot()['declared'] as List).cast<Map<String, Object?>>();
      declared.firstWhere(
        (n) => n['id'] == '${AutomationIds.myPleyaTile}[downloads]',
        orElse: () => throw StateError('my_pleya.tile[downloads] ontbreekt op de mobiele My Pleya'),
      );
    });
  }, skip: _verifyOn ? false : _skipReason);
}
