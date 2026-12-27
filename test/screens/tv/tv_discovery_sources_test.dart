import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_watch_state.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/tv/tv_discovery_activation_mixin.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/tv/tv_media_source_picker.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';

MediaItem _sintel(String serverId) => MediaItem(
  id: 'on-$serverId',
  backend: MediaBackend.plex,
  kind: MediaKind.movie,
  title: 'Sintel',
  year: 2010,
  guid: 'plex://movie/sintel',
  serverId: serverId,
  serverName: serverId,
  libraryId: '1',
);

class _Client implements MediaServerClient {
  _Client(this.id);
  final String id;
  int lookups = 0;

  @override
  ServerId get serverId => ServerId(id);
  @override
  String? get serverName => id;
  @override
  MediaBackend get backend => MediaBackend.plex;
  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;
  @override
  Future<List<MediaItem>> findAllByIdentity(MediaIdentity identity) async {
    lookups++;
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profile extends ChangeNotifier implements ActiveProfileProvider {
  @override
  String? get activeId => 'p1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Page extends StatefulWidget {
  const _Page({super.key});

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> with TvDiscoveryActivationMixin<_Page> {
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// How often a card on a TV row asks the servers for more copies. That no server
/// has one is only remembered once every one that could have answered did.
void main() {
  late AppDatabase db;

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    LocaleSettings.setLocaleSync(AppLocale.en);
    TvDetectionService.debugSetAppleTVOverride(true);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
  });

  tearDown(() async {
    TvDetectionService.debugSetAppleTVOverride(null);
    await db.close();
  });

  Future<int> lookupsAfterOpeningTwice(WidgetTester tester, {required Set<String> localSources}) async {
    final client = _Client('s1');
    final manager = MultiServerManager()
      ..debugRegisterClientForTesting(client)
      ..debugRegisterClientForTesting(_Client('s2'));
    final servers = MultiServerProvider(manager, DataAggregationService(manager))
      ..localSourceIds = localSources
      ..setExpectedVisibleServerIds({'s1', 's2', 'folder'});
    addTearDown(servers.dispose);
    final page = GlobalKey<_PageState>();
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: servers),
            ChangeNotifierProvider<ActiveProfileProvider>(create: (_) => _Profile()),
            ChangeNotifierProvider<HiddenLibrariesProvider>(create: (_) => HiddenLibrariesProvider()),
          ],
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: InputModeTracker(child: _Page(key: page)),
          ),
        ),
      ),
    );
    final sources = [
      for (final id in ['s1', 's2']) UnifiedMediaSource.fromItem(_sintel(id)),
    ];
    final group = UnifiedMediaGroup(
      groupId: 'g1',
      identity: CanonicalMediaIdentity.movie(title: 'Sintel', year: 2010),
      sources: sources,
      representativeSourceKey: sources.first.sourceKey,
      watchState: UnifiedWatchState(representativeSourceKey: sources.first.sourceKey),
    );
    for (var opened = 0; opened < 2; opened++) {
      page.currentState!.activateDiscoveryGroup(group).ignore();
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(TvMediaSourcePicker), findsOneWidget);
      Navigator.of(page.currentContext!).pop();
      await tester.pumpAndSettle();
      expect(find.byType(TvMediaSourcePicker), findsNothing);
    }
    return client.lookups;
  }

  testWidgets('a server that is not connected may still have it, so the next card open asks again', (tester) async {
    expect(await lookupsAfterOpeningTwice(tester, localSources: const {}), 2);
  });

  testWidgets('a local folder that is not connected has nothing to add, so once is enough', (tester) async {
    expect(await lookupsAfterOpeningTwice(tester, localSources: const {'folder'}), 1);
  });
}
