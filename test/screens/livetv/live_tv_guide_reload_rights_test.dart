/// The refresh action on Live TV: asking the server to reload its guide is for
/// the owner of that server, loading the channels again is for everyone.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/live_tv_dvr_support.dart';
import 'package:pleya/media/live_tv_support.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/noop_live_tv_support.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/models/livetv_channel.dart';
import 'package:pleya/models/livetv_dvr.dart';
import 'package:pleya/models/media_grab_operation.dart';
import 'package:pleya/models/media_subscription.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/livetv/live_tv_screen.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:pleya/widgets/tv/tv_page_chip_bar.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';

class _LiveTv extends NoopLiveTvSupport {
  _LiveTv(this.serverId);

  final String serverId;
  int channelLoads = 0;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<LiveTvDvr>> fetchDvrs() async => [LiveTvDvr(key: 'dvr-$serverId', uuid: 'dvr-$serverId')];

  @override
  Future<List<LiveTvChannel>> fetchChannels({String? lineup}) async {
    channelLoads++;
    return [LiveTvChannel(key: 'ch-$serverId', title: 'Channel $serverId', number: '1')];
  }

  @override
  Future<String> buildFavoriteChannelSource({String? lineup}) async => 'server://$serverId/epg';
}

class _Dvr implements LiveTvDvrSupport {
  final reloaded = <String>[];

  @override
  bool get canManageRecordings => true;

  @override
  Future<LiveTvActivityResult<void>> reloadGuide(String dvrId) async {
    reloaded.add(dvrId);
    return const LiveTvActivityResult(value: null);
  }

  @override
  Future<List<MediaGrabOperation>> fetchScheduledRecordings() async => const [];

  @override
  Future<List<MediaSubscription>> fetchRecordingRules({bool includeGrabs = true, bool includeStorage = true}) async =>
      const [];

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Client implements MediaServerClient {
  _Client(String id) : serverId = ServerId(id), liveTv = _LiveTv(id);

  @override
  final ServerId serverId;

  @override
  String? get serverName => serverId;

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  final _LiveTv liveTv;

  @override
  final _Dvr liveTvDvr = _Dvr();

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Manager extends MultiServerManager {
  final owned = <String>{};

  @override
  bool canManageServerMetadata(ServerId serverId) => owned.contains(serverId);
}

List<String> notices() => [for (final entry in noticeController.visible) entry.notice.title];

void main() {
  setUpAll(() => TvDetectionService.debugSetAppleTVOverride(true));
  tearDownAll(() => TvDetectionService.debugSetAppleTVOverride(null));

  setUp(() async {
    resetSharedPreferencesForTest();
    await SettingsService.getInstance();
    await initializeDateFormatting('en');
  });

  Future<(_Manager, MultiServerProvider)> pump(
    WidgetTester tester,
    List<_Client> clients, {
    required Set<String> owned,
    bool inShell = true,
  }) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final manager = _Manager()..owned.addAll(owned);
    for (final client in clients) {
      manager.debugRegisterClientForTesting(client);
    }
    final provider = MultiServerProvider(manager, DataAggregationService(manager))
      ..debugSetLiveTvServersForTesting([
        for (final c in clients)
          LiveTvServerInfo(
            serverId: c.serverId,
            dvrKey: 'dvr-${c.serverId}',
            dvrs: [LiveTvDvr(key: 'dvr-${c.serverId}', uuid: 'dvr-${c.serverId}')],
          ),
      ]);
    addTearDown(provider.dispose);
    final screen = ChangeNotifierProvider<MultiServerProvider>.value(value: provider, child: const LiveTvScreen());
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: InputModeTracker(child: inShell ? TvShellSurface(child: screen) : screen),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return (manager, provider);
  }

  TvPageChip refreshChip(WidgetTester tester) =>
      tester.widget<TvPageChipBar>(find.byType(TvPageChipBar)).chips.firstWhere((c) => c.key == 'liveTvAction_refresh');

  Future<void> refresh(WidgetTester tester) async {
    refreshChip(tester).onSelect!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('a viewer refreshes the channels and asks the server nothing', (tester) async {
    final client = _Client('shared');
    await pump(tester, [client], owned: {});
    expect(refreshChip(tester).label, t.common.refresh);
    final before = client.liveTv.channelLoads;

    await refresh(tester);

    expect(client.liveTvDvr.reloaded, isEmpty);
    expect(client.liveTv.channelLoads, before + 1);
    expect(notices(), isNot(contains(t.liveTv.guideReloadRequested)));
  });

  testWidgets('a viewer keeps the recordings tab and its actions', (tester) async {
    await pump(tester, [_Client('shared')], owned: {});
    final bar = tester.widget<TvPageChipBar>(find.byType(TvPageChipBar));
    final recordings = bar.chips.firstWhere((c) => c.key == 'liveTvTab_recordings');
    recordings.onSelect!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester.widget<TvPageChipBar>(find.byType(TvPageChipBar)).chips.map((c) => c.key),
      contains('liveTvAction_rules'),
    );
  });

  testWidgets('the owner reloads the guide of the owned server only', (tester) async {
    final own = _Client('own');
    final shared = _Client('shared');
    await pump(tester, [shared, own], owned: {'own'});
    expect(refreshChip(tester).label, t.liveTv.reloadGuide);

    await refresh(tester);

    expect(own.liveTvDvr.reloaded, ['dvr-own']);
    expect(shared.liveTvDvr.reloaded, isEmpty);
    expect(notices(), contains(t.liveTv.guideReloadRequested));
    noticeController.dismissWhere((_) => true);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the label follows the rights while the screen is open', (tester) async {
    final (manager, _) = await pump(tester, [_Client('own')], owned: {'own'});
    expect(refreshChip(tester).label, t.liveTv.reloadGuide);

    manager.owned.clear();
    manager.setServerAuthorityRestrictions(serverIds: {'own'});
    await tester.pump();
    await tester.pump();

    expect(refreshChip(tester).label, t.common.refresh);
  });

  testWidgets('outside the TV shell the app bar offers the same', (tester) async {
    await pump(tester, [_Client('shared')], owned: {}, inShell: false);
    expect(find.byTooltip(t.liveTv.reloadGuide), findsNothing);
    expect(find.byTooltip(t.common.refresh), findsOneWidget);
  });
}
