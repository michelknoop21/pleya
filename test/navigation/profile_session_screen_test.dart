import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/automation/automation_navigation_hooks.dart';
import 'package:pleya/automation/pleya_verify.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/models/plex/plex_home_user.dart';
import 'package:pleya/navigation/profile_navigation_scope.dart';
import 'package:pleya/navigation/profile_session_screen.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/providers/discover_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/recommendations/recommendation_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:provider/provider.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:pleya/providers/local_library_provider.dart';
import 'package:pleya/providers/offline_mode_provider.dart';

import '../test_helpers/prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the rows wait for the choice of libraries to be read', () {
    // In this session the storage is at hand and the keys are read at once, so
    // only the source tells the waiting variant from the other one.
    final session = File('lib/navigation/profile_session_screen.dart').readAsStringSync();
    expect(session, contains('hiddenLibraryKeys: context.read<HiddenLibrariesProvider>().loadedHiddenLibraryKeys,'));
  });

  setUp(() {
    resetSharedPreferencesForTest();
  });

  testWidgets('profile switch disposes the profile navigator, routes, and providers', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('pleya-profile-session-')))!;
    final originalPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FixturePaths(root.path);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final profileRegistry = ProfileRegistry(db);
    final connectionRegistry = ConnectionRegistry(db);
    final profileConnectionRegistry = ProfileConnectionRegistry(db);
    final storage = await StorageService.getInstance();
    final plexHome = _FakePlexHomeService(
      connections: connectionRegistry,
      profileConnections: profileConnectionRegistry,
      storage: storage,
    );
    final activeProfile = ActiveProfileProvider(
      registry: profileRegistry,
      plexHome: plexHome,
      connections: connectionRegistry,
      storage: storage,
    );
    final serverManager = MultiServerManager();
    final multiServer = MultiServerProvider(serverManager, DataAggregationService(serverManager));
    final network = OfflineModeProvider(serverManager, multiServerProvider: multiServer);
    final localProviders = <LocalLibraryProvider>[];
    final discoverProviders = <DiscoverProvider>[];
    final hiddenProviders = <HiddenLibrariesProvider>[];
    final disposedActiveIds = <String>[];

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await activeProfile.resetForTesting();
      activeProfile.dispose();
      network.dispose();
      multiServer.dispose();
      serverManager.dispose();
      await plexHome.dispose();
      await db.close();
      PathProviderPlatform.instance = originalPaths;
      await tester.runAsync(() => root.delete(recursive: true));
    });

    final owner = Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026, 1, 1));
    final kids = Profile.local(id: 'local-kids', displayName: 'Kids', createdAt: DateTime(2026, 1, 2));
    await profileRegistry.upsert(owner);
    await profileRegistry.upsert(kids);
    await storage.saveHiddenLibrariesForProfile(owner.id, {'srv:owner'});
    await storage.saveHiddenLibrariesForProfile(kids.id, {'srv:kids'});
    await storage.setActiveProfileId(owner.id);
    await activeProfile.initialize();

    // A sign-in helper's handoff that is still waiting when the session mounts
    // is void: it must not fire on the auth screen of a later sign-out.
    final hooks = AutomationNavigationHooks.instance;
    var staleHandoffs = 0;
    void staleHandoff() => staleHandoffs++;
    if (kPleyaVerify) hooks.handoffToFirstProfile();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          Provider<StorageService>.value(value: storage),
          Provider<ProfileConnectionRegistry>.value(value: profileConnectionRegistry),
          ChangeNotifierProvider<ActiveProfileProvider>.value(value: activeProfile),
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<OfflineModeProvider>.value(value: network),
        ],
        child: MaterialApp(
          home: ProfileSessionScreen.forTesting(
            initialPromptHandled: true,
            profileShellBuilder: (context) => _ProfileProbeShell(
              localProviders: localProviders,
              discoverProviders: discoverProviders,
              hiddenProviders: hiddenProviders,
              disposedActiveIds: disposedActiveIds,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    hooks.registerFirstProfileHandoff(staleHandoff);
    tester.binding.scheduleFrame();
    await tester.pump();
    hooks.unregisterFirstProfileHandoff(staleHandoff);
    expect(staleHandoffs, 0);

    for (var i = 0; i < 50 && !localProviders.single.initialized; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(localProviders.single.initialized, isTrue);
    final ownerLocal = localProviders.single;
    expect(ownerLocal.profileId, owner.id);
    expect(find.text('active:local-owner'), findsOneWidget);
    expect(discoverProviders, hasLength(1));
    expect(hiddenProviders, hasLength(1));
    final ownerNavigator = profileNavigationRegistry.navigator;
    final ownerDiscover = discoverProviders.single;
    final ownerHidden = hiddenProviders.single;
    await ownerHidden.ensureInitialized();
    expect(ownerHidden.profileId, owner.id);
    expect(ownerHidden.hiddenLibraryKeys, {'srv:owner'});
    Future<Set<String>> hiddenFromRows() async {
      final service = tester.element(find.byType(_ProfileProbeShell)).read<RecommendationService>();
      return (await service.libraryFilter(const [])).hiddenKeys;
    }

    expect(await hiddenFromRows(), {'srv:owner'});
    expect(ownerDiscover.snapshots?.profileId, owner.id);
    expect(ownerDiscover.isCurrentProfile!(), isTrue);

    await tester.tap(find.byKey(const ValueKey('push-profile-route')));
    await tester.pumpAndSettle();
    expect(find.text('old profile route'), findsOneWidget);

    expect(await activeProfile.activate(kids), isTrue);
    await tester.pumpAndSettle();

    for (var i = 0; i < 50 && !localProviders.last.initialized; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(ownerLocal.isDisposed, isTrue);
    expect(localProviders, hasLength(2));
    expect(localProviders.last.profileId, kids.id);
    expect(localProviders.last.initialized, isTrue);
    expect(localProviders.last.items, isEmpty);
    expect(find.text('old profile route'), findsNothing);
    expect(find.text('active:local-kids'), findsOneWidget);
    expect(disposedActiveIds, contains('local-owner'));
    expect(discoverProviders, hasLength(2));
    expect(discoverProviders.last, isNot(same(ownerDiscover)));
    expect(hiddenProviders, hasLength(2));
    expect(hiddenProviders.last, isNot(same(ownerHidden)));
    await hiddenProviders.last.ensureInitialized();
    expect(hiddenProviders.last.profileId, kids.id);
    expect(hiddenProviders.last.hiddenLibraryKeys, {'srv:kids'});
    expect(await hiddenFromRows(), {'srv:kids'});
    expect(discoverProviders.last.snapshots?.profileId, kids.id);
    expect(ownerDiscover.isCurrentProfile!(), isFalse);
    expect(profileNavigationRegistry.navigator, isNot(same(ownerNavigator)));
  });
}

class _ProfileProbeShell extends StatefulWidget {
  const _ProfileProbeShell({
    required this.localProviders,
    required this.discoverProviders,
    required this.hiddenProviders,
    required this.disposedActiveIds,
  });

  final List<LocalLibraryProvider> localProviders;
  final List<DiscoverProvider> discoverProviders;
  final List<HiddenLibrariesProvider> hiddenProviders;
  final List<String> disposedActiveIds;

  @override
  State<_ProfileProbeShell> createState() => _ProfileProbeShellState();
}

class _ProfileProbeShellState extends State<_ProfileProbeShell> {
  DiscoverProvider? _discoverProvider;
  HiddenLibrariesProvider? _hiddenProvider;
  String _activeId = 'none';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final local = context.read<LocalLibraryProvider>();
    if (widget.localProviders.isEmpty || !identical(widget.localProviders.last, local))
      widget.localProviders.add(local);
    _discoverProvider = context.read<DiscoverProvider>();
    _hiddenProvider = context.read<HiddenLibrariesProvider>();
    _activeId = context.read<ActiveProfileProvider>().activeId ?? 'none';
    if (widget.discoverProviders.isEmpty || !identical(widget.discoverProviders.last, _discoverProvider)) {
      widget.discoverProviders.add(_discoverProvider!);
    }
    if (widget.hiddenProviders.isEmpty || !identical(widget.hiddenProviders.last, _hiddenProvider)) {
      widget.hiddenProviders.add(_hiddenProvider!);
    }
  }

  @override
  void dispose() {
    widget.disposedActiveIds.add(_activeId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeId = context.watch<ActiveProfileProvider>().activeId;
    return Scaffold(
      body: Column(
        children: [
          Text('active:$activeId'),
          ElevatedButton(
            key: const ValueKey('push-profile-route'),
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Text('old profile route')));
            },
            child: const Text('push profile route'),
          ),
        ],
      ),
    );
  }
}

class _FakePlexHomeService extends PlexHomeService {
  _FakePlexHomeService({required super.connections, required super.profileConnections, required StorageService storage})
    : super(storage: storage, plexHomeUserFetcher: (_) async => const []);

  @override
  Map<String, List<PlexHomeUser>> get current => const {};

  @override
  Stream<Map<String, List<PlexHomeUser>>> get stream => Stream.value(const {});

  @override
  Future<void> start() async {}

  @override
  Future<void> reloadFromStorage() async {}

  @override
  Future<void> dispose() async {}
}

class _FixturePaths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _FixturePaths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}
