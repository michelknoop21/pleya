import '../../media/library_filter_values.dart';
import 'package:flutter/material.dart';
import '../../media/ids.dart';
import 'package:pleya/widgets/app_icon.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../focus/focusable_button.dart';
import '../../focus/input_mode_tracker.dart';
import '../../media/media_filter.dart';
import '../../services/plex_client.dart';
import '../../utils/scroll_utils.dart';
import '../../widgets/bottom_sheet_page_scaffold.dart';
import '../../widgets/focusable_list_tile.dart';
import '../../widgets/overlay_sheet.dart';
import '../../utils/provider_extensions.dart';
import '../../i18n/strings.g.dart';
import 'library_phone_filter_pages.dart';
import '../../widgets/skeletons.dart';

class FiltersBottomSheet extends StatefulWidget {
  final List<MediaFilter> filters;
  final Map<String, String> selectedFilters;
  final Function(Map<String, String>) onFiltersChanged;

  /// Called instead of [onFiltersChanged] for a change that leaves the sheet
  /// open: a value ticked inside a category.
  final void Function(Map<String, String> filters)? onFiltersChangedWhileOpen;

  /// Called once when the sheet goes away, however it was closed.
  final VoidCallback? onClosed;
  final String serverId;
  final String libraryKey;
  final VoidCallback? onBack;

  /// Optional pre-fetched values per filter name. When non-null the sheet
  /// reads from this instead of calling `client.getFilterValues` — used
  /// for Jellyfin libraries where values come back in the same call that
  /// lists the categories.
  final Map<String, List<MediaFilterValue>>? cachedValues;

  /// The iPhone library look: the quick choices with a check, a rule, then the
  /// categories, in [filters]' order. That order is the shared menu's
  /// (`libraryMenuOrderedFilters`).
  final bool phoneStyle;

  const FiltersBottomSheet({
    super.key,
    required this.filters,
    required this.selectedFilters,
    required this.onFiltersChanged,
    this.onFiltersChangedWhileOpen,
    this.onClosed,
    required this.serverId,
    required this.libraryKey,
    this.onBack,
    this.cachedValues,
    this.phoneStyle = false,
  });

  @override
  State<FiltersBottomSheet> createState() => _FiltersBottomSheetState();
}

class _FiltersBottomSheetState extends State<FiltersBottomSheet> {
  MediaFilter? _currentFilter;
  List<MediaFilterValue> _filterValues = [];
  bool _isLoadingValues = false;
  final Map<String, String> _tempSelectedFilters = {};
  static final Map<String, String> _filterDisplayNames = {}; // Cache for display names
  static const int _maxCachedDisplayNames = 1000;
  late List<MediaFilter> _sortedFilters;
  late final FocusNode _initialFocusNode;
  final _valuesFirstItemKey = GlobalKey();
  final _valuesScrollController = ScrollController();

  String _cacheKey(String filter, String value) => '${widget.serverId}:${widget.libraryKey}:$filter:$value';

  @override
  void initState() {
    super.initState();
    _tempSelectedFilters.addAll(widget.selectedFilters);
    _sortFilters();
    _initialFocusNode = FocusNode(debugLabel: 'FiltersBottomSheetInitialFocus');
  }

  @override
  void dispose() {
    widget.onClosed?.call();
    _valuesScrollController.dispose();
    _initialFocusNode.dispose();
    super.dispose();
  }

  void _sortFilters() {
    // Separate boolean filters (toggles) from regular filters
    final booleanFilters = widget.filters.where((f) => f.filterType == 'boolean').toList();
    final regularFilters = widget.filters.where((f) => f.filterType != 'boolean').toList();

    // Combine with boolean filters first
    _sortedFilters = [...booleanFilters, ...regularFilters];
  }

  bool _isBooleanFilter(MediaFilter filter) {
    return filter.filterType == 'boolean';
  }

  Future<void> _loadFilterValues(MediaFilter filter) async {
    setState(() {
      _currentFilter = filter;
      _isLoadingValues = true;
    });

    try {
      // Cached path (Jellyfin) — `/Items/Filters` returned values inline.
      final cached = widget.cachedValues?[filter.filter];
      // Backend-neutral lookup so a Jellyfin server with an empty/missing
      // cache row doesn't throw from `getPlexClientForServer`. Jellyfin's
      // canonical filter values come from the cached `/Items/Filters`
      // payload; if that's unavailable, an empty list is the honest answer
      // until a `getFilterValues` lands on [MediaServerClient].
      final List<MediaFilterValue> values;
      if (cached != null) {
        values = cached;
      } else {
        final client = context.tryGetMediaClientForServer(ServerId(widget.serverId));
        if (client is PlexClient) {
          values = await client.getFilterValues(filter.key);
        } else {
          values = const [];
        }
      }
      if (!mounted) return;
      setState(() {
        _filterValues = values;
        _isLoadingValues = false;
      });
      _requestInitialFocus();
      // Scroll to selected value if any
      final selectedValue = libraryFilterValues(_tempSelectedFilters[filter.filter]).firstOrNull;
      if (selectedValue != null) {
        // +1 because index 0 is the "All" row
        final idx = values.indexWhere((v) => _extractFilterValue(v.key, filter.filter) == selectedValue) + 1;
        if (idx > 0) {
          scrollToCurrentItem(_valuesScrollController, _valuesFirstItemKey, idx);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _filterValues = [];
        _isLoadingValues = false;
      });
      _requestInitialFocus();
    }
  }

  void _goBack() {
    setState(() {
      _currentFilter = null;
      _filterValues = [];
    });
    _requestInitialFocus();
  }

  void _requestInitialFocus() {
    if (!InputModeTracker.isKeyboardMode(context)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_initialFocusNode.context != null) {
        _initialFocusNode.requestFocus();
      } else {
        OverlaySheetController.maybeOf(context)?.refocus();
      }
    });
  }

  /// Alles: every quick choice off. A category stays set, it has its own row.
  void _clearQuickFilters() {
    setState(() {
      for (final filter in widget.filters) {
        if (_isBooleanFilter(filter)) _tempSelectedFilters.remove(filter.filter);
      }
    });
    _applyFilters();
  }

  void _toggleQuickFilter(MediaFilter filter) {
    setState(() {
      if (_tempSelectedFilters[filter.filter] == '1') {
        _tempSelectedFilters.remove(filter.filter);
      } else {
        _tempSelectedFilters[filter.filter] = '1';
      }
    });
    _applyFilters();
  }

  /// A value ticked or unticked; null is the first row, the category off.
  ///
  /// Several values of one category are alternatives, so the sheet stays on the
  /// list: closing after each would make two genres two visits.
  void _chooseFilterValue(MediaFilter filter, MediaFilterValue? value) {
    setState(() {
      if (value == null) {
        _tempSelectedFilters.remove(filter.filter);
      } else {
        final filterValue = _extractFilterValue(value.key, filter.filter);
        final next = toggleLibraryFilterValue(_tempSelectedFilters[filter.filter], filterValue);
        if (next == null) {
          _tempSelectedFilters.remove(filter.filter);
        } else {
          _tempSelectedFilters[filter.filter] = next;
        }
        // Cache the display name for this filter value.
        if (_filterDisplayNames.length > _maxCachedDisplayNames) {
          _filterDisplayNames.clear();
        }
        _filterDisplayNames[_cacheKey(filter.filter, filterValue)] = value.title;
      }
    });
    (widget.onFiltersChangedWhileOpen ?? widget.onFiltersChanged)(_tempSelectedFilters);
  }

  String? _displayValue(MediaFilter filter) {
    final selected = libraryFilterValues(_tempSelectedFilters[filter.filter]);
    if (selected.isEmpty) return null;
    // Try to get the cached display name, fall back to the value itself
    return [for (final value in selected) _filterDisplayNames[_cacheKey(filter.filter, value)] ?? value].join(', ');
  }

  void _clearFilters() {
    setState(() {
      _tempSelectedFilters.clear();
    });
    _applyFilters();
  }

  void _applyFilters() {
    widget.onFiltersChanged(_tempSelectedFilters);
    OverlaySheetController.of(context).close();
  }

  String _extractFilterValue(String key, String filterName) {
    if (key.contains('?')) {
      final queryStart = key.indexOf('?');
      final queryString = key.substring(queryStart + 1);
      final params = Uri.splitQueryString(queryString);
      return params[filterName] ?? key;
    } else if (key.startsWith('/')) {
      return key.split('/').last;
    }
    return key;
  }

  Widget _buildPhonePage(MediaFilter? currentFilter) {
    if (currentFilter != null) {
      return LibraryPhoneFilterValues(
        filter: currentFilter,
        values: _filterValues,
        isLoading: _isLoadingValues,
        selectedValues: libraryFilterValues(_tempSelectedFilters[currentFilter.filter]).toSet(),
        valueOf: (value) => _extractFilterValue(value.key, currentFilter.filter),
        scrollController: _valuesScrollController,
        firstRowKey: _valuesFirstItemKey,
        onBack: _goBack,
        onChosen: (value) => _chooseFilterValue(currentFilter, value),
      );
    }
    return LibraryPhoneFilterMenu(
      filters: _sortedFilters,
      selected: _tempSelectedFilters,
      displayValue: _displayValue,
      onAll: _clearQuickFilters,
      onToggle: _toggleQuickFilter,
      onCategory: _loadFilterValues,
      onClear: _tempSelectedFilters.isEmpty ? null : _clearFilters,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentFilter = _currentFilter;
    if (widget.phoneStyle) return _buildPhonePage(currentFilter);
    return BottomSheetPageScaffold(
      title: currentFilter?.title ?? t.libraries.filters,
      icon: Symbols.filter_alt_rounded,
      onBack: currentFilter != null ? _goBack : widget.onBack,
      action: currentFilter == null && _tempSelectedFilters.isNotEmpty
          ? FocusableButton(
              onPressed: _clearFilters,
              child: TextButton.icon(
                onPressed: _clearFilters,
                icon: const AppIcon(Symbols.clear_all_rounded, fill: 1),
                label: Text(t.libraries.clearAll),
              ),
            )
          : null,
      child: currentFilter != null ? _buildFilterValuesView(currentFilter) : _buildFiltersView(),
    );
  }

  Widget _buildFilterValuesView(MediaFilter filter) {
    if (_isLoadingValues) {
      return Focus(
        autofocus: InputModeTracker.isKeyboardMode(context),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: List.generate(6, (_) => const SkeletonListTile()),
        ),
      );
    }

    final autofocusFirst = InputModeTracker.isKeyboardMode(context);
    return ListView.builder(
      controller: _valuesScrollController,
      primary: false,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _filterValues.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          final isSelected = !_tempSelectedFilters.containsKey(filter.filter);
          return FocusableListTile(
            key: _valuesFirstItemKey,
            focusNode: _initialFocusNode,
            autofocus: autofocusFirst,
            title: Text(t.libraries.all),
            selected: isSelected,
            onTap: () => _chooseFilterValue(filter, null),
          );
        }

        final value = _filterValues[index - 1];
        final filterValue = _extractFilterValue(value.key, filter.filter);
        final isSelected = libraryFilterValues(_tempSelectedFilters[filter.filter]).contains(filterValue);

        return FocusableListTile(
          title: Text(value.title),
          selected: isSelected,
          onTap: () => _chooseFilterValue(filter, value),
        );
      },
    );
  }

  Widget _buildFiltersView() {
    final autofocusFirst = InputModeTracker.isKeyboardMode(context);
    return ListView.builder(
      primary: false,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _sortedFilters.length,
      itemBuilder: (context, index) {
        final filter = _sortedFilters[index];

        // Handle boolean filters as switches (unwatched, inProgress, unmatched, hdr, etc.)
        if (_isBooleanFilter(filter)) {
          final isActive =
              _tempSelectedFilters.containsKey(filter.filter) && _tempSelectedFilters[filter.filter] == '1';
          return FocusableSwitchListTile(
            focusNode: index == 0 ? _initialFocusNode : null,
            autofocus: index == 0 && autofocusFirst,
            value: isActive,
            onChanged: (value) {
              setState(() {
                if (value) {
                  _tempSelectedFilters[filter.filter] = '1';
                } else {
                  _tempSelectedFilters.remove(filter.filter);
                }
              });
              _applyFilters();
            },
            title: Text(filter.title),
          );
        }

        // Regular navigable filters - show selected value instead of checkmark
        final displayValue = _displayValue(filter);

        return FocusableListTile(
          focusNode: index == 0 ? _initialFocusNode : null,
          autofocus: index == 0 && autofocusFirst,
          title: Text(filter.title),
          trailing: Row(
            mainAxisSize: .min,
            children: [
              if (displayValue != null)
                Flexible(
                  child: Text(
                    displayValue,
                    style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: .w500),
                    overflow: .ellipsis,
                  ),
                ),
              if (displayValue != null) const SizedBox(width: 8),
              const AppIcon(Symbols.chevron_right_rounded, fill: 1),
            ],
          ),
          onTap: () => _loadFilterValues(filter),
        );
      },
    );
  }
}
