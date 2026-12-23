import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/providers/trakt_account_provider.dart';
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
}
