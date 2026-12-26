// AN-8 follow-up: phones now reach this screen from Mijn Pleya.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/models/plex/plex_home.dart';
import 'package:pleya/profiles/active_plex_identity.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/providers/companion_remote_provider.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/companion_remote/discovery_view.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';

class _NoProfile extends ChangeNotifier implements ActiveProfileProvider {
  @override
  Future<void> initialize() async {}

  @override
  Profile? get active => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoAccounts extends Fake implements ConnectionRegistry {
  @override
  Future<List<PlexAccountConnection>> listPlexAccounts() async => const [];
}

class _FakeProfileConnections extends Fake implements ProfileConnectionRegistry {}

class _FakePlexHome extends Fake implements PlexHomeService {}

/// A phone with an identity, on a network where nothing answers.
class _AlonePhone extends CompanionRemoteProvider {
  _AlonePhone({this.identity = true});

  /// False for a profile with only a local folder.
  final bool identity;

  @override
  bool get isCryptoReady => identity;

  @override
  Future<void> connectToManualHost(String hostAddress) async => throw StateError('Authentication failed');

  @override
  Future<bool> ensureCryptoReady(
    PlexHome? home, {
    required ConnectionRegistry connections,
    required ActiveProfileProvider activeProfile,
    required ProfileConnectionRegistry profileConnections,
    ActivePlexIdentity? identity,
    PlexAccountConnection? account,
    PlexHomeResolver? plexHomeForConnection,
    PleyaTicketFetchFor? pleyaTicketFetch,
    bool forHostUpkeep = false,
  }) async => this.identity;

  @override
  Stream<List<DiscoveredHost>>? discoverHosts() => const Stream.empty();

  @override
  void stopDiscovery() {}
}

void main() {
  setUpAll(() async {
    await loadAppFontsForGoldens();
    // Deferred: setLocaleSync only works once it has been loaded.
    await LocaleSettings.setLocale(AppLocale.nl);
  });

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
  });

  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.en));

  Future<void> open(
    WidgetTester tester, {
    required AppLocale locale,
    required double textScale,
    bool identity = true,
  }) async {
    LocaleSettings.setLocaleSync(locale);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final phone = _AlonePhone(identity: identity);
    addTearDown(phone.dispose);
    final profile = _NoProfile();
    addTearDown(profile.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CompanionRemoteProvider>.value(value: phone),
          ChangeNotifierProvider<ActiveProfileProvider>.value(value: profile),
          Provider<ConnectionRegistry>.value(value: _NoAccounts()),
          Provider<ProfileConnectionRegistry>.value(value: _FakeProfileConnections()),
          Provider<PlexHomeService>.value(value: _FakePlexHome()),
        ],
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: MediaQuery(
            data: MediaQueryData(size: const Size(320, 640), textScaler: TextScaler.linear(textScale)),
            child: const Scaffold(body: DiscoveryView()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    // The search gives up after ten seconds.
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
  }

  // Only a computer and an Apple TV listen without being asked to
  // (SettingsService.companionRemoteServerDefaultFor); the hint names those two.
  for (final (locale, hint) in [
    (AppLocale.en, 'Open Pleya on an Apple TV or computer and use the same WiFi'),
    (AppLocale.nl, 'Open Pleya op een Apple TV of computer en gebruik dezelfde wifi'),
  ]) {
    testWidgets('nothing found, ${locale.languageCode}: the hint names the devices that listen', (tester) async {
      await open(tester, locale: locale, textScale: 1);
      expect(find.text(hint), findsOneWidget);
    });
  }

  // Plex, Jellyfin and Pleya Server each give a remote identity
  // (CompanionRemoteProvider.ensureCryptoReady); none of these texts may ask for Plex alone.
  for (final (locale, same, missing, refused) in [
    (
      AppLocale.en,
      'Pleya devices with the same Plex, Jellyfin or Pleya Server account appear here',
      "Couldn't start a secure connection. This profile needs a Plex, Jellyfin or Pleya Server account. "
          'A Pleya Server also has to be reachable.',
      'Authentication failed. Use the same Plex, Jellyfin or Pleya Server account on both devices.',
    ),
    (
      AppLocale.nl,
      'Pleya-apparaten met hetzelfde account bij Plex, Jellyfin of Pleya Server verschijnen hier',
      'Kon geen beveiligde verbinding starten. Dit profiel heeft een account bij Plex, Jellyfin of Pleya Server nodig. '
          'Een Pleya Server moet ook bereikbaar zijn.',
      'Aanmelden is niet gelukt. Gebruik op beide apparaten hetzelfde account bij Plex, Jellyfin of Pleya Server.',
    ),
  ]) {
    testWidgets('${locale.languageCode}: which account it takes, before and after a refusal', (tester) async {
      await open(tester, locale: locale, textScale: 1);
      expect(find.text(same), findsOneWidget);

      await tester.tap(find.text(t.companionRemote.pairing.manualConnection));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '192.0.2.1:48632');
      await tester.ensureVisible(find.text(t.common.connect));
      await tester.tap(find.text(t.common.connect));
      await tester.pump();
      expect(find.text(refused, skipOffstage: false), findsOneWidget);
    });

    testWidgets('${locale.languageCode}: a profile without an identity hears which accounts give one', (tester) async {
      await open(tester, locale: locale, textScale: 1.3, identity: false);
      expect(tester.takeException(), isNull);
      expect(find.text(missing), findsWidgets);
    });
  }

  testWidgets('the manual connection header fits a 320 wide phone with larger text', (tester) async {
    await open(tester, locale: AppLocale.nl, textScale: 1.3);
    expect(tester.takeException(), isNull);
    expect(find.text('Handmatige verbinding'), findsOneWidget);
  });
}
