import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/pleya_notifications_screen.dart';
import 'package:pleya/services/android_update_check.dart';
import 'package:pleya/services/base_shared_preferences_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/app_logger.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../test_helpers/prefs.dart';

class _Profiles extends ChangeNotifier implements ActiveProfileProvider {
  @override
  String activeId = 'alice';

  @override
  bool get isBinding => false;

  void changeTo(String id) {
    activeId = id;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Servers extends ChangeNotifier implements MultiServerProvider {
  _Servers({bool fail = false}) : client = _PleyaLibrary(fail: fail);

  final _PleyaLibrary client;

  @override
  List<String> get onlineServerIds => [client.serverId];

  @override
  MediaServerClient? getClientForServer(ServerId serverId) => serverId == client.serverId ? client : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PleyaLibrary implements MediaServerClient {
  _PleyaLibrary({this.fail = false});

  final bool fail;

  @override
  final serverId = ServerId('fixture');

  @override
  MediaBackend get backend => MediaBackend.pleyaServer;

  @override
  Future<List<MediaLibrary>> fetchLibraries() async => [
    if (fail) throw StateError('libraries offline'),
    const MediaLibrary(id: 'shows', backend: MediaBackend.pleyaServer, title: 'Series', kind: MediaKind.show),
  ];

  @override
  Future<List<MediaHub>> fetchLibraryHubs(
    String libraryId, {
    required String libraryName,
    MediaKind? libraryKind,
    int limit = 20,
    bool includePlaybackHubs = true,
  }) async => [
    MediaHub(
      id: 'recently_added',
      title: 'Recent',
      type: 'episode',
      items: [
        MediaItem(
          id: '1',
          backend: backend,
          kind: MediaKind.episode,
          title: 'New episode',
          addedAt: DateTime(2026, 10, 8).millisecondsSinceEpoch ~/ 1000,
        ),
        MediaItem(
          id: '2',
          backend: backend,
          kind: MediaKind.episode,
          title: 'Old episode',
          addedAt: DateTime(2026, 10, 6).millisecondsSinceEpoch ~/ 1000,
        ),
      ],
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoBrowser extends UrlLauncherPlatform {
  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async =>
      throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
}

void main() {
  testWidgets('categories require opt-in and the saved choices are scoped to the profile', (tester) async {
    resetSharedPreferencesForTest();
    final profiles = _Profiles();
    addTearDown(profiles.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<ActiveProfileProvider>.value(
        value: profiles,
        child: MaterialApp(
          theme: monoTheme(dark: true).copyWith(platform: TargetPlatform.iOS),
          home: const PleyaNotificationsScreen(profileId: 'alice'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final prefs = await BaseSharedPreferencesService.sharedCache();
    const alice = 'pleya.notifications.alice';
    expect(prefs.getString(alice), isNull);
    expect(find.text(t.pleyaNotifications.disabled), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, t.pleyaNotifications.settings));
    await tester.pumpAndSettle();
    final films = find.widgetWithText(SwitchListTile, t.pleyaNotifications.movies);
    expect(tester.widget<SwitchListTile>(films).value, isFalse);
    expect(tester.widget<SwitchListTile>(films).onChanged, isNull);

    await tester.tap(find.text(t.pleyaNotifications.enable));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.pleyaNotifications.movies));
    await tester.pumpAndSettle();
    expect(jsonDecode(prefs.getString(alice)!)['movies'], isA<String>());

    profiles.changeTo('bob');
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNothing);
    expect(prefs.getString('pleya.notifications.bob'), isNull);
  });

  testWidgets('Pleya Server episodes use the recent hub and respect the consent timestamp', (tester) async {
    resetSharedPreferencesForTest(
      initialAsync: {'pleya.notifications.alice': '{"enabled":true,"episodes":"2026-10-07T00:00:00"}'},
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ActiveProfileProvider>(create: (_) => _Profiles()),
          ChangeNotifierProvider<MultiServerProvider>(create: (_) => _Servers()),
        ],
        child: MaterialApp(
          theme: monoTheme(dark: true).copyWith(platform: TargetPlatform.iOS),
          home: const PleyaNotificationsScreen(profileId: 'alice'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('New episode'), findsOneWidget);
    expect(find.text('Old episode'), findsNothing);
    expect(find.text(t.pleyaNotifications.loadPartial), findsNothing);
  });

  testWidgets('a failing source shows the partial notice and logs which source failed', (tester) async {
    resetSharedPreferencesForTest(
      initialAsync: {'pleya.notifications.alice': '{"enabled":true,"episodes":"2026-10-07T00:00:00"}'},
    );
    MemoryLogOutput.clearLogs();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ActiveProfileProvider>(create: (_) => _Profiles()),
          ChangeNotifierProvider<MultiServerProvider>(create: (_) => _Servers(fail: true)),
        ],
        child: MaterialApp(
          theme: monoTheme(dark: true).copyWith(platform: TargetPlatform.iOS),
          home: const PleyaNotificationsScreen(profileId: 'alice'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.pleyaNotifications.loadPartial), findsOneWidget);
    final failure = MemoryLogOutput.getLogs().where((e) => e.message.contains('source library pleyaServer failed'));
    expect(failure, hasLength(1));
    expect('${failure.single.error}', contains('libraries offline'));
  });

  testWidgets('a new Android build links to the install page; a broken check stays silent', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'Pleya',
      packageName: 'nl.michelknoop.pleya',
      version: '2.8.1',
      buildNumber: '470',
      buildSignature: '',
    );
    AndroidUpdateCheck.debugEnabledOverride = true;
    addTearDown(() {
      AndroidUpdateCheck.debugEnabledOverride = null;
      AndroidUpdateCheck.debugClientFactory = null;
    });

    Future<void> show(String body) async {
      resetSharedPreferencesForTest(
        initialAsync: {'pleya.notifications.alice': '{"enabled":true,"app":"2026-10-07T00:00:00"}'},
      );
      AndroidUpdateCheck.debugClientFactory = () => MockClient((_) async => http.Response(body, 200));
      await tester.pumpWidget(
        ChangeNotifierProvider<ActiveProfileProvider>(
          key: UniqueKey(),
          create: (_) => _Profiles(),
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: const PleyaNotificationsScreen(profileId: 'alice'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final title = find.text(t.pleyaNotifications.version(version: '2.8.1 (471)'));
    await show('{"versionCode":471,"versionName":"2.8.1","published":"2026-10-08T12:00:00Z"}');
    expect(title, findsOneWidget);
    expect(tester.widget<ListTile>(find.ancestor(of: title, matching: find.byType(ListTile))).onTap, isNotNull);

    // Android without a browser: launching throws, and the address is what helps.
    final previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _NoBrowser();
    addTearDown(() => UrlLauncherPlatform.instance = previous);
    noticeController.debugReset();
    await tester.tap(title);
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(noticeController.visible.map((n) => n.notice.title), [
      t.update.openDownloadPageFailed(address: 'pleya.app/install'),
    ]);
    noticeController.debugReset();

    await show('<html>');
    expect(title, findsNothing);
    expect(find.text(t.pleyaNotifications.loadPartial), findsNothing);
  });
}
