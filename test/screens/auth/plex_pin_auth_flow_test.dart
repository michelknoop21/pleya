import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/automation/automation_ids.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/screens/auth/plex_pin_auth_flow.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// App Review twice signed in through "Sign in with Plex" using Jellyfin demo
/// credentials. That PIN is never claimed, so the only signal was a timeout —
/// five minutes later. The way out has to be on screen while the PIN is still
/// outstanding.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => LocaleSettings.setLocaleSync(AppLocale.en));

  /// Mounts the flow with a Plex API that hands out a PIN and never claims it,
  /// then starts the QR attempt so the widget sits in its polling state.
  Future<void> pumpPollingFlow(WidgetTester tester, {VoidCallback? onSwitchToJellyfin}) async {
    final client = MediaServerHttpClient(
      client: MockClient((request) async {
        if (request.method == 'POST' && request.url.path.endsWith('/pins')) {
          return http.Response(
            jsonEncode({'id': 1, 'code': 'ABCD'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        // Poll response for an unclaimed PIN.
        return http.Response(jsonEncode({'authToken': null}), 200, headers: {'content-type': 'application/json'});
      }),
    );
    addTearDown(client.close);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlexPinAuthFlow(
                onTokenReceived: (_) async {},
                autoStartQrOnTV: false,
                onSwitchToJellyfin: onSwitchToJellyfin,
                authServiceFactory: () async => PlexAuthService.forTesting(http: client),
              ),
            ),
          ),
        ),
      ),
    );
    // Let the injected service resolve, then start the QR attempt.
    await tester.pump();
    await tester.tap(find.text(t.auth.showQRCode));
    await tester.pump();
    await tester.pump();
  }

  /// Disposal cancels the attempt; one more tick drains the backoff delay so
  /// no timer outlives the test.
  Future<void> tearDownFlow(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('offers the Jellyfin way out while the PIN is still being polled', (tester) async {
    await pumpPollingFlow(tester, onSwitchToJellyfin: () {});

    expect(find.text(t.auth.usingJellyfinInstead), findsOneWidget);
    final escape = tester.widget<AutomationNode>(
      find.byWidgetPredicate(
        (widget) => widget is AutomationNode && widget.id == AutomationIds.authChoice && widget.instance == 'jellyfin',
      ),
    );
    expect(escape.role, 'button');
    expect(escape.state?.call(), {'enabled': true});
    // Proves it is the polling-state hint, not the post-timeout error block.
    expect(find.text(t.auth.authenticationTimeout), findsNothing);
    expect(find.text(t.auth.tryAgain), findsNothing);

    await tearDownFlow(tester);
  });

  testWidgets('omits the Jellyfin way out when the parent offers no route', (tester) async {
    await pumpPollingFlow(tester);

    expect(find.text(t.auth.usingJellyfinInstead), findsNothing);

    await tearDownFlow(tester);
  });

  testWidgets('tapping the Jellyfin way out calls back to the parent and abandons the Plex attempt', (tester) async {
    var switched = 0;
    await pumpPollingFlow(tester, onSwitchToJellyfin: () => switched++);

    await tester.tap(find.text(t.auth.usingJellyfinInstead));
    await tester.pump();

    expect(switched, 1);
    // The parent pushes the Jellyfin route over this widget, so it keeps
    // living. Polling must stop, or a late PIN claim navigates out from
    // under the user mid-sign-in.
    expect(find.text(t.auth.showQRCode), findsOneWidget);
    expect(find.text(t.auth.waitingForAuth), findsNothing);

    await tearDownFlow(tester);
  });

  testWidgets('default rendering is unchanged when no shell builder is supplied', (tester) async {
    final client = MediaServerHttpClient(client: MockClient((_) async => http.Response('{}', 200)));
    addTearDown(client.close);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: PlexPinAuthFlow(
              onTokenReceived: (_) async {},
              autoStartQrOnTV: false,
              authServiceFactory: () async => PlexAuthService.forTesting(http: client),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(t.auth.signInWithPlex), findsOneWidget);
    expect(find.text(t.auth.showQRCode), findsOneWidget);

    await tearDownFlow(tester);
  });

  testWidgets('shell builder reports waiting before a QR PIN has been created', (tester) async {
    final createPinResponse = Completer<http.Response>();
    final pollResponse = Completer<http.Response>();
    final client = MediaServerHttpClient(
      client: MockClient((request) {
        if (request.method == 'POST') return createPinResponse.future;
        return pollResponse.future;
      }),
    );
    addTearDown(client.close);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: PlexPinAuthFlow(
              onTokenReceived: (_) async {},
              autoStartQrOnTV: false,
              authServiceFactory: () async => PlexAuthService.forTesting(http: client),
              shellBuilder: (context, scope) => Column(
                children: [
                  Text('state:${scope.state.name}'),
                  ?scope.activeBody,
                  TextButton(onPressed: scope.startQr, child: const Text('Start QR')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Start QR'));
    await tester.pump();

    expect(find.text('state:waiting'), findsOneWidget);
    expect(find.text(t.auth.waitingForAuth), findsOneWidget);

    createPinResponse.complete(
      http.Response(jsonEncode({'id': 1, 'code': 'ABCD'}), 200, headers: {'content-type': 'application/json'}),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('state:qr'), findsOneWidget);

    pollResponse.complete(
      http.Response(jsonEncode({'authToken': null}), 200, headers: {'content-type': 'application/json'}),
    );
    await tearDownFlow(tester);
  });

  testWidgets('shell builder reports an ordinary error and startQr retries with a new PIN', (tester) async {
    var createPinCalls = 0;
    final pollResponse = Completer<http.Response>();
    final client = MediaServerHttpClient(
      client: MockClient((request) async {
        if (request.method == 'POST') {
          createPinCalls++;
          if (createPinCalls == 1) return http.Response('failure', 500);
          return http.Response(
            jsonEncode({'id': 1, 'code': 'ABCD'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return pollResponse.future;
      }),
    );
    addTearDown(client.close);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: PlexPinAuthFlow(
              onTokenReceived: (_) async {},
              autoStartQrOnTV: false,
              authServiceFactory: () async => PlexAuthService.forTesting(http: client),
              shellBuilder: (context, scope) => Column(
                children: [
                  Text('state:${scope.state.name}'),
                  ?scope.activeBody,
                  TextButton(onPressed: scope.startQr, child: const Text('Start QR')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Start QR'));
    await tester.pump();
    await tester.pump();

    expect(find.text('state:error'), findsOneWidget);
    expect(createPinCalls, 1);

    await tester.tap(find.text('Start QR'));
    await tester.pump();
    await tester.pump();
    expect(find.text('state:qr'), findsOneWidget);
    expect(createPinCalls, 2);

    pollResponse.complete(
      http.Response(jsonEncode({'authToken': null}), 200, headers: {'content-type': 'application/json'}),
    );
    await tearDownFlow(tester);
  });

  testWidgets('shell builder reports timeout and its retry starts a new PIN attempt', (tester) async {
    var createPinCalls = 0;
    final client = MediaServerHttpClient(
      client: MockClient((request) async {
        createPinCalls++;
        return http.Response(
          jsonEncode({'id': createPinCalls, 'code': 'ABCD'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.close);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: PlexPinAuthFlow(
              onTokenReceived: (_) async {},
              autoStartQrOnTV: false,
              pollTimeout: Duration.zero,
              authServiceFactory: () async => PlexAuthService.forTesting(http: client),
              shellBuilder: (context, scope) => Column(
                children: [
                  Text('state:${scope.state.name}'),
                  ?scope.activeBody,
                  TextButton(onPressed: scope.startQr, child: const Text('Start QR')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Start QR'));
    await tester.pump();
    await tester.pump();

    expect(find.text('state:timedOut'), findsOneWidget);
    expect(find.text(t.auth.tryAgain), findsOneWidget);
    expect(createPinCalls, 1);

    await tester.tap(find.text(t.auth.tryAgain));
    await tester.pump(const Duration(milliseconds: 101));
    await tester.pump();
    expect(createPinCalls, 2);

    await tearDownFlow(tester);
  });

  testWidgets('shell builder exposes the QR body and cancelling Jellyfin action', (tester) async {
    final pollResponse = Completer<http.Response>();
    final receivedTokens = <String>[];
    var switched = 0;
    final client = MediaServerHttpClient(
      client: MockClient((request) async {
        if (request.method == 'POST' && request.url.path.endsWith('/pins')) {
          return http.Response(
            jsonEncode({'id': 1, 'code': 'ABCD'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return pollResponse.future;
      }),
    );
    addTearDown(client.close);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: PlexPinAuthFlow(
              onTokenReceived: (token) async => receivedTokens.add(token),
              autoStartQrOnTV: false,
              onSwitchToJellyfin: () => switched++,
              authServiceFactory: () async => PlexAuthService.forTesting(http: client),
              shellBuilder: (context, scope) => Column(
                children: [
                  Text('state:${scope.state.name}'),
                  ?scope.activeBody,
                  TextButton(key: const Key('shell-start-qr'), onPressed: scope.startQr, child: const Text('Start QR')),
                  TextButton(
                    key: const Key('shell-switch-jellyfin'),
                    onPressed: scope.switchToJellyfin,
                    child: const Text('Use Jellyfin'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('state:initial'), findsOneWidget);
    await tester.tap(find.byKey(const Key('shell-start-qr')));
    await tester.pump();
    await tester.pump();

    expect(find.text('state:qr'), findsOneWidget);
    expect(find.text(t.auth.scanQRToSignIn), findsOneWidget);
    expect(find.text(t.auth.usingJellyfinInstead), findsNothing);

    await tester.tap(find.byKey(const Key('shell-switch-jellyfin')));
    await tester.pump();
    expect(switched, 1);
    expect(find.text('state:initial'), findsOneWidget);

    pollResponse.complete(
      http.Response(jsonEncode({'authToken': 'late-token'}), 200, headers: {'content-type': 'application/json'}),
    );
    await tester.pump();
    expect(receivedTokens, isEmpty);

    await tearDownFlow(tester);
  });

  group('which PIN, and whether it is confirmed', () {
    late List<http.Request> requests;
    late List<String> received;
    late _RecordingUrlLauncher launcher;

    setUp(() {
      requests = [];
      received = [];
      launcher = _RecordingUrlLauncher();
      final previous = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = launcher;
      addTearDown(() {
        UrlLauncherPlatform.instance = previous;
        TvDetectionService.debugSetAppleTVOverride(null);
        TvDetectionService.debugSetTVOverride(null);
      });
    });

    Future<void> pump(WidgetTester tester, {Future<void> Function(String)? onToken}) async {
      Future<PlexAuthService> service() async => PlexAuthService.forTesting(
        http: MediaServerHttpClient(
          client: MockClient((request) async {
            requests.add(request);
            final body = switch (request) {
              http.Request(method: 'POST') => {'id': 1, 'code': 'X7Q4'},
              http.Request(method: 'DELETE') => const <String, Object?>{},
              _ when request.url.path.endsWith('/user') => {'username': 'Sanne', 'uuid': 'u'},
              _ => {'authToken': 'geheim'},
            };
            return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
          }),
        ),
      );
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: Scaffold(
              body: Center(
                child: PlexPinAuthFlow(
                  onTokenReceived: onToken ?? (token) async => received.add(token),
                  autoStartQrOnTV: false,
                  authServiceFactory: service,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> go(WidgetTester tester, String button) async {
      await tester.tap(find.text(button));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    for (final (way, button) in [('browser', () => t.auth.signInWithPlex), ('QR code', () => t.auth.showQRCode)]) {
      testWidgets('phone, tablet and desktop, by $way: a strong PIN and straight on', (tester) async {
        await pump(tester);
        await go(tester, button());
        expect(requests.first.url.query, 'strong=true');
        expect(received, ['geheim']);
        expect(find.textContaining('X7Q4'), findsNothing);
        expect(requests.where((r) => r.url.path.endsWith('/user')), isEmpty, reason: 'nothing new is asked');
        if (way == 'browser') expect(launcher.urls.single, startsWith('https://app.plex.tv/auth#?'));
        await tearDownFlow(tester);
      });
    }

    for (final (tv, apple) in [('Apple TV', true), ('Android TV', false)]) {
      void onTv() =>
          apple ? TvDetectionService.debugSetAppleTVOverride(true) : TvDetectionService.debugSetTVOverride(true);

      testWidgets('$tv by QR code: a short PIN, confirmed first', (tester) async {
        onTv();
        await pump(tester);
        await go(tester, t.auth.showQRCode);
        expect(requests.first.url.query, isEmpty);
        expect(received, isEmpty);
        expect(find.textContaining('Sanne'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 700));
        await go(tester, t.auth.confirmAccountContinue);
        expect(received, ['geheim']);
        expect(requests.where((r) => r.method == 'DELETE'), isEmpty);
        await tearDownFlow(tester);
      });

      testWidgets('$tv by browser: the strong PIN stays, the question is asked as well', (tester) async {
        onTv();
        await pump(tester);
        await go(tester, t.auth.signInWithPlex);
        expect(requests.first.url.query, 'strong=true');
        expect(launcher.urls.single, startsWith('https://app.plex.tv/auth#?'));
        expect(find.textContaining('Sanne'), findsOneWidget);
        expect(received, isEmpty);
        await tearDownFlow(tester);
        expect(requests.where((r) => r.method == 'DELETE'), hasLength(1));
      });
    }

    testWidgets('Continue counts once, and closing the page then leaves the account alone', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      final saving = Completer<void>();
      await pump(
        tester,
        onToken: (token) {
          received.add(token);
          return saving.future;
        },
      );
      await go(tester, t.auth.showQRCode);
      await tester.pump(const Duration(milliseconds: 700));
      // The second one lands before the first is drawn.
      await tester.tap(find.text(t.auth.confirmAccountContinue));
      await go(tester, t.auth.confirmAccountContinue);
      expect(find.text(t.auth.signingIn), findsOneWidget);
      await go(tester, t.auth.confirmAccountContinue);
      await go(tester, t.auth.otherAccount);
      expect(received, ['geheim']);
      expect(requests.where((r) => r.method == 'POST'), hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      saving.complete();
      await tester.pump(const Duration(seconds: 2));
      expect(requests.where((r) => r.method == 'DELETE'), isEmpty);
    });

    testWidgets('a parent that cannot save says so, with a way to try again', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      await pump(tester, onToken: (_) async => throw StateError('no'));
      await go(tester, t.auth.showQRCode);
      await tester.pump(const Duration(milliseconds: 700));
      await go(tester, t.auth.confirmAccountContinue);
      expect(find.textContaining('Sanne'), findsNothing);
      expect(find.text(t.auth.tryAgain), findsOneWidget);
      await tearDownFlow(tester);
    });
  });
}

class _RecordingUrlLauncher extends UrlLauncherPlatform {
  final urls = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    urls.add(url);
    return true;
  }
}
