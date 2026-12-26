import 'package:flutter/widgets.dart';

import '../navigation/navigation_tabs.dart';

/// `POST /v1/open`'s only way to move the app to a nav tab: a hook
/// `MainScreen` registers under `kPleyaVerify`, calling the exact same
/// `_selectTab` its own tab bar calls — not a second, parallel navigation
/// path. Same register/unregister-your-own shape as
/// `ProfileNavigationRegistry.attachNavigator`/`detachNavigator`, but compared
/// with `==`: a method tear-off is a new object on every evaluation, so
/// `identical` never matched and a disposed screen kept its hook.
class AutomationNavigationHooks {
  AutomationNavigationHooks._();

  static final AutomationNavigationHooks instance = AutomationNavigationHooks._();

  bool Function(NavigationTabId tab)? _selectTab;

  void registerSelectTab(bool Function(NavigationTabId tab) selectTab) {
    _selectTab = selectTab;
  }

  void unregisterSelectTab(bool Function(NavigationTabId tab) selectTab) {
    if (_selectTab == selectTab) _selectTab = null;
  }

  /// `null` when no `MainScreen` is mounted to drive — the caller (`/v1/open`)
  /// turns that into a clear "not mounted" error, never a crash on a null
  /// hook. Otherwise the hook's own answer: `true` when the tab was
  /// selected, `false` when `MainScreen` rejected it because it is not
  /// visible in the current mode — a different, equally clear error, rather
  /// than the caller polling out a full timeout waiting for a screen that
  /// was never going to mount.
  bool? selectTab(NavigationTabId tab) => _selectTab?.call(tab);

  /// A hook `AuthScreen` registers under `kPleyaVerify`: the same
  /// push-`ProfileSessionScreen`-after-first-bind tail its own
  /// `_connectToPleyaServer`/`_connectToJellyfin` handlers run
  /// (`lib/screens/auth_screen.dart:182-184`), so `POST /v1/signin` drives
  /// it instead of hardcoding the real widget — a widget test exercising
  /// `handleAutomationSignIn` in isolation (no `AuthScreen` mounted, no
  /// `ProfileSessionScreen`'s full provider tree available) sees this as a
  /// harmless no-op rather than a crash on an unmountable widget.
  void Function()? _firstProfileHandoff;

  /// A sign-in that finished before `AuthScreen` existed. `SetupScreen` reads
  /// the connections once; when that read is still empty it replaces itself
  /// with `AuthScreen`, which registers here only once its first frame builds.
  /// A sign-in completing in between has no hook to call and nothing else in
  /// the app looks again, so the request waits for the screen instead.
  bool _handoffPending = false;

  void registerFirstProfileHandoff(void Function() handoff) {
    _firstProfileHandoff = handoff;
    if (!_handoffPending) return;
    // Registration happens in `initState`, where the navigator is locked.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_handoffPending || _firstProfileHandoff != handoff) return;
      _handoffPending = false;
      handoff();
    });
  }

  void unregisterFirstProfileHandoff(void Function() handoff) {
    if (_firstProfileHandoff == handoff) _firstProfileHandoff = null;
  }

  /// Runs the registered handoff, or keeps it for the next screen that
  /// registers one. `false` means it is still waiting.
  bool handoffToFirstProfile() {
    final hook = _firstProfileHandoff;
    if (hook == null) {
      _handoffPending = true;
      return false;
    }
    hook();
    return true;
  }

  /// A profile session mounted, so the app got there on its own: `SetupScreen`
  /// saw the new connection and went straight to it. Without this a kept
  /// handoff would fire on the `AuthScreen` of a later sign-out.
  void cancelPendingHandoff() => _handoffPending = false;
}
