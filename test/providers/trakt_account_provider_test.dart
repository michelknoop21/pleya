import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/providers/trakt_account_provider.dart';
import 'package:pleya/services/base_shared_preferences_service.dart';
import 'package:pleya/services/trackers/tracker_account_store.dart';
import 'package:pleya/services/trackers/tracker_constants.dart';
import 'package:pleya/services/trackers/tracker_session.dart';
import 'package:pleya/services/trakt/trakt_client.dart';
import 'package:pleya/services/trakt/trakt_scrobble_service.dart';
import 'package:pleya/services/trakt/trakt_sync_service.dart';

import '../test_helpers/prefs.dart';

final _store = trackerAccountStore(TrackerService.trakt);

TrackerSession _session({String? username, String accessToken = 'at', String refreshToken = 'rt'}) {
  return TrackerSession(
    accessToken: accessToken,
    refreshToken: refreshToken,
    expiresAt: DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
    scope: 'public',
    createdAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    username: username,
  );
}

/// Trakt on this machine: the real clients of the provider and the services
/// end up at [answer] instead of at trakt.tv.
Future<void> _withTrakt(
  Future<(int, String)> Function(String path, Map<String, dynamic> body) answer,
  Future<void> Function() run,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final raw = await utf8.decoder.bind(request).join();
    final (status, body) = await answer(
      request.uri.path,
      raw.isEmpty ? const {} : (jsonDecode(raw) as Map).cast<String, dynamic>(),
    );
    request.response
      ..statusCode = status
      ..write(body);
    await request.response.close();
  });
  final before = HttpOverrides.current;
  HttpOverrides.global = _LocalTrakt(server.port);
  try {
    await run();
  } finally {
    HttpOverrides.global = before;
    await server.close(force: true);
  }
}

class _LocalTrakt extends HttpOverrides {
  _LocalTrakt(this.port);
  final int port;

  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = (_, _, _) => Socket.startConnect(InternetAddress.loopbackIPv4, port);
}

void main() {
  setUp(resetSharedPreferencesForTest);

  group('TraktAccountProvider', () {
    test('starts disconnected with null session', () {
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      expect(p.session, isNull);
      expect(p.isConnected, isFalse);
      expect(p.username, isNull);
      expect(p.isConnecting, isFalse);
      p.dispose();
    });

    test('onActiveProfileChanged loads stored session and notifies', () async {
      // Pre-seed the store for a specific profile uuid.
      const uuid = 'profile-1';
      await _store.save(uuid, _session(username: 'alice'));

      // Reset cached singletons so the provider reads fresh prefs state.
      BaseSharedPreferencesService.resetForTesting();

      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      var notified = 0;
      p.addListener(() => notified++);

      await p.onActiveProfileChanged(uuid);
      expect(p.isConnected, isTrue);
      expect(p.username, 'alice');
      expect(p.session?.accessToken, 'at');
      // _setSessionAndRebind notifies once.
      expect(notified, greaterThanOrEqualTo(1));

      p.dispose();
    });

    test('onActiveProfileChanged with unknown uuid clears session', () async {
      const uuid = 'profile-1';
      await _store.save(uuid, _session(username: 'alice'));
      BaseSharedPreferencesService.resetForTesting();

      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      await p.onActiveProfileChanged(uuid);
      expect(p.isConnected, isTrue);

      // Switch to a profile with no stored session.
      await p.onActiveProfileChanged('other-profile');
      expect(p.isConnected, isFalse);
      expect(p.username, isNull);

      p.dispose();
    });

    test('onActiveProfileChanged with null uuid loads from empty/global slot', () async {
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      await p.onActiveProfileChanged(null);
      expect(p.isConnected, isFalse);
      p.dispose();
    });

    test('disconnect with no session clears state and notifies', () async {
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      var notified = 0;
      p.addListener(() => notified++);

      await p.disconnect();
      expect(p.isConnected, isFalse);
      expect(p.session, isNull);
      // _setSessionAndRebind always notifies.
      expect(notified, 1);

      p.dispose();
    });

    test('late refresh update after disconnect does not restore session', () async {
      const uuid = 'profile-1';
      await _store.save(uuid, _session(username: 'alice'));
      BaseSharedPreferencesService.resetForTesting();

      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      await p.onActiveProfileChanged(uuid);
      final staleGeneration = p.debugBindingGenerationForTesting;

      await p.disconnect();
      expect(p.isConnected, isFalse);
      expect(await _store.load(uuid), isNull);

      p.debugHandleSessionUpdatedForTesting(
        uuid,
        staleGeneration,
        _session(accessToken: 'late-at', refreshToken: 'late-rt', username: 'alice'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(p.isConnected, isFalse);
      expect(await _store.load(uuid), isNull);

      p.dispose();
    });

    test('cancelConnect is a no-op when not connecting', () {
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      // Should not throw when no completer exists.
      expect(() => p.cancelConnect(), returnsNormally);
      expect(p.isConnecting, isFalse);
      p.dispose();
    });

    test('safeNotifyListeners after dispose is a no-op', () async {
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      p.dispose();
      // After dispose, calling onActiveProfileChanged still runs the rebind
      // path; safeNotifyListeners must swallow the post-dispose notification
      // without throwing.
      await p.onActiveProfileChanged('any-uuid');
    });
  });

  group('TraktAccountProvider against a slow Trakt', () {
    setUp(TraktClient.debugResetRefreshPause);

    test('disconnect is durable here before Trakt answers, and says what Trakt answered', () async {
      for (final (status, confirmed) in [(200, true), (503, false)]) {
        await _store.save('p1', _session(username: 'alice'));
        final asked = Completer<Map<String, dynamic>>();
        final gate = Completer<void>();
        await _withTrakt(
          (path, body) async {
            if (path != '/oauth/revoke') return (200, '[]');
            asked.complete(body);
            await gate.future;
            return (status, '');
          },
          () async {
            final p = TraktAccountProvider(kidsProfileCheck: () async => false);
            await p.onActiveProfileChanged('p1');
            final disconnecting = p.disconnect();
            expect((await asked.future)['token'], 'at', reason: 'the token comes from memory');

            expect(await _store.load('p1'), isNull);
            final restarted = TraktAccountProvider(kidsProfileCheck: () async => false);
            await restarted.onActiveProfileChanged('p1');
            expect(restarted.isConnected, isFalse, reason: 'after a restart');
            await p.onActiveProfileChanged('p2');
            await p.onActiveProfileChanged('p1');
            expect(p.isConnected, isFalse, reason: 'after switching away and back');

            gate.complete();
            expect(await disconnecting, confirmed);
            expect(await _store.load('p1'), isNull);
            restarted.dispose();
            p.dispose();
          },
        );
      }
    });

    /// Starts a refresh for `p1`, runs [meanwhile] while Trakt works on it, and
    /// lets it answer.
    Future<void> refreshDuring(Future<void> Function(TraktAccountProvider p) meanwhile) async {
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final asked = Completer<void>();
      final gate = Completer<void>();
      await _store.save(
        'p1',
        TrackerSession(accessToken: 'at', refreshToken: 'rt', expiresAt: now - 60, scope: 'public', createdAt: now),
      );
      await _withTrakt(
        (path, body) async {
          if (path != '/oauth/token') return (200, '[]');
          if (!asked.isCompleted) asked.complete();
          await gate.future;
          return (200, jsonEncode({'access_token': 'at2', 'refresh_token': 'rt2', 'expires_in': 86400}));
        },
        () async {
          final p = TraktAccountProvider(kidsProfileCheck: () async => false);
          await p.onActiveProfileChanged('p1');
          final reading = TraktSyncService.instance.library.seen(expectUser: 'p1');
          await asked.future;
          await meanwhile(p);
          gate.complete();
          await reading;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        },
      );
    }

    test('a pair that arrives after a profile switch is kept for its own profile', () async {
      await refreshDuring((p) async {
        addTearDown(p.dispose);
        await p.onActiveProfileChanged('p2');
      });
      expect((await _store.load('p1'))?.refreshToken, 'rt2');
      expect(await _store.load('p2'), isNull);
    });

    test('also when the provider is gone by then', () async {
      await refreshDuring((p) async => p.dispose());
      expect((await _store.load('p1'))?.refreshToken, 'rt2');
    });

    test('back on the same profile the running session gets the new pair too', () async {
      late TraktAccountProvider provider;
      await refreshDuring((p) async {
        provider = p;
        await p.onActiveProfileChanged('p2');
        await p.onActiveProfileChanged('p1');
        expect(p.session?.refreshToken, 'rt');
      });
      expect(provider.session?.refreshToken, 'rt2');
      provider.dispose();
    });

    test('a pair that arrives after a disconnect or a new link is dropped', () async {
      await refreshDuring((p) async {
        addTearDown(p.dispose);
        await p.disconnect();
      });
      expect(await _store.load('p1'), isNull);

      await refreshDuring((p) async {
        addTearDown(p.dispose);
        await p.disconnect();
        await _store.save('p1', _session(accessToken: 'new-at', refreshToken: 'new-rt'));
      });
      expect((await _store.load('p1'))?.refreshToken, 'new-rt');
    });

    test('both clients have the new pair before it is written', () async {
      await _store.save('p1', _session());
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      await p.onActiveProfileChanged('p1');
      var stored = false;
      final saving = p
          .debugHandleSessionUpdatedForTesting('p1', p.debugBindingGenerationForTesting, _session(refreshToken: 'rt2'))
          .then((_) => stored = true);
      expect(TraktSyncService.instance.debugSession?.refreshToken, 'rt2');
      expect(TraktScrobbleService.instance.debugSession?.refreshToken, 'rt2');
      expect(stored, isFalse);
      await saving;
      p.dispose();
    });
  });

  group('TraktAccountProvider kids gate', () {
    Future<void> seed(String uuid) async {
      await _store.save(uuid, _session(username: 'alice'));
      BaseSharedPreferencesService.resetForTesting();
    }

    test('an adult profile binds its stored session to the services', () async {
      await seed('adult');
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      await p.onActiveProfileChanged('adult');
      expect(p.isConnected, isTrue);
      expect(p.isKidsProfile, isFalse);
      expect(TraktScrobbleService.instance.hasClient, isTrue);
      expect(TraktSyncService.instance.hasClient, isTrue);
      p.dispose();
    });

    test('a kids profile gets no session and no service client, and the stored session stays', () async {
      await seed('kid');
      final p = TraktAccountProvider(kidsProfileCheck: () async => true);
      await p.onActiveProfileChanged('kid');
      expect(p.isConnected, isFalse);
      expect(p.isKidsProfile, isTrue);
      expect(TraktScrobbleService.instance.hasClient, isFalse);
      expect(TraktSyncService.instance.hasClient, isFalse);
      expect(await _store.load('kid'), isNotNull);
      p.dispose();
    });

    test('a failing check fails closed', () async {
      await seed('kid');
      final p = TraktAccountProvider(kidsProfileCheck: () async => throw StateError('prefs unavailable'));
      await p.onActiveProfileChanged('kid');
      expect(p.isConnected, isFalse);
      expect(p.isKidsProfile, isTrue);
      expect(TraktScrobbleService.instance.hasClient, isFalse);
      p.dispose();
    });

    test('the adult client is unbound before the kids check answers', () async {
      await seed('adult');
      final gate = Completer<bool>();
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      await p.onActiveProfileChanged('adult');
      expect(TraktScrobbleService.instance.hasClient, isTrue);

      p.debugSetKidsProfileCheckForTesting(() => gate.future);
      final switching = p.onActiveProfileChanged('adult');
      expect(TraktScrobbleService.instance.hasClient, isFalse);
      expect(TraktSyncService.instance.hasClient, isFalse);
      gate.complete(false);
      await switching;
      p.dispose();
    });

    test('switching the kids switch on stops scrobble and sync without removing the session', () async {
      await seed('adult');
      var kids = false;
      final p = TraktAccountProvider(kidsProfileCheck: () async => kids);
      await p.onActiveProfileChanged('adult');
      expect(TraktScrobbleService.instance.hasClient, isTrue);

      kids = true;
      await p.reevaluateKidsGate();
      expect(p.isKidsProfile, isTrue);
      expect(TraktScrobbleService.instance.hasClient, isFalse);
      expect(await _store.load('adult'), isNotNull);

      kids = false;
      await p.reevaluateKidsGate();
      expect(p.isConnected, isTrue);
      expect(TraktScrobbleService.instance.hasClient, isTrue);
      p.dispose();
    });

    test('connect refuses on a kids profile', () async {
      final p = TraktAccountProvider(kidsProfileCheck: () async => true);
      await p.onActiveProfileChanged('kid');
      var codeShown = false;
      expect(await p.connect(onCodeReady: (_) => codeShown = true), isFalse);
      expect(codeShown, isFalse);
      expect(p.isConnecting, isFalse);
      p.dispose();
    });

    test('the refreshed pair is written before the services use it', () async {
      await seed('adult');
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      await p.onActiveProfileChanged('adult');
      final generation = p.debugBindingGenerationForTesting;
      await p.debugHandleSessionUpdatedForTesting(
        'adult',
        generation,
        _session(accessToken: 'at2', refreshToken: 'rt2', username: 'alice'),
      );
      expect((await _store.load('adult'))?.refreshToken, 'rt2');
      p.dispose();
    });

    test('a refreshed pair on its way when the kids switch goes on is still written', () async {
      await seed('adult');
      var kids = false;
      final p = TraktAccountProvider(kidsProfileCheck: () async => kids);
      await p.onActiveProfileChanged('adult');
      final generation = p.debugBindingGenerationForTesting;

      kids = true;
      await p.reevaluateKidsGate();
      expect(p.debugBindingGenerationForTesting, generation);

      await p.debugHandleSessionUpdatedForTesting(
        'adult',
        generation,
        _session(accessToken: 'at3', refreshToken: 'rt3', username: 'alice'),
      );
      expect((await _store.load('adult'))?.refreshToken, 'rt3');
      expect(p.isConnected, isFalse);
      expect(TraktScrobbleService.instance.hasClient, isFalse);
      p.dispose();
    });

    test('disposing an old provider unbinds only what is still its own', () async {
      await seed('adult');
      final first = TraktAccountProvider(kidsProfileCheck: () async => false);
      await first.onActiveProfileChanged('adult');
      final second = TraktAccountProvider(kidsProfileCheck: () async => false);
      await second.onActiveProfileChanged('adult');

      first.dispose();
      expect(TraktScrobbleService.instance.hasClient, isTrue);

      second.dispose();
      expect(TraktScrobbleService.instance.hasClient, isFalse);
      expect(TraktSyncService.instance.hasClient, isFalse);
    });

    test('a kids profile that never reads its provider still ends the adult binding when it is created', () async {
      await seed('adult');
      final adult = TraktAccountProvider(kidsProfileCheck: () async => false);
      await adult.onActiveProfileChanged('adult');
      expect(TraktScrobbleService.instance.hasClient, isTrue);

      // The profile session creates the kids provider (lazy: false) and then
      // disposes the adult one.
      final kid = TraktAccountProvider(kidsProfileCheck: () async => true);
      final hydrating = kid.onActiveProfileChanged('kid');
      adult.dispose();
      await hydrating;

      expect(TraktScrobbleService.instance.hasClient, isFalse);
      expect(TraktSyncService.instance.hasClient, isFalse);
      kid.dispose();
    });

    test('a disconnect or invalidation during a rebind cancels the bind', () async {
      await seed('adult');
      final gate = Completer<bool>();
      final p = TraktAccountProvider(kidsProfileCheck: () => gate.future);
      final rebinding = p.onActiveProfileChanged('adult');

      p.debugBumpGenerationForTesting();
      gate.complete(false);
      await rebinding;

      expect(p.isConnected, isFalse);
      expect(TraktScrobbleService.instance.hasClient, isFalse);
      p.dispose();
    });

    test('the kids shield wins over a bind that happened while the check ran', () async {
      await seed('adult');
      final gate = Completer<bool>();
      final p = TraktAccountProvider(kidsProfileCheck: () async => false);
      await p.onActiveProfileChanged('adult');
      expect(TraktScrobbleService.instance.hasClient, isTrue);

      p.debugSetKidsProfileCheckForTesting(() => gate.future);
      final gating = p.reevaluateKidsGate();
      p.debugBumpGenerationForTesting();
      gate.complete(true);
      await gating;

      expect(p.isKidsProfile, isTrue);
      expect(p.isConnected, isFalse);
      expect(TraktScrobbleService.instance.hasClient, isFalse);
      p.dispose();
    });
  });
}
