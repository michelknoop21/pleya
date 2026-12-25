/// First sign-in on both TVs, driven with the arrows on the real
/// [AuthScreen]: what every state shows, that it fits, and that the remote
/// never ends up without a focus.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/screens/auth_screen.dart';
import 'package:pleya/screens/settings/add_jellyfin_screen.dart';
import 'package:pleya/screens/tv/tv_auth_view.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../test_helpers/golden.dart';
import '../test_helpers/prefs.dart';

/// Android TV lays out at 960x540, Apple TV at 1920x1080 / 1.85.
const _androidTv = Size(960, 540);
const _appleTv = Size(1038, 584);

const _secret = 'geheimecode';
const _token = 'geheim-token';

final _shot = GlobalKey();

enum _Tv {
  android(_androidTv),
  apple(_appleTv);

  const _Tv(this.size);
  final Size size;
}

/// plex.tv, played by the test. Each answer can be held back or changed.
class _Plex {
  Completer<http.Response>? pin;
  Completer<http.Response>? user;
  int pinStatus = 200;
  int userStatus = 200;
  String? token;
  bool expired = false;
  bool createFails = false;
  Completer<void>? create;
  int pins = 0;
  int services = 0;

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  static final okPin = _json({'id': 1, 'code': _secret});

  Future<PlexAuthService> service() async {
    services++;
    if (create case final wait?) await wait.future;
    if (createFails) throw const FileSystemException('no storage');
    return PlexAuthService.forTesting(
      http: MediaServerHttpClient(
        client: MockClient((request) async {
          if (request.method == 'POST') {
            pins++;
            if (pin case final wait?) return wait.future;
            return pinStatus == 200 ? okPin : _json({}, pinStatus);
          }
          if (request.url.path.contains('/pins/')) return expired ? _json({}, 404) : _json({'authToken': token});
          if (request.url.path.endsWith('/user')) {
            if (user case final wait?) return wait.future;
            return _json({'username': 'Sanne', 'uuid': 'u'}, userStatus);
          }
          return _json(const []);
        }),
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    await loadAppFontsForGoldens();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await LocaleSettings.setLocale(AppLocale.nl);
    await LocaleSettings.setLocale(AppLocale.de);
  });
  setUp(() {
    resetSharedPreferencesForTest();
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pumpAuth(
    WidgetTester tester,
    _Tv tv,
    _Plex plex, {
    double textScale = 1,
    Future<bool?> Function(BuildContext)? jellyfin,
    Duration pollTimeout = const Duration(minutes: 5),
  }) async {
    tv == _Tv.apple ? TvDetectionService.debugSetAppleTVOverride(true) : TvDetectionService.debugSetTVOverride(true);
    addTearDown(() {
      TvDetectionService.debugSetAppleTVOverride(null);
      TvDetectionService.debugSetTVOverride(null);
    });
    tester.view.physicalSize = tv.size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final connections = ConnectionRegistry(db);
    final storage = await tester.runAsync(StorageService.getInstance);
    final plexHome = PlexHomeService(
      connections: connections,
      profileConnections: ProfileConnectionRegistry(db),
      storage: storage!,
      plexHomeUserFetcher: (_) async => const [],
    );
    addTearDown(() async {
      await plexHome.dispose();
      await db.close();
    });

    final theme = monoTheme(dark: true);
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            Provider<ConnectionRegistry>.value(value: connections),
            Provider<PlexHomeService>.value(value: plexHome),
          ],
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
                home: AuthScreen(
                  plexPinAuthServiceFactory: plex.service,
                  plexConnectAuthServiceFactory: plex.service,
                  jellyfinRoute: jellyfin,
                  plexPollTimeout: pollTimeout,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  /// Ends the poll before the test does.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 40));
  }

  TvAuthPanelState panel(WidgetTester tester) => tester.widget<TvAuthView>(find.byType(TvAuthView)).state;

  /// The row or button the remote is on; null when it is on nothing.
  String? focused() {
    final node = FocusManager.instance.primaryFocus;
    final context = node?.context;
    if (node is FocusScopeNode || context == null || !context.mounted) return null;
    if (node!.debugLabel == t.auth.signInWithPlex || node.debugLabel == t.auth.connectToJellyfin) {
      return node.debugLabel;
    }
    String? label;
    void visit(Element element) {
      if (element.widget case Text(:final data?) when label == null) label = data;
      element.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    return label;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await settle(tester);
  }

  /// Brings the screen from a fresh start into [state].
  Future<_Plex> reach(WidgetTester tester, _Tv tv, TvAuthPanelState state, {double textScale = 1}) async {
    final plex = _Plex();
    var pollTimeout = const Duration(minutes: 5);
    switch (state) {
      case TvAuthPanelState.initial || TvAuthPanelState.qr:
        break;
      case TvAuthPanelState.waiting:
        plex.pin = Completer();
        addTearDown(() => plex.pin!.complete(_Plex.okPin));
      case TvAuthPanelState.plexError:
        plex.pinStatus = 500;
      case TvAuthPanelState.timedOut:
        pollTimeout = Duration.zero;
        plex.token = '';
      case TvAuthPanelState.authenticating:
        plex.token = _token;
        plex.user = Completer();
        addTearDown(() => plex.user!.complete(_Plex._json({}, 500)));
      case TvAuthPanelState.noServersFound:
        plex.token = _token;
      case TvAuthPanelState.networkError:
        plex.token = _token;
        plex.userStatus = 500;
    }
    await pumpAuth(tester, tv, plex, textScale: textScale, pollTimeout: pollTimeout);
    if (state != TvAuthPanelState.initial) await press(tester, LogicalKeyboardKey.select);
    expect(panel(tester), state);
    return plex;
  }

  for (final tv in _Tv.values) {
    group('${tv.name} TV ${tv.size}', () {
      for (final locale in [AppLocale.en, AppLocale.nl, AppLocale.de]) {
        for (final textScale in [1.0, 1.3, 2.0]) {
          testWidgets('every state fits, ${locale.name} at $textScale', (tester) async {
            for (final state in TvAuthPanelState.values) {
              LocaleSettings.setLocaleSync(locale);
              await reach(tester, tv, state, textScale: textScale);
              expect(tester.takeException(), isNull, reason: state.name);

              final screen = Offset.zero & tv.size;
              final inside = tester.getRect(find.byKey(ValueKey('tv-auth-panel-${state.name}')));
              if (textScale <= 1.3) {
                for (final row in [t.auth.signInWithPlex, t.auth.connectToJellyfin]) {
                  final rect = tester.getRect(find.widgetWithText(Row, row).first);
                  expect(screen.contains(rect.topLeft) && screen.contains(rect.bottomRight), isTrue, reason: row);
                }
                for (final button in tester.widgetList(
                  find.descendant(
                    of: find.byType(TvAuthView),
                    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
                  ),
                )) {
                  final rect = tester.getRect(find.byWidget(button));
                  expect(
                    inside.contains(rect.topLeft) && inside.contains(rect.bottomRight),
                    isTrue,
                    reason: '$state $rect',
                  );
                }
              }
              // On a television across the room, red on near-black is not enough.
              if (state == TvAuthPanelState.timedOut || state == TvAuthPanelState.plexError) {
                final message = find.descendant(
                  of: find.byKey(ValueKey('tv-auth-panel-${state.name}')),
                  matching: find.byType(Text),
                );
                final ink = tester.widget<Text>(message.first).style!.color!;
                // The lightest the glass panel gets.
                final ground = tokens(tester.element(message.first)).surfaceElevated;
                expect(
                  (ink.computeLuminance() + 0.05) / (ground.computeLuminance() + 0.05),
                  greaterThanOrEqualTo(4.5),
                  reason: 'contrast in ${state.name}',
                );
              }
              final brand = tester.getRect(find.text(t.auth.tagline));
              final heading = tester.getRect(
                find.descendant(
                  of: find.byKey(const ValueKey('tv-auth-left-column')),
                  matching: find.text(t.auth.chooseHowToSignIn),
                ),
              );
              // Squeezed to nothing it is not painted at all.
              final painted = !tester
                  .getSize(find.ancestor(of: find.text(t.auth.tagline), matching: find.byType(FittedBox)))
                  .isEmpty;
              if (painted) {
                expect(brand.bottom, lessThanOrEqualTo(heading.top), reason: 'the brand gives way');
              }
              if (textScale <= 1.3) {
                // Nothing scrolled half out of the panel.
                for (final part in tester.widgetList(
                  find.descendant(
                    of: find.byKey(ValueKey('tv-auth-panel-${state.name}')),
                    matching: find.byWidgetPredicate((w) => w is Text || w is Icon),
                  ),
                )) {
                  expect(inside.contains(tester.getRect(find.byWidget(part)).topLeft), isTrue, reason: '$state $part');
                }
              }
              if (state == TvAuthPanelState.qr && textScale <= 1.3) {
                final qr = tester.getRect(find.byType(QrImageView));
                expect(qr.shortestSide, greaterThanOrEqualTo(120), reason: 'still scannable');
                expect(inside.contains(qr.topLeft) && inside.contains(qr.bottomRight), isTrue);
              }
              if (Platform.environment['AN6F_SHOTS'] case final dir?) {
                await tester.runAsync(() async {
                  await precacheImage(
                    const AssetImage('assets/branding/pleya_logo.png'),
                    tester.element(find.byType(AuthScreen)),
                  );
                });
                await settle(tester);
                await tester.runAsync(() async {
                  final image = await (_shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(
                    pixelRatio: 1,
                  );
                  final png = await image.toByteData(format: ui.ImageByteFormat.png);
                  await File(
                    '$dir/${tv.name}-${locale.name}-$textScale-${state.name}.png',
                  ).writeAsBytes(png!.buffer.asUint8List());
                });
              }
              await finish(tester);
            }
          });
        }
      }

      for (final state in TvAuthPanelState.values) {
        testWidgets('${state.name}: the remote is on something and can move', (tester) async {
          await reach(tester, tv, state);
          expect(focused(), isNotNull);
          for (final key in [
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.arrowUp,
          ]) {
            await press(tester, key);
            expect(focused(), isNotNull, reason: '${key.keyLabel} in ${state.name}');
          }
          // The root screen: Back belongs to the system, which leaves the app.
          expect(
            await tester.sendKeyDownEvent(LogicalKeyboardKey.goBack, physicalKey: PhysicalKeyboardKey.escape),
            isFalse,
          );
          expect(
            await tester.sendKeyUpEvent(LogicalKeyboardKey.goBack, physicalKey: PhysicalKeyboardKey.escape),
            isFalse,
          );
          await settle(tester);
          expect(focused(), isNotNull);
          expect(find.byType(AuthScreen), findsOneWidget);
          await finish(tester);
        });
      }

      testWidgets('focus on Retry survives a new code, an expired one and a failed one', (tester) async {
        final plex = await reach(tester, tv, TvAuthPanelState.qr);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focused(), t.common.retry);
        await press(tester, LogicalKeyboardKey.select);
        expect(panel(tester), TvAuthPanelState.qr);
        expect(plex.pins, 2);
        expect(focused(), isNotNull);

        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focused(), t.common.retry);
        plex.expired = true;
        await tester.pump(const Duration(seconds: 2));
        await settle(tester);
        expect(panel(tester), TvAuthPanelState.plexError);
        expect(find.text(t.addServer.pinExpired), findsOneWidget);
        expect(focused(), isNotNull);

        // And from there a new code is one press away.
        plex.expired = false;
        await press(tester, LogicalKeyboardKey.select);
        expect(panel(tester), TvAuthPanelState.qr);
        await finish(tester);
      });

      testWidgets('try again after a timeout asks for a new code', (tester) async {
        final plex = await reach(tester, tv, TvAuthPanelState.timedOut);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focused(), t.auth.tryAgain);
        await press(tester, LogicalKeyboardKey.select);
        expect(plex.pins, 2);
        expect(focused(), isNotNull);
        await finish(tester);
      });

      testWidgets('recovery: Retry has the focus and leads back to the choice', (tester) async {
        for (final state in [TvAuthPanelState.noServersFound, TvAuthPanelState.networkError]) {
          await reach(tester, tv, state);
          expect(focused(), t.auth.tryAgain, reason: state.name);
          await press(tester, LogicalKeyboardKey.select);
          expect(panel(tester), TvAuthPanelState.initial);
          expect(focused(), t.auth.signInWithPlex);
          await finish(tester);
        }
      });

      testWidgets('no servers: Jellyfin is one press down and Back returns there', (tester) async {
        await reach(tester, tv, TvAuthPanelState.noServersFound);
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focused(), t.serverSelection.noServersFoundTryJellyfin);
        await press(tester, LogicalKeyboardKey.select);
        expect(find.byType(AddJellyfinScreen), findsOneWidget);
        await press(tester, LogicalKeyboardKey.escape);
        await settle(tester);
        expect(find.byType(AddJellyfinScreen), findsNothing);
        expect(focused(), t.serverSelection.noServersFoundTryJellyfin);
        await finish(tester);
      });

      testWidgets('a slow start: the remote already works and the press is not lost', (tester) async {
        final plex = _Plex()..create = Completer();
        await pumpAuth(tester, tv, plex);
        expect(focused(), t.auth.signInWithPlex);
        await press(tester, LogicalKeyboardKey.select);
        expect(focused(), isNotNull);
        expect(panel(tester), TvAuthPanelState.waiting);
        plex.create!.complete();
        await settle(tester);
        expect(panel(tester), TvAuthPanelState.qr);
        await finish(tester);
      });

      testWidgets('on to Jellyfin while the service still starts: plex.tv is not asked', (tester) async {
        final plex = _Plex()..create = Completer();
        final jellyfin = Completer<bool?>();
        var opened = 0;
        await pumpAuth(
          tester,
          tv,
          plex,
          jellyfin: (_) {
            opened++;
            return jellyfin.future;
          },
        );
        await press(tester, LogicalKeyboardKey.select);
        await press(tester, LogicalKeyboardKey.arrowDown);
        await press(tester, LogicalKeyboardKey.select);
        expect(opened, 1);
        plex.create!.complete();
        await settle(tester);
        expect(plex.pins, 0);

        jellyfin.complete(null);
        await settle(tester);
        expect(panel(tester), TvAuthPanelState.initial);
        await finish(tester);
      });

      testWidgets('four presses while the service starts: one service, one code', (tester) async {
        final plex = _Plex()..create = Completer();
        await pumpAuth(tester, tv, plex);
        final started = plex.services;
        for (var i = 0; i < 4; i++) {
          await press(tester, LogicalKeyboardKey.select);
        }
        expect(plex.services, started, reason: 'every press waits for the same start');
        plex.create!.complete();
        await settle(tester);
        expect(plex.pins, 1);
        expect(panel(tester), TvAuthPanelState.qr);
        await finish(tester);
      });

      testWidgets('a start that fails says so, and a second try works', (tester) async {
        final plex = _Plex()..createFails = true;
        await pumpAuth(tester, tv, plex);
        expect(focused(), t.auth.signInWithPlex);
        await press(tester, LogicalKeyboardKey.select);
        expect(panel(tester), TvAuthPanelState.plexError);
        expect(focused(), isNotNull);
        plex.createFails = false;
        await press(tester, LogicalKeyboardKey.select);
        expect(panel(tester), TvAuthPanelState.qr);
        await finish(tester);
      });

      testWidgets('a phone that confirms the code while the remote is on Retry', (tester) async {
        final plex = await reach(tester, tv, TvAuthPanelState.qr);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focused(), t.common.retry);
        plex
          ..token = _token
          ..user = Completer();
        await tester.pump(const Duration(seconds: 2));
        await settle(tester);
        expect(panel(tester), TvAuthPanelState.authenticating);
        expect(focused(), isNotNull);
        await press(tester, LogicalKeyboardKey.select);
        expect(plex.pins, 1, reason: 'a second sign-in cannot start');
        plex.user!.complete(_Plex._json({'username': 'Sanne', 'uuid': 'u'}));
        await settle(tester);
        expect(panel(tester), TvAuthPanelState.noServersFound);
        expect(focused(), t.auth.tryAgain);
        await finish(tester);
      });

      testWidgets('loading the servers cannot start: recovery, not an endless spinner', (tester) async {
        final plex = _Plex()..token = _token;
        await pumpAuth(tester, tv, plex);
        plex.createFails = true;
        await press(tester, LogicalKeyboardKey.select);
        expect(panel(tester), TvAuthPanelState.networkError);
        expect(focused(), t.auth.tryAgain);
        await finish(tester);
      });

      testWidgets('neither the code nor the token is ever on screen', (tester) async {
        for (final state in TvAuthPanelState.values) {
          await reach(tester, tv, state);
          for (final secret in [_secret, _token]) {
            expect(find.textContaining(secret, findRichText: true), findsNothing);
            expect(find.bySemanticsLabel(RegExp(secret)), findsNothing);
          }
          await finish(tester);
        }
      });
    });
  }

  testWidgets('Android TV has the ways in it had, without Use browser', (tester) async {
    await reach(tester, _Tv.android, TvAuthPanelState.initial);
    expect(find.text(t.auth.signInWithPlex), findsOneWidget);
    expect(find.text(t.auth.connectToJellyfin), findsOneWidget);
    expect(find.text(t.auth.useBrowser), findsNothing);
    // Debug builds only, and only where it already was.
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 'Debug: Enter Plex Token');
    await finish(tester);

    await reach(tester, _Tv.apple, TvAuthPanelState.initial);
    expect(find.text('Debug: Enter Plex Token'), findsNothing);
    await finish(tester);
  });
}
