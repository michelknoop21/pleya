// De setState-aanroepen achter een await in dit bestand staan achter
// _isCurrentAttempt, en die begint met `mounted &&`. De linter herkent alleen een
// letterlijke mounted-controle, dus hij ziet de guard niet.
// ignore_for_file: use-setstate-synchronously

import 'dart:async';
import 'dart:math';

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
import '../../widgets/loading_indicator_box.dart';
import '../../utils/app_logger.dart';
import '../../utils/error_message_utils.dart';
import '../../utils/log_redaction_manager.dart';
import '../../utils/platform_detector.dart';
import '../../utils/plex_account_identity.dart';

enum PlexPinAuthVisualState { initial, waiting, qr, confirming, error, timedOut }

class PlexPinAuthShellScope {
  const PlexPinAuthShellScope({
    required this.state,
    required this.activeBody,
    required this.startQr,
    required this.switchToJellyfin,
    this.cancelConfirmation,
  });

  final PlexPinAuthVisualState state;
  final Widget? activeBody;
  final VoidCallback startQr;
  final VoidCallback? switchToJellyfin;

  /// Set while an account waits for the viewer's answer. Back then belongs to
  /// that question: it drops the account and returns to [initial].
  final VoidCallback? cancelConfirmation;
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
/// On a television the flow asks one thing more. Its QR code and the code
/// beside it are one short PIN, which somebody else in the room (or a lucky
/// guess) can claim first, and the television would then sign in to *their*
/// account. So there the flow holds the token in memory, asks "Sign in as
/// …?", and calls [onTokenReceived] only after Continue. Every other way out
/// drops the token and signs it out at plex.tv.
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

  /// Whether this device may already hold the account behind a refused token.
  /// Such a token is only forgotten, not signed out: see
  /// [ConnectionRegistry.mayHoldPlexAccount].
  final Future<bool> Function(String token, String? accountUuid)? mayHoldAccount;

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
    this.mayHoldAccount,
    this.authServiceFactory,
    this.pollTimeout = const Duration(minutes: 5),
  });

  @override
  State<PlexPinAuthFlow> createState() => _PlexPinAuthFlowState();
}

/// A claimed PIN whose account nobody has confirmed yet. Lives in memory only.
class _PendingSignIn {
  _PendingSignIn(this._token);

  String? _token;

  /// Who it is, once plex.tv has said so.
  PlexAccountIdentity? identity;

  /// Continue was pressed; the token is still here while an earlier sign-out
  /// finishes.
  bool confirmed = false;

  bool get isOpen => _token != null;

  String get token => _token!;

  /// Hands the token over once; after this nothing here can use or drop it.
  String take() {
    final token = _token!;
    _token = null;
    return token;
  }
}

class _PlexPinAuthFlowState extends State<PlexPinAuthFlow> with WidgetsBindingObserver {
  /// A television QR code. Twice this on the panel, and it leaves room for the
  /// code beside it.
  static const _tvQrSize = 160.0;

  /// How long the remote's OK must have been quiet before it can answer the
  /// question. The question replaces a screen that also had a button under the
  /// remote, without the viewer asking for it, so a press or the second half
  /// of a double press may be meant for what was there before. Counted from
  /// the frame that shows the question, and again after every OK that comes
  /// too early: see [_guardQuestion].
  static const _confirmGuard = Duration(milliseconds: 700);

  PlexAuthService? _authService;
  Future<PlexAuthService?>? _starting;
  bool _isPolling = false;
  bool _useQr = false;
  String? _qrAuthUrl;

  /// The short code on a television, always the one inside [_qrAuthUrl].
  String? _linkCode;
  _PendingSignIn? _pending;
  bool _confirmArmed = false;
  Timer? _confirmGuardTimer;
  final _continueFocus = FocusNode(debugLabel: 'plexContinue');

  /// The sign-outs of dropped tokens, while they run. Never fails. Shared,
  /// because the next sign-in may be on another screen than the last one.
  static Future<void>? _signingOut;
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
    WidgetsBinding.instance.addObserver(this);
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
    WidgetsBinding.instance.removeObserver(this);
    _attemptId++;
    _confirmGuardTimer?.cancel();
    _continueFocus.dispose();
    _dropPending();
    final service = _authService;
    if (_signingOut case final signingOut? when service != null) {
      unawaited(signingOut.whenComplete(service.dispose));
    } else {
      service?.dispose();
    }
    super.dispose();
  }

  /// Leaving the app is an answer to an open question: nobody comes back later
  /// to an account that has been waiting on the television. `paused` only,
  /// because a return passes through `hidden` again. A code that is still open
  /// stays open, so the question can also arrive while the app is away; it then
  /// starts listening only after the return.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final pending = _pending;
    if (pending == null || !pending.isOpen || pending.confirmed) return;
    if (state == AppLifecycleState.paused) _cancelConfirmation();
    if (state == AppLifecycleState.resumed && pending.identity != null) _askInNextFrame();
  }

  /// Forgets an account that was not confirmed.
  void _dropPending() {
    final pending = _pending;
    _pending = null;
    _confirmGuardTimer?.cancel();
    _confirmArmed = false;
    final service = _authService;
    if (pending == null || !pending.isOpen || service == null) return;
    _signOut(service, pending.take(), pending.identity?.uuid);
  }

  void _signOut(PlexAuthService service, String token, String? accountUuid) {
    LogRedactionManager.registerToken(token);
    final mayHold = widget.mayHoldAccount;
    Future<void> run() async {
      try {
        if (mayHold != null && await mayHold(token, accountUuid)) return;
        await service.signOut(token);
      } catch (e) {
        appLogger.w('Plex sign-out of an unconfirmed account failed', error: e);
      }
    }

    final previous = _signingOut;
    late final Future<void> current;
    current = Future.wait([?previous, run()]).whenComplete(() {
      if (identical(_signingOut, current)) _signingOut = null;
    });
    _signingOut = current;
  }

  Future<void> _start({required bool useQr}) async {
    final attemptId = ++_attemptId;
    final onTv = PlatformDetector.isTV();
    final shortCode = onTv && useQr;
    _dropPending();
    setState(() {
      _useQr = useQr;
      _isPolling = true;
      _errorMessage = null;
      _timedOut = false;
      _qrAuthUrl = null;
      _linkCode = null;
    });

    try {
      final svc = _authService ?? await _service();
      if (svc == null || !_isCurrentAttempt(attemptId)) return;
      // The next account may be the same one: let the sign-out land first, so
      // that it cannot take the new session with it.
      if (_signingOut case final signingOut?) {
        await signingOut;
        if (!_isCurrentAttempt(attemptId)) return;
      }
      final pinData = await svc.createPin(strong: !shortCode);
      if (!_isCurrentAttempt(attemptId)) return;
      final pinId = pinData['id'] as int;
      final pinCode = pinData['code'] as String;
      final url = shortCode ? PlexAuthService.getLinkUrl(pinCode) : svc.getAuthUrl(pinCode);

      if (!_isCurrentAttempt(attemptId)) return;
      if (useQr) {
        setState(() {
          _qrAuthUrl = url;
          _linkCode = shortCode ? pinCode : null;
        });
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
        timeout: shortCode ? _shortCodeTimeout(pinData['expiresIn']) : widget.pollTimeout,
        shouldCancel: () => attemptId != _attemptId,
      );
      if (!_isCurrentAttempt(attemptId)) {
        // Claimed just as the viewer turned away from this code.
        if (onTv && mounted && token != null) _signOut(svc, token, null);
        return;
      }

      if (token == null) {
        setState(() {
          _isPolling = false;
          _qrAuthUrl = null;
          _linkCode = null;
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
      if (onTv) {
        await _askWhoseAccount(svc, token, attemptId);
        return;
      }
      setState(() {
        _qrAuthUrl = null;
      });
      await _handOver(token, attemptId);
    } catch (e) {
      _failAttempt(e, attemptId);
    }
  }

  Future<void> _handOver(String token, int attemptId) async {
    await widget.onTokenReceived(token);
    if (!_isCurrentAttempt(attemptId)) return;
    setState(() {
      _isPolling = false;
      _pending = null;
    });
  }

  void _failAttempt(Object error, int attemptId) {
    appLogger.w('Plex PIN auth failed', error: error);
    if (!_isCurrentAttempt(attemptId)) return;
    _dropPending();
    setState(() {
      _isPolling = false;
      _qrAuthUrl = null;
      _linkCode = null;
      _errorMessage = _authErrorMessage(error);
      _timedOut = false;
    });
  }

  /// Plex says how long a short code lives; waiting longer only leaves a dead
  /// code on screen.
  Duration _shortCodeTimeout(Object? expiresIn) {
    if (expiresIn is! num || !expiresIn.isFinite || expiresIn <= 0) return widget.pollTimeout;
    return Duration(seconds: min(expiresIn.toInt(), widget.pollTimeout.inSeconds));
  }

  /// Holds [token] and asks the viewer whether this is their account.
  Future<void> _askWhoseAccount(PlexAuthService svc, String token, int attemptId) async {
    LogRedactionManager.registerToken(token);
    final pending = _PendingSignIn(token);
    setState(() {
      _qrAuthUrl = null;
      _linkCode = null;
      _pending = pending;
    });

    PlexAccountIdentity? identity;
    try {
      identity = PlexAccountIdentity.fromUserInfo(await svc.getUserInfo(token));
    } catch (e) {
      appLogger.w('Plex account check failed', error: e);
    }
    // Whoever ended this attempt has dropped the token already.
    if (!_isCurrentAttempt(attemptId)) return;
    if (identity == null) {
      _dropPending();
      setState(() {
        _isPolling = false;
        _errorMessage = t.auth.accountCheckFailed;
        _timedOut = false;
      });
      return;
    }

    setState(() => pending.identity = identity);
    // On Continue: signing in costs one OK more than it did. What keeps a
    // blind OK from accepting a stranger's account is the guard.
    _askInNextFrame(focus: true);
  }

  /// Lets the question listen only once it is on screen: a slow television can
  /// draw it long after the state changed.
  void _askInNextFrame({bool focus = false}) {
    final attemptId = _attemptId;
    _confirmGuardTimer?.cancel();
    _confirmGuardTimer = null;
    _confirmArmed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isCurrentAttempt(attemptId) || _pending?.isOpen != true) return;
      if (focus) _continueFocus.requestFocus();
      _guardQuestion();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _guardQuestion() {
    _confirmGuardTimer?.cancel();
    _confirmGuardTimer = Timer(_confirmGuard, () => _confirmArmed = true);
  }

  /// Whether an OK is an answer. One that comes too early starts the wait
  /// again, so tapping on through the previous screen never becomes one, and
  /// the first OK after a short rest always does.
  bool _mayAnswer() {
    if (_pending?.isOpen != true) return false;
    if (_confirmArmed) return true;
    // Null until the question has been drawn; the frame starts the wait then.
    if (_confirmGuardTimer != null) _guardQuestion();
    return false;
  }

  Future<void> _confirmAccount() async {
    final pending = _pending;
    if (pending == null || pending.confirmed || !_mayAnswer()) return;
    final attemptId = _attemptId;
    setState(() => pending.confirmed = true);
    // A code given up just now may have been claimed with this same account:
    // its sign-out must not land after this sign-in.
    if (_signingOut case final signingOut?) {
      await signingOut;
      if (!_isCurrentAttempt(attemptId)) return;
    }
    final token = pending.take();
    setState(() {});
    try {
      await _handOver(token, attemptId);
    } catch (e) {
      _failAttempt(e, attemptId);
    }
  }

  void _refuseAccount() {
    if (!_mayAnswer()) return;
    unawaited(_start(useQr: _useQr));
  }

  void _cancelConfirmation() {
    if (!mounted) return;
    _resetAttempt();
  }

  /// Back to the choice, with nothing left of the attempt that was running.
  void _resetAttempt() {
    _attemptId++;
    _dropPending();
    setState(() {
      _isPolling = false;
      _qrAuthUrl = null;
      _linkCode = null;
      _errorMessage = null;
      _timedOut = false;
    });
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
    _resetAttempt();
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
        // On a television every failure leaves a button under the remote: an
        // expired code has nothing else in this panel to press.
        if (_timedOut || PlatformDetector.isTV()) ...[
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
          if (_timedOut && includeJellyfinEscape && widget.onSwitchToJellyfin != null) ...[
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
    // The old code leaves the television at once.
    if (PlatformDetector.isTV()) {
      unawaited(_start(useQr: useQr));
      return;
    }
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
        if (_pending?.identity case final identity?) {
          activeBody = _buildConfirmation(theme, identity, inShell: true);
          state = PlexPinAuthVisualState.confirming;
        } else if (_useQr && _qrAuthUrl != null) {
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
          cancelConfirmation: _pending?.isOpen == true ? _cancelConfirmation : null,
        ),
      );
    }

    if (_isPolling) {
      if (_pending?.identity case final identity?) return _buildConfirmation(theme, identity);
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
    if (_linkCode case final linkCode?) return _buildLinkCode(theme, linkCode, inShell: inShell);
    final jellyfinEscape = inShell ? null : _buildJellyfinEscape();
    // Tight SizedBox so ancestors that measure intrinsics (e.g.
    // SliverFillRemaining with hasScrollBody: false) never recurse into
    // QrImageView's internal LayoutBuilder, which doesn't support them.
    final code = _buildQrImage(qrSize);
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
        _buildRetryButton(),
        ?jellyfinEscape,
        if (_errorMessage != null) ...[const SizedBox(height: 12), _buildErrorBlock(theme)],
      ],
    );
  }

  Widget _buildQrImage(double size) => SizedBox.square(
    dimension: size,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(tokens(context).radiusMd),
      child: QrImageView(data: _qrAuthUrl!, size: size, version: QrVersions.auto, backgroundColor: Colors.white),
    ),
  );

  /// The television's two ways to one short PIN: scan it, or type it.
  Widget _buildLinkCode(ThemeData theme, String linkCode, {required bool inShell}) {
    final muted = theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.7));
    final typed = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: Column(
        mainAxisSize: .min,
        children: [
          Text(
            t.auth.plexLinkInstructions(url: PlexAuthService.linkPage),
            textAlign: TextAlign.center,
            style: muted,
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              // letterSpacing adds a trailing gap after the last glyph;
              // matching left padding keeps the code optically centered.
              padding: const EdgeInsets.only(left: 12),
              // Read out one character at a time, not as a word. Nothing in
              // the app copies the semantics tree to a log or to automation.
              child: Text(
                linkCode,
                semanticsLabel: linkCode.split('').join(' '),
                maxLines: 1,
                style: theme.textTheme.displayLarge?.copyWith(
                  fontFamily: 'monospace',
                  fontWeight: .bold,
                  letterSpacing: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final row = Row(
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: _buildQrImage(_tvQrSize)),
        const SizedBox(width: 20),
        Expanded(
          child: Center(
            heightFactor: 1,
            child: FittedBox(fit: BoxFit.scaleDown, child: typed),
          ),
        ),
      ],
    );
    return Column(
      mainAxisSize: .min,
      children: [
        Text(t.auth.scanQRToSignIn, textAlign: TextAlign.center, style: muted),
        const SizedBox(height: 20),
        // The shell's panel has a fixed height: with large text the codes give
        // way, so that they and Retry all stay whole.
        if (inShell) Flexible(child: row) else row,
        const SizedBox(height: 20),
        _buildRetryButton(),
        if (_errorMessage != null) ...[const SizedBox(height: 12), _buildErrorBlock(theme)],
      ],
    );
  }

  /// "Sign in as …?". The name is plex.tv's word for whoever claimed the code:
  /// see [PlexAccountIdentity] for what may reach the screen.
  Widget _buildConfirmation(ThemeData theme, PlexAccountIdentity identity, {bool inShell = false}) {
    final open = _pending?.isOpen == true;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.7);
    final question = Column(
      mainAxisSize: .min,
      children: [
        Text(
          // Isolated, so that a right-to-left name cannot turn the question.
          t.auth.confirmAccountTitle(name: '\u2068${identity.name}\u2069'),
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.headlineSmall,
        ),
        if (identity.maskedEmail case final email?) ...[
          const SizedBox(height: 6),
          Text(
            email,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(color: muted),
          ),
        ],
        const SizedBox(height: 12),
        if (open && _pending?.confirmed != true)
          Text(
            t.auth.confirmAccountHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          )
        else
          Row(
            mainAxisAlignment: .center,
            children: [
              const LoadingIndicatorBox(size: 16),
              const SizedBox(width: 10),
              Flexible(
                child: Text(t.auth.signingIn, style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
              ),
            ],
          ),
      ],
    );
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        // The shell's panel has a fixed height. The question shrinks rather
        // than scroll: a long name must not push "Sign in as" out of sight.
        if (inShell)
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: question),
            ),
          )
        else
          question,
        const SizedBox(height: 20),
        AutomationNode(
          id: AutomationIds.authConfirm,
          role: 'button',
          child: FocusableButton(
            focusNode: _continueFocus,
            onPressed: open ? _confirmAccount : null,
            child: FilledButton(
              onPressed: open ? _confirmAccount : null,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              child: Text(t.auth.confirmAccountContinue),
            ),
          ),
        ),
        const SizedBox(height: 8),
        AutomationNode(
          id: AutomationIds.authOtherAccount,
          role: 'button',
          child: FocusableButton(
            onPressed: open ? _refuseAccount : null,
            child: OutlinedButton(
              onPressed: open ? _refuseAccount : null,
              // The default red label is too dark on a television.
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(t.auth.otherAccount),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRetryButton() => AutomationNode(
    id: AutomationIds.authRetry,
    role: 'button',
    child: FocusableButton(
      onPressed: _retry,
      child: OutlinedButton(
        onPressed: _retry,
        style: OutlinedButton.styleFrom(
          // The default red label is too dark on a television.
          foregroundColor: PlatformDetector.isTV() ? Theme.of(context).colorScheme.onSurface : null,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
        ),
        child: Text(t.common.retry),
      ),
    ),
  );

  /// What the spinner waits for. The browser line only fits the browser.
  String get _waitingText {
    if (_pending != null) return t.auth.checkingAccount;
    if (_useQr && PlatformDetector.isTV()) return t.auth.preparingCode;
    return t.auth.waitingForAuth;
  }

  Widget _buildBrowserWaiting(ThemeData theme, {bool includeJellyfinEscape = true}) {
    final jellyfinEscape = includeJellyfinEscape ? _buildJellyfinEscape() : null;
    return Column(
      mainAxisSize: .min,
      children: [
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 16),
        Text(
          _waitingText,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 16),
        _buildRetryButton(),
        ?jellyfinEscape,
        if (_errorMessage != null) ...[const SizedBox(height: 12), _buildErrorBlock(theme)],
      ],
    );
  }
}
