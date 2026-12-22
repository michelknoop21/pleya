import 'package:flutter/widgets.dart';

/// Whether a control other than [lost] holds the focus. A surface that rescues
/// the focus of a card that disappeared asks this first, so it never takes the
/// focus from a menu or page that claimed it in between.
bool focusIsClaimedOutside(FocusNode? lost) {
  final primary = FocusManager.instance.primaryFocus;
  return primary != null && primary != lost && primary.context != null && primary is! FocusScopeNode;
}

/// Moves the focus to [node] from outside the directional traversal.
///
/// LEFT and RIGHT go through that traversal, which keeps a history and answers
/// the opposite direction by popping it. The history belongs to the row just
/// left: kept, it sends the next LEFT back to a card rows away.
void requestFocusClearingDirectionalHistory(FocusNode node) {
  final context = node.context;
  final scope = node.nearestScope;
  if (context != null && scope != null) FocusTraversalGroup.maybeOf(context)?.invalidateScopeData(scope);
  node.requestFocus();
}
