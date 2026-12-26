import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/profiles/plex_home_service.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/providers/companion_remote_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/playback_state_provider.dart';
import 'package:pleya/providers/user_profile_provider.dart';
import 'package:pleya/services/account_ui_actions.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:provider/provider.dart';

/// Signing out that fails on the way: the spinner goes, everything else stays.
void main() {
  late _Connections connections;
  late GlobalKey<NavigatorState> root;

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    root = GlobalKey<NavigatorState>();
  });

  /// The app as it is signed in: a page on the root navigator, with the profile
  /// session's own navigator in it.
  Future<void> startLogout(WidgetTester tester) async {
    connections = _Connections();
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ListenableProvider<UserProfileProvider>(create: (_) => _UserProfile(), dispose: (_, _) {}),
            ListenableProvider<MultiServerProvider>(create: (_) => _Servers(), dispose: (_, _) {}),
            ListenableProvider<HiddenLibrariesProvider>(create: (_) => _HiddenLibraries(), dispose: (_, _) {}),
            ListenableProvider<PlaybackStateProvider>(create: (_) => _PlaybackState(), dispose: (_, _) {}),
            ListenableProvider<CompanionRemoteProvider>(create: (_) => _CompanionRemote(), dispose: (_, _) {}),
            Provider<ConnectionRegistry>.value(value: connections),
            Provider<ProfileRegistry>.value(value: _Profiles()),
            Provider<ProfileConnectionRegistry>.value(value: _ProfileConnections()),
            Provider<PlexHomeService>.value(value: _PlexHome()),
          ],
          child: MaterialApp(
            navigatorKey: root,
            theme: monoTheme(dark: true),
            home: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (context) => TextButton(
                  onPressed: () => unawaited(AccountUiActions.logout(context).catchError((Object _) {})),
                  child: const Text('leave'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('leave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.logout).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  }

  testWidgets('leaves the page as it was', (tester) async {
    await startLogout(tester);
    connections.answer.completeError(StateError('no registry'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('leave').hitTestable(), findsOneWidget);
  });

  testWidgets('leaves a page that came on top, which cannot be closed', (tester) async {
    await startLogout(tester);
    unawaited(
      root.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const PopScope(canPop: false, child: Text('chooser'))),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    connections.answer.completeError(StateError('no registry'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('chooser').hitTestable(), findsOneWidget);
    expect(find.byType(CircularProgressIndicator, skipOffstage: false), findsNothing);
  });
}

/// The rest of the app around signing out: does nothing.
mixin _Idle {
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

mixin _IdleNotifier on _Idle implements Listenable {
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}

class _Connections with _Idle implements ConnectionRegistry {
  final answer = Completer<List<PleyaServerConnection>>();

  @override
  Future<List<PleyaServerConnection>> listPleyaServers() => answer.future;
}

class _Servers with _Idle, _IdleNotifier implements MultiServerProvider {
  @override
  MultiServerManager get serverManager => MultiServerManager();
}

class _UserProfile with _Idle, _IdleNotifier implements UserProfileProvider {}

class _HiddenLibraries with _Idle, _IdleNotifier implements HiddenLibrariesProvider {}

class _PlaybackState with _Idle, _IdleNotifier implements PlaybackStateProvider {}

class _CompanionRemote with _Idle, _IdleNotifier implements CompanionRemoteProvider {}

class _Profiles with _Idle implements ProfileRegistry {}

class _ProfileConnections with _Idle implements ProfileConnectionRegistry {}

class _PlexHome with _Idle implements PlexHomeService {}
