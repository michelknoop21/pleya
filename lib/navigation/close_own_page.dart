import 'package:flutter/widgets.dart';

/// Closes the page [context] is on, with [result], and nothing else.
///
/// For a page that ends after an await: `Navigator.pop` closes whatever is on
/// top by then. Something can have opened over this page meanwhile, and that
/// stays. A page that is gone already is left alone.
void closeOwnPage(BuildContext context, [Object? result]) {
  if (!context.mounted) return;
  final route = ModalRoute.of(context);
  final navigator = route?.navigator;
  if (route == null || navigator == null || !route.isActive) return;
  if (route.isCurrent) {
    navigator.pop(result);
  } else {
    navigator.removeRoute(route, result);
  }
}
