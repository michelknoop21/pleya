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
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection.dart';
import 'package:pleya/screens/settings/add_plex_account_screen.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';

void main() {
  const plexId = 'plex.6bf2014a773a93f8';
  final created = DateTime(2026, 1, 1);

  group('profileAlreadyUsesConnection', () {
    test('a Plex Home profile already owns its parent account', () {
      // Signing into the account a Home profile belongs to must not route
      // into the borrow step: every candidate from that account is filtered
      // out there, which left an empty "Nothing to borrow yet" page.
      final michel = Profile.plexHome(
        id: 'plex-home-$plexId-6bf2014a773a93f8',
        displayName: 'Michel',
        parentConnectionId: plexId,
        createdAt: created,
      );

      expect(profileAlreadyUsesConnection(michel, plexId, const []), isTrue);
    });

    test('a stored profile connection to the account counts as owned', () {
      final local = Profile.local(id: 'local-a', displayName: 'A', createdAt: created);
      const pcs = [ProfileConnection(profileId: 'local-a', connectionId: plexId, userIdentifier: 'u1')];

      expect(profileAlreadyUsesConnection(local, plexId, pcs), isTrue);
    });

    test('another profile\'s row or another account does not count', () {
      final local = Profile.local(id: 'local-a', displayName: 'A', createdAt: created);
      const pcs = [
        ProfileConnection(profileId: 'local-b', connectionId: plexId, userIdentifier: 'u1'),
        ProfileConnection(profileId: 'local-a', connectionId: 'plex.other', userIdentifier: 'u2'),
      ];

      expect(profileAlreadyUsesConnection(local, plexId, pcs), isFalse);
    });
  });

  group('on a television', () {
    setUpAll(loadAppFontsForGoldens);
    setUp(() {
      resetSharedPreferencesForTest();
      LocaleSettings.setLocaleSync(AppLocale.en);
    });

    for (final (tv, size) in [('Android TV', const Size(960, 540)), ('Apple TV', const Size(1038, 584))]) {
      for (final textScale in [1.0, 1.3]) {
        testWidgets('$tv at $textScale: code and QR, then the question, before anything is saved', (tester) async {
          tv == 'Apple TV'
              ? TvDetectionService.debugSetAppleTVOverride(true)
              : TvDetectionService.debugSetTVOverride(true);
          addTearDown(() {
            TvDetectionService.debugSetAppleTVOverride(null);
            TvDetectionService.debugSetTVOverride(null);
          });
          tester.view.physicalSize = size * 2;
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);

          final db = AppDatabase.forTesting(NativeDatabase.memory());
          addTearDown(db.close);
          final connections = ConnectionRegistry(db);
          String? token;
          final requests = <http.Request>[];
          Future<PlexAuthService> service() async => PlexAuthService.forTesting(
            http: MediaServerHttpClient(
              client: MockClient((request) async {
                requests.add(request);
                final body = switch (request) {
                  http.Request(method: 'POST') => {'id': 1, 'code': 'X7Q4'},
                  http.Request(method: 'DELETE') => const <String, Object?>{},
                  _ when request.url.path.endsWith('/user') => {
                    'username': 'Sanne',
                    'email': 'sanne@example.com',
                    'uuid': 'u',
                  },
                  _ when request.url.path.contains('/pins/') => {'authToken': token},
                  _ => throw http.ClientException('no servers today'),
                };
                return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
              }),
            ),
          );
          Iterable<String> asked(String end) =>
              requests.map((r) => '${r.method} ${r.url.path}').where((r) => r.endsWith(end));

          Future<void> settle() async {
            for (var i = 0; i < 8; i++) {
              await tester.pump(const Duration(milliseconds: 60));
            }
          }

          final theme = monoTheme(dark: true);
          final navigator = GlobalKey<NavigatorState>();
          final shot = GlobalKey();
          await tester.pumpWidget(
            TranslationProvider(
              child: Provider<ConnectionRegistry>.value(
                value: connections,
                child: RepaintBoundary(
                  key: shot,
                  child: InputModeTracker(
                    child: MaterialApp(
                      debugShowCheckedModeBanner: false,
                      navigatorKey: navigator,
                      theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Inter')),
                      builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
                        child: child!,
                      ),
                      home: const Scaffold(body: SizedBox.expand()),
                    ),
                  ),
                ),
              ),
            ),
          );
          Future<void> picture(String name) async {
            final dir = Platform.environment['AN6F_SHOTS'];
            if (dir == null) return;
            await tester.runAsync(() async {
              final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
              final png = await image.toByteData(format: ui.ImageByteFormat.png);
              await File(
                '$dir/toevoegen-${tv == 'Apple TV' ? 'apple' : 'android'}-$textScale-$name.png',
              ).writeAsBytes(png!.buffer.asUint8List());
            });
          }

          void open() => unawaited(
            navigator.currentState!.push(
              MaterialPageRoute<bool>(builder: (_) => AddPlexAccountScreen(authServiceFactory: service)),
            ),
          );
          bool onScreen(Finder finder) {
            final rect = tester.getRect(finder);
            return (Offset.zero & size).contains(rect.topLeft) && (Offset.zero & size).contains(rect.bottomRight);
          }

          open();
          await settle();
          expect(tester.takeException(), isNull);
          expect(requests.first.url.query, isEmpty, reason: 'the short PIN');
          expect(onScreen(find.text('X7Q4')), isTrue);
          expect(onScreen(find.byType(QrImageView)), isTrue);
          expect(tester.getSize(find.byType(QrImageView)).shortestSide, greaterThanOrEqualTo(120));
          expect(onScreen(find.text(t.common.retry)), isTrue);
          await picture('code');

          // Back while the question is open: gone, signed out, nothing kept.
          token = 'geheim';
          await tester.pump(const Duration(seconds: 2));
          await settle();
          expect(tester.takeException(), isNull);
          expect(find.textContaining('Sanne'), findsOneWidget);
          expect(onScreen(find.text(t.auth.confirmAccountContinue)), isTrue);
          expect(onScreen(find.text(t.auth.otherAccount)), isTrue);
          expect(FocusManager.instance.primaryFocus?.debugLabel, 'plexOtherAccount');
          await picture('bevestigen');
          expect(asked('/resources'), isEmpty);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
          await tester.pump(const Duration(seconds: 1));
          await settle();
          expect(find.byType(AddPlexAccountScreen), findsNothing);
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await settle();
          expect(asked('/users/signout'), ['DELETE /api/v2/users/signout']);
          expect(await tester.runAsync(connections.list), isEmpty);

          // Again, and now Continue: only here does the page go on to save.
          open();
          await settle();
          await tester.pump(const Duration(milliseconds: 700));
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await settle();
          await tester.sendKeyEvent(LogicalKeyboardKey.select);
          await settle();
          expect(asked('/resources'), isNotEmpty);
          expect(asked('/users/signout'), hasLength(1));
          expect(find.text(t.auth.tryAgain), findsOneWidget, reason: 'the servers did not load');
          expect(FocusManager.instance.primaryFocus?.context, isNotNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 6));
        });
      }
    }
  });
}
