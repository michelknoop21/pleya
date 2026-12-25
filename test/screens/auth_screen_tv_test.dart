/// First sign-in on both TVs, driven with the arrows on the real
/// [AuthScreen]: what every state shows, that it fits, and that the remote
/// never ends up without a focus.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/models/plex/plex_home_user.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/screens/auth_screen.dart';
import 'package:pleya/screens/settings/add_jellyfin_screen.dart';
import 'package:pleya/screens/tv/tv_auth_view.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/utils/app_logger.dart';
import 'package:pleya/utils/log_redaction_manager.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../test_helpers/golden.dart';
import '../test_helpers/prefs.dart';

/// Android TV lays out at 960x540, Apple TV at 1920x1080 / 1.85.
const _androidTv = Size(960, 540);
const _appleTv = Size(1038, 584);

const _code = 'X7Q4';
const _token = 'geheim-token';
const _email = 'sanne@example.com';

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

  /// The answer to "whose token is this", before the question is asked.
  Completer<http.Response>? identity;
  int identityStatus = 200;
  Map<String, Object?> account = {'username': 'Sanne', 'email': _email, 'uuid': 'u'};

  /// The same question again, once the servers load.
  Completer<http.Response>? user;
  int pinStatus = 200;
  int userStatus = 200;
  String? token;
  bool expired = false;

  /// The answer to the poll, held back.
  Completer<http.Response>? poll;
  bool createFails = false;
  Completer<void>? create;
  int services = 0;
  Object? expiresIn;
  int signOutStatus = 204;

  /// The answer to the sign-out, held back.
  Completer<http.Response>? signOut;
  final requests = <http.Request>[];

  Iterable<http.Request> get _created => requests.where((r) => r.method == 'POST');
  int get pins => _created.length;

  /// The tokens signed out at plex.tv.
  List<String?> get signedOut => [
    for (final r in requests)
      if (r.method == 'DELETE' && r.url.path == '/api/v2/users/signout') r.headers['X-Plex-Token'],
  ];

  /// A code of its own per PIN, so that an old one cannot pass for a new one.
  String get code => pins <= 1 ? _code : 'N${pins.toString().padLeft(3, '0')}';

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  http.Response get okPin => _json({'id': pins, 'code': code, 'expiresIn': expiresIn});

  Future<PlexAuthService> pinService() => service(forPin: true);

  Future<PlexAuthService> service({bool forPin = false}) async {
    services++;
    if (create case final wait?) await wait.future;
    if (createFails) throw const FileSystemException('no storage');
    return PlexAuthService.forTesting(
      http: MediaServerHttpClient(
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'DELETE') return signOut?.future ?? http.Response('', signOutStatus);
          if (request.method == 'POST') {
            if (pin case final wait?) return wait.future;
            return pinStatus == 200 ? okPin : _json({}, pinStatus);
          }
          if (request.url.path.contains('/pins/') && poll != null) return poll!.future;
          if (request.url.path.contains('/pins/')) return expired ? _json({}, 404) : _json({'authToken': token});
          if (forPin && request.url.path.endsWith('/user')) {
            if (identity case final wait?) return wait.future;
            return _json(account, identityStatus);
          }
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
    final mono = File('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf');
    if (Platform.environment['AN6F_SHOTS'] != null && mono.existsSync()) {
      await (FontLoader('monospace')..addFont(mono.readAsBytes().then(ByteData.sublistView))).load();
    }
    await LocaleSettings.setLocale(AppLocale.nl);
    await LocaleSettings.setLocale(AppLocale.de);
  });
  setUp(() {
    LogRedactionManager.clearTrackedValues();
    resetSharedPreferencesForTest();
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  late ConnectionRegistry connections;
  late PlexHomeService plexHome;
  var homeUsers = const <PlexHomeUser>[];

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
    connections = ConnectionRegistry(db);
    final storage = await tester.runAsync(StorageService.getInstance);
    plexHome = PlexHomeService(
      connections: connections,
      profileConnections: ProfileConnectionRegistry(db),
      storage: storage!,
      plexHomeUserFetcher: (_) async => homeUsers,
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
                  plexPinAuthServiceFactory: plex.pinService,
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

  /// Saves what is on screen, only when a directory for it is given.
  Future<void> picture(WidgetTester tester, String name) async {
    final dir = Platform.environment['AN6F_SHOTS'];
    if (dir == null) return;
    await tester.runAsync(
      () => precacheImage(const AssetImage('assets/branding/pleya_logo.png'), tester.element(find.byType(AuthScreen))),
    );
    await settle(tester);
    await tester.runAsync(() async {
      final image = await (_shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$dir/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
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

  /// Waits until the question listens, walks to [button] and presses it.
  Future<void> answer(WidgetTester tester, String button) async {
    expect(panel(tester), TvAuthPanelState.confirming);
    await tester.pump(const Duration(milliseconds: 700));
    if (focused() != button) await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), button);
    await press(tester, LogicalKeyboardKey.select);
  }

  void lifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  /// The first frame that shows the question, before its wait is over.
  Future<_Plex> question(WidgetTester tester, _Tv tv) async {
    final plex = _Plex()
      ..token = _token
      ..identity = Completer();
    await pumpAuth(tester, tv, plex);
    await press(tester, LogicalKeyboardKey.select);
    plex.identity!.complete(_Plex._json(plex.account));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    return plex;
  }

  void expectUnanswered(WidgetTester tester, _Plex plex) {
    expect(panel(tester), TvAuthPanelState.confirming);
    expect(find.text(t.auth.signingIn), findsNothing);
    expect(plex.pins, 1);
    expect(plex.signedOut, isEmpty);
    expect(plex.requests.where((r) => r.url.path.endsWith('/resources')), isEmpty);
  }

  Future<List<Connection>> saved(WidgetTester tester) async => (await tester.runAsync(connections.list))!;

  Future<void> back(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.goBack, physicalKey: PhysicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.goBack, physicalKey: PhysicalKeyboardKey.escape);
    await settle(tester);
  }

  /// Whether the QR code on screen is the one for [data], module by module.
  Future<bool> qrShows(WidgetTester tester, String data) async {
    final paint = find.descendant(of: find.byType(QrImageView), matching: find.byType(CustomPaint));
    final shown = tester.widgetList<CustomPaint>(paint).map((w) => w.painter).whereType<QrPainter>().single;
    final wanted = QrPainter(data: data, version: QrVersions.auto, gapless: true);
    final (a, b) = (await tester.runAsync(() async => (await shown.toImageData(200), await wanted.toImageData(200))))!;
    return listEquals(a!.buffer.asUint8List(), b!.buffer.asUint8List());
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
        addTearDown(() => plex.pin!.complete(plex.okPin));
      case TvAuthPanelState.confirming:
        plex.token = _token;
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
    if (const {
      TvAuthPanelState.authenticating,
      TvAuthPanelState.noServersFound,
      TvAuthPanelState.networkError,
    }.contains(state)) {
      await answer(tester, t.auth.confirmAccountContinue);
    }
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
                final code = tester.getRect(find.text(_code));
                expect(inside.contains(code.topLeft) && inside.contains(code.bottomRight), isTrue);
                expect(code.overlaps(qr), isFalse);
                expect(code.height, greaterThanOrEqualTo(28), reason: 'readable from the couch');
              }
              await picture(tester, '${tv.name}-${locale.name}-$textScale-${state.name}');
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
          if (state == TvAuthPanelState.confirming) {
            // Here Back answers the question; see below.
            await finish(tester);
            return;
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
        await answer(tester, t.auth.confirmAccountContinue);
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
        await press(tester, LogicalKeyboardKey.select);
        plex.createFails = true;
        await answer(tester, t.auth.confirmAccountContinue);
        expect(panel(tester), TvAuthPanelState.networkError);
        expect(focused(), t.auth.tryAgain);
        await finish(tester);
      });

      testWidgets('the code is on screen while it works, and only then', (tester) async {
        for (final state in TvAuthPanelState.values) {
          final plex = await reach(tester, tv, state);
          expect(
            find.textContaining(_code, findRichText: true),
            state == TvAuthPanelState.qr ? findsOneWidget : findsNothing,
            reason: state.name,
          );
          if (state == TvAuthPanelState.qr) {
            expect(await qrShows(tester, 'https://plex.tv/link/?pin=$_code'), isTrue, reason: 'one PIN for both');
            expect(await qrShows(tester, 'https://plex.tv/link/?pin=X7Q5'), isFalse, reason: 'the check itself');
            expect(find.textContaining('plex.tv/link'), findsOneWidget);
            expect(plex._created.single.url.query, isEmpty, reason: 'a plain PIN, not a strong one');
          }
          await finish(tester);
        }
      });

      testWidgets('the token is never on screen, the code is read out but never handed to automation', (tester) async {
        final semantics = tester.ensureSemantics();
        for (final state in TvAuthPanelState.values) {
          final plex = await reach(tester, tv, state);
          await settle(tester);
          expect(find.textContaining(_token, findRichText: true), findsNothing);
          final spoken = tester.binding.renderViews.first.debugSemantics!.toStringDeep();
          final spelled = _code.split('').join(' ');
          expect(spoken, state == TvAuthPanelState.qr ? contains(spelled) : isNot(contains(spelled)));
          expect(spoken, isNot(contains(_token)), reason: state.name);
          expect(spoken, isNot(contains(_code)), reason: 'a word, not characters');
          for (final dump in [
            for (final node in tester.widgetList<AutomationNode>(find.byType(AutomationNode)))
              '${node.id} ${node.instance} ${node.role} ${node.label} ${node.focusNode?.debugLabel} ${node.state?.call()}',
          ]) {
            expect(dump, isNot(contains(_token)), reason: state.name);
            expect(dump, isNot(contains(_code)), reason: state.name);
            expect(dump, isNot(contains(spelled)), reason: state.name);
          }
          expect(plex.requests.map((r) => '${r.url}'), everyElement(isNot(contains(_token))));
          await finish(tester);
        }
        semantics.dispose();
      });

      testWidgets('the log knows neither the code, the token, nor the number of the PIN', (tester) async {
        MemoryLogOutput.clearLogs();
        final plex = await reach(tester, tv, TvAuthPanelState.confirming);
        plex.signOutStatus = 500;
        await answer(tester, t.auth.otherAccount);
        plex.expired = true;
        await tester.pump(const Duration(seconds: 2));
        await settle(tester);
        final log = MemoryLogOutput.getLogs().map((e) => '${e.message} ${e.error}').join('\n');
        expect(log, contains('/api/v2/pins/[REDACTED]'), reason: 'the request itself is worth a line');
        expect(log, contains('sign-out of an unconfirmed account failed'));
        expect(log, isNot(matches(RegExp(r'pins/\d'))));
        for (final secret in [_code, 'N002', _code.split('').join(' '), _token, 'Sanne', _email]) {
          expect(log, isNot(contains(secret)));
        }
        await finish(tester);
      });

      testWidgets('nothing is saved or loaded before Continue', (tester) async {
        final plex = await reach(tester, tv, TvAuthPanelState.confirming);
        final before = plex.services;
        expect(find.textContaining('Sanne'), findsOneWidget);
        expect(find.text('s•••@e•••.com'), findsOneWidget);
        expect(find.textContaining(_email), findsNothing);
        expect(plex.signedOut, isEmpty);
        expect(await saved(tester), isEmpty);
        await tester.pump(const Duration(minutes: 10));
        expect(panel(tester), TvAuthPanelState.confirming);
        expect(plex.services, before, reason: 'the sign-in proper has not begun');
        expect(plex.requests.where((r) => r.url.path.endsWith('/resources')), isEmpty);

        await answer(tester, t.auth.confirmAccountContinue);
        expect(plex.requests.where((r) => r.url.path.endsWith('/resources')), hasLength(1));
        expect(plex.signedOut, isEmpty, reason: 'a confirmed account stays signed in');
        await finish(tester);
        expect(plex.signedOut, isEmpty);
      });

      testWidgets('presses meant for the previous panel answer nothing, on either button', (tester) async {
        for (final button in [t.auth.confirmAccountContinue, t.auth.otherAccount]) {
          final plex = await question(tester, tv);
          expect(focused(), t.auth.confirmAccountContinue, reason: 'one OK is enough');
          if (button == t.auth.otherAccount) await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();
          expect(focused(), button);
          // Tapping on, five times a second, for longer than the wait.
          for (var i = 0; i < 10; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.select);
            await tester.pump(const Duration(milliseconds: 200));
          }
          expectUnanswered(tester, plex);
          // Nobody gets stuck: after a short rest the next OK counts.
          await tester.pump(const Duration(milliseconds: 500));
          plex.token = null;
          await press(tester, LogicalKeyboardKey.select);
          expect(panel(tester), isNot(TvAuthPanelState.confirming), reason: button);
          await finish(tester);
        }
      });

      testWidgets('calm tapping gets through by itself, at the second OK', (tester) async {
        final plex = await question(tester, tv);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump(const Duration(seconds: 1));
        expectUnanswered(tester, plex);
        await press(tester, LogicalKeyboardKey.select);
        expect(panel(tester), isNot(TvAuthPanelState.confirming));
        expect(plex.requests.where((r) => r.url.path.endsWith('/resources')), hasLength(1));
        await finish(tester);
      });

      testWidgets('a slow television: the wait starts at the frame that shows the question', (tester) async {
        final plex = _Plex()
          ..token = _token
          ..identity = Completer();
        await pumpAuth(tester, tv, plex);
        await press(tester, LogicalKeyboardKey.select);
        plex.identity!.complete(_Plex._json(plex.account));
        // One frame that takes 800 ms.
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pump(Duration.zero);
        expect(focused(), t.auth.confirmAccountContinue);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await settle(tester);
        expectUnanswered(tester, plex);
        await answer(tester, t.auth.confirmAccountContinue);
        expect(panel(tester), isNot(TvAuthPanelState.confirming));
        await finish(tester);
      });

      testWidgets('a question that arrived while the app was away or covered waits for the return', (tester) async {
        const away = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
        const back = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];
        // Covered by a system panel, the app keeps drawing: only the return
        // itself can tell that nobody saw the question.
        for (final (leave, comeBack) in [
          (away, back),
          (const [AppLifecycleState.inactive], const [AppLifecycleState.resumed]),
        ]) {
          final plex = _Plex();
          await pumpAuth(tester, tv, plex);
          await press(tester, LogicalKeyboardKey.select);
          lifecycle(tester, leave);
          plex.token = _token;
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(seconds: 1));
          }
          lifecycle(tester, comeBack);
          await tester.pump();
          await tester.pump();
          expect(panel(tester), TvAuthPanelState.confirming);
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
          await settle(tester);
          expectUnanswered(tester, plex);
          await answer(tester, t.auth.confirmAccountContinue);
          expect(panel(tester), isNot(TvAuthPanelState.confirming));
          await finish(tester);
        }
      });

      testWidgets('Continue waits for the sign-out of a code given up just before', (tester) async {
        final poll = Completer<http.Response>();
        final plex = _Plex()..poll = poll;
        await pumpAuth(tester, tv, plex);
        await press(tester, LogicalKeyboardKey.select);
        await press(tester, LogicalKeyboardKey.arrowRight);
        plex
          ..poll = null
          ..signOut = Completer();
        await press(tester, LogicalKeyboardKey.select);
        poll.complete(_Plex._json({'authToken': 'eerste-token'}));
        await tester.pump(const Duration(milliseconds: 10));
        plex.token = _token;
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
        expect(plex.signedOut, ['eerste-token']);
        await answer(tester, t.auth.confirmAccountContinue);
        expect(find.text(t.auth.signingIn), findsOneWidget);
        expect(focused(), isNotNull);
        Iterable<http.Request> resources() => plex.requests.where((r) => r.url.path.endsWith('/resources'));
        expect(resources(), isEmpty);
        plex.signOut!.complete(http.Response('', 204));
        await settle(tester);
        expect(resources(), hasLength(1));
        expect(plex.signedOut, ['eerste-token']);
        await finish(tester);
      });

      testWidgets('an OK held down since the previous panel does not repeat into an answer', (tester) async {
        final plex = _Plex()..identity = Completer();
        await pumpAuth(tester, tv, plex);
        plex.token = _token;
        await press(tester, LogicalKeyboardKey.select);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
        plex.identity!.complete(_Plex._json(plex.account));
        await settle(tester);
        await tester.pump(const Duration(seconds: 1));
        for (var i = 0; i < 5; i++) {
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.select);
        }
        await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
        await settle(tester);
        expect(panel(tester), TvAuthPanelState.confirming);
        await finish(tester);
      });

      testWidgets('Other account: signed out first, then a new code', (tester) async {
        final plex = await reach(tester, tv, TvAuthPanelState.confirming);
        plex.token = null;
        await answer(tester, t.auth.otherAccount);
        expect(plex.signedOut, [_token]);
        expect(plex.pins, 2);
        final methods = [for (final r in plex.requests) r.method];
        expect(methods.indexOf('DELETE'), lessThan(methods.lastIndexOf('POST')));
        expect(panel(tester), TvAuthPanelState.qr);
        expect(find.text('N002'), findsOneWidget);
        expect(await qrShows(tester, 'https://plex.tv/link/?pin=N002'), isTrue);
        expect(find.text(_code), findsNothing);
        expect(focused(), isNotNull);
        expect(await saved(tester), isEmpty);
        expect(find.textContaining('Sanne'), findsNothing);
        await finish(tester);
        expect(plex.signedOut, [_token], reason: 'once');
      });

      testWidgets('Other account when plex.tv refuses the sign-out: still a new code', (tester) async {
        final plex = await reach(tester, tv, TvAuthPanelState.confirming);
        plex
          ..token = null
          ..signOutStatus = 500;
        await answer(tester, t.auth.otherAccount);
        expect(panel(tester), TvAuthPanelState.qr);
        expect(plex.pins, 2);
        await finish(tester);
      });

      testWidgets('an account or Home member this television already holds is forgotten, not signed out', (
        tester,
      ) async {
        addTearDown(() => homeUsers = const []);
        homeUsers = [
          PlexHomeUser.fromJson({'id': 2, 'uuid': 'member', 'title': 'Bo', 'thumb': ''}),
        ];
        for (final (uuid, held) in [('u', true), ('member', true), ('stranger', false)]) {
          final plex = _Plex();
          plex.account = {...plex.account, 'uuid': uuid};
          await pumpAuth(tester, tv, plex);
          await tester.runAsync(() async {
            final stored = PlexAccountConnection(
              id: 'plex.u',
              accountToken: 'in-use',
              clientIdentifier: 'test-client',
              accountLabel: 'Sanne',
              servers: const [],
              createdAt: DateTime(2026),
            );
            await connections.upsert(stored);
            await plexHome.refresh(stored);
          });
          plex.token = _token;
          await press(tester, LogicalKeyboardKey.select);
          plex.token = null;
          await answer(tester, t.auth.otherAccount);
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await settle(tester);
          expect(plex.signedOut, held ? isEmpty : [_token], reason: uuid);
          expect(panel(tester), TvAuthPanelState.qr);
          expect(plex.pins, 2);
          await finish(tester);
        }
      });

      testWidgets('Back, Jellyfin, closing and leaving the app all drop the account', (tester) async {
        final ways = <String, Future<void> Function()>{
          'back': () => back(tester),
          'system back': () async {
            await tester.binding.handlePopRoute();
            await settle(tester);
          },
          'jellyfin': () async {
            await press(tester, LogicalKeyboardKey.arrowLeft);
            expect(focused(), t.auth.connectToJellyfin);
            await press(tester, LogicalKeyboardKey.select);
          },
          'close': () async => tester.pumpWidget(const SizedBox.shrink()),
          'background': () async {
            lifecycle(tester, [
              AppLifecycleState.inactive,
              AppLifecycleState.hidden,
              AppLifecycleState.paused,
              AppLifecycleState.hidden,
              AppLifecycleState.inactive,
              AppLifecycleState.resumed,
            ]);
            await settle(tester);
          },
        };
        for (final MapEntry(key: way, value: leave) in ways.entries) {
          for (final asked in [true, false]) {
            final plex = _Plex()..token = _token;
            if (!asked) plex.identity = Completer();
            await pumpAuth(tester, tv, plex, jellyfin: (_) async => null);
            await press(tester, LogicalKeyboardKey.select);
            if (asked) expect(panel(tester), TvAuthPanelState.confirming);
            if (!asked) {
              expect(panel(tester), TvAuthPanelState.waiting);
              expect(find.text(t.auth.checkingAccount), findsOneWidget);
              if (way == 'back') await picture(tester, '${tv.name}-en-1.0-checking');
              if (way == 'jellyfin') await press(tester, LogicalKeyboardKey.arrowDown);
            }
            if (!asked && way == 'jellyfin') {
              await press(tester, LogicalKeyboardKey.select);
            } else {
              await leave();
            }
            await tester.pump(const Duration(seconds: 1));
            expect(plex.signedOut, [_token], reason: '$way asked=$asked');
            expect(await saved(tester), isEmpty, reason: way);
            if (way != 'close') {
              expect(panel(tester), TvAuthPanelState.initial, reason: '$way asked=$asked');
              expect(focused(), isNotNull, reason: way);
            }
            // The name arriving late brings nothing back.
            if (!asked) {
              plex.identity!.complete(_Plex._json(plex.account));
              await settle(tester);
              if (way != 'close') expect(panel(tester), TvAuthPanelState.initial, reason: way);
            }
            expect(plex.requests.where((r) => r.url.path.endsWith('/resources')), isEmpty);
            await finish(tester);
          }
        }
      });

      testWidgets('an old account check that fails late leaves the next question alone', (tester) async {
        final first = Completer<http.Response>();
        final plex = _Plex()
          ..token = _token
          ..identity = first;
        await pumpAuth(tester, tv, plex);
        await press(tester, LogicalKeyboardKey.select);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focused(), t.common.retry);
        plex
          ..identity = null
          ..token = 'tweede-token';
        await press(tester, LogicalKeyboardKey.select);
        expect(panel(tester), TvAuthPanelState.confirming);
        expect(plex.signedOut, [_token]);
        first.complete(_Plex._json({}, 500));
        await settle(tester);
        expect(panel(tester), TvAuthPanelState.confirming);
        expect(plex.signedOut, [_token]);
        await finish(tester);
        expect(plex.signedOut, [_token, 'tweede-token']);
      });

      testWidgets('an account that cannot be named is refused, with Try again', (tester) async {
        for (final broken in <void Function(_Plex)>[
          (plex) => plex.identityStatus = 500,
          (plex) => plex.identityStatus = 401,
          (plex) => plex.account = {'uuid': 'u'},
          (plex) => plex.account = {'username': '\u200b\u202e \n', 'uuid': 'u'},
          (plex) => plex.account = {'username': 7, 'title': <String>[], 'uuid': 'u'},
        ]) {
          final plex = _Plex()..token = _token;
          broken(plex);
          await pumpAuth(tester, tv, plex);
          await press(tester, LogicalKeyboardKey.select);
          expect(panel(tester), TvAuthPanelState.plexError);
          expect(find.text(t.auth.accountCheckFailed), findsOneWidget);
          await picture(tester, '${tv.name}-en-1.0-unnamed');
          expect(plex.signedOut, [_token]);
          expect(await saved(tester), isEmpty);
          expect(plex.requests.where((r) => r.url.path.endsWith('/resources')), isEmpty);

          plex.token = null;
          await press(tester, LogicalKeyboardKey.arrowRight);
          expect(focused(), t.auth.tryAgain);
          await press(tester, LogicalKeyboardKey.select);
          expect(panel(tester), TvAuthPanelState.qr);
          expect(plex.pins, 2);
          await finish(tester);
        }
      });

      testWidgets('expired and timed out: the code is gone and Try again is one step away', (tester) async {
        for (final expired in [true, false]) {
          final plex = _Plex()..expiresIn = expired ? 1800 : 2;
          await pumpAuth(tester, tv, plex);
          await press(tester, LogicalKeyboardKey.select);
          expect(find.text(_code), findsOneWidget);
          plex.expired = expired;
          // Real clock: the poll compares wall time.
          if (!expired) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2100)));
          await tester.pump(const Duration(seconds: 6));
          await settle(tester);
          expect(panel(tester), expired ? TvAuthPanelState.plexError : TvAuthPanelState.timedOut);
          if (expired) await picture(tester, '${tv.name}-en-1.0-expired');
          expect(find.text(_code), findsNothing);
          expect(find.byType(QrImageView), findsNothing);
          expect(focused(), isNotNull);
          plex.expired = false;
          await press(tester, LogicalKeyboardKey.arrowRight);
          expect(focused(), t.auth.tryAgain);
          await press(tester, LogicalKeyboardKey.select);
          expect(find.text('N002'), findsOneWidget);
          await finish(tester);
        }
      });

      testWidgets('Retry takes the old code away at once, and its late token counts for nothing', (tester) async {
        final plex = await reach(tester, tv, TvAuthPanelState.qr);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focused(), t.common.retry);
        plex.pin = Completer();
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(find.text(_code), findsNothing);
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text(t.auth.preparingCode), findsOneWidget);
        expect(find.text(t.auth.waitingForAuth), findsNothing);
        plex.pin!.complete(plex.okPin);
        await settle(tester);
        expect(find.text('N002'), findsOneWidget);
        await finish(tester);
      });

      testWidgets('a token for an abandoned code is signed out and asks nothing', (tester) async {
        final plex = _Plex()..poll = Completer();
        await pumpAuth(tester, tv, plex, jellyfin: (_) async => null);
        await press(tester, LogicalKeyboardKey.select);
        expect(panel(tester), TvAuthPanelState.qr);
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focused(), t.auth.connectToJellyfin);
        await press(tester, LogicalKeyboardKey.select);
        plex.poll!.complete(_Plex._json({'authToken': _token}));
        await settle(tester);
        expect(panel(tester), TvAuthPanelState.initial);
        expect(plex.signedOut, [_token]);
        expect(await saved(tester), isEmpty);
        expect(LogRedactionManager.redact('x $_token'), isNot(contains(_token)));
        await finish(tester);
      });

      testWidgets('the longest name a stranger can pick still leaves both answers on screen', (tester) async {
        for (final textScale in [1.0, 1.3, 2.0]) {
          final plex = _Plex()
            ..token = _token
            ..account = {'username': '${'W' * 400}\n<b>vet</b>', 'email': _email, 'uuid': 'u'};
          await pumpAuth(tester, tv, plex, textScale: textScale);
          await press(tester, LogicalKeyboardKey.select);
          expect(tester.takeException(), isNull);
          await picture(tester, '${tv.name}-en-$textScale-longname');
          final inside = tester.getRect(find.byKey(const ValueKey('tv-auth-panel-confirming')));
          for (final text in ['Sign in as ', t.auth.confirmAccountContinue, t.auth.otherAccount, 's•••@e•••.com']) {
            final rect = tester.getRect(find.textContaining(text, findRichText: true).last);
            expect(inside.contains(rect.topLeft) && inside.contains(rect.bottomRight), isTrue, reason: text);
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
