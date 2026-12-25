// De setState-aanroepen achter een await in dit bestand staan achter
// _isCurrentAttempt, en die begint met `mounted &&`. De linter herkent alleen een
// letterlijke mounted-controle, dus hij ziet de guard niet.
// ignore_for_file: use-setstate-synchronously

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../exceptions/media_server_exceptions.dart';
import '../../i18n/strings.g.dart';
import '../../services/plex_auth_service.dart';
import '../../focus/focusable_button.dart';
import '../../media/media_backend.dart';
import '../../theme/mono_theme.dart';
import '../../theme/mono_tokens.dart';
import '../../widgets/backend_badge.dart';
import '../../utils/app_logger.dart';
import '../../utils/error_message_utils.dart';
import '../../utils/platform_detector.dart';

enum PlexPinAuthVisualState { initial, waiting, qr, error, timedOut }

class PlexPinAuthShellScope {
  const PlexPinAuthShellScope({
    required this.state,
    required this.activeBody,
    required this.startQr,
    required this.switchToJellyfin,
  });

  final PlexPinAuthVisualState state;
  final Widget? activeBody;
  final VoidCallback startQr;
  final VoidCallback? switchToJellyfin;
}

typedef PlexPinAuthShellBuilder = Widget Function(BuildContext context, PlexPinAuthShellScope scope);

/// Self-contained Plex PIN/QR auth flow.
///
/// Renders the polling UI (QR code or browser-waiting spinner) once an
/// auth attempt is started via [PlexPinAuthFlowController.startBrowser] /
/// [PlexPinAuthFlowController.startQr]. When polling resolves successfully
/// it invokes [onTokenReceived(token)]; the parent decides what to do next
/// (the legacy [AuthScreen] connects to all servers + navigates to
/// MainScreen, while [AddPlexAccountScreen] pops with success or routes
/// into the borrow flow).
///
/// Both screens previously implemented this flow inline — same `PlexAuthService`
/// orchestration, same QR widget, same browser-waiting state. Extracting
/// here removes ~300 lines of duplicate UI code and centralises the
/// poll-cancel-retry plumbing.
class PlexPinAuthFlow extends StatefulWidget {
  /// Fires when the user successfully claims the PIN. The token is the raw
  /// `X-Plex-Token` value — parent code is responsible for exchanging it
  /// for a [PlexAccountConnection] (account label + servers list).
  final Future<void> Function(String token) onTokenReceived;

  /// QR size on mobile / narrow layouts.
  final double mobileQrSize;

  /// QR size on desktop / wide layouts (where the auth screen has more
  /// horizontal room). The two-column login screen uses 300; the bottom-sheet
  /// add-account screen uses 200.
  final double desktopQrSize;

  /// When `true` and running on TV, auto-start the QR flow on first build so
  /// the user doesn't have to navigate to the QR button with the remote.
  final bool autoStartQrOnTV;

  /// Override the QR-vs-browser default before any user interaction. Useful
  /// for callers that want to force one mode (the add-account screen
  /// auto-starts QR on TV; the legacy login screen offers both).
  final bool? initialUseQr;

  /// Optional builder for the initial action buttons. The default (`null`)
  /// shows two buttons — "Sign in with Plex" (browser) and "Show QR Code".
  /// Pass a custom builder when the parent wants to integrate the buttons
  /// into a richer layout (extra Jellyfin button, debug button, branding).
  ///
  /// `clearError` wipes any lingering Plex error text — call it from buttons
  /// that route the user away from the Plex flow so a stale red message
  /// doesn't hang around underneath an unrelated screen.
  final Widget Function(
    BuildContext context,
    VoidCallback startBrowser,
    VoidCallback startQr,
    bool busy,
    VoidCallback clearError,
  )?
  initialButtonsBuilder;

  /// When non-null, the sign-in offers a way out to the other backend — both
  /// while the PIN is outstanding and after it times out. Kept as a callback
  /// so this widget stays independent of [AuthScreen]; [AddPlexAccountScreen]
  /// passes nothing and keeps its current behaviour.
  final VoidCallback? onSwitchToJellyfin;

  /// Optional presentation shell for surfaces that own their surrounding
  /// actions. The callbacks remain wired to this flow so callers cannot start
  /// a second PIN state machine or bypass attempt cancellation.
  final PlexPinAuthShellBuilder? shellBuilder;

  /// Injection seam for widget tests that need to drive the polling UI
  /// without reaching plex.tv. Production always gets [PlexAuthService.create].
  @visibleForTesting
  final Future<PlexAuthService> Function()? authServiceFactory;

  /// Keeps the real five-minute Plex window in production while allowing
  /// widget tests to reach the timeout presentation deterministically.
  @visibleForTesting
  final Duration pollTimeout;

  const PlexPinAuthFlow({
    super.key,
    required this.onTokenReceived,
    this.mobileQrSize = 200,
    this.desktopQrSize = 300,
    this.autoStartQrOnTV = true,
    this.initialUseQr,
    this.initialButtonsBuilder,
    this.onSwitchToJellyfin,
    this.shellBuilder,
    this.authServiceFactory,
    this.pollTimeout = const Duration(minutes: 5),
  });

  @override
  State<PlexPinAuthFlow> createState() => _PlexPinAuthFlowState();
}

class _PlexPinAuthFlowState extends State<PlexPinAuthFlow> {
  PlexAuthService? _authService;
  Future<PlexAuthService?>? _starting;
  bool _isPolling = false;
  bool _useQr = false;
  String? _qrAuthUrl;
  int _attemptId = 0;
  String? _errorMessage;

  /// True when the last attempt ended because the PIN was never claimed (as
  /// opposed to a hard failure). That case is recoverable and almost always
  /// means the user signed in somewhere it couldn't count — e.g. typing
  /// Jellyfin credentials into plex.tv — so it gets actions, not just text.
  bool _timedOut = false;

  @override
  void initState() {
    super.initState();
    _useQr = widget.initialUseQr ?? PlatformDetector.isTV();
    unawaited(_initService());
  }

  Future<void> _initService() async {
    try {
      if (await _service() == null) return;
    } catch (e) {
      // Not shown yet: a press on the Plex row tries again and does say so.
      appLogger.w('Plex auth service failed to start', error: e);
      return;
    }
    if (widget.autoStartQrOnTV && PlatformDetector.isTV()) {
      unawaited(_start(useQr: true));
    }
  }

  /// The service, started if it is not there yet. Null once this widget is gone.
  Future<PlexAuthService?> _service() async {
    if (_authService case final ready?) return ready;
    try {
      return await (_starting ??= _createService());
    } finally {
      _starting = null;
    }
  }

  Future<PlexAuthService?> _createService() async {
    final svc = await (widget.authServiceFactory ?? PlexAuthService.create)();
    if (!mounted) {
      svc.dispose();
      return null;
    }
    setState(() => _authService = svc);
    return svc;
  }

  @override
  void dispose() {
    _attemptId++;
    _authService?.dispose();
    super.dispose();
  }

  Future<void> _start({required bool useQr}) async {
    final attemptId = ++_attemptId;
    setState(() {
      _useQr = useQr;
      _isPolling = true;
      _errorMessage = null;
      _timedOut = false;
      _qrAuthUrl = null;
    });

    try {
      final svc = _authService ?? await _service();
      if (svc == null || !_isCurrentAttempt(attemptId)) return;
      final pinData = await svc.createPin();
      if (!_isCurrentAttempt(attemptId)) return;
      final pinId = pinData['id'] as int;
      final pinCode = pinData['code'] as String;
      final url = svc.getAuthUrl(pinCode);

      if (!_isCurrentAttempt(attemptId)) return;
      if (useQr) {
        setState(() => _qrAuthUrl = url);
      } else {
        final uri = Uri.parse(url);
        try {
          final mode = PlatformDetector.isTV() ? LaunchMode.inAppWebView : LaunchMode.inAppBrowserView;
          await launchUrl(uri, mode: mode);
        } catch (_) {
          // Chrome Custom Tabs may not be available — fall back to default
          // external browser.
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      }

      final token = await svc.pollPinUntilClaimed(
        pinId,
        timeout: widget.pollTimeout,
        shouldCancel: () => attemptId != _attemptId,
      );
      if (!_isCurrentAttempt(attemptId)) return;

      if (token == null) {
        setState(() {
          _isPolling = false;
          _qrAuthUrl = null;
          _errorMessage = t.auth.authenticationTimeout;
          _timedOut = true;
        });
        return;
      }

      // Auto-close the in-app browser on mobile (no-op on desktop / when
      // already closed).
      if (!useQr) {
        try {
          await closeInAppWebView();
        } catch (_) {}
      }

      if (!_isCurrentAttempt(attemptId)) return;
      setState(() {
        _qrAuthUrl = null;
      });
      await widget.onTokenReceived(token);
      if (!_isCurrentAttempt(attemptId)) return;
      setState(() {
        _isPolling = false;
      });
    } catch (e) {
      appLogger.w('Plex PIN auth failed', error: e);
      if (!_isCurrentAttempt(attemptId)) return;
      setState(() {
        _isPolling = false;
        _qrAuthUrl = null;
        _errorMessage = _authErrorMessage(e);
        _timedOut = false;
      });
    }
  }

  String _authErrorMessage(Object error) {
    // The one auth failure with a more specific, actionable message than
    // friendlyError's generic "Authentication failed" — everything else
    // delegates.
    if (error is MediaServerPinExpiredException) return t.addServer.pinExpired;
    return friendlyError(error);
  }

  bool _isCurrentAttempt(int attemptId) => mounted && attemptId == _attemptId;

  void _clearError() {
    if (_errorMessage == null && !_timedOut) return;
    setState(() {
      _errorMessage = null;
      _timedOut = false;
    });
  }

  void _switchToJellyfin() {
    final onSwitch = widget.onSwitchToJellyfin;
    if (onSwitch == null) return;
    // Abandon the Plex attempt first. The parent pushes the Jellyfin route on
    // top of this widget, so it stays alive and polling; a PIN claimed after
    // the user walked away would fire `onTokenReceived` and navigate out from
    // under whatever they are typing. Bumping the attempt id makes
    // `shouldCancel` true and orphans any in-flight poll result.
    _attemptId++;
    setState(() {
      _isPolling = false;
      _qrAuthUrl = null;
      _errorMessage = null;
      _timedOut = false;
    });
    onSwitch();
  }

  /// Single rendering of the error state. On a timeout it's not just red text:
  /// the user gets a retry and — when the parent offered one — a route to the
  /// other backend, because "the PIN was never claimed" usually means they were
  /// never going to succeed on Plex in the first place.
  Widget _buildErrorBlock(ThemeData theme, {bool includeJellyfinEscape = true, bool inShell = false}) {
    // The shell is the television panel, read from across the room: the theme's
    // error red is too dark there.
    final ink = !inShell
        ? theme.colorScheme.error
        : tokens(context).isLight
        ? kNoticeErrorLight
        : kNoticeErrorDark;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        Text(
          _errorMessage!,
          style: TextStyle(color: ink),
          textAlign: TextAlign.center,
        ),
        if (_timedOut) ...[
          const SizedBox(height: 16),
          AutomationNode(
            id: AutomationIds.authRetry,
            role: 'button',
            child: FocusableButton(
              onPressed: _retry,
              child: FilledButton(
                onPressed: _retry,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(t.auth.tryAgain),
              ),
            ),
          ),
          if (includeJellyfinEscape && widget.onSwitchToJellyfin != null) ...[
            const SizedBox(height: 8),
            FocusableButton(
              onPressed: _switchToJellyfin,
              child: OutlinedButton.icon(
                onPressed: _switchToJellyfin,
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                icon: const BackendBadge(backend: MediaBackend.jellyfin, size: 18),
                label: Text(t.auth.usingJellyfinInstead),
              ),
            ),
          ],
        ],
      ],
    );
  }

  /// The same escape hatch as in [_buildErrorBlock], but offered *while* the
  /// PIN is still outstanding. Someone who typed Jellyfin credentials on
  /// plex.tv will never claim this PIN, and waiting out the five-minute poll
  /// to be told so reads as a broken app (App Review 2.1(a) twice over).
  /// Deliberately a quiet text button — the PIN/QR stays the main event.
  Widget? _buildJellyfinEscape() {
    if (widget.onSwitchToJellyfin == null) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: AutomationNode(
        id: AutomationIds.authChoice,
        instance: 'jellyfin',
        role: 'button',
        state: () => {'enabled': true},
        child: FocusableButton(
          onPressed: _switchToJellyfin,
          child: TextButton.icon(
            onPressed: _switchToJellyfin,
            icon: const BackendBadge(backend: MediaBackend.jellyfin, size: 16),
            label: Text(t.auth.usingJellyfinInstead, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }

  void _retry() {
    final useQr = _useQr;
    _attemptId++;
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) unawaited(_start(useQr: useQr));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shellBuilder = widget.shellBuilder;

    if (shellBuilder != null) {
      final isDesktop = MediaQuery.sizeOf(context).width > 700;
      final Widget? activeBody;
      final PlexPinAuthVisualState state;
      if (_isPolling) {
        if (_useQr && _qrAuthUrl != null) {
          activeBody = _buildQr(theme, isDesktop ? widget.desktopQrSize : widget.mobileQrSize, inShell: true);
          state = PlexPinAuthVisualState.qr;
        } else {
          activeBody = _buildBrowserWaiting(theme, includeJellyfinEscape: false);
          state = PlexPinAuthVisualState.waiting;
        }
      } else if (_errorMessage != null) {
        activeBody = _buildErrorBlock(theme, includeJellyfinEscape: false, inShell: true);
        state = _timedOut ? PlexPinAuthVisualState.timedOut : PlexPinAuthVisualState.error;
      } else {
        activeBody = null;
        state = PlexPinAuthVisualState.initial;
      }

      return shellBuilder(
        context,
        PlexPinAuthShellScope(
          state: state,
          activeBody: activeBody,
          startQr: () => _start(useQr: true),
          switchToJellyfin: widget.onSwitchToJellyfin == null ? null : _switchToJellyfin,
        ),
      );
    }

    if (_isPolling) {
      final isDesktop = MediaQuery.sizeOf(context).width > 700;
      if (_useQr && _qrAuthUrl != null) {
        return _buildQr(theme, isDesktop ? widget.desktopQrSize : widget.mobileQrSize);
      }
      return _buildBrowserWaiting(theme);
    }

    final builder = widget.initialButtonsBuilder ?? _defaultInitialButtons;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        builder(context, () => _start(useQr: false), () => _start(useQr: true), _authService == null, _clearError),
        if (_errorMessage != null) ...[const SizedBox(height: 16), _buildErrorBlock(theme)],
      ],
    );
  }

  Widget _defaultInitialButtons(
    BuildContext context,
    VoidCallback browser,
    VoidCallback qr,
    bool busy,
    VoidCallback clearError,
  ) {
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        FocusableButton(
          onPressed: busy ? null : browser,
          child: FilledButton(onPressed: busy ? null : browser, child: Text(t.auth.signInWithPlex)),
        ),
        const SizedBox(height: 12),
        FocusableButton(
          onPressed: busy ? null : qr,
          child: OutlinedButton(onPressed: busy ? null : qr, child: Text(t.auth.showQRCode)),
        ),
      ],
    );
  }

  Widget _buildQr(ThemeData theme, double qrSize, {bool inShell = false}) {
    final jellyfinEscape = inShell ? null : _buildJellyfinEscape();
    // Tight SizedBox so ancestors that measure intrinsics (e.g.
    // SliverFillRemaining with hasScrollBody: false) never recurse into
    // QrImageView's internal LayoutBuilder, which doesn't support them.
    final code = SizedBox.square(
      dimension: qrSize,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(tokens(context).radiusMd),
        child: QrImageView(data: _qrAuthUrl!, size: qrSize, version: QrVersions.auto, backgroundColor: Colors.white),
      ),
    );
    return Column(
      mainAxisSize: .min,
      children: [
        Text(
          t.auth.scanQRToSignIn,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 24),
        // The shell's panel has a fixed height: with large text the code gives
        // way, so that it and Retry both stay whole.
        if (inShell)
          Flexible(
            child: Center(
              heightFactor: 1,
              child: FittedBox(fit: BoxFit.scaleDown, child: code),
            ),
          )
        else
          Center(child: code),
        const SizedBox(height: 24),
        AutomationNode(
          id: AutomationIds.authRetry,
          role: 'button',
          child: FocusableButton(
            onPressed: _retry,
            child: OutlinedButton(
              onPressed: _retry,
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24)),
              child: Text(t.common.retry),
            ),
          ),
        ),
        ?jellyfinEscape,
        if (_errorMessage != null) ...[const SizedBox(height: 12), _buildErrorBlock(theme)],
      ],
    );
  }

  Widget _buildBrowserWaiting(ThemeData theme, {bool includeJellyfinEscape = true}) {
    final jellyfinEscape = includeJellyfinEscape ? _buildJellyfinEscape() : null;
    return Column(
      mainAxisSize: .min,
      children: [
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 16),
        Text(
          t.auth.waitingForAuth,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 16),
        AutomationNode(
          id: AutomationIds.authRetry,
          role: 'button',
          child: FocusableButton(
            onPressed: _retry,
            child: OutlinedButton(
              onPressed: _retry,
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24)),
              child: Text(t.common.retry),
            ),
          ),
        ),
        ?jellyfinEscape,
        if (_errorMessage != null) ...[const SizedBox(height: 12), _buildErrorBlock(theme)],
      ],
    );
  }
}
