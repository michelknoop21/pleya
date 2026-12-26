import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/providers/trackers_provider.dart';
import 'package:pleya/providers/trakt_account_provider.dart';
import 'package:pleya/screens/settings/tracker_settings_screen.dart';
import 'package:pleya/screens/settings/trakt_settings_screen.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';

/// Connected until [disconnect], whose answer the test gives.
class _Account extends TraktAccountProvider {
  _Account() : super(kidsProfileCheck: () async => false);

  final answer = Completer<bool>();
  bool _connected = true;

  @override
  bool get isConnected => _connected;

  @override
  Future<bool> disconnect() {
    _connected = false;
    notifyListeners();
    return answer.future;
  }
}

class _Trackers extends TrackersProvider {
  bool _connected = true;

  @override
  bool get isSimklConnected => _connected;

  void signOut() {
    _connected = false;
    notifyListeners();
  }
}

void main() {
  setUp(() async {
    resetSharedPreferencesForTest();
    noticeController.debugReset();
    await SettingsService.getInstance();
  });

  for (final confirmed in [true, false]) {
    testWidgets('disconnecting closes the screen at once; confirmed by Trakt: $confirmed', (tester) async {
      final account = _Account();
      addTearDown(account.dispose);
      await tester.pumpWidget(
        TranslationProvider(
          child: ChangeNotifierProvider<TraktAccountProvider>.value(
            value: account,
            child: MaterialApp(
              theme: monoTheme(dark: true),
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TraktSettingsScreen())),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.common.disconnect));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.common.disconnect).last);
      await tester.pumpAndSettle();
      expect(find.byType(TraktSettingsScreen), findsNothing);
      expect(noticeController.visible, isEmpty);

      account.answer.complete(confirmed);
      await tester.pump();
      final shown = noticeController.visible.map((e) => e.notice.title);
      expect(shown, confirmed ? isEmpty : [t.trakt.disconnectUnconfirmed]);
      noticeController.debugReset();
      await tester.pumpAndSettle();
    });
  }

  for (final trakt in [true, false]) {
    testWidgets('a service that is signed out closes only its own page; Trakt: $trakt', (tester) async {
      final account = _Account();
      final trackers = _Trackers();
      addTearDown(account.dispose);
      addTearDown(trackers.dispose);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        TranslationProvider(
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider<TraktAccountProvider>.value(value: account),
              ChangeNotifierProvider<TrackersProvider>.value(value: trackers),
            ],
            child: MaterialApp(theme: monoTheme(dark: true), navigatorKey: navigator, home: const Text('beneath')),
          ),
        ),
      );
      final page = trakt ? const TraktSettingsScreen() : TrackerSettingsScreen(config: TrackerConfig.simkl());
      unawaited(navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => page)));
      await tester.pumpAndSettle();
      // Over it and see-through, so the page beneath keeps building.
      unawaited(
        navigator.currentState!.push(
          PageRouteBuilder<void>(opaque: false, pageBuilder: (_, _, _) => const Text('on top')),
        ),
      );
      await tester.pumpAndSettle();
      trakt ? unawaited(account.disconnect()) : trackers.signOut();
      await tester.pumpAndSettle();
      expect(find.text('on top'), findsOneWidget);
      expect(find.byType(page.runtimeType, skipOffstage: false), findsNothing);
      account.answer.complete(true);
    });
  }
}
