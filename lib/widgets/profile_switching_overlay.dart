import 'dart:async';

import 'package:flutter/material.dart';

import '../focus/focusable_button.dart';
import '../i18n/strings.g.dart';
import '../profiles/profile.dart';
import '../profiles/profile_avatar.dart';
import '../theme/mono_tokens.dart';
import '../utils/platform_detector.dart';
import 'pleya_wordmark.dart';

/// Modal Stack child shown while a profile activation is rebinding servers.
///
/// The barrier is deliberately non-dismissible, but it is never a permanent
/// trap: after [escapeAfter] a focusable Cancel button appears, so a rebind
/// that hangs on a flaky connection can still be abandoned. That matters most
/// on tvOS, where system BACK cannot exit the app and this overlay was
/// previously fully inert.
///
/// When [profile] is given on an iPhone, the overlay is the profile-loading
/// comp of the iOS northstar set (DEC-090, A-09): the lockup at the top and the
/// chosen profile's squircle avatar and name above a brand-red spinner. Every
/// other form factor (iPad, Android, desktop, tvOS), and a switch without a
/// known target, keeps the spinner with its label.
class ProfileSwitchingOverlay extends StatefulWidget {
  const ProfileSwitchingOverlay({
    super.key,
    this.onCancel,
    this.escapeAfter = const Duration(seconds: 8),
    this.profile,
  });

  final VoidCallback? onCancel;
  final Duration escapeAfter;

  /// The profile being switched to, when the caller knows it.
  final Profile? profile;

  @override
  State<ProfileSwitchingOverlay> createState() => _ProfileSwitchingOverlayState();
}

class _ProfileSwitchingOverlayState extends State<ProfileSwitchingOverlay> {
  Timer? _timer;
  bool _showCancel = false;

  @override
  void initState() {
    super.initState();
    if (widget.onCancel != null) {
      _timer = Timer(widget.escapeAfter, () {
        if (mounted) setState(() => _showCancel = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onCancel = widget.onCancel;
    final target = PlatformDetector.isIPhone(context) ? widget.profile : null;
    // The comp sits on the app's own background, so its ink follows the theme
    // (white in dark, dark in light); the plain spinner keeps its black wash
    // with white ink.
    final theme = Theme.of(context);
    final ink = target != null ? theme.colorScheme.onSurface : Colors.white;
    // Netflix-style fade to (near) black with a centered spinner + label.
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
        builder: (context, v, child) => Opacity(opacity: v, child: child),
        child: Stack(
          children: [
            ModalBarrier(
              color: target != null ? theme.scaffoldBackgroundColor.withValues(alpha: 0.95) : const Color(0xF2000000),
              dismissible: false,
            ),
            if (target != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Center(child: PleyaWordmark(height: 32, letteringColor: ink)),
                  ),
                ),
              ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (target != null) ...[
                    ProfileAvatar(
                      profile: target,
                      size: 120,
                      showLockBadge: false,
                      shape: ProfileAvatarShape.roundedSquare,
                      borderRadius: 14,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      target.displayName,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: ink, fontSize: 17),
                    ),
                    const SizedBox(height: 32),
                    // The comp has no label under the spinner; screen readers
                    // still hear what is happening.
                    Semantics(
                      container: true,
                      label: t.profiles.switchingProfile,
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: CircularProgressIndicator(color: theme.extension<MonoTokens>()?.accent ?? ink),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(width: 56, height: 56, child: CircularProgressIndicator(color: Colors.white)),
                    const SizedBox(height: 20),
                    Text(
                      t.profiles.switchingProfile,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                  ],
                  if (_showCancel && onCancel != null) ...[
                    const SizedBox(height: 28),
                    FocusableButton(
                      autofocus: true,
                      onPressed: onCancel,
                      child: TextButton(
                        onPressed: onCancel,
                        style: TextButton.styleFrom(foregroundColor: ink),
                        child: Text(t.common.cancel),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
