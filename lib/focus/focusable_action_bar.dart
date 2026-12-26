import 'package:flutter/material.dart';

import '../widgets/app_icon.dart';
import '../widgets/clickable_cursor.dart';
import 'focus_theme.dart';
import 'input_mode_tracker.dart';
import 'key_event_utils.dart';

typedef FocusableActionBuilder = Widget Function(BuildContext context, FocusableActionBuildState state);

class FocusableActionBuildState {
  final FocusNode focusNode;
  final bool isFocused;
  final bool showFocus;
  final bool isKeyboardMode;
  final Duration animationDuration;

  const FocusableActionBuildState({
    required this.focusNode,
    required this.isFocused,
    required this.showFocus,
    required this.isKeyboardMode,
    required this.animationDuration,
  });
}

class FocusableAction {
  final IconData icon;
  final Color? iconColor;
  final double iconFill;

  final String? debugLabel;
  final FocusNode? focusNode;
  final bool autofocus;

  final String? tooltip;
  final VoidCallback? onPressed;
  final Widget? child;
  final FocusableActionBuilder? builder;

  /// Gives way when the row is wider than its place. The others keep their size.
  final bool flexible;

  const FocusableAction({
    this.icon = Icons.circle,
    this.iconColor,
    this.iconFill = 1.0,
    this.debugLabel,
    this.focusNode,
    this.autofocus = false,
    this.tooltip,
    this.onPressed,
    this.child,
    this.builder,
    this.flexible = false,
  });
}

class FocusableActionBar extends StatefulWidget {
  final List<FocusableAction> actions;

  /// Called when the user presses down from any action button.
  final VoidCallback? onNavigateDown;

  /// Called when the user presses up from any action button.
  final VoidCallback? onNavigateUp;

  /// Called when the user presses left from the leftmost button.
  final VoidCallback? onNavigateLeft;

  /// Called when the user presses right from the rightmost button.
  final VoidCallback? onNavigateRight;

  /// Called when the user presses the back key while an action is focused.
  final VoidCallback? onBack;

  /// Called when any action in the row gains or loses focus.
  final ValueChanged<bool>? onFocusChange;

  final double spacing;
  final MainAxisSize mainAxisSize;

  const FocusableActionBar({
    super.key,
    required this.actions,
    this.onNavigateDown,
    this.onNavigateUp,
    this.onNavigateLeft,
    this.onNavigateRight,
    this.onBack,
    this.onFocusChange,
    this.spacing = 0,
    this.mainAxisSize = MainAxisSize.min,
  });

  /// A release build drops every [FocusNode.debugLabel]. A test sets this to
  /// run the bar the way a release build does.
  @visibleForTesting
  static bool debugOmitNodeLabels = false;

  @override
  State<FocusableActionBar> createState() => FocusableActionBarState();
}

class FocusableActionBarState extends State<FocusableActionBar> {
  late List<FocusNode> _focusNodes;
  late List<Object> _slots;
  late List<bool> _ownsFocusNodes;
  late List<VoidCallback> _focusListeners;
  late List<bool> _focusStates;
  bool _hasAnyFocus = false;

  FocusNode? getFocusNode(int index) => index >= 0 && index < _focusNodes.length ? _focusNodes[index] : null;

  void requestFocusOnFirst() {
    if (_focusNodes.isNotEmpty) _focusNodes.first.requestFocus();
  }

  @override
  void initState() {
    super.initState();
    _initNodes();
  }

  @override
  void didUpdateWidget(FocusableActionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shouldRebuildFocusNodes(oldWidget)) _syncNodes();
  }

  /// Follows a row whose buttons came or went. An action keeps its node by its
  /// slot, and [build] keys a button on that slot, so the element, its state and
  /// the focus move along with it. When the button in use is gone, the focus
  /// goes to the one that took its place, or the last one.
  void _syncNodes() {
    final focused = _focusNodes.indexWhere((node) => node.hasPrimaryFocus);
    final slots = _slotsFor(widget.actions);
    final reusable = <Object, FocusNode>{
      for (var i = 0; i < _focusNodes.length; i++)
        if (_ownsFocusNodes[i]) _slots[i]: _focusNodes[i],
    };
    final previous = _focusNodes;
    final previousOwned = _ownsFocusNodes;
    for (var i = 0; i < previous.length; i++) {
      previous[i].removeListener(_focusListeners[i]);
    }

    final next = <FocusNode>[];
    for (final (index, action) in widget.actions.indexed) {
      next.add(action.focusNode ?? reusable.remove(slots[index]) ?? _newNode(action, index));
    }
    _adoptNodes(next);

    final moved = focused >= 0 && !next.contains(previous[focused]);
    if (moved && next.isNotEmpty) {
      final heir = next[focused.clamp(0, next.length - 1)];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && heir.context != null) heir.requestFocus();
      });
    }
    for (var i = 0; i < previous.length; i++) {
      if (previousOwned[i] && !next.contains(previous[i])) {
        // Not before the frame: its Focus still holds it until then, and the
        // focus it carries is what the heir takes over.
        final gone = previous[i];
        WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
      }
    }
  }

  /// What says "the same button" from one build to the next: its label, or its
  /// place in a row without labels. Read from the actions and never from the
  /// nodes, because a [FocusNode] keeps no label in a release build. A label
  /// that comes twice counts on, so two keys never collide.
  static List<Object> _slotsFor(List<FocusableAction> actions) {
    final seen = <String, int>{};
    return [
      for (final (index, action) in actions.indexed)
        switch (action.debugLabel) {
          null => index,
          final label => (label, seen.update(label, (count) => count + 1, ifAbsent: () => 0)),
        },
    ];
  }

  FocusNode _newNode(FocusableAction action, int index) =>
      FocusNode(debugLabel: FocusableActionBar.debugOmitNodeLabels ? null : action.debugLabel ?? 'ActionBar[$index]');

  bool _shouldRebuildFocusNodes(FocusableActionBar oldWidget) {
    if (oldWidget.actions.length != widget.actions.length) return true;
    for (var i = 0; i < widget.actions.length; i++) {
      if (oldWidget.actions[i].focusNode != widget.actions[i].focusNode) return true;
      if (oldWidget.actions[i].debugLabel != widget.actions[i].debugLabel) return true;
    }
    return false;
  }

  void _initNodes() {
    _adoptNodes([for (final (index, action) in widget.actions.indexed) action.focusNode ?? _newNode(action, index)]);
  }

  void _adoptNodes(List<FocusNode> nodes) {
    _focusNodes = nodes;
    _slots = _slotsFor(widget.actions);
    _ownsFocusNodes = List.generate(widget.actions.length, (i) => widget.actions[i].focusNode == null);
    _focusListeners = [];
    _focusStates = List.generate(widget.actions.length, (i) => _focusNodes[i].hasFocus);
    _hasAnyFocus = _focusNodes.any((node) => node.hasFocus);
    for (var i = 0; i < _focusNodes.length; i++) {
      final idx = i;
      void listener() {
        final hasFocus = _focusNodes[idx].hasFocus;
        if (_focusStates[idx] != hasFocus) {
          setState(() => _focusStates[idx] = hasFocus);
        }
        _notifyRowFocusIfChanged();
      }

      _focusListeners.add(listener);
      _focusNodes[i].addListener(listener);
    }
  }

  void _notifyRowFocusIfChanged() {
    final hasAnyFocus = _focusNodes.any((node) => node.hasFocus);
    if (_hasAnyFocus == hasAnyFocus) return;
    _hasAnyFocus = hasAnyFocus;
    widget.onFocusChange?.call(hasAnyFocus);
  }

  void _disposeNodes() {
    for (var i = 0; i < _focusNodes.length; i++) {
      _focusNodes[i].removeListener(_focusListeners[i]);
      if (_ownsFocusNodes[i]) {
        _focusNodes[i].dispose();
      }
    }
  }

  @override
  void dispose() {
    _disposeNodes();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isKeyboard = InputModeTracker.isKeyboardMode(context);
    final duration = FocusTheme.getAnimationDuration(context);

    return Row(
      mainAxisSize: widget.mainAxisSize,
      children: [
        for (var i = 0; i < widget.actions.length; i++) ...[
          if (i > 0 && widget.spacing > 0) SizedBox(width: widget.spacing),
          if (widget.actions[i].flexible)
            Flexible(key: ValueKey<Object>(_slots[i]), child: _buildButton(i, isKeyboard, duration))
          else
            KeyedSubtree(key: ValueKey<Object>(_slots[i]), child: _buildButton(i, isKeyboard, duration)),
        ],
      ],
    );
  }

  Widget _buildButton(int index, bool isKeyboard, Duration duration) {
    final action = widget.actions[index];
    final isFocused = _focusStates[index];
    final showFocus = isFocused && isKeyboard;
    final opacity = isKeyboard && !isFocused ? 0.6 : 1.0;

    final buildState = FocusableActionBuildState(
      focusNode: _focusNodes[index],
      isFocused: isFocused,
      showFocus: showFocus,
      isKeyboardMode: isKeyboard,
      animationDuration: duration,
    );
    final customChild = action.builder?.call(context, buildState);

    return Focus(
      focusNode: _focusNodes[index],
      autofocus: action.autofocus,
      descendantsAreFocusable: false,
      onKeyEvent: (node, event) {
        if (widget.onBack != null) {
          final backResult = handleBackKeyAction(event, widget.onBack!);
          if (backResult != KeyEventResult.ignored) return backResult;
        }
        return dpadKeyHandler(
          onSelect: action.onPressed,
          onLeft: index > 0 ? () => _focusNodes[index - 1].requestFocus() : widget.onNavigateLeft,
          onRight: index < _focusNodes.length - 1
              ? () => _focusNodes[index + 1].requestFocus()
              : widget.onNavigateRight,
          onDown: widget.onNavigateDown,
          onUp: widget.onNavigateUp,
          // Consume LEFT/RIGHT at the row's first/last button when no edge
          // callback is wired, so focus can't fall off the row (#1181).
          trapHorizontalEdges: true,
        )(node, event);
      },
      child: ClickableCursor(
        enabled: action.onPressed != null || action.child != null || customChild != null,
        child: AnimatedOpacity(
          opacity: showFocus ? 1.0 : opacity,
          duration: duration,
          child:
              customChild ??
              Container(
                decoration: FocusTheme.focusBackgroundDecoration(isFocused: showFocus, borderRadius: 20),
                child:
                    action.child ??
                    IconButton(
                      icon: AppIcon(action.icon, fill: action.iconFill, color: action.iconColor),
                      tooltip: action.tooltip,
                      onPressed: action.onPressed,
                    ),
              ),
        ),
      ),
    );
  }
}
