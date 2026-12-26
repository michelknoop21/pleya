import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../connection/connection.dart';
import '../exceptions/media_server_exceptions.dart';
import '../main.dart' show rootNavigatorKey;
import '../navigation/navigation_tabs.dart';
import '../navigation/profile_navigation_scope.dart';
import '../profiles/active_profile_binder.dart';
import '../profiles/active_profile_provider.dart';
import '../profiles/profile.dart';
import '../profiles/profile_connection.dart';
import '../profiles/profile_registry.dart';
import '../providers/seerr_provider.dart';
import '../screens/settings/connection_persistence.dart';
import '../services/jellyfin_auth_service.dart';
import '../services/pleya_server_auth_service.dart';
import '../services/seerr/seerr_constants.dart';
import 'automation_ids.dart';
import 'automation_navigation_hooks.dart';
import 'automation_screen.dart';

/// Polls for [rootNavigatorKey]'s context becoming available — the same
/// "polled, never a sleep" style [handleAutomationOpen] already uses for
/// screen readiness. `/v1/signin`/`/v1/connections/seed` run as the very
/// next setup step after `launch`, and `/v1/health` only proves the
/// automation HTTP server itself is bound, not that the widget tree has
/// painted its first frame — on iOS-sim that gap was wide enough for a
/// single unretried check to fail every run.
/// Loopback-only guard for every `base_url` this control plane accepts —
/// shared by [handleAutomationSignIn] and [handleAutomationConnectionsSeed]
/// so the two endpoints can never drift into two subtly different SSRF
/// boundaries. Pleya Verify's automation sign-in exists to reach the local
/// fixture server: `{{fixture}}` always resolves to a literal
/// `http://127.0.0.1:<port>` (see `resolvePlaceholders` in
/// `pleya_verify/runner/lib/src/engine/run_scenario.dart`), never a real
/// server anywhere else. Accepting an arbitrary caller-supplied origin here
/// would turn a loopback-only automation endpoint into an open proxy that
/// probes, logs into, and persists credentials against whatever URL it is
/// handed — including a LAN host, a cloud metadata service, or anything
/// else reachable from wherever the app happens to be running.
///
/// Checked before any network call or persistence happens, and deliberately
/// conservative: `http` only (never `https`, which nothing on this path
/// needs), and a literal loopback address, never a hostname — resolving
/// `localhost` still means trusting whatever `/etc/hosts` or the resolver
/// says, and a literal check has no such dependency. Returns an error
/// message when [rawUrl] is not an accepted loopback origin, `null` when it
/// is.
String? rejectNonLoopbackBaseUrl(String rawUrl) {
  final uri = Uri.tryParse(rawUrl);
  if (uri == null) return '"$rawUrl" is not a valid URL';
  if (uri.scheme != 'http') {
    return 'base_url must be a plain http:// loopback address — got scheme "${uri.scheme}" ($rawUrl)';
  }
  if (uri.host != '127.0.0.1' && uri.host != '::1') {
    return 'base_url must point at a literal loopback address (127.0.0.1 or ::1) — got host "${uri.host}" ($rawUrl)';
  }
  if (!uri.hasPort || uri.port <= 0 || uri.port > 65535) {
    return 'base_url must include a valid port ($rawUrl)';
  }
  return null;
}

Future<BuildContext?> _waitForRootContext({Duration timeout = const Duration(seconds: 5)}) async {
  final deadline = DateTime.now().add(timeout);
  while (true) {
    final context = rootNavigatorKey.currentContext;
    if (context != null && context.mounted) return context;
    if (DateTime.now().isAfter(deadline)) return null;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

Future<BuildContext?> _waitForProfileContext({Duration timeout = const Duration(seconds: 5)}) async {
  final deadline = DateTime.now().add(timeout);
  while (true) {
    final context = profileNavigationRegistry.navigator?.context;
    if (context != null && context.mounted) return context;
    if (DateTime.now().isAfter(deadline)) return null;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

/// `POST /v1/signin` body: `{"base_url", "username", "password",
/// "setup_code"?}`. Drives the exact chain
/// `lib/screens/settings/add_pleya_server_screen.dart`'s `_submit()`/
/// `_persist()` use — probe -> login/setup (the server's own
/// `auth.setup_required` decides which) -> persist -> bind, creating the
/// first local profile when none is active yet. No second connection
/// architecture: same [PleyaServerAuthService], same
/// [persistAndBindConnection].
///
/// Uses [rootNavigatorKey]'s context, not `profileNavigationRegistry`'s:
/// this can run *before* any profile session exists (it may create the very
/// first one), and `profileNavigationRegistry` only attaches once a profile
/// session is mounted. Same seam `main.dart`'s `_rootPinPrompt` already uses
/// for exactly that reason.
Future<Map<String, Object?>> handleAutomationSignIn(Map<String, Object?> body) async {
  final baseUrlInput = body['base_url'] as String?;
  final username = body['username'] as String?;
  final password = body['password'] as String?;
  if (baseUrlInput == null || username == null || password == null) {
    return {'ok': false, 'error': 'base_url, username and password are required'};
  }

  if (body['backend'] == 'jellyfin') {
    return _signInJellyfin(baseUrlInput, username: username, password: password);
  }

  final String baseUrl;
  try {
    baseUrl = PleyaServerAuthService.normaliseBaseUrl(baseUrlInput);
  } on MediaServerException catch (e) {
    return {'ok': false, 'error': e.toString()};
  }
  final rejectedBaseUrl = rejectNonLoopbackBaseUrl(baseUrl);
  if (rejectedBaseUrl != null) return {'ok': false, 'error': rejectedBaseUrl};

  final context = await _waitForRootContext();
  if (context == null) {
    return {'ok': false, 'error': 'no root context available yet — the app has not finished booting'};
  }

  final auth = PleyaServerAuthService();
  try {
    final info = await auth.probe(baseUrl);
    final authResult = info.auth.setupRequired
        ? await auth.completeSetup(
            baseUrl: baseUrl,
            setupCode: body['setup_code'] as String? ?? '',
            username: username,
            password: password,
          )
        : await auth.login(baseUrl: baseUrl, username: username, password: password);

    final detail = await auth.fetchServerDetail(baseUrl: baseUrl, accessToken: authResult.tokens.accessToken);
    if (!context.mounted) return {'ok': false, 'error': 'context unmounted mid-signin'};

    final connection = PleyaServerConnection(
      id: pleyaServerConnectionId(serverId: authResult.info.serverId, userId: authResult.userId),
      baseUrl: baseUrl,
      serverId: authResult.info.serverId,
      serverName: detail?.name.isNotEmpty == true ? detail!.name : 'Pleya Server',
      userName: authResult.userName,
      refreshToken: authResult.tokens.refreshToken,
      role: authResult.role,
      status: ConnectionStatus.online,
      createdAt: DateTime.now(),
      lastAuthenticatedAt: DateTime.now(),
    );

    return await _persistPleyaConnection(context, connection);
  } on MediaServerException catch (e) {
    return {'ok': false, 'error': e.toString()};
  }
}

/// `POST /v1/signin` with `"backend": "jellyfin"`: the chain of
/// `add_jellyfin_screen.dart`, against the fixture's fake Jellyfin. Pleya
/// Protocol has no scores, so a scenario about scores needs this backend.
Future<Map<String, Object?>> _signInJellyfin(
  String baseUrl, {
  required String username,
  required String password,
}) async {
  final rejectedBaseUrl = rejectNonLoopbackBaseUrl(baseUrl);
  if (rejectedBaseUrl != null) return {'ok': false, 'error': rejectedBaseUrl};
  final context = await _waitForRootContext();
  if (context == null) {
    return {'ok': false, 'error': 'no root context available yet — the app has not finished booting'};
  }
  final auth = JellyfinConnectionAuthService(clientName: 'Pleya', clientVersion: 'verify', deviceName: 'Pleya Verify');
  try {
    final connection = await auth.authenticateByName(
      baseUrl: baseUrl,
      username: username,
      password: password,
      deviceId: 'pleya-verify',
    );
    if (!context.mounted) return {'ok': false, 'error': 'context unmounted mid-signin'};
    return await _persistConnectionAndBindProfile(
      context,
      connection,
      userToken: connection.accessToken,
      userIdentifier: connection.userId,
      userName: connection.userName,
      serverName: connection.serverName,
    );
  } on MediaServerException catch (e) {
    return {'ok': false, 'error': e.toString()};
  }
}

/// `POST /v1/connections/seed` body: `{"base_url", "server_id", "user_id",
/// "server_name", "user_name", "refresh_token"}`. The fast path for a
/// scenario that only needs *a* connection to exist and doesn't care to
/// re-prove the sign-in UI on every run: skips the probe/login HTTP round
/// trip and persists a [PleyaServerConnection] built straight from the
/// caller's own knowledge of the fixture it already seeded. Shares
/// [_persistConnectionAndBindProfile] with `/v1/signin` — the two endpoints
/// differ only in how the connection gets built, not in what happens to it
/// afterward.
Future<Map<String, Object?>> handleAutomationConnectionsSeed(Map<String, Object?> body) async {
  final baseUrl = body['base_url'] as String?;
  final serverId = body['server_id'] as String?;
  final serverName = body['server_name'] as String?;
  final userName = body['user_name'] as String?;
  final userId = body['user_id'] as String?;
  final refreshToken = body['refresh_token'] as String?;
  if (baseUrl == null || serverId == null || serverName == null || userName == null || refreshToken == null) {
    return {'ok': false, 'error': 'base_url, server_id, server_name, user_name and refresh_token are required'};
  }
  final rejectedBaseUrl = rejectNonLoopbackBaseUrl(baseUrl);
  if (rejectedBaseUrl != null) return {'ok': false, 'error': rejectedBaseUrl};

  final context = await _waitForRootContext();
  if (context == null) {
    return {'ok': false, 'error': 'no root context available yet — the app has not finished booting'};
  }

  final connection = PleyaServerConnection(
    id: pleyaServerConnectionId(serverId: serverId, userId: userId),
    baseUrl: baseUrl,
    serverId: serverId,
    serverName: serverName,
    userName: userName,
    refreshToken: refreshToken,
    status: ConnectionStatus.online,
    createdAt: DateTime.now(),
    lastAuthenticatedAt: DateTime.now(),
  );

  if (!context.mounted) return {'ok': false, 'error': 'context unmounted mid-signin'};
  return _persistPleyaConnection(context, connection);
}

/// `POST /v1/seerr/seed`: connects the active profile's [SeerrProvider] to a
/// fixture Seerr server without driving the Settings form. It deliberately
/// calls the same test/commit pair as that form; this only makes the
/// Seerr-gated Aanvragen destination reachable to a touch scenario.
Future<Map<String, Object?>> handleAutomationSeedSeerr(Map<String, Object?> body) async {
  final baseUrl = body['base_url'] as String?;
  final apiKey = body['api_key'] as String?;
  if (baseUrl == null || apiKey == null) {
    return {'ok': false, 'error': 'base_url and api_key are required'};
  }
  final rejectedBaseUrl = rejectNonLoopbackBaseUrl(baseUrl);
  if (rejectedBaseUrl != null) return {'ok': false, 'error': rejectedBaseUrl};

  final context = await _waitForProfileContext();
  if (context == null || !context.mounted) {
    return {'ok': false, 'error': 'no profile session is mounted yet — sign in first'};
  }

  try {
    // Inside the try: a session tree without a SeerrProvider is a failed seed, answered
    // like every other failure of this endpoint, not an empty 500.
    final provider = context.read<SeerrProvider>();
    final result = await provider.test(baseUrl: baseUrl, mode: SeerrAuthMode.apiKey, apiKey: apiKey);
    // The test is a network round trip; committing to a provider whose session went away
    // during it would store the credentials for a profile nobody is looking at.
    if (!context.mounted) return {'ok': false, 'error': 'profile session unmounted during the seerr test'};
    await provider.commit(result.session);
  } on Exception catch (e) {
    return {'ok': false, 'error': 'seerr connect failed: $e'};
  }
  return {'ok': true};
}

/// Shared tail of `/v1/signin` and `/v1/connections/seed`: persist
/// [connection], creating the first local profile if none is active yet
/// (mirrors `add_pleya_server_screen.dart`'s `_persist()`), then
/// `rebindIfActive` when the newly bound profile is the active one.
Future<Map<String, Object?>> _persistPleyaConnection(BuildContext context, PleyaServerConnection connection) =>
    _persistConnectionAndBindProfile(
      context,
      connection,
      // The refresh token is the only credential there is; the access token
      // is minted per session and would be stale before the next launch.
      userToken: connection.refreshToken,
      userIdentifier: connection.serverId,
      userName: connection.userName,
      serverName: connection.serverName,
    );

Future<Map<String, Object?>> _persistConnectionAndBindProfile(
  BuildContext context,
  Connection connection, {
  required String userToken,
  required String userIdentifier,
  required String userName,
  required String serverName,
}) async {
  final activeProvider = context.read<ActiveProfileProvider>();
  await activeProvider.initialize();
  if (!context.mounted) return {'ok': false, 'error': 'context unmounted mid-signin'};

  var boundProfile = activeProvider.active;
  final createdFirstProfile = boundProfile == null;
  if (boundProfile == null) {
    final now = DateTime.now();
    final profile = Profile.local(
      id: 'local-${const Uuid().v4()}',
      displayName: userName.isNotEmpty ? userName : serverName,
      sortOrder: now.millisecondsSinceEpoch,
      createdAt: now,
    );
    await context.read<ProfileRegistry>().upsert(profile);
    await activeProvider.activate(profile);
    if (!context.mounted) return {'ok': false, 'error': 'context unmounted mid-signin'};
    boundProfile = activeProvider.active ?? profile;
  }

  final bindProfile = boundProfile;
  final boundToActive = bindProfile.id == activeProvider.activeId;

  await persistAndBindConnection(
    context: context,
    connection: connection,
    bindToProfile: ProfileConnection(
      profileId: bindProfile.id,
      connectionId: connection.id,
      userToken: userToken,
      userIdentifier: userIdentifier,
      tokenAcquiredAt: DateTime.now(),
    ),
    addToManager: null,
  );

  if (!context.mounted) return {'ok': false, 'error': 'context unmounted mid-signin'};
  if (boundToActive) {
    await context.read<ActiveProfileBinder>().rebindIfActive(bindProfile.id);
  }

  // A real user reaches this exact state by tapping through AddPleyaServerScreen/
  // AddJellyfinScreen, which pop back into AuthScreen, and AuthScreen's own
  // handler pushes ProfileSessionScreen once the first profile is bound
  // (lib/screens/auth_screen.dart:182-184). This endpoint never goes through
  // that screen, so nothing else ever fires that transition — without this,
  // the app is left showing AuthScreen forever with a fully bound profile
  // underneath it. Routed through AutomationNavigationHooks rather than a
  // hardcoded `Navigator.pushReplacement(..., ProfileSessionScreen())` here:
  // that widget's full provider tree only exists in the real app. When
  // AuthScreen has not built yet the hook keeps the request for it; when
  // SetupScreen already took the new connection into a session by itself,
  // there is nothing left to hand off.
  if (createdFirstProfile && profileNavigationRegistry.navigator == null) {
    AutomationNavigationHooks.instance.handoffToFirstProfile();
  }

  return {'ok': true, 'profileId': bindProfile.id, 'connectionId': connection.id};
}

/// The only screens `/v1/open` currently knows how to reach a
/// [NavigationTabId] for — `screen.main` needs no tab switch (it's the
/// always-mounted container), and `screen.media_detail` needs an item id
/// `/v1/open` doesn't accept yet, so it fails clearly rather than guessing.
const Map<String, NavigationTabId> _screenToTab = {
  AutomationIds.screenDiscover: NavigationTabId.discover,
  AutomationIds.screenLibraries: NavigationTabId.libraries,
  // The fase-2 landings. Mapped so a scenario reaches them the way the app
  // does, through `_selectTab`, rather than by tapping a bar slot at
  // coordinates that shift the moment the tabset changes.
  AutomationIds.screenSeries: NavigationTabId.series,
  AutomationIds.screenMovies: NavigationTabId.movies,
  AutomationIds.screenRequests: NavigationTabId.requests,
};

/// `POST /v1/open` body: `{"screen": "screen.discover", "timeoutMs"?}`.
/// Drives [AutomationNavigationHooks] — the exact `_selectTab` the sidebar's
/// own tab bar calls, not a second navigation path — then waits for that
/// screen's `AutomationScreen` to report ready via
/// [AutomationScreenRegistry] (polled, matching `AutomationWait`'s style —
/// never a sleep).
///
/// Uses `profileNavigationRegistry`'s context, not [rootNavigatorKey]'s: that
/// registry only attaches once a profile session is mounted
/// (`profile_session_screen.dart`), which is exactly the precondition for
/// "open a screen inside the app" to mean anything — before that, this fails
/// with a clear error instead of pushing on a null/wrong navigator.
Future<Map<String, Object?>> handleAutomationOpen(Map<String, Object?> body) async {
  final screen = body['screen'] as String?;
  if (screen == null) return {'ok': false, 'error': 'screen is required'};

  // `/v1/signin` returns before `ProfileSessionScreen` has attached its navigator, so a
  // scenario that opens a screen straight after signing in has to wait for it, exactly like
  // `/v1/seerr/seed` does.
  final timeoutMs = (body['timeoutMs'] as num?)?.toInt() ?? 5000;
  if (await _waitForProfileContext(timeout: Duration(milliseconds: timeoutMs)) == null) {
    return {'ok': false, 'error': 'no profile session is mounted yet — sign in first'};
  }

  if (screen != AutomationIds.screenMain) {
    final tab = _screenToTab[screen];
    if (tab == null) {
      return {'ok': false, 'error': 'unsupported screen "$screen" — no nav-tab mapping registered for it yet'};
    }
    final selected = AutomationNavigationHooks.instance.selectTab(tab);
    if (selected == null) {
      return {'ok': false, 'error': 'MainScreen is not mounted to open a tab on'};
    }
    if (!selected) {
      return {'ok': false, 'error': 'destination "$screen" is not available on this platform'};
    }
  }

  final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
  while (true) {
    final entry = AutomationScreenRegistry.instance.snapshot().firstWhereOrNull((s) => s['id'] == screen);
    if (entry != null && entry['ready'] == true) return {'ok': true, 'screen': screen};
    if (DateTime.now().isAfter(deadline)) {
      return {'ok': false, 'error': 'timeout waiting for "$screen" to become ready'};
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}
