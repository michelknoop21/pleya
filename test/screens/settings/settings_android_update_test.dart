/// A-27, AN-9: checking for updates by hand on Android TV, from Instellingen.
/// Someone who asks gets an answer, also when the check could not be done.
library;

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pleya/automation/automation_ids.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/focusable_wrapper.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/services/android_update_check.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';

import '../../test_helpers/prefs.dart';
import '../../test_helpers/settings_tv_harness.dart';

void main() {
  late AppDatabase db;
  setUpAll(() => PlexApiCache.initialize(db = AppDatabase.forTesting(NativeDatabase.memory())));

  setUp(() {
    resetSharedPreferencesForTest();
    TvDetectionService.debugSetTVOverride(true);
    AndroidUpdateCheck.debugEnabledOverride = true;
    PackageInfo.setMockInitialValues(
      appName: 'Pleya',
      packageName: 'nl.michelknoop.pleya',
      version: '2.8.1',
      buildNumber: '470',
      buildSignature: '',
    );
  });
  tearDown(() {
    TvDetectionService.debugSetTVOverride(null);
    AndroidUpdateCheck.debugEnabledOverride = null;
    AndroidUpdateCheck.debugClientFactory = null;
  });

  final row = find.byWidgetPredicate(
    (w) =>
        w is FocusableWrapper &&
        w.automationId == AutomationIds.myPleyaSectionTile &&
        w.automationInstance == 'settings.check_for_updates',
  );
  FocusNode nodeOf(WidgetTester tester, Finder finder) =>
      tester.widget<FocusableWrapper>(finder).focusNode ??
      tester.widget<Focus>(find.descendant(of: finder, matching: find.byType(Focus)).first).focusNode!;

  Future<void> check(WidgetTester tester, String body) async {
    AndroidUpdateCheck.debugClientFactory = () => MockClient((_) async => http.Response(body, 200));
    await tester.runAsync(() => SettingsService.getInstance());
    await pumpTvSettings(tester, db: db);
    final category = find.byWidgetPredicate(
      (w) => w is FocusableWrapper && w.automationId == AutomationIds.settingsCategory,
    );
    final advanced = find.ancestor(of: find.text(t.settings.advanced), matching: category).first;
    nodeOf(tester, advanced).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 300));
    nodeOf(tester, row).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  String file(int code) =>
      jsonEncode({'versionCode': code, 'versionName': '2.8.1', 'published': '2026-12-28T14:03:09Z'});

  testWidgets('a newer build opens the dialog, and Back returns to the row', (tester) async {
    await check(tester, file(471));
    final dialog = find.byType(AlertDialog);
    // On a TV the row names the version first; one more press opens the dialog.
    expect(find.text(t.update.versionAvailable(version: '2.8.1 (471)')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 500));
    expect(dialog, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 500));
    expect(dialog, findsNothing);
    expect(nodeOf(tester, row).hasPrimaryFocus, isTrue);
    await unmountTvSettings(tester);
  });

  testWidgets('no newer build says so', (tester) async {
    await check(tester, file(470));
    expect(noticeController.visible.map((n) => n.notice.title), [t.update.latestVersion]);
    noticeController.debugReset();
    await unmountTvSettings(tester);
  });

  testWidgets('a failed check does not claim this is the latest version', (tester) async {
    await check(tester, 'kapot');
    expect(noticeController.visible.map((n) => n.notice.title), [t.update.checkFailed]);
    noticeController.debugReset();
    await unmountTvSettings(tester);
  });
}
