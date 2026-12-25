import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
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
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/profile/pin_entry_dialog.dart';
import 'package:pleya/screens/profile/profile_detail_screen.dart';
import 'package:pleya/screens/profile/profile_switch_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:provider/provider.dart';

import '../test_helpers/plex_switch_server.dart';
import '../test_helpers/prefs.dart';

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
      await w.settle();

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

      gateTest('opens as before until its PIN was entered online once', (tester) async {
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

    for (final status in [401, 403, 429, 500]) {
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

    test('the chooser in its launch form is always the one that is counted', () {
      expect(filesWith('requireSelection: true'), ['lib/screens/profile/profile_switch_screen.dart']);
    });
  });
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
  }) async {
    final w = _World._(tester, AppDatabase.forTesting(NativeDatabase.memory()), GlobalKey<NavigatorState>());
    late DownloadProvider downloads;
    late MultiServerManager manager;
    late MultiServerProvider multiServer;
    late StorageService storage;
    await tester.runAsync(() async {
      storage = await StorageService.getInstance();
      // A connection besides the Plex account, so signing that out does not
      // end at the sign-in screen.
      await w.connections.upsert(_jellyfin);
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
      manager = MultiServerManager();
      multiServer = MultiServerProvider(manager, DataAggregationService(manager));
      w.binder = ActiveProfileBinder(
        activeProfile: w.active,
        connections: w.connections,
        profileConnections: w.profileConnections,
        serverManager: manager,
        multiServerProvider: multiServer,
        pinPrompt: (_, {String? errorMessage}) async => null,
      );
      final downloadManager = DownloadManagerService(
        database: w.db,
        storageService: DownloadStorageService.instance,
        clientResolver: (serverId, {clientScopeId}) => null,
      )..recoveryFuture = Future<void>.value();
      downloads = DownloadProvider.forTesting(downloadManager: downloadManager, database: w.db);
      await downloads.ensureInitialized();
    });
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
          ],
          child: MaterialApp(
            navigatorKey: w.navigatorKey,
            theme: monoTheme(dark: true),
            home: const Scaffold(body: Center(child: Text('beneath'))),
          ),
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
        manager.dispose();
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
