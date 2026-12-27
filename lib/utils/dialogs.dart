import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../automation/automation_ids.dart';
import '../automation/automation_node.dart';
import '../focus/focusable_button.dart';
import '../focus/focusable_text_field.dart';
import '../i18n/strings.g.dart';
import '../mixins/controller_disposer_mixin.dart';
import '../widgets/dialog_action_button.dart';

export 'option_picker_dialog.dart' show OptionPickerToggle, showOptionPickerDialog;

const _buttonPadding = EdgeInsets.symmetric(horizontal: 18, vertical: 14);

/// Shows a dialog on the nearest navigator instead of Flutter's default root
/// navigator. Use this for profile/session-owned modal routes so they are
/// disposed when the active profile session is replaced.
Future<T?> showScopedDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    builder: builder,
    barrierDismissible: barrierDismissible,
    useRootNavigator: false,
  );
}

/// Shows a confirmation dialog with consistent button sizing and autofocus.
/// Returns true if user confirmed, false if cancelled.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmText,
  String? cancelText,
  bool isDestructive = false,
  String? confirmAutomationId,
  String? cancelAutomationId,
}) async {
  final confirmed = await showScopedDialog<bool>(
    context: context,
    builder: (_) => _ConfirmDialog(
      title: title,
      message: message,
      confirmText: confirmText,
      cancelText: cancelText,
      isDestructive: isDestructive,
      confirmAutomationId: confirmAutomationId,
      cancelAutomationId: cancelAutomationId,
    ),
  );

  return confirmed ?? false;
}

/// The dialog of [showConfirmDialog] as a route of its own, for a caller that
/// must be able to take exactly this dialog away again. Goes on the nearest
/// navigator, like [showScopedDialog]. Answers null when the viewer backed out
/// without picking a button.
Route<bool> confirmDialogRoute(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmText,
  String? cancelText,
  String? confirmAutomationId,
  String? cancelAutomationId,
}) => DialogRoute<bool>(
  context: context,
  barrierColor: DialogTheme.of(context).barrierColor ?? Colors.black54,
  traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  themes: InheritedTheme.capture(from: context, to: Navigator.of(context).context),
  builder: (_) => _ConfirmDialog(
    title: title,
    message: message,
    confirmText: confirmText,
    cancelText: cancelText,
    confirmAutomationId: confirmAutomationId,
    cancelAutomationId: cancelAutomationId,
  ),
);

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmText,
    this.cancelText,
    this.isDestructive = false,
    this.confirmAutomationId,
    this.cancelAutomationId,
  });

  final String title;
  final String message;
  final String confirmText;
  final String? cancelText;
  final bool isDestructive;
  final String? confirmAutomationId;
  final String? cancelAutomationId;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  // Shared with the automation ids, which otherwise never read as focused.
  final _cancelFocus = FocusNode(debugLabel: 'ConfirmDialogCancel');
  final _confirmFocus = FocusNode(debugLabel: 'ConfirmDialogConfirm');

  @override
  void dispose() {
    _cancelFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: Text(widget.message),
      actions: [
        FocusableButton(
          autofocus: true,
          focusNode: _cancelFocus,
          onPressed: () => Navigator.pop(context, false),
          child: AutomationNode(
            id: widget.cancelAutomationId,
            role: 'button',
            focusNode: _cancelFocus,
            child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(padding: _buttonPadding),
              child: Text(widget.cancelText ?? t.common.cancel),
            ),
          ),
        ),
        FocusableButton(
          focusNode: _confirmFocus,
          onPressed: () => Navigator.pop(context, true),
          child: AutomationNode(
            id: widget.confirmAutomationId,
            role: 'button',
            focusNode: _confirmFocus,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: widget.isDestructive
                  ? FilledButton.styleFrom(backgroundColor: colorScheme.error, foregroundColor: colorScheme.onError)
                  : null,
              child: Text(widget.confirmText),
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows a non-dismissible loading-spinner dialog on the root navigator, so it
/// outlives the profile session. Returns what closes it: exactly this dialog,
/// whatever came on top of it since.
///
/// Prefer [showCancellableLoadingDialog]: it always cleans up and gives the user
/// a focusable way out.
VoidCallback showLoadingDialog(BuildContext context) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  unawaited(navigator.push(route));
  return () {
    if (route.isActive) navigator.removeRoute(route);
  };
}

/// Runs [task] behind a blocking spinner that the user can always escape from.
///
/// Holds on to its own [Route] and removes exactly that route when it is done —
/// so a dialog pushed on top of it can no longer turn the close into a silent
/// no-op, and it can never pop somebody else's route. It also always ends: on
/// cancel (focusable button or BACK), on [timeout], or when [task] settles.
///
/// Returns the task's value, or `null` when the user cancelled or the timeout
/// fired. Errors from [task] are rethrown after the dialog is closed, so
/// existing caller-side error handling keeps working.
Future<T?> showCancellableLoadingDialog<T>({
  required BuildContext context,
  required Future<T> task,
  Duration timeout = const Duration(seconds: 30),
  VoidCallback? onCancel,
  String? message,
  String? timeoutMessage,
}) async {
  final navigator = Navigator.of(context, rootNavigator: false);
  final messenger = ScaffoldMessenger.maybeOf(context);

  final gate = Completer<T?>();
  var timedOut = false;
  var closed = false;

  late final DialogRoute<void> route;
  void close() {
    if (closed) return;
    closed = true;
    // Unconditional: `route.isCurrent` would skip cleanup whenever anything
    // got pushed on top, which is exactly how these dialogs got stuck before.
    if (route.isActive) navigator.removeRoute(route);
  }

  void cancel() {
    if (!gate.isCompleted) gate.complete(null);
    onCancel?.call();
  }

  route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    builder: (_) => _CancellableLoadingDialog(message: message, onCancel: cancel),
  );

  // Attach handlers before the await so a task that is already complete (or
  // already failed) can never slip past the gate unobserved.
  unawaited(
    task.then(
      (value) {
        if (!gate.isCompleted) gate.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        if (!gate.isCompleted) gate.completeError(error, stack);
      },
    ),
  );

  final timer = Timer(timeout, () {
    if (gate.isCompleted) return;
    timedOut = true;
    gate.complete(null);
  });

  unawaited(navigator.push(route));
  try {
    return await gate.future;
  } finally {
    timer.cancel();
    close();
    if (timedOut && timeoutMessage != null) {
      messenger?.showSnackBar(SnackBar(content: Text(timeoutMessage)));
    }
  }
}

class _CancellableLoadingDialog extends StatelessWidget {
  const _CancellableLoadingDialog({required this.message, required this.onCancel});

  final String? message;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onCancel();
      },
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                if (message != null) ...[const SizedBox(height: 16), Text(message!, style: theme.textTheme.bodyMedium)],
                const SizedBox(height: 16),
                FocusableButton(
                  autofocus: true,
                  onPressed: onCancel,
                  child: TextButton(
                    onPressed: onCancel,
                    style: TextButton.styleFrom(padding: _buttonPadding),
                    child: Text(t.common.cancel),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the server-side 500 modal (bandwidth/transcoding limit rejection).
///
/// When [canTryLowerQuality] is set, offers a "Try lower quality" action;
/// returns `true` if the user picked it (caller restarts one preset down),
/// `false` if they closed the dialog.
Future<bool> showServerLimitDialog(BuildContext context, {bool canTryLowerQuality = false}) async {
  final result = await showScopedDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(t.messages.serverLimitTitle),
      content: Text(t.messages.serverLimitBody),
      actions: [
        if (canTryLowerQuality)
          FocusableButton(
            autofocus: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(padding: _buttonPadding),
              child: Text(t.videoSettings.tryLowerQuality),
            ),
          ),
        FocusableButton(
          autofocus: !canTryLowerQuality,
          onPressed: () => Navigator.of(ctx).pop(false),
          child: canTryLowerQuality
              ? TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.common.close))
              : FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  style: FilledButton.styleFrom(padding: _buttonPadding),
                  child: Text(t.common.close),
                ),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Says that a stream cannot be watched here now, with a way out and, when
/// [canRetry], one more try. True when the viewer picked that. Back and Menu
/// close it, like the close button.
Future<bool> showPlaybackRefusedDialog(
  BuildContext context, {
  required String title,
  required String message,
  bool canRetry = false,
}) async {
  final retry = await showScopedDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PlaybackRefusedDialog(title: title, message: message, canRetry: canRetry),
  );
  return retry ?? false;
}

class _PlaybackRefusedDialog extends StatefulWidget {
  const _PlaybackRefusedDialog({required this.title, required this.message, required this.canRetry});

  final String title;
  final String message;
  final bool canRetry;

  @override
  State<_PlaybackRefusedDialog> createState() => _PlaybackRefusedDialogState();
}

class _PlaybackRefusedDialogState extends State<_PlaybackRefusedDialog> {
  // Shared with the automation ids, which otherwise never read as focused.
  final _retryFocus = FocusNode(debugLabel: 'PlaybackRefusedRetry');
  final _closeFocus = FocusNode(debugLabel: 'PlaybackRefusedClose');

  @override
  void dispose() {
    _retryFocus.dispose();
    _closeFocus.dispose();
    super.dispose();
  }

  Widget _button(String name, String label, FocusNode focus, {required bool answer, required bool filled}) {
    void pick() => Navigator.of(context).pop(answer);
    return AutomationNode(
      id: AutomationIds.playerRefusedButton,
      instance: name,
      role: 'button',
      label: label,
      focusNode: focus,
      child: FocusableButton(
        focusNode: focus,
        autofocus: filled,
        onPressed: pick,
        child: filled
            ? FilledButton(
                onPressed: pick,
                style: FilledButton.styleFrom(padding: _buttonPadding),
                child: Text(label),
              )
            : TextButton(
                onPressed: pick,
                style: TextButton.styleFrom(padding: _buttonPadding),
                child: Text(label),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AutomationNode(
      id: AutomationIds.playerRefused,
      role: 'dialog',
      label: widget.title,
      child: AlertDialog(
        // Two or three sentences: without this they run the width of a tv.
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 480),
        title: Text(widget.title),
        content: Text(widget.message),
        actions: [
          _button('close', t.common.close, _closeFocus, answer: false, filled: !widget.canRetry),
          if (widget.canRetry) _button('retry', t.common.retry, _retryFocus, answer: true, filled: true),
        ],
      ),
    );
  }
}

/// Shows a delete confirmation dialog.
/// Convenience wrapper around [showConfirmDialog] with destructive styling.
Future<bool> showDeleteConfirmation(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmText,
  String? confirmAutomationId,
  String? cancelAutomationId,
}) {
  return showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmText: confirmText ?? t.common.delete,
    isDestructive: true,
    confirmAutomationId: confirmAutomationId,
    cancelAutomationId: cancelAutomationId,
  );
}

/// Shows a text input dialog for creating/naming items
/// Returns the entered text, or null if cancelled
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String labelText,
  required String hintText,
  String? initialValue,
  String? confirmText,
  TextInputType? keyboardType,
  List<TextInputFormatter>? inputFormatters,
  String? Function(String)? validator,
  bool allowEmpty = false,
  bool obscureText = false,
}) {
  return showScopedDialog<String>(
    context: context,
    builder: (context) => _TextInputDialog(
      title: title,
      labelText: labelText,
      hintText: hintText,
      initialValue: initialValue,
      confirmText: confirmText,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      allowEmpty: allowEmpty,
      obscureText: obscureText,
    ),
  );
}

/// Shows a multiline text input dialog for editing longer text like summaries.
/// Returns the entered text, or null if cancelled.
/// Allows empty text to be submitted (for clearing fields).
Future<String?> showMultilineTextInputDialog(
  BuildContext context, {
  required String title,
  required String labelText,
  String? initialValue,
}) {
  return showScopedDialog<String>(
    context: context,
    builder: (context) => _MultilineTextInputDialog(title: title, labelText: labelText, initialValue: initialValue),
  );
}

/// Shared lifecycle for the two private text-input dialogs below: a single
/// [TextEditingController] seeded from [initialValue], plus a focus node for
/// the save button.
mixin _TextInputDialogStateMixin<T extends StatefulWidget> on State<T>, ControllerDisposerMixin<T> {
  late final TextEditingController _controller;
  final _fieldFocusNode = FocusNode();
  final _cancelFocusNode = FocusNode();
  final _saveFocusNode = FocusNode();

  String? get initialValue;

  @override
  void initState() {
    super.initState();
    _controller = createTextEditingController(text: initialValue);
  }

  @override
  void dispose() {
    _fieldFocusNode.dispose();
    _cancelFocusNode.dispose();
    _saveFocusNode.dispose();
    super.dispose();
  }
}

class _MultilineTextInputDialog extends StatefulWidget {
  final String title;
  final String labelText;
  final String? initialValue;

  const _MultilineTextInputDialog({required this.title, required this.labelText, this.initialValue});

  @override
  State<_MultilineTextInputDialog> createState() => _MultilineTextInputDialogState();
}

class _MultilineTextInputDialogState extends State<_MultilineTextInputDialog>
    with ControllerDisposerMixin, _TextInputDialogStateMixin<_MultilineTextInputDialog> {
  @override
  String? get initialValue => widget.initialValue;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        child: FocusableTextField(
          controller: _controller,
          focusNode: _fieldFocusNode,
          autofocus: true,
          decoration: InputDecoration(labelText: widget.labelText),
          keyboardType: TextInputType.multiline,
          maxLines: 8,
          minLines: 3,
          onNavigateDown: _saveFocusNode.requestFocus,
        ),
      ),
      actions: [
        DialogActionButton(
          focusNode: _cancelFocusNode,
          onPressed: () => Navigator.pop(context),
          onNavigateRight: _saveFocusNode.requestFocus,
          label: t.common.cancel,
        ),
        DialogActionButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          label: t.common.save,
          focusNode: _saveFocusNode,
          onNavigateLeft: _cancelFocusNode.requestFocus,
        ),
      ],
    );
  }
}

class _TextInputDialog extends StatefulWidget {
  final String title;
  final String labelText;
  final String hintText;
  final String? initialValue;
  final String? confirmText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String)? validator;
  final bool allowEmpty;

  /// A password: masked, never shown on screen.
  final bool obscureText;

  const _TextInputDialog({
    required this.title,
    required this.labelText,
    required this.hintText,
    this.initialValue,
    this.confirmText,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.allowEmpty = false,
    this.obscureText = false,
  });

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog>
    with ControllerDisposerMixin, _TextInputDialogStateMixin<_TextInputDialog> {
  @override
  String? get initialValue => widget.initialValue;

  void _submit() {
    final text = _controller.text;
    if (text.isEmpty && !widget.allowEmpty) return;
    if (widget.validator != null && widget.validator!(text) != null) return;
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: FocusableTextField(
        controller: _controller,
        focusNode: _fieldFocusNode,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.labelText, hintText: widget.hintText),
        keyboardType: widget.keyboardType,
        inputFormatters: widget.inputFormatters,
        obscureText: widget.obscureText,
        autocorrect: !widget.obscureText,
        enableSuggestions: !widget.obscureText,
        textInputAction: TextInputAction.done,
        onNavigateDown: _saveFocusNode.requestFocus,
        onSubmitted: (_) => _saveFocusNode.requestFocus(),
      ),
      actions: [
        AutomationNode(
          id: AutomationIds.dialogInputButton,
          instance: 'cancel',
          role: 'button',
          focusNode: _cancelFocusNode,
          child: DialogActionButton(
            focusNode: _cancelFocusNode,
            onPressed: () => Navigator.pop(context),
            onNavigateRight: _saveFocusNode.requestFocus,
            label: t.common.cancel,
          ),
        ),
        AutomationNode(
          id: AutomationIds.dialogInputButton,
          instance: 'confirm',
          role: 'button',
          focusNode: _saveFocusNode,
          child: DialogActionButton(
            onPressed: _submit,
            label: widget.confirmText ?? t.common.save,
            focusNode: _saveFocusNode,
            onNavigateLeft: _cancelFocusNode.requestFocus,
          ),
        ),
      ],
    );
  }
}
