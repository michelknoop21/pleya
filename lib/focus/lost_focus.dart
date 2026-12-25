import 'package:flutter/widgets.dart';

/// Runs [move] after this frame when the focus really was lost: the card, row
/// or band of [surface] that held it left the tree and nothing took over.
///
/// The one rescue for a TV surface whose content changes under the remote. It
/// never takes the focus from somewhere else, so it does nothing when
/// * another route covers the surface, also one with no control to focus yet;
/// * the surface is excluded from the focus: a nested page or another
///   destination is in front of it;
/// * any other control, or a scope the surface is not in, holds the focus.
///
/// [lost] is the node that held it, for a caller that still has it.
void rescueLostFocus(State surface, VoidCallback move, {FocusNode? lost}) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (surface.mounted && _focusIsLostFor(surface.context, lost)) move();
  });
}

/// Runs [open], a press on a card of [surface] that opens the player, a menu or
/// a page, and puts the remote right once that is closed again.
///
/// The route hands the focus back to the card. When that card is [gone], the
/// scope hands it to whatever held it before, or to nothing: neither is a
/// choice of the viewer, so [move] decides. A viewer who never left [surface],
/// because the press opened nothing, keeps the place they are on.
Future<void> rescueAfterReturn(
  State surface, {
  required Future<void> Function() open,
  required bool Function() gone,
  required VoidCallback move,
}) async {
  var left = false;
  void watch() {
    if (surface.mounted && !_holdsFocus(surface.context)) left = true;
  }

  FocusManager.instance.addListener(watch);
  try {
    await open();
  } finally {
    FocusManager.instance.removeListener(watch);
  }
  if (!surface.mounted) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!surface.mounted) return;
    final context = surface.context;
    final fellBack = left && gone() && _canHoldFocus(context) && _holdsFocus(context);
    if (fellBack || _focusIsLostFor(context, null)) move();
  });
  // Nothing on screen may have changed, and the callback needs a frame.
  WidgetsBinding.instance.ensureVisualUpdate();
}

bool _holdsFocus(BuildContext context) {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null || !focused.mounted) return false;
  var inside = false;
  focused.visitAncestorElements((element) => !(inside = element == context));
  return inside;
}

bool _canHoldFocus(BuildContext context) {
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
  return _around(context).every((node) => node.descendantsAreFocusable);
}

List<FocusNode> _around(BuildContext context) {
  final own = Focus.maybeOf(context, scopeOk: true, createDependency: false);
  return [?own, ...?own?.ancestors];
}

bool _focusIsLostFor(BuildContext context, FocusNode? lost) {
  if (!_canHoldFocus(context)) return false;
  final around = _around(context);
  final primary = FocusManager.instance.primaryFocus;
  if (primary == null || primary == lost || primary.parent == null) return true;
  return primary is FocusScopeNode && around.contains(primary);
}

/// Whether [node] is in the tree and can take the focus now. A node keeps its
/// `context` after its widget is gone, so that alone proves nothing.
bool canTakeFocus(FocusNode node) => node.parent != null && node.canRequestFocus;
