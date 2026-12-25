/// Quick Connect on both TVs: the code to type over on another device.
/// The remote keeps a focus through slow, failed and expired requests, Back
/// leaves from every step, and the code fits at larger text.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/screens/settings/add_jellyfin_screen.dart';
import 'package:pleya/services/jellyfin_auth_service.dart';
import 'package:pleya/services/jellyfin_lan_discovery_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';

final _shot = GlobalKey();

class _Jellyfin {
  Completer<void>? hold;
  int infoStatus = 200;
  int pollStatus = 200;

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  JellyfinConnectionAuthService service() => JellyfinConnectionAuthService(
    clientName: 'Pleya',
    clientVersion: 'test',
    deviceName: 'test',
    testHttpClientFactory: () => MockClient((request) async {
      switch (request.url.path) {
        case '/System/Info/Public':
          if (hold case final wait?) await wait.future;
          return _json({'Id': 'srv', 'ServerName': 'Woonkamer', 'Version': '10.9.0'}, infoStatus);
        case '/QuickConnect/Enabled':
          return _json(true);
        case '/QuickConnect/Initiate':
          return _json({'Code': '123456', 'Secret': 'geheim'});
        case '/QuickConnect/Connect':
          return _json({'Authenticated': false}, pollStatus);
      }
      return http.Response('', 404);
    }),
  );
}

void main() {
  setUpAll(() async {
    await loadAppFontsForGoldens();
    await LocaleSettings.setLocale(AppLocale.nl);
    await LocaleSettings.setLocale(AppLocale.de);
  });
  setUp(() {
    resetSharedPreferencesForTest();
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key, physicalKey: key == LogicalKeyboardKey.goBack ? PhysicalKeyboardKey.escape : null);
    await settle(tester);
  }

  String? focused() {
    final node = FocusManager.instance.primaryFocus;
    return node is FocusScopeNode || node?.context == null ? null : node!.debugLabel;
  }

  /// Opens the screen from a page below it and walks to the found server.
  Future<void> open(WidgetTester tester, Size size, bool apple, _Jellyfin server, {double textScale = 1}) async {
    apple ? TvDetectionService.debugSetAppleTVOverride(true) : TvDetectionService.debugSetTVOverride(true);
    addTearDown(() {
      TvDetectionService.debugSetAppleTVOverride(null);
      TvDetectionService.debugSetTVOverride(null);
    });
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final theme = monoTheme(dark: true);
    await tester.pumpWidget(
      TranslationProvider(
        child: RepaintBoundary(
          key: _shot,
          child: InputModeTracker(
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Inter')),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
              home: const Text('inlogscherm'),
            ),
          ),
        ),
      ),
    );
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<bool>(
              builder: (_) => AddJellyfinScreen(
                authServiceFactory: server.service,
                localDiscoveryFactory: () async => [
                  DiscoveredJellyfinServer(address: 'http://192.168.1.20:8096', id: 'srv', name: 'Woonkamer'),
                ],
              ),
            ),
          ),
    );
    await settle(tester);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), 'AddJellyfin:Discovered:srv');
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 40));
  }

  Future<void> leaves(WidgetTester tester) async {
    await press(tester, LogicalKeyboardKey.goBack);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.byType(AddJellyfinScreen), findsNothing);
    expect(find.text('inlogscherm'), findsOneWidget);
    await finish(tester);
  }

  for (final (name, size, apple) in [
    ('Android TV', const Size(960, 540), false),
    ('Apple TV', const Size(1038, 584), true),
  ]) {
    group(name, () {
      for (final locale in [AppLocale.en, AppLocale.nl, AppLocale.de]) {
        for (final textScale in [1.0, 1.3]) {
          testWidgets('the code and Cancel fit, ${locale.name} at $textScale', (tester) async {
            LocaleSettings.setLocaleSync(locale);
            await open(tester, size, apple, _Jellyfin(), textScale: textScale);
            await press(tester, LogicalKeyboardKey.select);
            expect(tester.takeException(), isNull);
            expect(focused(), 'AddJellyfin:CancelQuickConnect');
            final screen = Offset.zero & size;
            for (final text in ['123456', t.auth.quickConnectInstructions, t.auth.quickConnectCancel]) {
              final rect = tester.getRect(find.text(text));
              expect(screen.contains(rect.topLeft) && screen.contains(rect.bottomRight), isTrue, reason: '$text $rect');
            }
            if (Platform.environment['AN6F_SHOTS'] case final dir?) {
              await tester.runAsync(() async {
                final image = await (_shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
                final png = await image.toByteData(format: ui.ImageByteFormat.png);
                await File(
                  '$dir/${apple ? 'apple' : 'android'}-${locale.name}-$textScale-quickconnect.png',
                ).writeAsBytes(png!.buffer.asUint8List());
              });
            }
            await finish(tester);
          });
        }
      }

      testWidgets('a slow server keeps the focus, and Back leaves', (tester) async {
        final server = _Jellyfin()..hold = Completer();
        await open(tester, size, apple, server);
        await press(tester, LogicalKeyboardKey.select);
        for (final key in [LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowUp]) {
          expect(focused(), isNotNull);
          await press(tester, key);
        }
        expect(focused(), isNotNull);
        await leaves(tester);
        server.hold!.complete();
      });

      testWidgets('a server that fails keeps the focus, and Back leaves', (tester) async {
        await open(tester, size, apple, _Jellyfin()..infoStatus = 500);
        await press(tester, LogicalKeyboardKey.select);
        await tester.pump(const Duration(seconds: 12));
        await settle(tester);
        expect(find.text('123456'), findsNothing);
        expect(focused(), isNotNull);
        await leaves(tester);
      });

      testWidgets('an expired code hands the focus on, and Back leaves', (tester) async {
        final server = _Jellyfin();
        await open(tester, size, apple, server);
        await press(tester, LogicalKeyboardKey.select);
        expect(find.text('123456'), findsOneWidget);
        server.pollStatus = 404;
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        expect(find.text('123456'), findsNothing);
        expect(find.byKey(const Key('tv_virtual_keyboard_panel')), findsNothing);
        expect(focused(), isNotNull);
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focused(), isNotNull);
        await leaves(tester);
      });

      testWidgets('Back leaves while the code is up', (tester) async {
        await open(tester, size, apple, _Jellyfin());
        await press(tester, LogicalKeyboardKey.select);
        expect(find.text('123456'), findsOneWidget);
        await leaves(tester);
      });
    });
  }
}
