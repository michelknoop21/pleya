import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection.dart';
import 'package:pleya/providers/discover_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/jellyfin_client.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:provider/provider.dart';

import '../test_helpers/prefs.dart';
import '../test_helpers/tv_main_screen_harness.dart';

// A-02: a switch to another profile on the same server. Its session opens at
// once; what it needs from the server has to come when the bind is over,
// however long that took.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final kid = Profile.local(id: 'local-kid', displayName: 'Kid', createdAt: DateTime(2026, 2));

  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    LocaleSettings.setLocaleSync(AppLocale.en);
    TvDetectionService.debugSetAppleTVOverride(true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => null,
    );
  });
  tearDown(() => TvDetectionService.debugSetAppleTVOverride(null));

  final connections = [
    for (final user in ['owner', 'kid']) _account(user),
  ];
  final links = [
    for (final (profile, connection) in [('local-owner', connections[0]), ('local-kid', connections[1])])
      ProfileConnection(
        profileId: profile,
        connectionId: connection.id,
        userToken: connection.accessToken,
        userIdentifier: connection.userId,
      ),
  ];

  for (final (name, wait) in [('a quick switch', 1), ('a switch that takes twenty seconds', 20)]) {
    testWidgets('$name ends with a filled Home and a running download queue', (tester) async {
      final manager = _SlowManager();
      late final _Downloads downloads;
      final h = await pumpTvMainScreen(
        tester,
        serverManager: manager,
        otherProfiles: [kid],
        connected: connections,
        profileLinks: links,
        downloadService: (db) => downloads = _Downloads(db, manager),
      );
      BuildContext context() => tester.element(find.byType(TvRootShell, skipOffstage: false));
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await h.settle();
        }
      }

      // As long as a server has to stay online. In real time and in the test's:
      // which of the two the timer runs in depends on who brought the news.
      Future<void> aWhile() async {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 3050)));
        await tester.pump(const Duration(seconds: 3));
        await settle();
      }

      h.offline.set(true);
      h.offline.set(false);
      await settle();
      final active = Provider.of<ActiveProfileProvider>(context(), listen: false);
      expect(manager.isServerVisible(ServerId('jf')), isTrue);
      await aWhile();
      downloads.resumed.clear();

      final hold = manager.hold = Completer<void>();
      final kidNow = active.profiles.firstWhere((p) => p.id == kid.id);
      await tester.runAsync(() => active.activate(kidNow));
      await settle();
      expect(active.isBinding, isTrue);
      await tester.pump(Duration(seconds: wait));
      await settle();
      expect(downloads.resumed, isNot(contains(true)), reason: 'nothing may run on a server that is not shown');

      hold.complete();
      await settle();
      expect(active.isBinding, isFalse);
      expect(manager.isServerVisible(ServerId('jf')), isTrue);

      final libraries = Provider.of<LibrariesProvider>(context(), listen: false);
      final home = Provider.of<DiscoverProvider>(context(), listen: false);
      expect([for (final library in libraries.libraries) library.title], ['Films of kid']);
      expect([for (final item in home.onDeck) item.title], ['Film of kid']);
      expect(downloads.resumed, isEmpty, reason: 'a server has to stay for a moment');
      await aWhile();
      expect(downloads.resumed, [true]);

      if (wait > 1) {
        await h.dispose(tester);
        await tester.pump(const Duration(seconds: 30));
        return;
      }

      // What waits for another server was skipped by that one start.
      manager.setVisibleServerIds({...?manager.visibleServerIds, 'later', 'second'});
      for (final server in ['later', 'second']) {
        manager.debugRegisterJellyfinClientForTesting(
          JellyfinClient.forTesting(
            connection: _account('kid', server: server),
            httpClient: MockClient((request) async => _SlowManager._answer('kid', request.url.path)),
          ),
          online: false,
        );
      }
      Future<void> goes(bool online) async {
        manager.updateServerStatus(ServerId('later'), online);
        await settle();
      }

      Future<int> startsAfterAWhile() async {
        await aWhile();
        return downloads.resumed.length;
      }

      await goes(true);
      expect(await startsAfterAWhile(), 2, reason: 'a server that comes later');
      await goes(false);
      expect(await startsAfterAWhile(), 2, reason: 'a server that goes');
      for (var i = 0; i < 10; i++) {
        await goes(true);
        await goes(false);
      }
      expect(await startsAfterAWhile(), 2, reason: 'a server that never stays');
      for (var i = 0; i < 3; i++) {
        await goes(false);
        await goes(true);
      }
      expect(await startsAfterAWhile(), 3, reason: 'a server that comes back in the end');

      // The device without a network: nothing starts, and its return does.
      h.offline.set(true);
      await settle();
      await goes(false);
      await goes(true);
      expect(await startsAfterAWhile(), 3, reason: 'without a network');
      h.offline.set(false);
      await settle();
      expect(await startsAfterAWhile(), 4, reason: 'with the network back');

      // Two that come together share one start, which needs only one of them.
      Future<void> bothComeOnline() async {
        manager.updateServerStatus(ServerId('later'), false);
        manager.updateServerStatus(ServerId('second'), false);
        await settle();
        manager.updateServerStatus(ServerId('later'), true);
        manager.updateServerStatus(ServerId('second'), true);
        await settle();
      }

      await bothComeOnline();
      expect(await startsAfterAWhile(), 5, reason: 'two servers together');
      await bothComeOnline();
      await goes(false);
      expect(await startsAfterAWhile(), 6, reason: 'one of two goes');
      await bothComeOnline();
      manager.setVisibleServerIds({...?manager.visibleServerIds}..remove('later'));
      expect(await startsAfterAWhile(), 7, reason: 'one of two is hidden');
      expect(downloads.startedFor, 'second');

      await h.dispose(tester);
      await tester.pump(const Duration(seconds: 30));
    });
  }
}

JellyfinConnection _account(String user, {String server = 'jf'}) => JellyfinConnection(
  id: '$server/$user',
  baseUrl: 'https://jf.invalid',
  serverName: 'Server',
  serverMachineId: server,
  userId: user,
  userName: user,
  accessToken: 'token',
  deviceId: 'device',
  createdAt: DateTime(2026),
);

class _SlowManager extends MultiServerManager {
  /// Holds back every connection made until it completes.
  Completer<void>? hold;

  @override
  Future<bool> addJellyfinConnection(JellyfinConnection connection) async {
    await hold?.future;
    debugRegisterJellyfinClientForTesting(
      JellyfinClient.forTesting(
        connection: connection,
        httpClient: MockClient((request) async => _answer(connection.userId, request.url.path)),
      ),
    );
    return true;
  }

  static http.Response _answer(String user, String path) {
    final film = {
      'Id': 'film-$user',
      'Type': 'Movie',
      'Name': 'Film of $user',
      'RunTimeTicks': 72000000000,
      'UserData': {'PlaybackPositionTicks': 36000000000, 'Played': false, 'LastPlayedDate': '2026-01-01T00:00:00Z'},
    };
    final library = {
      'Id': 'lib-$user',
      'Type': 'CollectionFolder',
      'Name': 'Films of $user',
      'CollectionType': 'movies',
    };
    final items = path.endsWith('/Views')
        ? [library]
        : path.endsWith('/NextUp') || path.contains('LiveTv')
        ? const []
        : [film];
    final Object body = path.endsWith('/Latest') ? items : {'Items': items, 'TotalRecordCount': items.length};
    return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
  }
}

/// Notes for each start of the queue whether the server's downloads could go.
class _Downloads extends DownloadManagerService {
  _Downloads(AppDatabase db, MultiServerManager manager)
    : _manager = manager,
      super(
        database: db,
        storageService: DownloadStorageService.instance,
        clientResolver: manager.resolveDownloadClient,
      );

  final MultiServerManager _manager;
  final resumed = <bool>[];
  String? startedFor;

  @override
  void resumeQueuedDownloads(MediaServerClient client) {
    startedFor = client.serverId;
    resumed.add(_manager.resolveDownloadClient(ServerId('jf')) != null);
  }
}
