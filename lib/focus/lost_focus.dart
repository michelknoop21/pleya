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

bool _focusIsLostFor(BuildContext context, FocusNode? lost) {
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
  final own = Focus.maybeOf(context, scopeOk: true, createDependency: false);
  final around = [?own, ...?own?.ancestors];
  if (around.any((node) => !node.descendantsAreFocusable)) return false;
  final primary = FocusManager.instance.primaryFocus;
  if (primary == null || primary == lost || primary.parent == null) return true;
  return primary is FocusScopeNode && around.contains(primary);
}

/// Whether [node] is in the tree and can take the focus now. A node keeps its
/// `context` after its widget is gone, so that alone proves nothing.
bool canTakeFocus(FocusNode node) => node.parent != null && node.canRequestFocus;

/// The rows of a page of [length] rows, nearest to where row [index] was first:
/// downwards, then back up.
Iterable<int> rowsNearest(int index, int length) sync* {
  for (var i = index; i < length; i++) {
    yield i;
  }
  for (var i = (index < length ? index : length) - 1; i >= 0; i--) {
    yield i;
  }
}
