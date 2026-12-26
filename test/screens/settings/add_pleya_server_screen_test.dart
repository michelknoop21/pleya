import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/focus/focusable_button.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/screens/settings/add_pleya_server_screen.dart';
import 'package:pleya/services/pleya_server_auth_service.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/theme/mono_theme.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';

/// The screen used to answer only Enter and the remote: a finger or a mouse on
/// its buttons did nothing. These tests press them the way a person does.
void main() {
  setUpAll(loadAppFontsForGoldens);
  setUp(() {
    resetSharedPreferencesForTest();
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  final shot = GlobalKey();

  Future<List<String>> pump(
    WidgetTester tester, {
    required Size size,
    bool setupRequired = false,
    Future<http.Response> Function(String path)? answer,
  }) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final requests = <String>[];
    final theme = monoTheme(dark: true);
    await tester.pumpWidget(
      TranslationProvider(
        child: RepaintBoundary(
          key: shot,
          child: InputModeTracker(
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Inter')),
              home: AddPleyaServerScreen(
                authServiceFactory: () => PleyaServerAuthService(
                  httpClientFactory: () => MockClient((request) async {
                    requests.add(request.url.path);
                    if (!request.url.path.endsWith('/info')) {
                      return await answer?.call(request.url.path) ?? http.Response('{}', 401);
                    }
                    return http.Response(
                      jsonEncode({
                        'protocol': {'major': 1, 'feature_level': 1, 'profile': 'full'},
                        'server': {'id': 'srv-1'},
                        'capabilities': {'browse': true, 'search': true, 'artwork': true, 'watch_state': false},
                        'auth': {
                          'methods': ['password'],
                          'setup_required': setupRequired,
                        },
                      }),
                      200,
                      headers: {'content-type': 'application/json'},
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return requests;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> picture(WidgetTester tester, String name) async {
    final dir = Platform.environment['PLEYA_SHOTS'];
    if (dir == null) return;
    await tester.runAsync(() async {
      final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$dir/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  for (final (device, size, kind) in [
    ('phone', const Size(390, 844), PointerDeviceKind.touch),
    ('tablet', const Size(834, 1194), PointerDeviceKind.touch),
    ('desktop', const Size(1280, 800), PointerDeviceKind.mouse),
  ]) {
    testWidgets('$device, ${kind.name}: the buttons answer a press', (tester) async {
      final requests = await pump(tester, size: size);
      Future<void> press(String label) async {
        await tester.tap(find.text(label), kind: kind);
        await settle(tester);
      }

      await tester.enterText(find.byType(EditableText), 'http://pleya.invalid:8832');
      await tester.pump();
      await picture(tester, '$device-1-adres');
      await press(t.addServer.pleyaServerFindServer);
      expect(requests, ['/pleya/v1/info']);
      expect(find.text(t.addServer.username), findsOneWidget);

      await press(t.addServer.pleyaServerChangeServer);
      expect(find.text(t.addServer.pleyaServerAddressLabel), findsOneWidget);
      await press(t.addServer.pleyaServerFindServer);

      await tester.enterText(find.byType(EditableText).at(0), 'dad');
      await tester.enterText(find.byType(EditableText).at(1), 'secret12');
      await tester.pump();
      await picture(tester, '$device-2-inloggen');
      requests.clear();
      await press(t.addServer.signIn);
      expect(requests, contains('/pleya/v1/auth/login'));
    });
  }

  testWidgets('a new server: creating the owner answers a press', (tester) async {
    final requests = await pump(tester, size: const Size(390, 844), setupRequired: true);
    await tester.enterText(find.byType(EditableText), 'http://pleya.invalid:8832');
    await tester.tap(find.text(t.addServer.pleyaServerFindServer));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).at(0), '123456');
    await tester.enterText(find.byType(EditableText).at(1), 'dad');
    await tester.enterText(find.byType(EditableText).at(2), 'secret12');
    await tester.pump();
    await picture(tester, 'phone-3-eigenaar');
    requests.clear();
    await tester.tap(find.text(t.addServer.pleyaServerCreateOwner));
    await settle(tester);
    expect(requests, contains('/pleya/v1/auth/setup'));
  });

  // Each of these fails before a request is made, so nothing about it says the
  // server is at fault.
  for (final address in ['http://pleya:88x2', 'pleya:88x2', 'http://', 'http://pleya:883200', 'http://[pleya']) {
    testWidgets('an address that cannot be one asks for the address again: $address', (tester) async {
      final requests = await pump(tester, size: const Size(390, 844));
      await tester.enterText(find.byType(EditableText), address);
      await tester.tap(find.text(t.addServer.pleyaServerFindServer));
      await settle(tester);
      expect(requests, isEmpty);
      expect(find.text(t.addServer.enterPleyaServerUrlError), findsOneWidget);
      expect(find.text(t.addServer.pleyaServerFindServer), findsOneWidget);
      if (address == 'http://pleya:88x2') await picture(tester, 'phone-5-adres-fout');
    });
  }

  // The owner is made on the server before anything is stored here, so a save
  // that fails leaves a server that no longer takes the setup code.
  testWidgets('an owner that was made but not saved: the same button signs in with it', (tester) async {
    var owners = 0;
    http.Response tokens() => http.Response(
      jsonEncode({'access_token': 'at', 'refresh_token': 'rt', 'token_type': 'bearer', 'expires_in_ms': 900000}),
      200,
      headers: {'content-type': 'application/json'},
    );
    final requests = await pump(
      tester,
      size: const Size(390, 844),
      setupRequired: true,
      answer: (path) async {
        if (path.endsWith('/auth/login')) return tokens();
        if (!path.endsWith('/auth/setup')) return http.Response('{}', 404);
        if (++owners == 1) return tokens();
        return http.Response(
          jsonEncode({
            'error': {'code': 'auth.setup_already_completed', 'message': 'setup already completed'},
          }),
          409,
          headers: {'content-type': 'application/json'},
        );
      },
    );
    await tester.enterText(find.byType(EditableText), 'http://pleya.invalid:8832');
    await tester.tap(find.text(t.addServer.pleyaServerFindServer));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).at(0), '123456');
    await tester.enterText(find.byType(EditableText).at(1), 'dad');
    await tester.enterText(find.byType(EditableText).at(2), 'secret12');
    await tester.pump();

    // Nothing here to store a connection in, so saving fails.
    await tester.tap(find.text(t.addServer.pleyaServerCreateOwner));
    await settle(tester);
    expect(find.text(t.errors.somethingWentWrongTryAgain), findsOneWidget);

    requests.clear();
    await tester.tap(find.text(t.addServer.pleyaServerCreateOwner));
    await settle(tester);
    expect(requests, contains('/pleya/v1/auth/login'));
    // The server has an owner now: no setup code is asked for any more.
    expect(find.text(t.addServer.pleyaServerSetupCodeLabel), findsNothing);
    expect(find.text(t.addServer.signIn), findsOneWidget);
    await picture(tester, 'phone-6-eigenaar-bestaat');
    expect(find.text(t.errors.somethingWentWrongTryAgain), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final status in [400, 401, 403, 429, 500]) {
    testWidgets('a setup refused with $status does not sign in', (tester) async {
      final requests = await pump(
        tester,
        size: const Size(390, 844),
        setupRequired: true,
        answer: (_) async => http.Response('{}', status),
      );
      await tester.enterText(find.byType(EditableText), 'http://pleya.invalid:8832');
      await tester.tap(find.text(t.addServer.pleyaServerFindServer));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).at(0), '123456');
      await tester.enterText(find.byType(EditableText).at(1), 'dad');
      await tester.enterText(find.byType(EditableText).at(2), 'secret12');
      await tester.pump();
      await tester.tap(find.text(t.addServer.pleyaServerCreateOwner));
      await settle(tester);
      expect(requests, contains('/pleya/v1/auth/setup'));
      expect(requests, isNot(contains('/pleya/v1/auth/login')));
      expect(find.text(t.addServer.pleyaServerSetupCodeLabel), findsOneWidget);
    });
  }

  testWidgets('signing in is one request until the page is done, also while the server name is read', (tester) async {
    final login = Completer<void>();
    final server = Completer<http.Response>();
    final requests = await pump(
      tester,
      size: const Size(390, 844),
      answer: (path) async {
        if (!path.endsWith('/auth/login')) return server.future;
        await login.future;
        return http.Response(
          jsonEncode({
            'access_token': 'at',
            'refresh_token': 'rt',
            'token_type': 'bearer',
            'expires_in_ms': 900000,
            'user': {'id': 'u1', 'username': 'dad', 'role': 'member'},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      },
    );
    await tester.enterText(find.byType(EditableText), 'http://pleya.invalid:8832');
    await tester.tap(find.text(t.addServer.pleyaServerFindServer));
    await settle(tester);
    await tester.enterText(find.byType(EditableText).at(0), 'dad');
    await tester.enterText(find.byType(EditableText).at(1), 'secret12');
    await tester.pump();
    requests.clear();
    final signIn = find.ancestor(
      of: find.text(t.addServer.signIn),
      matching: find.byWidgetPredicate((w) => w is FilledButton),
    );

    Future<void> expectBusy(String when) async {
      expect(
        find.descendant(of: signIn, matching: find.byType(CircularProgressIndicator)),
        findsOneWidget,
        reason: when,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget, reason: when);
      expect(tester.widget<FilledButton>(signIn).onPressed, isNull, reason: when);
      expect(
        tester.widget<FocusableButton>(find.ancestor(of: signIn, matching: find.byType(FocusableButton))).onPressed,
        isNull,
        reason: when,
      );
      await tester.tap(signIn, warnIfMissed: false);
      await settle(tester);
      expect(requests.where((path) => path.endsWith('/auth/login')), hasLength(1), reason: when);
    }

    await tester.tap(signIn);
    await settle(tester);
    await expectBusy('while signing in');

    login.complete();
    await settle(tester);
    expect(requests.last, endsWith('/server'));
    await expectBusy('while the server name is read');
    await picture(tester, 'phone-4-bezig');

    // Leaving meanwhile ends it: nothing is stored for a page that is gone.
    await tester.pumpWidget(const SizedBox.shrink());
    server.complete(http.Response('{}', 200));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a television: the remote reaches each button and Select presses it once', (tester) async {
    TvDetectionService.debugSetAppleTVOverride(true);
    addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
    final requests = await pump(tester, size: const Size(1038, 584));
    Future<void> focusAndSelect(String node) async {
      final target = tester
          .widgetList<Focus>(find.byType(Focus, skipOffstage: false))
          .map((focus) => focus.focusNode)
          .nonNulls
          .firstWhere((n) => n.debugLabel == node);
      target.requestFocus();
      await settle(tester);
      expect(FocusManager.instance.primaryFocus, target);
      await picture(tester, 'tv-${node.split(':').last}');
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await settle(tester);
    }

    tester.widget<EditableText>(find.byType(EditableText)).controller.text = 'http://pleya.invalid:8832';
    await focusAndSelect('AddPleyaServer:Continue');
    expect(requests, ['/pleya/v1/info']);
    tester.widget<EditableText>(find.byType(EditableText).at(0)).controller.text = 'dad';
    tester.widget<EditableText>(find.byType(EditableText).at(1)).controller.text = 'secret12';
    requests.clear();
    await focusAndSelect('AddPleyaServer:Submit');
    expect(requests.where((path) => path.endsWith('/auth/login')), hasLength(1));
    await focusAndSelect('AddPleyaServer:ChangeServer');
    expect(find.text(t.addServer.pleyaServerAddressLabel), findsOneWidget);
  });
}
