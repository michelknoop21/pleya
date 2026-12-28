/// Instellingen > Afspelen > Externe speler: the two headers stand above their
/// card, as on every other settings page, instead of as rows inside the card
/// of the switch (App 21).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/models/external_player_models.dart';
import 'package:pleya/screens/settings/external_player_screen.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/settings_section.dart';

import '../../test_helpers/prefs.dart';

void main() {
  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  Future<void> pump(WidgetTester tester, {required bool on}) async {
    final settings = (await tester.runAsync(SettingsService.getInstance))!;
    await tester.runAsync(() async {
      await settings.write(SettingsService.useExternalPlayer, on);
      await settings.write(SettingsService.customExternalPlayers, [
        ExternalPlayer.custom(id: 'custom_1', name: 'My player', value: 'myplayer', type: CustomPlayerType.command),
      ]);
    });
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: monoTheme(dark: true),
          home: const ExternalPlayerScreen(),
        ),
      ),
    );
    await tester.pump();
  }

  SettingsGroup groupOf(WidgetTester tester, String text) =>
      tester.widget<SettingsGroup>(find.ancestor(of: find.text(text), matching: find.byType(SettingsGroup)));

  testWidgets('each header stands above a card of its own', (tester) async {
    await pump(tester, on: true);
    final known = KnownPlayers.getForCurrentPlatform();
    final firstKnown = known.first.id == 'system_default' ? t.externalPlayer.systemDefault : known.first.name;

    expect(find.byType(SettingsGroup), findsNWidgets(3));
    // The switch is alone in its card.
    final switchGroup = groupOf(tester, t.externalPlayer.useExternalPlayer);
    expect(switchGroup.title, isNull);
    expect(switchGroup.children, hasLength(1));
    // The players and the custom players each have their card, with the
    // header as its title and not as a row.
    final players = groupOf(tester, firstKnown);
    expect(players.title, t.externalPlayer.selectPlayer);
    expect(players.children, hasLength(known.length));
    final custom = groupOf(tester, 'My player');
    expect(custom.title, t.externalPlayer.customPlayers);
    expect(custom.children, hasLength(2));
    expect(groupOf(tester, t.externalPlayer.addCustomPlayer), same(custom));

    // Above the card: the header ends where the card's first row begins.
    final header = tester.getRect(find.text(t.externalPlayer.selectPlayer.toUpperCase()));
    final card = tester.getRect(find.ancestor(of: find.text(firstKnown), matching: find.byType(SettingsRows)));
    expect(header.bottom, lessThanOrEqualTo(card.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('off: only the switch, no headers', (tester) async {
    await pump(tester, on: false);
    expect(find.byType(SettingsGroup), findsOneWidget);
    expect(find.text(t.externalPlayer.selectPlayer.toUpperCase()), findsNothing);
    expect(find.text(t.externalPlayer.customPlayers.toUpperCase()), findsNothing);
  });

  testWidgets('with the keys: the switch keeps focus when it opens the lists, and down walks the rows in order', (
    tester,
  ) async {
    await pump(tester, on: false);
    final known = KnownPlayers.getForCurrentPlatform();
    String label(ExternalPlayer p) => p.id == 'system_default' ? t.externalPlayer.systemDefault : p.name;
    // The row that holds the focus is the one [text] is drawn in.
    bool focusIn(String text) {
      final focus = FocusManager.instance.primaryFocus;
      if (focus == null || focus is FocusScopeNode) return false;
      return focus.rect.contains(tester.getCenter(find.text(text)));
    }

    // The first press only wakes the page's focus scope.
    for (var i = 0; i < 2 && !focusIn(t.externalPlayer.useExternalPlayer); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    expect(focusIn(t.externalPlayer.useExternalPlayer), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(SettingsService.instance.read(SettingsService.useExternalPlayer), isTrue);
    expect(find.byType(SettingsGroup), findsNWidgets(3));
    expect(focusIn(t.externalPlayer.useExternalPlayer), isTrue, reason: 'the switch lost focus when the lists opened');

    for (final text in [...known.map(label), 'My player', t.externalPlayer.addCustomPlayer]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(focusIn(text), isTrue, reason: text);
    }
  });
}
