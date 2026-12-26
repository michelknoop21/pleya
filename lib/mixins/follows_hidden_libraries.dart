import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../providers/hidden_libraries_provider.dart';

/// For a screen that holds a list of titles of its own: says when the profile
/// hides or shows a library while that list is up.
mixin FollowsHiddenLibraries<T extends StatefulWidget> on State<T> {
  HiddenLibrariesProvider? _hiddenLibraries;
  Set<String> _seen = const {};

  void onHiddenLibrariesChanged(Set<String> hiddenKeys);

  @override
  void initState() {
    super.initState();
    _hiddenLibraries = Provider.of<HiddenLibrariesProvider?>(context, listen: false);
    _seen = _hiddenLibraries?.hiddenLibraryKeys ?? const {};
    _hiddenLibraries?.addListener(_changed);
  }

  @override
  void dispose() {
    _hiddenLibraries?.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final keys = _hiddenLibraries!.hiddenLibraryKeys;
    if (!mounted || setEquals(keys, _seen)) return;
    _seen = Set.of(keys);
    onHiddenLibrariesChanged(keys);
  }
}
