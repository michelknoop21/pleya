/// Recordings on a borrowed connection are for reading: the list stays, the
/// actions that change it are not offered. On a connection of the profile's
/// own nothing changes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/live_tv_dvr_support.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/noop_live_tv_support.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/models/livetv_channel.dart';
import 'package:pleya/models/livetv_dvr.dart';
import 'package:pleya/models/livetv_program.dart';
import 'package:pleya/models/media_grab_operation.dart';
import 'package:pleya/models/media_subscription.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/livetv/live_tv_screen.dart';
import 'package:pleya/screens/livetv/program_details_sheet.dart';
import 'package:pleya/screens/livetv/tabs/recordings_tab.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/tv/tv_page_chip_bar.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';

const _grabKey = '/media/grabbers/operations/1';
const _ruleTitle = 'A rule';

class _LiveTv extends NoopLiveTvSupport {
  _LiveTv(this.serverId);

  final String serverId;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<LiveTvDvr>> fetchDvrs() async => [LiveTvDvr(key: 'dvr-$serverId', uuid: 'dvr-$serverId')];

  @override
  Future<List<LiveTvChannel>> fetchChannels({String? lineup}) async => [
    LiveTvChannel(key: 'ch-$serverId', title: 'Channel $serverId', number: '1'),
  ];

  @override
  Future<String> buildFavoriteChannelSource({String? lineup}) async => 'server://$serverId/epg';
}

class _Dvr implements LiveTvDvrSupport {
  _Dvr({required this.canManageRecordings});

  @override
  final bool canManageRecordings;

  final writes = <String>[];

  @override
  Future<List<MediaGrabOperation>> fetchScheduledRecordings() async => [
    MediaGrabOperation.fromJson(const {'key': _grabKey, 'id': '1'}),
  ];

  @override
  Future<List<MediaSubscription>> fetchRecordingRules({bool includeGrabs = true, bool includeStorage = true}) async => [
    MediaSubscription.fromJson(const {'key': '18', 'title': _ruleTitle}),
  ];

  @override
  Future<List<MediaSubscription>> fetchSubscriptionMapping({
    required String providerId,
    required List<String> ratingKeys,
    bool includeStorage = true,
  }) async => const [];

  @override
  Future<void> processRecordingRules() async => writes.add('process');

  @override
  Future<void> cancelGrab(String operationId) async => writes.add('cancel');

  @override
  Future<void> deleteRecordingRule(String subscriptionId) async => writes.add('delete');

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Client implements MediaServerClient {
  _Client(String id, {required bool own})
    : serverId = ServerId(id),
      liveTv = _LiveTv(id),
      liveTvDvr = _Dvr(canManageRecordings: own);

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
  final _Dvr liveTvDvr;

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<String> notices() => [for (final entry in noticeController.visible) entry.notice.title];

void main() {
  setUp(() async {
    resetSharedPreferencesForTest();
    await SettingsService.getInstance();
    await initializeDateFormatting('en');
    noticeController.debugReset();
  });
  tearDown(noticeController.debugReset);

  MultiServerProvider providerFor(List<_Client> clients) {
    final manager = MultiServerManager();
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
    return provider;
  }

  Future<MultiServerProvider> pump(WidgetTester tester, List<_Client> clients, Widget child) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final provider = providerFor(clients);
    await tester.pumpWidget(
      TranslationProvider(
        child: ChangeNotifierProvider<MultiServerProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: InputModeTracker(child: child),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return provider;
  }

  /// Ends the tab's refresh timer before the framework looks for pending ones.
  Future<void> unmount(WidgetTester tester) async {
    noticeController.dismissWhere((_) => true);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  group('the recordings list', () {
    for (final (what, target) in [('a scheduled recording', _grabKey), ('a rule', _ruleTitle)]) {
      testWidgets('$what on a borrowed connection is shown and opens nothing', (tester) async {
        final client = _Client('lent', own: false);
        await pump(tester, [client], const Scaffold(body: RecordingsTab()));
        expect(find.text(target), findsOneWidget, reason: 'reading stays');

        await tester.tap(find.text(target));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(Dialog), findsNothing);
        expect(find.text(t.liveTv.cancelRecording), findsNothing);
        expect(find.text(t.liveTv.editRuleAction), findsNothing);
        expect(notices(), contains(t.liveTv.recordingsReadOnly));
        expect(client.liveTvDvr.writes, isEmpty);
        await unmount(tester);
      });
    }

    testWidgets('a list that shows a client that has been replaced reloads and says nothing about borrowing', (
      tester,
    ) async {
      final provider = await pump(tester, [_Client('server', own: false)], const Scaffold(body: RecordingsTab()));
      provider.serverManager.debugRegisterClientForTesting(_Client('server', own: true));

      await tester.tap(find.text(_ruleTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(notices(), isNot(contains(t.liveTv.recordingsReadOnly)));

      await tester.tap(find.text(_ruleTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(t.liveTv.editRuleAction), findsOneWidget, reason: 'the list now holds the current client');
      await unmount(tester);
    });

    testWidgets('on a connection of his own a viewer still cancels and edits', (tester) async {
      final client = _Client('shared', own: true);
      await pump(tester, [client], const Scaffold(body: RecordingsTab()));

      await tester.tap(find.text(_ruleTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(t.liveTv.editRuleAction), findsOneWidget);
      expect(notices(), isNot(contains(t.liveTv.recordingsReadOnly)));
      await tester.tap(find.text(t.common.delete));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(t.liveTv.deleteRule).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(client.liveTvDvr.writes, ['delete']);
      await unmount(tester);
    });
  });

  group('evaluating the rules', () {
    setUp(() => TvDetectionService.debugSetAppleTVOverride(true));
    tearDown(() => TvDetectionService.debugSetAppleTVOverride(null));

    Future<List<TvPageChip>> recordingsChips(WidgetTester tester, List<_Client> clients) async {
      await pump(tester, clients, const TvShellSurface(child: LiveTvScreen()));
      final bar = tester.widget<TvPageChipBar>(find.byType(TvPageChipBar));
      bar.chips.firstWhere((c) => c.key == 'liveTvTab_recordings').onSelect!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return tester.widget<TvPageChipBar>(find.byType(TvPageChipBar)).chips;
    }

    testWidgets('is not offered when every DVR is on a borrowed connection', (tester) async {
      final chips = await recordingsChips(tester, [_Client('lent', own: false)]);
      expect(chips.map((c) => c.key), contains('liveTvTab_recordings'), reason: 'the list stays');
      expect(chips.map((c) => c.key), isNot(contains('liveTvAction_rules')));
      await unmount(tester);
    });

    testWidgets('asks only the servers on a connection of his own', (tester) async {
      final lent = _Client('lent', own: false);
      final own = _Client('own', own: true);
      final chips = await recordingsChips(tester, [lent, own]);

      chips.firstWhere((c) => c.key == 'liveTvAction_rules').onSelect!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(own.liveTvDvr.writes, ['process']);
      expect(lent.liveTvDvr.writes, isEmpty);
      await unmount(tester);
    });
  });

  group('the programme sheet', () {
    Future<void> open(WidgetTester tester, _Client client) async {
      late BuildContext context;
      await pump(
        tester,
        [client],
        OverlaySheetHost(
          child: Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      showProgramDetailsSheet(
        context,
        program: LiveTvProgram(title: 'A programme', guid: 'plex://episode/1'),
        channel: null,
        posterUrl: null,
        onTuneChannel: null,
        client: client,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('A programme'), findsWidgets);
    }

    testWidgets('offers no recording on a borrowed connection', (tester) async {
      await open(tester, _Client('lent', own: false));
      expect(find.text(t.liveTv.record), findsNothing);
      await unmount(tester);
    });

    testWidgets('offers it on a connection of his own', (tester) async {
      await open(tester, _Client('shared', own: true));
      expect(find.text(t.liveTv.record), findsOneWidget);
      await unmount(tester);
    });
  });
}
