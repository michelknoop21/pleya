import 'dart:async';
import 'dart:convert';
import 'dart:io';

// ignore: implementation_imports
import 'package:file_picker/src/platform/file_picker_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/focus/focusable_button.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/navigation/close_own_page.dart';
import 'package:pleya/screens/settings/add_jellyfin_screen.dart';
import 'package:pleya/screens/settings/add_pleya_server_screen.dart';
import 'package:pleya/screens/settings/pleya_share_join_screen.dart';
import 'package:pleya/services/jellyfin_auth_service.dart';
import 'package:pleya/services/pleya_server_auth_service.dart';
import 'package:pleya/services/pleya_share/pleya_share_channel.dart';
import 'package:pleya/services/pleya_share/pleya_share_uri.dart';
import 'package:pleya/services/pleya_share/pleya_share_host_service.dart';

import 'package:flutter/services.dart';
import 'package:pleya/assistant/assistant_kids_profile_store.dart';
import 'package:pleya/assistant/assistant_provider.dart';
import 'package:pleya/providers/theme_provider.dart';
import 'package:pleya/screens/settings/appearance_settings_screen.dart';
import 'package:pleya/screens/settings/assistant_settings_screen.dart';
import 'package:pleya/automation/automation_registry.dart';
import 'package:pleya/automation/pleya_verify.dart';
import 'package:pleya/screens/tv/tv_profile_gate.dart';
import 'package:pleya/services/account_ui_actions.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/navigation/tv/tv_live_tv_capability.dart';
import 'package:pleya/services/unified_catalog/preferred_server_store.dart';
import 'package:pleya/services/unified_catalog/source_preference_store.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_query_store.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/screens/profile/add_local_profile_screen.dart';
import 'package:pleya/screens/profile/borrow_connection_screen.dart';
import 'package:pleya/screens/settings/add_connection_screen.dart';
import 'package:pleya/screens/settings/add_local_folder_screen.dart';
import 'package:pleya/screens/settings/add_plex_account_screen.dart';
import 'package:pleya/screens/settings/edit_jellyfin_connection_screen.dart';
import 'package:pleya/screens/settings/pleya_share_host_screen.dart';
import 'package:pleya/widgets/auth_error_banner.dart';
import 'package:pleya/widgets/focused_scroll_scaffold.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/main.dart' show chooseProfileBeforeOfflineStart;
import 'package:pleya/models/plex/plex_home_user.dart';
import 'package:pleya/profiles/active_profile_binder.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/plex_home_switch.dart';
import 'package:pleya/profiles/plex_pin_proof_store.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_management_gate.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/profile/pin_entry_dialog.dart';
import 'package:pleya/screens/profile/profile_delete_flow.dart';
import 'package:pleya/screens/profile/profile_detail_screen.dart';
import 'package:pleya/screens/profile/profile_switch_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:provider/provider.dart';

import '../test_helpers/plex_switch_server.dart';
import '../test_helpers/prefs.dart';
import '../test_helpers/local_network_only.dart';

// A-02 step 1: the PIN in front of managing a profile (F1), who comes next when
// the active one goes (F2), and the chooser on an offline start (F3).

const _account = 'plex-1';

final _owner = Profile.local(id: 'local-owner', displayName: 'Owner', createdAt: DateTime(2026));
final _kid = _kidWithPin('1234');

Profile _kidWithPin(String pin) =>
    Profile.local(id: 'local-kid', displayName: 'Kid', pinHash: computePinHash(pin), createdAt: DateTime(2026, 2));

PlexHomeUser _homeUser(String uuid, String title, {bool admin = false, bool protected = false}) =>
    PlexHomeUser.fromJson({'id': 1, 'uuid': uuid, 'title': title, 'admin': admin, 'protected': protected});

final _homeUsers = [
  _homeUser('u-admin', 'Admin', admin: true, protected: true),
  _homeUser('u-anna', 'Anna', protected: true),
  _homeUser('u-guest', 'Guest'),
];

void main() {
  late PlexSwitchServer plex;

  // Unmounts inside the test: the pages' own timers have to be gone before the
  // framework checks for pending ones.
  void gateTest(String name, Future<void> Function(WidgetTester tester) body) => testWidgets(name, (tester) async {
    await body(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
  });

  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    LocaleSettings.setLocaleSync(AppLocale.en);
    SourcePreferenceStore.resetForTesting();
    PreferredServerStore.resetForTesting();
    UnifiedCatalogQueryStore.resetForTesting();
    TvLiveTvCapabilityStore.resetForTesting();
    noticeController.debugReset();
    plex = PlexSwitchServer({'u-admin': '9999', 'u-anna': '1111', 'u-guest': null});
    PlexAuthService.debugCreate = plex.service;
  });

  tearDown(() {
    PlexAuthService.debugCreate = null;
    noticeController.debugReset();
  });

  Finder tile(String name) => find.ancestor(of: find.text(name), matching: find.byType(Card));

  Future<void> choose(_World w, String name, String action) async {
    await w.tester.tap(find.descendant(of: tile(name), matching: find.byType(IconButton)));
    await w.settle();
    await w.tester.tap(find.text(action).last);
    await w.settle();
  }

  group('F1: managing a profile', () {
    gateTest('a protected profile opens its page only after its PIN', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await w.openManagement();

      await choose(w, 'Kid', t.profiles.manage);
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(find.byType(ProfileDetailScreen), findsNothing);

      await w.enterPin('0000');
      expect(find.byType(ProfileDetailScreen), findsNothing);
      expect(find.text(t.profiles.incorrectPinTryAgain), findsOneWidget);

      await w.enterPin('1234');
      expect(find.byType(ProfileDetailScreen), findsOneWidget);
    });

    // Without `enterText`, which would put the focus back itself.
    gateTest('after a wrong PIN the next one can be typed at once', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await w.openManagement();
      await choose(w, 'Kid', t.profiles.manage);
      for (final pin in ['0000', '1234']) {
        tester.testTextInput.updateEditingValue(TextEditingValue(text: pin));
        await w.settle();
        if (pin == '1234') break;
        expect(find.text(t.profiles.incorrectPinTryAgain), findsOneWidget);
        // It stays: nothing takes it away on a timer.
        await tester.pump(const Duration(seconds: 20));
        expect(find.text(t.profiles.incorrectPinTryAgain), findsOneWidget);
      }
      expect(find.byType(ProfileDetailScreen), findsOneWidget);
    });

    gateTest('on a tv too, with the remote', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      final results = <ProfileManagePass?>[];
      unawaited(requestProfileManagePass(w.context, _kid).then(results.add));
      await w.settle();
      Future<void> digits(List<LogicalKeyboardKey> keys) async {
        for (final key in keys) {
          await tester.sendKeyEvent(key);
          await tester.pump();
        }
        await w.settle();
      }

      const select = LogicalKeyboardKey.select;
      const right = LogicalKeyboardKey.arrowRight;
      await digits([select, select, select, select]);
      expect(find.text(t.profiles.incorrectPinTryAgain), findsOneWidget);
      expect(results, isEmpty);
      await digits([select, right, select, right, select, LogicalKeyboardKey.arrowDown]);
      await digits([LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowLeft, select]);
      expect(results.single?.profileId, _kid.id);
    });

    gateTest('backing out of the PIN leaves the profile alone', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await w.openManagement();
      await choose(w, 'Kid', t.profiles.delete);
      expect(find.byType(PinEntryDialog), findsOneWidget);
      await tester.tap(find.text(t.common.cancel));
      await w.settle();
      expect(find.text(t.profiles.deleteThisProfileTitle), findsNothing);
      expect(await w.profileIds(), containsAll([_owner.id, _kid.id]));
    });

    gateTest('a profile without a PIN is managed as before', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _kid.id);
      await w.openManagement();
      await choose(w, 'Owner', t.profiles.manage);
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(find.byType(ProfileDetailScreen), findsOneWidget);
    });

    gateTest('being inside a protected profile does not skip the question', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _kid.id);
      await w.openManagement();
      await choose(w, 'Kid', t.profiles.manage);
      expect(find.byType(PinEntryDialog), findsOneWidget);
    });

    gateTest('a second request while the first is open does nothing', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      final results = <ProfileManagePass?>[];
      unawaited(requestProfileManagePass(w.context, _kid).then(results.add));
      unawaited(requestProfileManagePass(w.context, _kid).then(results.add));
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(results, [null]);
      await w.enterPin('1234');
      expect(results.last?.profileId, _kid.id);
      expect(find.byType(PinEntryDialog), findsNothing);
    });

    gateTest('the page asks again after the app left the screen', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await w.openManagement();
      await choose(w, 'Kid', t.profiles.manage);
      await w.enterPin('1234');
      await w.leaveAndReturn();

      final page = find.byType(ProfileDetailScreen);
      await tester.scrollUntilVisible(
        find.text(t.profiles.removePin),
        200,
        scrollable: find.descendant(of: page, matching: find.byType(Scrollable)).first,
      );
      await tester.tap(find.text(t.profiles.removePin));
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect((await w.profile(_kid.id))?.pinHash, isNotNull);

      await w.enterPin('1234');
      expect((await w.profile(_kid.id))?.pinHash, isNull);
    });

    gateTest('the PIN asked is the one on file, not the one a page was opened with', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await tester.runAsync(() => w.profiles.upsert(_kidWithPin('5678')));
      final results = <ProfileManagePass?>[];
      unawaited(requestProfileManagePass(w.context, _kid).then(results.add));
      await w.settle();
      await w.enterPin('1234');
      expect(results, isEmpty);
      await w.enterPin('5678');
      expect(results.single, isNotNull);
    });

    gateTest('a protected Home profile is checked by plex.tv, and needs it', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      final anna = w.active.profiles.firstWhere((p) => p.plexHomeUserUuid == 'u-anna');
      // A PIN on file here opens the profile offline; it does not manage it.
      await tester.runAsync(() => w.proofs.accepted(_account, 'u-anna', '1111'));

      plex.reachable = false;
      final results = <ProfileManagePass?>[];
      unawaited(requestProfileManagePass(w.context, anna).then(results.add));
      await w.settle();
      await w.enterPin('1111');
      expect(results, [null]);
      expect(w.notices, contains(t.profiles.plexPinNeedsInternet));

      plex.reachable = true;
      unawaited(requestProfileManagePass(w.context, anna).then(results.add));
      await w.settle();
      await w.enterPin('1111');
      expect(results.last?.profileId, anna.id);
    });
  });

  group('F1: signing a Plex account out', () {
    gateTest('asks the PIN of the admin, also from the tile of an unprotected member', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      await w.openManagement();
      await choose(w, 'Guest', t.profiles.signOut);
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(tester.widget<PinEntryDialog>(find.byType(PinEntryDialog)).userName, 'Admin');

      // The PIN of a member is not the admin's.
      await w.enterPin('1111');
      expect(find.text(t.profiles.signOutPlexTitle), findsNothing);
      await w.enterPin('9999');
      expect(find.text(t.profiles.signOutPlexTitle), findsOneWidget);
      await tester.tap(find.text(t.profiles.signOut).last);
      await w.settle();
      expect(await w.accountIds(), isNot(contains(_account)));
    });

    gateTest('without plex.tv a protected account stays', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      plex.reachable = false;
      await w.openManagement();
      await choose(w, 'Guest', t.profiles.signOut);
      await w.enterPin('9999');
      expect(find.text(t.profiles.signOutPlexTitle), findsNothing);
      expect(await w.accountIds(), contains(_account));
    });

    gateTest('an admin without a PIN asks nothing', (tester) async {
      final w = await _World.pump(
        tester,
        profiles: [_owner],
        active: _owner.id,
        home: true,
        homeUsers: [_homeUser('u-admin', 'Admin', admin: true), _homeUser('u-anna', 'Anna', protected: true)],
      );
      await w.openManagement();
      await choose(w, 'Admin', t.profiles.signOut);
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(find.text(t.profiles.signOutPlexTitle), findsOneWidget);
    });

    // V34: signing out leaves the account's downloads on the device, and the
    // question says so, in both languages the app ships complete.
    gateTest('the question says that downloads stay on the device', (tester) async {
      final w = await _World.pump(
        tester,
        profiles: [_owner],
        active: _owner.id,
        home: true,
        homeUsers: [_homeUser('u-admin', 'Admin', admin: true)],
      );
      await w.openManagement();
      await choose(w, 'Admin', t.profiles.signOut);
      expect(find.textContaining('Downloads from this account stay on this device'), findsOneWidget);
      final dutch = (await tester.runAsync(AppLocale.nl.build))!.profiles.signOutPlexMessage(displayName: 'Admin');
      expect(dutch, contains('Downloads van dit account blijven op dit toestel staan'));
    });

    gateTest('signing out the account of the active profile opens the chooser, activating nobody', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: null, home: true);
      final guest = w.active.profiles.firstWhere((p) => p.plexHomeUserUuid == 'u-guest');
      await tester.runAsync(() => w.active.activate(guest));
      await w.openManagement();
      await choose(w, 'Guest', t.profiles.signOut);
      await w.enterPin('9999');
      await tester.tap(find.text(t.profiles.signOut).last);
      await w.settle();
      expect(w.active.activeId, isNull);
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
      expect(ProfileSwitchScreen.gateOpen.value, isTrue);
    });
  });

  group('a Plex account whose sign-in expired', () {
    Profile member(_World w, String uuid) => w.active.profiles.firstWhere((p) => p.plexHomeUserUuid == uuid);

    // Offline start of the owner, whose PIN this device knows.
    Future<(_World, List<bool>)> chooser(WidgetTester tester) async {
      final w = await _World.pump(tester, profiles: const [], active: null, home: true);
      await tester.runAsync(() async {
        await w.active.activate(member(w, 'u-admin'));
        await w.proofs.accepted(_account, 'u-admin', '9999');
        await w.proofs.accepted(_account, 'u-anna', '1111');
      });
      plex.expiredToken = 'account-token';
      final started = <bool>[];
      unawaited(chooseProfileBeforeOfflineStart(w.context).then((_) => started.add(true)));
      await w.settle();
      return (w, started);
    }

    Future<void> openSignIn(_World w) async {
      await w.tester.tap(find.text('Admin'));
      await w.settle();
      await w.enterPin('9999');
      expect(find.text(t.profiles.plexSignInExpiredTitle), findsOneWidget);
      await w.tester.tap(find.text(t.connections.signInAgain));
      await w.settle();
      expect(find.byType(AddPlexAccountScreen), findsOneWidget);
    }

    Future<void> expectPins(_World w) async {
      for (final uuid in ['u-admin', 'u-anna']) {
        expect(await w.tester.runAsync(() => w.proofs.state(_account, uuid)), PlexPinProofState.usable, reason: uuid);
      }
    }

    gateTest('signs in again from the chooser, which stays and still asks the PIN', (tester) async {
      final (w, started) = await chooser(tester);
      await openSignIn(w);
      plex.signsInAs = _account;
      await w.signIn();

      expect(await w.accountToken(), 'token-new');
      expect(find.byType(AddPlexAccountScreen), findsNothing);
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
      expect(started, isEmpty);
      expect(w.binderPrompts, 0, reason: 'nobody was let in yet, so nothing is bound');
      await expectPins(w);

      await tester.tap(find.text('Admin'));
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(started, isEmpty);
      await w.enterPin('9999');
      expect(started, [true]);
    });

    for (final (who, uuid, signedOut) in [
      ('another account with the same name', 'someone-else', 1),
      ('a member of the Home with an account of their own', 'u-anna', 0),
      ('an account plex.tv gives no id for', null, 0),
    ]) {
      gateTest('turns away $who and changes nothing', (tester) async {
        final (w, started) = await chooser(tester);
        await openSignIn(w);
        final before = await w.accountIds();
        plex.signsInAs = uuid;
        await w.signIn();

        expect(find.text(t.profiles.plexSignInOtherAccount(account: 'Plex')), findsOneWidget);
        expect(find.text(t.auth.showQRCode), findsOneWidget, reason: 'and the page is ready for another try');
        expect(await w.accountToken(), 'account-token');
        expect(await w.accountIds(), before);
        // Only a sign-in this device does not use elsewhere is ended at Plex.
        expect(plex.signOuts, signedOut);
        expect(started, isEmpty);
        await expectPins(w);
      });
    }

    gateTest('changes nothing when the sign-in is given up or fails halfway', (tester) async {
      final (w, started) = await chooser(tester);
      await tester.tap(find.text('Admin'));
      await w.settle();
      await w.enterPin('9999');
      await tester.tap(find.text(t.common.cancel));
      await w.settle();
      expect(find.byType(AddPlexAccountScreen), findsNothing);

      await openSignIn(w);
      plex
        ..signsInAs = _account
        ..servesResources = false;
      await w.signIn();
      expect(await w.accountToken(), 'account-token');
      w.navigator.pop();
      await w.settle();

      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
      expect(started, isEmpty);
      await expectPins(w);
    });

    gateTest('an account that was signed out meanwhile does not come back', (tester) async {
      final (w, _) = await chooser(tester);
      await openSignIn(w);
      unawaited(w.connections.remove(_account));
      await w.settle();
      plex.signsInAs = _account;
      await w.signIn();
      expect(await w.accountIds(), isNot(contains(_account)));
    });

    gateTest('is offered where a PIN could not be checked', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      plex.expiredToken = 'account-token';
      final results = <ProfileManagePass?>[];
      unawaited(requestProfileManagePass(w.context, member(w, 'u-anna')).then(results.add));
      await w.settle();
      await w.enterPin('1111');
      await tester.tap(find.text(t.connections.signInAgain));
      await w.settle();
      plex.signsInAs = _account;
      await w.signIn();
      expect(results, [null], reason: 'the sign-in is not the PIN of a member');
      expect(await w.accountToken(), 'token-new');
    });

    gateTest('the sign-in bar leads there without a PIN, and only for that account', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: null, home: true);
      await tester.runAsync(() async {
        await w.active.activate(member(w, 'u-admin'));
        await w.connections.upsert(_withServer('plex-server'));
      });
      w.manager.debugMarkAuthErrorForTesting(ServerId('plex-server'));
      await w.open(const Scaffold(body: AuthErrorBanner()));
      await tester.tap(find.text(t.connections.signInAgain));
      await w.settle();
      expect(find.byType(PinEntryDialog), findsNothing);
      final page = tester.widget<AddPlexAccountScreen>(find.byType(AddPlexAccountScreen));
      expect(page.renew?.id, _account);

      plex.signsInAs = _account;
      await w.signIn();
      expect(await w.accountToken(), 'token-new');
      expect(w.binderPrompts, 1, reason: 'the session that is open is bound again, PIN and all');
    });

    gateTest('the sign-in bar means the account this profile uses, when two reach the server', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _kid.id, home: true);
      final second = _withServer('plex-server', id: 'plex.second');
      await tester.runAsync(() async {
        await w.connections.upsert(_withServer('plex-server'));
        await w.connections.upsert(second);
        await w.profileConnections.upsert(
          ProfileConnection(profileId: _kid.id, connectionId: second.id, userIdentifier: 'u', userToken: 't'),
        );
      });
      w.manager.debugMarkAuthErrorForTesting(ServerId('plex-server'));
      await w.open(const Scaffold(body: AuthErrorBanner()));
      await tester.tap(find.text(t.connections.signInAgain));
      await w.settle();
      expect(tester.widget<AddPlexAccountScreen>(find.byType(AddPlexAccountScreen)).renew?.id, second.id);
    });

    gateTest('is offered where a source is taken from another profile', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      plex.expiredToken = 'account-token';
      await w.open(BorrowConnectionScreen(targetProfile: _owner));
      await tester.tap(find.textContaining('Guest').last);
      await w.settle();
      expect(find.text(t.profiles.plexSignInExpiredTitle), findsOneWidget);
      expect(w.notices, isEmpty);
    });

    gateTest('the sign-in bar asks the PIN for any other source', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _kid.id, home: true);
      w.manager.debugMarkAuthErrorForTesting(ServerId('other-server'));
      await w.open(const Scaffold(body: AuthErrorBanner()));
      await tester.tap(find.text(t.connections.signInAgain));
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(find.byType(AddConnectionScreen), findsNothing);
      await w.enterPin('1234');
      expect(find.byType(AddConnectionScreen), findsOneWidget);
    });
  });

  group('F1: a proof does not outlive its moment', () {
    Finder inPage(Finder matching) => find.descendant(of: find.byType(ProfileDetailScreen), matching: matching);

    Future<void> tapInPage(_World w, Finder target) async {
      await w.tester.scrollUntilVisible(target, 200, scrollable: inPage(find.byType(Scrollable)).first);
      await w.tester.tap(target);
      await w.settle();
    }

    Future<_World> kidPage(WidgetTester tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await w.openManagement();
      await choose(w, 'Kid', t.profiles.manage);
      await w.enterPin('1234');
      return w;
    }

    Future<void> connectionMenu(_World w, String action, {bool first = false}) async {
      final menus = inPage(find.byIcon(Symbols.more_vert_rounded));
      await tapInPage(w, first ? menus.first : menus.last);
      await w.tester.tap(find.text(action).last);
      await w.settle();
    }

    gateTest('another active profile ends it', (tester) async {
      final w = await kidPage(tester);
      await tester.runAsync(() => w.active.activate(_kid, pin: '1234'));
      await w.settle();
      await tapInPage(w, find.text(t.profiles.removePin));
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect((await w.profile(_kid.id))?.pinHash, isNotNull);
    });

    gateTest('changing the default connection, editing or adding one asks again', (tester) async {
      final w = await kidPage(tester);
      await tester.runAsync(
        () => w.profileConnections.upsert(
          ProfileConnection(profileId: _kid.id, connectionId: _folder.id, userIdentifier: _folder.id),
        ),
      );
      await w.settle();
      await w.leaveAndReturn();

      for (final open in [
        () => connectionMenu(w, t.profiles.makeDefault),
        () => connectionMenu(w, t.common.edit, first: true),
        () => tapInPage(w, find.text(t.profiles.add)),
      ]) {
        await open();
        expect(find.byType(PinEntryDialog), findsOneWidget);
        await tester.tap(find.text(t.common.cancel));
        await w.settle();
      }
      expect(find.byType(AddConnectionScreen), findsNothing);
      expect(find.byType(EditJellyfinConnectionScreen), findsNothing);
      final rows = await tester.runAsync(() => w.profileConnections.listForProfile(_kid.id));
      expect(rows!.singleWhere((row) => row.isDefault).connectionId, _jellyfin.id);
    });

    gateTest('a delete question that was left open asks the PIN again', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await w.openManagement();
      await choose(w, 'Kid', t.profiles.delete);
      await w.enterPin('1234');
      await w.leaveAndReturn();
      await tester.tap(find.text(t.common.delete).last);
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(await w.profileIds(), contains(_kid.id));
      await w.enterPin('1234');
      expect(await w.profileIds(), isNot(contains(_kid.id)));
    });

    gateTest('a remove question that was left open asks the PIN again', (tester) async {
      final w = await kidPage(tester);
      await connectionMenu(w, t.profiles.removeConnection);
      await w.leaveAndReturn();
      await tester.tap(find.text(t.profiles.removeConnection).last);
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(await tester.runAsync(() => w.profileConnections.listForProfile(_kid.id)), hasLength(1));
    });

    gateTest('a sign-out question that was left open asks the PIN again', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      await w.openManagement();
      await choose(w, 'Guest', t.profiles.signOut);
      await w.enterPin('9999');
      await w.leaveAndReturn();
      await tester.tap(find.text(t.profiles.signOut).last);
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(await w.accountIds(), contains(_account));
    });

    gateTest('a new PIN typed after leaving the app needs the old one first', (tester) async {
      final w = await kidPage(tester);
      await tapInPage(w, find.text(t.profiles.changePin));
      await w.leaveAndReturn();
      await w.enterPin('7777');
      await w.enterPin('7777');
      expect(verifyPin('1234', (await w.profile(_kid.id))!.pinHash!), isTrue);
      expect(find.byType(PinEntryDialog), findsOneWidget);
      await w.enterPin('1234');
      expect(verifyPin('7777', (await w.profile(_kid.id))!.pinHash!), isTrue);
    });

    gateTest('a source is only bound while the proof holds', (tester) async {
      final w = await kidPage(tester);
      await w.active.initialize();
      final results = <bool>[];
      Future<void> ask() async {
        unawaited(mayStillManageProfile(w.context, _kid).then(results.add));
        await w.settle();
      }

      await ask();
      expect(results, [true]);
      await w.leaveAndReturn();
      await ask();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      await tester.tap(find.text(t.common.cancel));
      await w.settle();
      expect(results, [true, false]);
    });

    gateTest('a new account given up at the PIN is signed out again, without an error', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _kid.id, home: true);
      await w.open(const AddPlexAccountScreen());
      final before = await w.accountIds();
      plex.signsInAs = 'someone-else';
      // Signing in happens elsewhere, so a proof given before it has lapsed.
      await w.leaveAndReturn();
      await w.signIn();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      await tester.tap(find.text(t.common.cancel));
      await w.settle();
      expect(plex.signOuts, 1);
      expect(await w.accountIds(), before);
      expect(find.byType(AddPlexAccountScreen), findsOneWidget);
      expect(find.text(t.addServer.failedToRegisterAccount), findsNothing);
      expect(find.text(t.errors.somethingWentWrongTryAgain), findsNothing);
      expect(find.text(t.auth.showQRCode), findsOneWidget);
    });

    gateTest('borrowing for a profile asks again after leaving the app', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await tester.runAsync(() => w.profileConnections.remove(_kid.id, _jellyfin.id));
      await w.open(BorrowConnectionScreen(targetProfile: _kid));
      await tester.tap(find.textContaining('Owner').last);
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(await tester.runAsync(() => w.profileConnections.listForProfile(_kid.id)), isEmpty);
      await w.enterPin('1234');
      expect(await tester.runAsync(() => w.profileConnections.listForProfile(_kid.id)), hasLength(1));
    });

    gateTest('whoever just made a profile with a PIN adds its first source without it', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      await w.open(const AddLocalProfileScreen());
      await tester.enterText(find.byType(EditableText).first, 'New');
      await tester.tap(find.text(t.profiles.setPin));
      await w.settle();
      await w.enterPin('5555');
      await w.enterPin('5555');
      await tester.tap(find.text(t.profiles.continueButton));
      await w.settle();
      final made = w.active.profiles.firstWhere((p) => p.displayName == 'New');
      expect(made.isPinProtected, isTrue);
      final results = <bool>[];
      unawaited(mayStillManageProfile(w.context, made).then(results.add));
      await w.settle();
      expect(results, [true]);
    });

    gateTest('a proof for one profile does not delete another', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      final deleted = confirmAndDeleteProfile(
        w.context,
        profile: _kid,
        pass: ProfileManagePass.forTesting(_owner.id),
        title: 'title',
        message: 'message',
      );
      await w.settle();
      expect(find.text('title'), findsNothing);
      expect(await deleted, isFalse);
      expect(await w.profileIds(), contains(_kid.id));
    });
  });

  group('a page that ends late closes only itself', () {
    void lateTest(String name, Future<void> Function(WidgetTester tester) body) => gateTest(name, (tester) {
      tester.view.physicalSize = const Size(500, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return body(tester);
    });

    /// Another page comes over the one that is still busy.
    void cover(_World w) {
      unawaited(w.navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('on top')))));
    }

    void expectOnlyClosed(Type page) {
      expect(find.byType(page, skipOffstage: false), findsNothing);
      expect(find.text('on top'), findsOneWidget);
    }

    http.Response json(Object body) =>
        http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});

    lateTest('signing in again, under the launch chooser', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _kid.id, home: true);
      await w.open(AddPlexAccountScreen(renew: _plexAccount));
      plex
        ..signsInAs = _account
        ..hold = Completer<void>();
      await w.signIn();
      unawaited(w.navigator.push(ProfileSwitchScreen.gateRoute()));
      await w.settle();
      plex.hold!.complete();
      await w.settle(rounds: 60);
      expect(await w.accountToken(), 'token-new');
      expect(find.byType(AddPlexAccountScreen, skipOffstage: false), findsNothing);
      expect(ProfileSwitchScreen.gateOpen.value, isTrue);
      // Nor does anything else close it: only a profile does.
      w.navigator.pop(true);
      await w.settle();
      expect(ProfileSwitchScreen.gateOpen.value, isTrue);
      await tester.tap(find.text('Kid'));
      await w.settle();
      await w.enterPin('1234');
      expect(ProfileSwitchScreen.gateOpen.value, isFalse);
      expect(find.text('beneath'), findsOneWidget);
    });

    lateTest('adding a Plex account', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      await w.open(const AddPlexAccountScreen());
      plex
        ..signsInAs = 'someone-else'
        ..hold = Completer<void>();
      await w.signIn();
      cover(w);
      await w.settle();
      plex.hold!.complete();
      await w.settle(rounds: 60);
      expect(await w.accountIds(), contains('plex.someone-else'));
      expectOnlyClosed(AddPlexAccountScreen);
    });

    lateTest('adding a Plex account for one profile, and the pick that follows', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      await w.open(AddPlexAccountScreen(targetProfile: _owner));
      plex
        ..signsInAs = 'someone-else'
        ..hold = Completer<void>();
      await w.signIn();
      cover(w);
      await w.settle();
      plex.hold!.complete();
      await w.settle(rounds: 60);
      expect(find.byType(BorrowConnectionScreen), findsOneWidget);
      plex.hold = Completer<void>();
      await tester.tap(find.textContaining('Guest').last);
      await w.settle();
      unawaited(w.navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('later')))));
      await w.settle();
      plex.hold!.complete();
      await w.settle(rounds: 60);
      expect(find.byType(BorrowConnectionScreen, skipOffstage: false), findsNothing);
      expect(find.byType(AddPlexAccountScreen, skipOffstage: false), findsNothing);
      expect(find.text('later'), findsOneWidget);
      expect(find.text('on top', skipOffstage: false), findsOneWidget);
    });

    lateTest('adding a Jellyfin server', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      final hold = Completer<void>();
      await w.open(
        AddJellyfinScreen(
          localDiscoveryFactory: () => const [],
          authServiceFactory: () => JellyfinConnectionAuthService(
            clientName: 'Pleya',
            clientVersion: 'test',
            deviceName: 'test',
            testHttpClientFactory: () => MockClient((request) async {
              switch (request.url.path) {
                case '/System/Info/Public':
                  return json({'Id': 'srv-1', 'ServerName': 'Home', 'Version': '10.9.0'});
                case '/QuickConnect/Enabled':
                  return json(false);
                case '/Users/AuthenticateByName':
                  await hold.future;
                  return json({
                    'AccessToken': 'access',
                    'User': {'Id': 'u1', 'Name': 'Dad'},
                  });
              }
              return http.Response('', 404);
            }),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText).first, 'https://jellyfin.invalid');
      await tester.pump();
      await tester.tap(find.text(t.addServer.findServer));
      await w.settle(rounds: 60);
      await tester.enterText(find.byType(EditableText).at(1), 'Dad');
      await tester.enterText(find.byType(EditableText).at(2), 'secret');
      await tester.pump();
      await tester.tap(find.text(t.addServer.signIn));
      await w.settle();
      cover(w);
      await w.settle();
      hold.complete();
      await w.settle();
      expect(await w.accountIds(), contains('srv-1/u1'));
      expectOnlyClosed(AddJellyfinScreen);
    });

    lateTest('adding a Pleya Server', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      final hold = Completer<void>();
      await w.open(
        AddPleyaServerScreen(
          authServiceFactory: () => PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              if (request.url.path.endsWith('/info')) {
                return json({
                  'protocol': {'major': 1, 'feature_level': 1, 'profile': 'full'},
                  'server': {'id': 'srv-1'},
                  'capabilities': {'browse': true, 'search': true, 'artwork': true, 'watch_state': false},
                  'auth': {
                    'methods': ['password'],
                    'setup_required': false,
                  },
                });
              }
              if (request.url.path.endsWith('/auth/login')) {
                await hold.future;
                return json({
                  'access_token': 'access',
                  'refresh_token': 'refresh',
                  'token_type': 'bearer',
                  'expires_in_ms': 900000,
                });
              }
              return http.Response('{}', 404);
            }),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText).first, 'http://pleya.invalid:8832');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await w.settle(rounds: 60);
      await tester.enterText(find.byType(EditableText).at(0), 'dad');
      await tester.enterText(find.byType(EditableText).at(1), 'secret12');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await w.settle();
      cover(w);
      await w.settle();
      final before = (await w.accountIds()).length;
      hold.complete();
      await w.settle();
      expect(await w.accountIds(), hasLength(before + 1));
      expectOnlyClosed(AddPleyaServerScreen);
      w.manager.removeServer(ServerId('srv-1')); // and with it the retry it planned
    });

    gateTest('a Pleya Server that cannot be saved says so in general words, and the next try works', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      var logins = 0;
      await w.open(
        AddPleyaServerScreen(
          authServiceFactory: () => PleyaServerAuthService(
            httpClientFactory: () => MockClient((request) async {
              if (request.url.path.endsWith('/info')) {
                return json({
                  'protocol': {'major': 1, 'feature_level': 1, 'profile': 'full'},
                  'server': {'id': 'srv-1'},
                  'capabilities': {'browse': true, 'search': true, 'artwork': true, 'watch_state': false},
                  'auth': {
                    'methods': ['password'],
                    'setup_required': false,
                  },
                });
              }
              if (request.url.path.endsWith('/auth/login')) {
                logins++;
                return json({
                  'access_token': 'access',
                  'refresh_token': 'refresh',
                  'token_type': 'bearer',
                  'expires_in_ms': 900000,
                });
              }
              return http.Response('{}', 404);
            }),
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText).first, 'http://pleya.invalid:8832');
      await tester.pump();
      await tester.tap(find.text(t.addServer.pleyaServerFindServer));
      await w.settle(rounds: 60);
      await tester.enterText(find.byType(EditableText).at(0), 'dad');
      await tester.enterText(find.byType(EditableText).at(1), 'secret12');
      await tester.pump();
      await w.db.customStatement(
        "CREATE TRIGGER no_room BEFORE INSERT ON connections BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      final before = (await w.accountIds()).length;

      await tester.tap(find.text(t.addServer.signIn));
      await w.settle(rounds: 60);
      expect(logins, 1);
      expect(find.text(t.errors.somethingWentWrongTryAgain), findsOneWidget);
      for (final private in ['disk full', 'Sqlite', 'refresh']) {
        expect(find.textContaining(private), findsNothing, reason: private);
      }
      expect(await w.accountIds(), hasLength(before));
      final button = find.ancestor(of: find.text(t.addServer.signIn), matching: find.byType(FocusableButton));
      expect(tester.widget<FocusableButton>(button).onPressed, isNotNull);

      await w.db.customStatement('DROP TRIGGER no_room');
      await tester.tap(find.text(t.addServer.signIn));
      await w.settle(rounds: 60);
      expect(logins, 2);
      expect(await w.accountIds(), hasLength(before + 1));
      expect(find.byType(AddPleyaServerScreen), findsNothing);
      w.manager.removeServer(ServerId('srv-1')); // and with it the retry it planned
    });

    lateTest('joining a Pleya Share', (tester) async {
      final overrides = HttpOverrides.current;
      HttpOverrides.global = LocalNetworkOnly();
      PleyaShareChannel.discoveryDisabledForTest = true;
      const connectivity = MethodChannel('dev.fluttercommunity.plus/connectivity_status');
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(connectivity, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(connectivity, null));
      final host = PleyaShareHostService.instance;
      addTearDown(() async {
        HttpOverrides.global = overrides;
        await tester.runAsync(host.stop);
      });
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      PlexApiCache.initialize(w.db);
      await tester.runAsync(() => host.start(clients: () => const [], deviceName: 'host'));
      await w.open(const PleyaShareJoinScreen());
      await tester.tap(find.text(t.pleyaShare.scanQr));
      w.navigator.pop(
        PleyaSharePairUri(ips: ['127.0.0.1'], port: host.port, code: host.pairCode!, saltB64: host.pairSaltB64!),
      );
      await tester.pump();
      cover(w);
      await w.settle(rounds: 60);
      expect(await tester.runAsync(() => w.profileConnections.listForProfile(_owner.id)), hasLength(2));
      expectOnlyClosed(PleyaShareJoinScreen);
    });

    lateTest('adding a folder', (tester) async {
      final folder = Directory.systemTemp.createTempSync('pleya-folder');
      final picker = FilePickerPlatform.instance;
      FilePickerPlatform.instance = _Picker(folder.path);
      addTearDown(() {
        FilePickerPlatform.instance = picker;
        folder.deleteSync(recursive: true);
      });
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      await w.open(const AddLocalFolderScreen());
      await tester.tap(find.text(t.addLocalFolder.chooseDirectory));
      await w.settle();
      await tester.tap(find.text(t.addLocalFolder.save));
      cover(w);
      await w.settle();
      expect(await tester.runAsync(() => w.profileConnections.listForProfile(_owner.id)), hasLength(2));
      expectOnlyClosed(AddLocalFolderScreen);
    });

    lateTest('changing a Jellyfin address', (tester) async {
      final overrides = HttpOverrides.current;
      HttpOverrides.global = LocalNetworkOnly();
      addTearDown(() => HttpOverrides.global = overrides);
      final server = (await tester.runAsync(() => HttpServer.bind(InternetAddress.loopbackIPv4, 0)))!;
      addTearDown(() => server.close(force: true));
      server.listen((request) {
        request.response
          ..headers.contentType = ContentType.json
          ..write('{"ServerName":"Jellyfin","Id":"${_jellyfin.serverMachineId}","Version":"10.10.0"}')
          ..close();
      });
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      await w.open(EditJellyfinConnectionScreen(connection: _jellyfin));
      await tester.enterText(find.byType(EditableText).first, 'http://127.0.0.1:${server.port}');
      await tester.pump();
      await tester.tap(find.text(t.common.save));
      cover(w);
      await w.settle(rounds: 60);
      final saved = await tester.runAsync(() => w.connections.getJellyfin(_jellyfin.id));
      expect(saved?.baseUrl, 'http://127.0.0.1:${server.port}');
      expectOnlyClosed(EditJellyfinConnectionScreen);
    });

    lateTest('the list of kinds, and the new profile it was opened for', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      await w.open(const AddLocalProfileScreen());
      await tester.enterText(find.byType(EditableText).first, 'New');
      await tester.pump();
      await tester.tap(find.text(t.profiles.continueButton));
      await w.settle();
      expect(find.byType(AddConnectionScreen), findsOneWidget);
      await tester.tap(find.text(t.addServer.connectToJellyfinCard));
      await w.settle();
      final added = tester.element(find.byType(AddJellyfinScreen));
      cover(w);
      await w.settle();
      closeOwnPage(added, true);
      await w.settle();
      expectOnlyClosed(AddJellyfinScreen);
      expectOnlyClosed(AddConnectionScreen);
      expectOnlyClosed(AddLocalProfileScreen);
    });

    lateTest('the page of a profile that was deleted', (tester) async {
      final other = Profile.local(id: 'local-other', displayName: 'Other', createdAt: DateTime(2026));
      final w = await _World.pump(tester, profiles: [_owner, other], active: _owner.id);
      await w.openManagement();
      await choose(w, 'Other', t.profiles.manage);
      final page = find.byType(ProfileDetailScreen);
      final delete = find.descendant(of: page, matching: find.text(t.profiles.deleteProfileButton));
      await tester.scrollUntilVisible(
        delete,
        200,
        scrollable: find.descendant(of: page, matching: find.byType(Scrollable)).first,
      );
      await tester.tap(delete);
      await w.settle();
      await tester.tap(find.text(t.common.delete).last);
      cover(w);
      await w.settle();
      expect(await w.profileIds(), isNot(contains(other.id)));
      expectOnlyClosed(ProfileDetailScreen);
    });

    test('none of them closes whatever is on top', () {
      final others = [
        for (final dir in ['lib/screens/settings', 'lib/screens/profile'])
          for (final file in Directory(dir).listSync().whereType<File>())
            if (file.readAsStringSync().contains(
              RegExp(r'Navigator\.of\(context\)\.pop\(true\)|navigator\.pop\(true\)'),
            ))
              file.path,
      ];
      expect(others, ['lib/screens/profile/profile_switch_screen.dart'], reason: 'which looks at the top itself');
    });
  });

  group('F1: what several profiles share', () {
    gateTest('editing a shared source asks every protected profile that has it', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await w.openManagement();
      await choose(w, 'Owner', t.profiles.manage);
      final page = find.byType(ProfileDetailScreen);
      final menu = find.descendant(of: page, matching: find.byIcon(Symbols.more_vert_rounded));
      await tester.scrollUntilVisible(
        menu.last,
        200,
        scrollable: find.descendant(of: page, matching: find.byType(Scrollable)).first,
      );
      Future<void> edit() async {
        await tester.tap(menu.last);
        await w.settle();
        await tester.tap(find.text(t.common.edit).last);
        await w.settle();
      }

      await edit();
      expect(find.byType(EditJellyfinConnectionScreen), findsNothing);
      expect(tester.widget<PinEntryDialog>(find.byType(PinEntryDialog)).userName, 'Kid');
      await tester.tap(find.text(t.common.cancel));
      await w.settle();
      expect(find.byType(EditJellyfinConnectionScreen), findsNothing);
      await edit();
      await w.enterPin('1234');
      expect(find.byType(EditJellyfinConnectionScreen), findsOneWidget);

      // And right before saving, when the page was left open.
      final results = <bool>[];
      Future<void> save() async {
        unawaited(
          mayChangeConnectionEverywhere(
            w.context,
            _jellyfin,
            profiles: w.active.profiles,
            stillHeld: true,
          ).then(results.add),
        );
        await w.settle();
      }

      await save();
      expect(results, [true]);
      await w.leaveAndReturn();
      await save();
      expect(find.byType(PinEntryDialog), findsOneWidget);
    });

    gateTest('sharing a folder from a protected profile asks its PIN', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _kid.id);
      await w.open(const PleyaShareHostScreen());
      final add = find.byIcon(Symbols.create_new_folder_rounded);
      await tester.scrollUntilVisible(add, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(add);
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(find.byType(AddLocalFolderScreen), findsNothing);
      await w.enterPin('1234');
      expect(find.byType(AddLocalFolderScreen), findsOneWidget);
    });

    gateTest('without a known admin a Home with a PIN cannot be signed out', (tester) async {
      for (final (users, may) in [
        ([_homeUser('u-anna', 'Anna', protected: true)], false),
        ([_homeUser('u-anna', 'Anna')], true),
      ]) {
        final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true, homeUsers: users);
        expect(await maySignOutPlexAccount(w.context, _plexAccount), may);
        expect(w.notices, may ? isEmpty : [t.profiles.failedToVerifyPin]);
        noticeController.debugReset();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 30));
      }
    });
  });

  group('F2: the active profile goes', () {
    Future<void> deleteActive(_World w, String name, {String? pin}) async {
      await w.openManagement();
      await choose(w, name, t.profiles.delete);
      if (pin != null) await w.enterPin(pin);
      expect(find.text(t.profiles.deleteThisProfileTitle), findsOneWidget);
      await w.tester.tap(find.text(t.common.delete).last);
      await w.settle();
    }

    gateTest('deleting it opens the chooser and activates nobody', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await deleteActive(w, 'Owner');
      expect(w.active.activeId, isNull);
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);

      // The launch form: Back does not leave it.
      await tester.binding.handlePopRoute();
      await w.settle();
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
      expect(find.text('beneath'), findsNothing);

      // And the next profile still asks its PIN.
      await tester.tap(find.text('Kid'));
      await w.settle();
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(w.active.activeId, isNull);
      await w.enterPin('1234');
      expect(w.active.activeId, _kid.id);
      expect(find.text('beneath'), findsOneWidget);
      expect(ProfileSwitchScreen.gateOpen.value, isFalse);
    });

    gateTest('deleting it from its own page does the same', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await w.openManagement();
      await choose(w, 'Owner', t.profiles.manage);
      final page = find.byType(ProfileDetailScreen);
      final delete = find.descendant(of: page, matching: find.text(t.profiles.deleteProfileButton));
      await tester.scrollUntilVisible(
        delete,
        200,
        scrollable: find.descendant(of: page, matching: find.byType(Scrollable)).first,
      );
      await tester.tap(delete);
      await w.settle();
      await tester.tap(find.text(t.common.delete).last);
      await w.settle();
      expect(w.active.activeId, isNull);
      expect(find.byType(ProfileDetailScreen), findsNothing);
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
    });

    gateTest('deleting the last one leaves the chooser with only adding a profile', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      await deleteActive(w, 'Owner');
      expect(w.active.activeId, isNull);
      expect(find.text(t.messages.noProfilesAvailable), findsOneWidget);
      expect(find.text(t.profiles.addPleyaProfile), findsOneWidget);
      await tester.binding.handlePopRoute();
      await w.settle();
      expect(find.text('beneath'), findsNothing);
    });

    gateTest('from a launch chooser it returns to that one and does not answer it', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      var answered = false;
      unawaited(w.navigator.push(ProfileSwitchScreen.gateRoute()).then((_) => answered = true));
      await w.settle();
      await tester.tap(find.text(t.screens.manageProfiles.toUpperCase()));
      await w.settle();
      await choose(w, 'Owner', t.profiles.delete);
      await tester.tap(find.text(t.common.delete).last);
      await w.settle();
      expect(answered, isFalse);
      expect(find.byType(ProfileSwitchScreen, skipOffstage: false), findsOneWidget);
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
    });

    gateTest('deleting another profile keeps the active one and the page', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await deleteActive(w, 'Kid', pin: '1234');
      expect(await w.profileIds(), isNot(contains(_kid.id)));
      expect(w.active.activeId, _owner.id);
      expect(find.text(t.screens.whoIsWatching), findsNothing);
      expect(find.text(t.screens.switchProfile), findsOneWidget);
    });
  });

  // The path of `tvos.profile.manage-gate`, with the remote and at the size of
  // a tv. The ids are only there in a build with --dart-define=PLEYA_VERIFY=true;
  // where the focus is, is checked in every run.
  gateTest('the remote manages behind the PIN, deletes the active profile and opens the next', (tester) async {
    TvDetectionService.debugSetAppleTVOverride(true);
    addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1920 / 1038;
    addTearDown(tester.view.reset);
    final w = await _World.pump(tester, profiles: [_owner, _kidWithPin('1233')], active: _owner.id, remote: true);

    Future<void> press(List<LogicalKeyboardKey> keys) async {
      for (final key in keys) {
        await tester.sendKeyEvent(key);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await w.settle();
    }

    const select = LogicalKeyboardKey.select;
    const menu = LogicalKeyboardKey.escape;
    const up = LogicalKeyboardKey.arrowUp;
    const down = LogicalKeyboardKey.arrowDown;
    const left = LogicalKeyboardKey.arrowLeft;
    const right = LogicalKeyboardKey.arrowRight;

    List<Map<String, Object?>> nodes(String id) => [
      for (final node in (AutomationRegistry.instance.snapshot()['declared']! as List).cast<Map<String, Object?>>())
        if (node['id'] == id) node,
    ];
    // What `wait_until {focused: ...}` reads.
    void focused(String id, {Type? on, String? label}) {
      if (label != null) {
        // A tile that can be opened holds an InkWell with a node of its own.
        final node = FocusManager.instance.primaryFocus!;
        expect([node, ...node.ancestors].map((n) => n.debugLabel), contains(label));
      }
      if (on != null) {
        final page = ModalRoute.of(FocusManager.instance.primaryFocus!.context!);
        expect(page?.isCurrent, isTrue, reason: 'the focus is on the page in view');
        expect(
          find.ancestor(
            of: find.byElementPredicate((e) => identical(e, FocusManager.instance.primaryFocus!.context)),
            matching: find.byType(on),
          ),
          findsOneWidget,
        );
      }
      if (kPleyaVerify) expect(nodes(id).single['focused'], isTrue, reason: id);
    }

    void present(String id, bool value) {
      if (kPleyaVerify) expect(nodes(id), hasLength(value ? 1 : 0), reason: id);
    }

    void state(String id, Map<String, Object?> value) {
      if (kPleyaVerify) expect(nodes(id).single['state'], value, reason: id);
    }

    const pin = [select, right, select, right, select, select];

    unawaited(AccountUiActions.openProfiles(w.context, asGate: true));
    await w.settle();
    expect(find.byType(TvProfileGate), findsOneWidget);
    focused('profile.tile[0]', on: TvProfileGate, label: 'ProfileTile:local-owner');
    await press([down]);
    await press([select]);
    expect(find.text(t.screens.switchProfile), findsOneWidget);
    expect(find.byType(TvProfileGate), findsNothing);
    focused('profile.tile[0]', on: FocusedScrollScaffold, label: 'ProfileTile:local-owner');

    // Beheren asks the PIN, and Menu steps back.
    await press([down]);
    focused('profile.tile[1]', label: 'ProfileTile:local-kid');
    state('profile.tile[1]', {'name': 'Kid', 'active': false});
    await press([right]);
    focused('profile.menu[1]', label: 'ProfileActions:local-kid');
    await press([select]);
    present('profile.menu_action[manage]', true);
    await press([select]);
    focused('profile.pin', on: PinEntryDialog);
    await press([menu]);
    expect(find.byType(PinEntryDialog), findsNothing);
    expect(find.byType(ProfileDetailScreen), findsNothing);
    present('profile.pin', false);
    present('profile.detail', false);
    focused('profile.menu[1]', label: 'ProfileActions:local-kid');

    await press([select]);
    await press([select]);
    focused('profile.pin', on: PinEntryDialog);
    await press(pin);
    expect(find.byType(ProfileDetailScreen), findsOneWidget);
    state('profile.detail', {'name': 'Kid'});
    await press([menu]);
    expect(find.byType(ProfileDetailScreen), findsNothing);
    present('profile.detail', false);

    // Deleting the active one leaves the chooser with nobody active.
    await press([left]);
    focused('profile.tile[1]', label: 'ProfileTile:local-kid');
    await press([up]);
    focused('profile.tile[0]', label: 'ProfileTile:local-owner');
    state('profile.tile[0]', {'name': 'Owner', 'active': true});
    await press([right]);
    focused('profile.menu[0]', label: 'ProfileActions:local-owner');
    await press([select]);
    present('profile.menu_action[delete]', true);
    await press([down]);
    await press([select]);
    present('profile.delete_confirm', true);
    await press([right]);
    await press([select]);
    expect(find.byType(TvProfileGate, skipOffstage: false), findsOneWidget);
    focused('profile.tile[0]', on: TvProfileGate, label: 'ProfileTile:local-kid');
    state('profile.tile[0]', {'name': 'Kid', 'active': false});
    present('profile.tile[1]', false);

    // The next one still asks its PIN.
    await press([select]);
    focused('profile.pin', on: PinEntryDialog);
    await press(pin);
    expect(w.active.activeId, _kid.id);
    expect(find.text('beneath'), findsOneWidget);
    present('profile.tile[0]', false);
    present('profile.pin', false);
  });

  group('F2: a switch that ends late', () {
    gateTest('leaves the launch chooser that came on top', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      unawaited(w.navigator.push(MaterialPageRoute<void>(builder: (_) => const ProfileSwitchScreen())));
      await w.settle();
      plex.hold = Completer<void>();
      await tester.tap(find.text('Anna'));
      await w.settle();
      await w.enterPin('1111');
      expect(find.byType(PinEntryDialog), findsNothing);
      unawaited(w.navigator.push(ProfileSwitchScreen.gateRoute()));
      await tester.pump(const Duration(seconds: 1));
      plex.hold!.complete();
      await w.settle();
      expect(plex.switches, 1);
      expect(ProfileSwitchScreen.gateOpen.value, isTrue);
      expect(find.byType(ProfileSwitchScreen, skipOffstage: false), findsNWidgets(2));
    });
  });

  group('F3: an offline start', () {
    Future<void> requireOnOpen(WidgetTester tester) => tester.runAsync(() async {
      final settings = await SettingsService.getInstance();
      await settings.write(SettingsService.requireProfileSelectionOnOpen, true);
    });

    Future<List<bool>> start(_World w) async {
      final started = <bool>[];
      unawaited(chooseProfileBeforeOfflineStart(w.context).then((_) => started.add(true)));
      await w.settle();
      return started;
    }

    gateTest('shows the chooser when choosing on open is on', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await requireOnOpen(tester);
      final started = await start(w);
      expect(find.text(t.screens.whoIsWatching), findsOneWidget);
      expect(started, isEmpty);

      await tester.tap(find.text('Kid'));
      await w.settle();
      await w.enterPin('1234');
      expect(started, [true]);
      expect(w.active.activeId, _kid.id);
    });

    gateTest('starts at once with the setting off, or with one profile', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id);
      expect(await start(w), [true]);
      await requireOnOpen(tester);
      expect(await start(w), [true]);
    });

    gateTest('a failed bind does not stop an offline choice', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id);
      await requireOnOpen(tester);
      w.active.markBindingFinished(success: false);
      final started = await start(w);
      await tester.tap(find.text('Owner'));
      await w.settle();
      expect(started, [true]);
      expect(w.notices, isEmpty);
    });

    gateTest('a Home profile without a PIN opens offline', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      await requireOnOpen(tester);
      plex.reachable = false;
      final started = await start(w);
      await tester.tap(find.text('Guest'));
      await w.settle();
      expect(started, [true]);
      expect(plex.requests, 0);
    });

    gateTest('a protected Home profile opens offline with the PIN Plex accepted before', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      await requireOnOpen(tester);
      await tester.runAsync(() => w.proofs.accepted(_account, 'u-anna', '1111'));
      plex.reachable = false;
      final started = await start(w);
      await tester.tap(find.text('Anna'));
      await w.settle();
      await w.enterPin('2222');
      expect(started, isEmpty);
      expect(find.text(t.profiles.incorrectPinTryAgain), findsOneWidget);
      await w.enterPin('1111');
      expect(started, [true]);
      expect(w.active.active?.plexHomeUserUuid, 'u-anna');
    });

    gateTest('wrong offline entries have to wait', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      await requireOnOpen(tester);
      await tester.runAsync(() => w.proofs.accepted(_account, 'u-anna', '1111'));
      plex.reachable = false;
      final started = await start(w);
      await tester.tap(find.text('Anna'));
      await w.settle();
      await w.enterPin('2222');
      await w.enterPin('3333');
      await w.enterPin('1111');
      expect(started, isEmpty);
      expect(find.textContaining('Too many attempts'), findsOneWidget);
    });

    gateTest('a protected Home profile that was never entered online stays shut', (tester) async {
      final w = await _World.pump(tester, profiles: [_owner], active: _owner.id, home: true);
      await requireOnOpen(tester);
      plex.reachable = false;
      final started = await start(w);
      await tester.tap(find.text('Anna'));
      await w.settle();
      await w.enterPin('1111');
      expect(started, isEmpty);
      expect(w.active.activeId, _owner.id);
      expect(w.notices, [t.profiles.plexPinNeedsInternet]);
    });

    group('the last active protected Home profile', () {
      Future<_World> withAnna(WidgetTester tester) async {
        final w = await _World.pump(tester, profiles: [_owner], active: null, home: true);
        final anna = w.active.profiles.firstWhere((p) => p.plexHomeUserUuid == 'u-anna');
        await tester.runAsync(() => w.active.activate(anna));
        return w;
      }

      gateTest('without a PIN known here, the offline start is unchanged', (tester) async {
        final w = await withAnna(tester);
        plex.reachable = false;
        expect(await start(w), [true], reason: 'the setting is off');

        await requireOnOpen(tester);
        final started = await start(w);
        await tester.tap(find.text('Anna'));
        await w.settle();
        expect(find.byType(PinEntryDialog), findsNothing);
        expect(started, [true]);
      });

      gateTest('asks the PIN all the same when plex.tv does answer', (tester) async {
        final w = await withAnna(tester);
        await requireOnOpen(tester);
        final started = await start(w);
        await tester.tap(find.text('Anna'));
        await w.settle();
        expect(find.byType(PinEntryDialog), findsOneWidget);
        expect(find.text(t.profiles.incorrectPinTryAgain), findsNothing);
        expect(started, isEmpty);
        await w.enterPin('1111');
        expect(started, [true]);
      });

      gateTest('stays shut when plex.tv goes away after asking the PIN', (tester) async {
        final w = await withAnna(tester);
        await requireOnOpen(tester);
        final started = await start(w);
        await tester.tap(find.text('Anna'));
        await w.settle();
        expect(find.byType(PinEntryDialog), findsOneWidget);
        plex.reachable = false;
        await w.enterPin('2222');
        expect(started, isEmpty);
        expect(w.notices, [t.profiles.plexPinNeedsInternet]);
      });

      gateTest('is asked for once its PIN is known here, whatever the setting', (tester) async {
        final w = await withAnna(tester);
        await tester.runAsync(() => w.proofs.accepted(_account, 'u-anna', '1111'));
        plex.reachable = false;
        final started = await start(w);
        expect(find.text(t.screens.whoIsWatching), findsOneWidget);
        await tester.tap(find.text('Anna'));
        await w.settle();
        expect(find.byType(PinEntryDialog), findsOneWidget);
        expect(started, isEmpty);
      });

      gateTest('stays shut offline after Plex refused the PIN on file', (tester) async {
        final w = await withAnna(tester);
        await tester.runAsync(() async {
          await w.proofs.accepted(_account, 'u-anna', '1111');
          await w.proofs.refused(_account, 'u-anna', '1111');
        });
        plex.reachable = false;
        final started = await start(w);
        await tester.tap(find.text('Anna'));
        await w.settle();
        await w.enterPin('1111');
        expect(started, isEmpty);
        expect(w.notices, [t.profiles.plexPinNeedsInternet]);
      });
    });
  });

  group('switchPlexHomeUserWithPin', () {
    late AppDatabase db;
    late PlexPinProofStore proofs;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await ConnectionRegistry(db).upsert(_plexAccount);
      proofs = PlexPinProofStore(db);
    });
    tearDown(() => db.close());

    Future<PlexHomeSwitchStatus> run(List<String?> pins, {bool offline = true, bool requiresPin = true}) async {
      final entries = [...pins];
      final result = await switchPlexHomeUserWithPin(
        auth: plex.service(),
        accountToken: 'account-token',
        homeUserUuid: 'u-anna',
        requiresPin: requiresPin,
        promptForPin: ({String? errorMessage}) async => entries.isEmpty ? null : entries.removeAt(0),
        pinProofs: proofs,
        connectionId: _account,
        acceptOfflineProof: offline,
      );
      expect(result.succeeded, result.status == PlexHomeSwitchStatus.success);
      expect(result.userToken != null, result.succeeded);
      return result.status;
    }

    test('an accepted PIN is kept, and then answers without plex.tv', () async {
      expect(await run(['1111']), PlexHomeSwitchStatus.success);
      plex.reachable = false;
      expect(await run(['1111']), PlexHomeSwitchStatus.provenOffline);
      expect(await run(['1111'], offline: false), PlexHomeSwitchStatus.unreachable);
    });

    for (final status in [502, 503, 504]) {
      test('a gateway saying $status counts as out of reach', () async {
        await proofs.accepted(_account, 'u-anna', '1111');
        plex.status = status;
        expect(await run(['1111']), PlexHomeSwitchStatus.provenOffline);
      });
    }

    test('plex.tv answering 401 means the account has to sign in, not that the PIN on file counts', () async {
      await proofs.accepted(_account, 'u-anna', '1111');
      plex.status = 401;
      expect(await run(['1111']), PlexHomeSwitchStatus.signInExpired);
      expect(await proofs.state(_account, 'u-anna'), PlexPinProofState.usable);
    });

    test('an entry for a user without a PIN at Plex is not kept', () async {
      plex.pins['u-anna'] = null;
      expect(await run(['4242']), PlexHomeSwitchStatus.success);
      expect(await proofs.state(_account, 'u-anna'), PlexPinProofState.none);
      plex.reachable = false;
      expect(await run(['4242']), PlexHomeSwitchStatus.unreachable);
    });

    for (final status in [403, 429, 500]) {
      test('plex.tv answering $status is an answer: the PIN on file does not overrule it', () async {
        await proofs.accepted(_account, 'u-anna', '1111');
        plex.status = status;
        expect(await run(['1111']), PlexHomeSwitchStatus.failed);
      });
    }

    test('a PIN changed at Plex: the old one is refused, dropped, and shut offline', () async {
      await run(['1111']);
      plex.pins['u-anna'] = '7777';
      expect(await run(['1111']), PlexHomeSwitchStatus.cancelled);
      expect(await proofs.state(_account, 'u-anna'), PlexPinProofState.closed);
      plex.reachable = false;
      expect(await run(['1111']), PlexHomeSwitchStatus.unreachable);
      plex.reachable = true;
      expect(await run(['7777']), PlexHomeSwitchStatus.success);
      plex.reachable = false;
      expect(await run(['7777']), PlexHomeSwitchStatus.provenOffline);
    });
  });

  test('a fresh Home list of an account clears the PIN of who lost it', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final connections = ConnectionRegistry(db);
    final profileConnections = ProfileConnectionRegistry(db);
    await connections.upsert(_plexAccount);
    await profileConnections.plexPinProofs.accepted(_account, 'u-anna', '1111');
    final service = PlexHomeService(
      connections: connections,
      profileConnections: profileConnections,
      storage: await StorageService.getInstance(),
      plexHomeUserFetcher: (_) async => [_homeUser('u-admin', 'Admin', admin: true), _homeUser('u-anna', 'Anna')],
    );
    await service.refresh(_plexAccount);
    expect(await profileConnections.plexPinProofs.state(_account, 'u-anna'), PlexPinProofState.none);
    await service.dispose();
    await db.close();
  });

  group('taking a source from another profile', () {
    Finder from(String name) => find.text(t.profiles.borrowFromProfile(displayName: name));

    Future<List<ProfileConnection>> rowsOf(_World w, Profile profile) async =>
        (await w.tester.runAsync(() => w.profileConnections.listForProfile(profile.id)))!;

    /// The owner, without a PIN and without a source, picks from the others.
    Future<_World> picking(WidgetTester tester, {bool home = false}) async {
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: _owner.id, home: home);
      await tester.runAsync(() => w.profileConnections.remove(_owner.id, _jellyfin.id));
      return w;
    }

    gateTest('needs the PIN of a local lender', (tester) async {
      final w = await picking(tester);
      await w.open(BorrowConnectionScreen(targetProfile: _owner));
      await tester.tap(from('Kid'));
      await w.settle();
      expect(tester.widget<PinEntryDialog>(find.byType(PinEntryDialog)).userName, 'Kid');
      await w.enterPin('0000');
      expect(w.notices, contains(t.profiles.incorrectPin));
      expect(await rowsOf(w, _owner), isEmpty);

      await tester.tap(from('Kid'));
      await w.settle();
      Navigator.of(tester.element(find.byType(PinEntryDialog))).pop();
      await w.settle();
      expect(await rowsOf(w, _owner), isEmpty);

      await tester.tap(from('Kid'));
      await w.settle();
      await w.enterPin('1234');
      final row = (await rowsOf(w, _owner)).single;
      expect(row.connectionId, _jellyfin.id);
      expect(row.borrowed, isTrue);
    });

    gateTest('needs the PIN of a Home lender for a source outside Plex, checked by plex.tv', (tester) async {
      final w = await picking(tester, home: true);
      await tester.runAsync(() async {
        await w.profileConnections.remove(_kid.id, _jellyfin.id);
        await w.profileConnections.upsert(
          ProfileConnection(
            profileId: plexHomeProfileId(accountConnectionId: _account, homeUserUuid: 'u-anna'),
            connectionId: _jellyfin.id,
            userToken: 't',
            userIdentifier: 'u',
          ),
        );
        // Known here, but only plex.tv may say so for this.
        await w.proofs.accepted(_account, 'u-anna', '1111');
      });
      await w.open(BorrowConnectionScreen(targetProfile: _owner));
      final jellyfinRow = find.descendant(
        of: find.ancestor(of: find.text(_jellyfin.displayLabel), matching: find.byType(Card)),
        matching: from('Anna'),
      );
      plex.reachable = false;
      await tester.tap(jellyfinRow);
      await w.settle();
      await w.enterPin('1111');
      expect(await rowsOf(w, _owner), isEmpty);

      plex.reachable = true;
      await tester.tap(jellyfinRow);
      await w.settle();
      await w.enterPin('0000');
      expect(await rowsOf(w, _owner), isEmpty);
      expect(find.byType(PinEntryDialog), findsOneWidget, reason: 'asked again after a wrong PIN');
      await w.enterPin('1111');
      expect((await rowsOf(w, _owner)).single.connectionId, _jellyfin.id);
    });

    gateTest('needs the PIN of a Home user for their Plex account', (tester) async {
      final w = await picking(tester, home: true);
      await w.open(BorrowConnectionScreen(targetProfile: _owner));
      await tester.tap(from('Anna'));
      await w.settle();
      await w.enterPin('9999');
      expect(await rowsOf(w, _owner), isEmpty, reason: 'the PIN of the admin is not hers');
      await w.enterPin('1111');
      final row = (await rowsOf(w, _owner)).single;
      expect(row.connectionId, _account);
      expect(row.userIdentifier, 'u-anna');
      expect(row.borrowed, isTrue);
    });

    gateTest('does not offer a folder or a Pleya Share, and hands over no Pleya Server account', (tester) async {
      final w = await picking(tester);
      final lender = Profile.local(id: 'local-sam', displayName: 'Sam', createdAt: DateTime(2026, 3));
      final share = PleyaShareConnection(
        id: 'share-1',
        hostName: 'Laptop',
        pairId: 'pair',
        pairSecret: 's',
        lastKnownIps: const ['192.0.2.1'],
        port: 1,
        createdAt: DateTime(2026),
      );
      await tester.runAsync(() async {
        await w.profileConnections.remove(_kid.id, _jellyfin.id);
        await w.profiles.upsert(lender);
        await w.connections.upsert(share);
        await w.connections.upsert(_pleyaServer);
        for (final id in [_folder.id, share.id, _pleyaServer.id]) {
          await w.profileConnections.upsert(
            ProfileConnection(profileId: lender.id, connectionId: id, userIdentifier: 'u'),
          );
        }
      });
      await w.open(BorrowConnectionScreen(targetProfile: _owner));
      expect(from('Sam'), findsOneWidget);
      expect(find.text(_pleyaServer.displayLabel), findsOneWidget);

      await tester.tap(from('Sam'));
      await w.settle();
      expect(await rowsOf(w, _owner), isEmpty);
    });
  });

  // Owner decision, 28 December 2026: two switches that a profile could flip
  // for itself take a PIN to switch off.
  group('choosing a profile on open', () {
    Future<bool> setting(WidgetTester tester) async => (await tester.runAsync(
      () async => (await SettingsService.getInstance()).read(SettingsService.requireProfileSelectionOnOpen),
    ))!;

    Future<_World> openAppearance(WidgetTester tester, {required Profile active, required bool on}) async {
      tester.view.physicalSize = const Size(900, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final w = await _World.pump(tester, profiles: [_owner, _kid], active: active.id);
      await tester.runAsync(
        () async => (await SettingsService.getInstance()).write(SettingsService.requireProfileSelectionOnOpen, on),
      );
      await w.open(
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider(), child: const AppearanceSettingsScreen()),
      );
      return w;
    }

    Future<void> flip(_World w) async {
      await w.tester.ensureVisible(find.text(t.settings.requireProfileSelectionOnOpen));
      await w.tester.tap(find.text(t.settings.requireProfileSelectionOnOpen));
      await w.settle();
    }

    gateTest('a profile with a PIN switches it off only after that PIN', (tester) async {
      final w = await openAppearance(tester, active: _kid, on: true);

      await flip(w);
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(await setting(tester), isTrue, reason: 'nothing is written while the question is open');

      await w.enterPin('0000');
      expect(find.text(t.profiles.incorrectPinTryAgain), findsOneWidget);
      expect(await setting(tester), isTrue);

      await w.enterPin('1234');
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(await setting(tester), isFalse);
    });

    gateTest('backing out of the PIN leaves it on', (tester) async {
      final w = await openAppearance(tester, active: _kid, on: true);
      await flip(w);
      await tester.tap(find.text(t.common.cancel));
      await w.settle();
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(await setting(tester), isTrue);
    });

    gateTest('switching it on asks nothing', (tester) async {
      final w = await openAppearance(tester, active: _kid, on: false);
      await flip(w);
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(await setting(tester), isTrue);
    });

    gateTest('a profile without a PIN switches it off as before', (tester) async {
      final w = await openAppearance(tester, active: _owner, on: true);
      await flip(w);
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(await setting(tester), isFalse);
    });
  });

  group('Kinderprofiel', () {
    final s = t.assistant.settings;
    Finder row() => find.widgetWithText(SwitchListTile, s.kidsProfile);
    Future<bool> stored(WidgetTester tester) async => (await tester.runAsync(() => KidsProfileStore().read()))!;

    Future<_World> openBigP(WidgetTester tester, List<Profile> profiles, {required bool on}) async {
      tester.view.physicalSize = const Size(900, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // The first one is the child at the device.
      final w = await _World.pump(tester, profiles: profiles, active: profiles.first.id);
      await tester.runAsync(() => KidsProfileStore().save(on));
      await w.open(
        AssistantSettingsScreen(
          store: _AssistantStore(),
          listModels: (_) async => const [],
          autoLoadDelay: Duration.zero,
        ),
      );
      expect(tester.widget<SwitchListTile>(row()).value, on);
      return w;
    }

    Future<void> flip(_World w) async {
      await w.tester.ensureVisible(row());
      await w.tester.tap(row());
      await w.settle();
    }

    final child = Profile.local(id: 'local-child', displayName: 'Child', createdAt: DateTime(2026));
    final parent = Profile.local(
      id: 'local-parent',
      displayName: 'Parent',
      pinHash: computePinHash('4321'),
      createdAt: DateTime(2026, 3),
    );

    gateTest('goes off only after the PIN of the protected profile on the device', (tester) async {
      final w = await openBigP(tester, [child, _kid], on: true);
      expect(find.textContaining(s.kidsProfileNoPin), findsNothing);

      await flip(w);
      expect(find.byType(PinEntryDialog), findsOneWidget);
      expect(await stored(tester), isTrue);

      await w.enterPin('0000');
      expect(await stored(tester), isTrue);

      await w.enterPin('1234');
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(await stored(tester), isFalse);
      expect(tester.widget<SwitchListTile>(row()).value, isFalse);
    });

    gateTest('backing out of the PIN leaves it on', (tester) async {
      final w = await openBigP(tester, [child, _kid], on: true);
      await flip(w);
      await tester.tap(find.text(t.common.cancel));
      await w.settle();
      expect(await stored(tester), isTrue);
      expect(tester.widget<SwitchListTile>(row()).value, isTrue);
    });

    gateTest('with two protected profiles it asks whose PIN, and takes only that one', (tester) async {
      final w = await openBigP(tester, [child, _kid, parent], on: true);

      await flip(w);
      expect(find.text(s.kidsProfilePinTitle), findsOneWidget);
      expect(find.byType(PinEntryDialog), findsNothing);
      await tester.tap(find.text('Parent'));
      await w.settle();

      await w.enterPin('1234');
      expect(await stored(tester), isTrue, reason: 'the PIN of the other profile is not the one asked');
      await w.enterPin('4321');
      expect(await stored(tester), isFalse);
    });

    gateTest('backing out of that choice leaves it on', (tester) async {
      final w = await openBigP(tester, [child, _kid, parent], on: true);
      await flip(w);
      w.navigator.pop();
      await w.settle();
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(await stored(tester), isTrue);
    });

    gateTest('switching it on asks nothing', (tester) async {
      final w = await openBigP(tester, [child, _kid], on: false);
      await flip(w);
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(await stored(tester), isTrue);
    });

    gateTest('without any PIN on the device the switch stays free and the row says so', (tester) async {
      final w = await openBigP(tester, [child, _owner], on: true);
      expect(find.textContaining(s.kidsProfileNoPin), findsOneWidget);

      await flip(w);
      expect(find.byType(PinEntryDialog), findsNothing);
      expect(await stored(tester), isFalse);
      expect(find.textContaining(s.kidsProfileNoPin), findsNothing, reason: 'only said while it is on');
    });
  });

  group('who may go around the flows above', () {
    List<String> filesWith(Pattern pattern) => [
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && file.readAsStringSync().contains(pattern)) file.path,
    ]..sort();

    test('activating a profile directly is for a login that just created or proved it', () {
      // The first three run right after a successful sign-in on the account the
      // profile comes from; the fourth is Verify's own sign-in; the last asks.
      expect(
        filesWith(RegExp(r'\b(active|activeProfile|activeProfiles|activeProvider|activeProfileProvider)\.activate\(')),
        [
          'lib/automation/automation_signin.dart',
          'lib/profiles/profile_activation.dart',
          'lib/screens/auth_screen.dart',
          'lib/screens/settings/add_jellyfin_screen.dart',
          'lib/screens/settings/add_pleya_server_screen.dart',
        ],
      );
      expect(filesWith(RegExp(r'<ActiveProfileProvider\??>\(\)\??\.activate\(')), isEmpty);
    });

    test('a pass comes from the gate alone, and only its two flows delete', () {
      expect(filesWith('ProfileManagePass.forTesting'), ['lib/profiles/profile_management_gate.dart']);
      expect(filesWith(RegExp(r'\bdeleteProfile\(')), ['lib/screens/profile/profile_delete_flow.dart']);
      expect(filesWith(RegExp(r'ProfileDetailScreen\(profile|ProfileDetailScreen\(\s*profile')), [
        'lib/screens/profile/profile_switch_screen.dart',
      ]);
    });

    test('every flow that adds a source looks at the proof again before it writes', () {
      // The sign-in Verify does itself has nobody at the device to ask.
      final writers = {...filesWith('persistAndBindConnection('), ...filesWith('recordBorrowedConnection(')}
        ..removeAll(['lib/automation/automation_signin.dart', 'lib/screens/settings/connection_persistence.dart']);
      expect(writers, hasLength(6));
      expect(writers.difference(filesWith('mayStillManageProfile(').toSet()), isEmpty);
    });

    test('the app starts offline through the choice of a profile', () {
      final main = File('lib/main.dart').readAsStringSync();
      final offline = main.substring(main.indexOf('Future<void> _enterOfflineMode('));
      final asked = offline.indexOf('await chooseProfileBeforeOfflineStart(context);');
      expect(asked, isNonNegative);
      expect(asked, lessThan(offline.indexOf('ProfileSessionScreen(isOfflineMode: true')));
      expect('isOfflineMode: true'.allMatches(main), hasLength(1));
    });

    test('the downloads know who is active, and hear of a switch', () {
      expect(
        File('lib/main.dart').readAsStringSync(),
        allOf(
          contains('_downloadManager.setActiveProfileSource(() => activeProfile.activeId, changes: activeProfile);'),
          contains('isServerOnline: _serverManager.isServerOnline,'),
        ),
      );
    });

    // The launch chooser refuses to be popped, and `popUntil` keeps asking the
    // page on top: on the root navigator it would never return while the
    // chooser is up. `ProfileSwitchScreen.returnToGate` stops at it.
    test('popping back to the first page happens inside the profile session only', () {
      expect(filesWith(RegExp(r'popUntil\(\(\w+\) => \w+\.isFirst\)')), [
        'lib/screens/big_p/big_p_detail_peek.dart',
        'lib/screens/seerr/seerr_media_detail_screen.dart',
      ]);
      expect(filesWith('Navigator.of(context).popUntil((r'), [
        'lib/screens/big_p/big_p_detail_peek.dart',
        'lib/screens/seerr/seerr_media_detail_screen.dart',
      ]);
      expect(filesWith('ModalRoute.withName'), isEmpty);
    });

    test('the chooser in its launch form is always the one that is counted', () {
      expect(filesWith('requireSelection: true'), ['lib/screens/profile/profile_switch_screen.dart']);
    });
  });
}

class _AssistantStore implements AssistantProviderStore {
  @override
  Future<AssistantProviderConfig?> load() async => const AssistantProviderConfig(
    kind: AssistantProviderKind.ollamaServer,
    baseUrl: 'http://nas.lan:11434',
    model: 'llama3.1',
  );

  @override
  Future<void> save(AssistantProviderConfig config, {bool replaceUnreadable = false}) async {}

  @override
  Future<void> clear() async {}
}

final _plexAccount = PlexAccountConnection(
  id: _account,
  accountToken: 'account-token',
  clientIdentifier: 'client-plex-1',
  accountLabel: 'Plex',
  createdAt: DateTime(2026),
);

/// The profile pages on a real in-memory database, above a page that says
/// `beneath`.
class _World {
  _World._(this.tester, this.db, this.navigatorKey);

  final WidgetTester tester;
  final AppDatabase db;
  final GlobalKey<NavigatorState> navigatorKey;
  late final ProfileRegistry profiles = ProfileRegistry(db);
  late final ConnectionRegistry connections = ConnectionRegistry(db);
  late final ProfileConnectionRegistry profileConnections = ProfileConnectionRegistry(db);
  late final PlexHomeService plexHome;
  late final ActiveProfileProvider active;
  late final ActiveProfileBinder binder;
  late final MultiServerManager manager;

  /// How often the binder wanted the PIN of the active profile.
  int binderPrompts = 0;

  PlexPinProofStore get proofs => profileConnections.plexPinProofs;
  NavigatorState get navigator => navigatorKey.currentState!;
  BuildContext get context => tester.element(find.text('beneath', skipOffstage: false));
  List<String> get notices => [for (final n in noticeController.visible) n.notice.title];

  Future<List<String>> profileIds() async => (await tester.runAsync(() => profiles.list()))!.map((p) => p.id).toList();
  Future<Profile?> profile(String id) => tester.runAsync<Profile?>(() => profiles.get(id));
  Future<List<String>> accountIds() async =>
      (await tester.runAsync(() => connections.list()))!.map((c) => c.id).toList();

  static Future<_World> pump(
    WidgetTester tester, {
    required List<Profile> profiles,
    required String? active,
    bool home = false,
    List<PlexHomeUser>? homeUsers,
    // As `lib/main.dart` wraps the app; a page then gives the remote its focus.
    bool remote = false,
  }) async {
    final w = _World._(tester, AppDatabase.forTesting(NativeDatabase.memory()), GlobalKey<NavigatorState>());
    late DownloadProvider downloads;
    late MultiServerProvider multiServer;
    late StorageService storage;
    await tester.runAsync(() async {
      storage = await StorageService.getInstance();
      // A connection besides the Plex account, so signing that out does not
      // end at the sign-in screen.
      await w.connections.upsert(_jellyfin);
      await w.connections.upsert(_folder);
      if (home) await w.connections.upsert(_plexAccount);
      for (final profile in profiles) {
        await w.profiles.upsert(profile);
        await w.profileConnections.upsert(
          ProfileConnection(profileId: profile.id, connectionId: _jellyfin.id, userIdentifier: 'u', userToken: 't'),
        );
      }
      if (active != null) await storage.setActiveProfileId(active);
      w.plexHome = PlexHomeService(
        connections: w.connections,
        profileConnections: w.profileConnections,
        storage: storage,
        plexHomeUserFetcher: (_) async => homeUsers ?? _homeUsers,
      );
      if (home) await w.plexHome.refresh(_plexAccount);
      w.active = ActiveProfileProvider(
        registry: w.profiles,
        plexHome: w.plexHome,
        connections: w.connections,
        storage: storage,
      );
      await w.active.initialize();
      final manager = w.manager = MultiServerManager();
      multiServer = MultiServerProvider(manager, DataAggregationService(manager));
      w.binder = ActiveProfileBinder(
        activeProfile: w.active,
        connections: w.connections,
        profileConnections: w.profileConnections,
        serverManager: manager,
        multiServerProvider: multiServer,
        pinPrompt: (_, {String? errorMessage}) async {
          w.binderPrompts++;
          return null;
        },
      );
      final downloadManager = DownloadManagerService(
        database: w.db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
      )..recoveryFuture = Future<void>.value();
      downloads = DownloadProvider.forTesting(downloadManager: downloadManager, database: w.db);
      await downloads.ensureInitialized();
    });
    final app = MaterialApp(
      navigatorKey: w.navigatorKey,
      theme: monoTheme(dark: true),
      home: const Scaffold(body: Center(child: Text('beneath'))),
    );
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            Provider<AppDatabase>.value(value: w.db),
            Provider<StorageService>.value(value: storage),
            Provider<ProfileRegistry>.value(value: w.profiles),
            Provider<ProfileConnectionRegistry>.value(value: w.profileConnections),
            Provider<ConnectionRegistry>.value(value: w.connections),
            Provider<PlexHomeService>.value(value: w.plexHome),
            ChangeNotifierProvider<ActiveProfileProvider>.value(value: w.active),
            Provider<ActiveProfileBinder>.value(value: w.binder),
            ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
            ChangeNotifierProvider<DownloadProvider>.value(value: downloads),
            ChangeNotifierProvider<LibrariesProvider>(create: (_) => LibrariesProvider()),
          ],
          child: remote ? InputModeTracker(child: app) : app,
        ),
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
      await tester.runAsync(() async {
        w.binder.dispose();
        await w.active.resetForTesting();
        w.active.dispose();
        downloads.dispose();
        multiServer.dispose();
        w.manager.dispose();
        await w.plexHome.dispose();
        await w.db.close();
      });
    });
    await w.settle();
    return w;
  }

  /// The database and the PIN derivation run on real time, the pages on the
  /// test clock.
  Future<void> settle({int rounds = 25}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> leaveAndReturn() async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle();
  }

  Future<String?> accountToken() async =>
      (await tester.runAsync(() => connections.getPlexAccount(_account)))?.accountToken;

  /// Signs in on the open sign-in page, by the QR code.
  Future<void> signIn() async {
    await tester.tap(find.text(t.auth.showQRCode));
    await settle(rounds: 60);
  }

  Future<void> open(Widget page) async {
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => page)));
    await settle();
  }

  Future<void> openManagement() async {
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => const ProfileSwitchScreen())));
    await settle();
  }

  Future<void> enterPin(String pin) async {
    expect(find.byType(PinEntryDialog), findsOneWidget);
    await tester.enterText(
      find.descendant(of: find.byType(PinEntryDialog), matching: find.byType(EditableText)).first,
      pin,
    );
    // Longer: the derivation takes a while on a loaded machine.
    await settle(rounds: 40);
  }
}

PlexAccountConnection _withServer(String server, {String? id}) => PlexAccountConnection(
  id: id ?? _plexAccount.id,
  accountToken: _plexAccount.accountToken,
  clientIdentifier: _plexAccount.clientIdentifier,
  accountLabel: _plexAccount.accountLabel,
  servers: [
    PlexServer(name: 'Plex', clientIdentifier: server, accessToken: 't', connections: [_address], owned: true),
  ],
  createdAt: _plexAccount.createdAt,
);

final _address = PlexConnection(
  protocol: 'https',
  address: 'plex.invalid',
  port: 32400,
  uri: 'https://plex.invalid:32400',
  local: false,
  relay: false,
  ipv6: false,
);

final _folder = LocalFolderConnection(
  id: 'local-films',
  directoryUri: '/media/films',
  displayName: 'Films',
  createdAt: DateTime(2026),
);

final _pleyaServer = PleyaServerConnection(
  id: 'pleyaServer.srv-1',
  baseUrl: 'http://pleya.invalid',
  serverId: 'srv-1',
  serverName: 'Zolder',
  userName: 'sam',
  refreshToken: 'rt',
  createdAt: DateTime(2026),
);

final _jellyfin = JellyfinConnection(
  id: 'jf-machine/dad',
  baseUrl: 'https://jellyfin.invalid',
  serverName: 'Jellyfin',
  serverMachineId: 'jf-machine',
  userId: 'dad',
  userName: 'Dad',
  accessToken: 'access-dad',
  deviceId: 'device-1',
  createdAt: DateTime(2026),
  lastAuthenticatedAt: DateTime(2026),
);

class _Picker extends FilePickerPlatform {
  _Picker(this.path);

  final String path;

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    bool lockParentWindow = false,
    String? initialDirectory,
  }) async => path;
}
