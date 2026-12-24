import 'package:flutter/material.dart';

import '../focus/focusable_button.dart';
import '../focus/focusable_wrapper.dart';

/// A dialog action button that wraps [FocusableButton] around a [TextButton]
/// (or [FilledButton] when [isPrimary] is true).
///
/// Use in an [AlertDialog]'s `actions:` list — replaces the 4-line
/// `FocusableButton(onPressed: ..., child: TextButton(onPressed: ..., ...))`
/// boilerplate with a single call.
class DialogActionButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;
  final FocusNode? focusNode;
  final bool isPrimary;
  final bool autofocus;
  final VoidCallback? onNavigateUp;
  final VoidCallback? onNavigateDown;
  final VoidCallback? onNavigateLeft;
  final VoidCallback? onNavigateRight;

  const DialogActionButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.focusNode,
    this.isPrimary = false,
    this.autofocus = false,
    this.onNavigateUp,
    this.onNavigateDown,
    this.onNavigateLeft,
    this.onNavigateRight,
  });

  @override
  Widget build(BuildContext context) {
    return FocusableButton(
      focusNode: focusNode,
      autofocus: autofocus,
      onPressed: onPressed,
      mode: FocusIndicatorMode.ring,
      onNavigateUp: onNavigateUp,
      onNavigateDown: onNavigateDown,
      onNavigateLeft: onNavigateLeft,
      onNavigateRight: onNavigateRight,
      child: isPrimary
          ? FilledButton(onPressed: onPressed, child: Text(label))
          : TextButton(onPressed: onPressed, child: Text(label)),
    );
  }
}
