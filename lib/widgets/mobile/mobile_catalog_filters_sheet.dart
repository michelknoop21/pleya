/// The filter sheet for Alle films/Alle series (iOS Unified 2026 fase 3,
/// `docs/ios-unified-2026-fase3-plan.md`), against the frozen
/// `04-filters-sheet.png`.
///
/// Two zones, not five stacked sections with a heading each: a narrow rail of
/// categories on the left (Status, Genre, Jaar, Servers, Bibliotheken, each
/// present only when the participating backends can execute it), and the
/// active category's choices on the right. The TV sheet this is modelled on
/// (`tv_catalog_filter_panel.dart`, read via `git show origin/main:...`, it
/// does not exist on this branch) took the same two-zone shape for the same
/// reason a stacked list gives: on a 393pt-wide phone a heading-per-section
/// column is even more awkward than on a ten-foot screen, and an unavailable
/// category simply has no row rather than a greyed-out apology.
///
/// What the rail offers comes from `TvCatalogFilterModel`, the model behind the
/// TV side panel (owner decision F1, 22 December 2026): the quick choices
/// under Status, the categories of `library_menu_definition.dart` in its
/// order, then the categories the servers list beyond it.
///
/// Nothing here is applied until Toepassen. A `_draft` copy of the caller's
/// selection is mutated by every tap; the catalog behind the sheet does not
/// restart its query until the caller receives this sheet's result. On touch
/// that is a UX choice rather than the remote-control necessity it is on TV
/// (hoofdstuk 10.6), but the effect the codebase already relies on (closing
/// without Toepassen leaves the previous query untouched) is the same
/// either way.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../i18n/strings.g.dart';
import '../../media/library_menu_definition.dart';
import '../../media/media_server_client.dart';
import '../../services/unified_catalog/source_cursor.dart';
import '../../services/unified_catalog/unified_catalog_filters.dart';
import '../../theme/mono_tokens.dart';
import '../app_icon.dart';
import '../overlay_sheet.dart';
import '../tv/tv_catalog_filter_model.dart';

/// Which category the sheet opens on. [servers] is what "Alle bronnen"
/// promises; the other four are all reachable from "Filters".
enum MobileCatalogFilterSection {
  status,
  genre,
  audioLanguage,
  year,
  decade,
  contentRating,
  servers,
  libraries,
  serverCategory,
}

Future<UnifiedCatalogFilterSelection?> showMobileCatalogFiltersSheet(
  BuildContext context, {
  required UnifiedCatalogFilterSelection selection,
  required UnifiedFilterCapabilities capabilities,
  required List<CatalogLibrary> libraries,
  required MediaServerClient? Function(String serverId) clientFor,
  MobileCatalogFilterSection initialSection = MobileCatalogFilterSection.genre,
}) {
  return OverlaySheetController.of(context).show<UnifiedCatalogFilterSelection>(
    showDragHandle: true,
    builder: (sheetContext) => MobileCatalogFiltersSheet(
      selection: selection,
      capabilities: capabilities,
      libraries: libraries,
      clientFor: clientFor,
      initialSection: initialSection,
      onApply: (result) => OverlaySheetController.of(sheetContext).pop(result),
    ),
  );
}

class MobileCatalogFiltersSheet extends StatefulWidget {
  const MobileCatalogFiltersSheet({
    super.key,
    required this.selection,
    required this.capabilities,
    required this.libraries,
    required this.clientFor,
    required this.onApply,
    this.initialSection = MobileCatalogFilterSection.genre,
  });

  final UnifiedCatalogFilterSelection selection;
  final UnifiedFilterCapabilities capabilities;

  /// Every eligible library, restricted or not: a server the user has
  /// excluded still needs a row, or there is no way back to it.
  final List<CatalogLibrary> libraries;
  final MediaServerClient? Function(String serverId) clientFor;
  final ValueChanged<UnifiedCatalogFilterSelection> onApply;
  final MobileCatalogFilterSection initialSection;

  @override
  State<MobileCatalogFiltersSheet> createState() => _MobileCatalogFiltersSheetState();
}

/// One row of the rail: a section of the shared menu, or a category a server
/// lists beyond it.
class _RailEntry {
  const _RailEntry(this.section, {this.server});

  final MobileCatalogFilterSection section;
  final LibraryServerFilter? server;

  String get id => server == null ? section.name : 'server.${server!.key}';
}

MobileCatalogFilterSection _fromShared(TvCatalogFilterSection section) => switch (section) {
  TvCatalogFilterSection.status => MobileCatalogFilterSection.status,
  TvCatalogFilterSection.genre => MobileCatalogFilterSection.genre,
  TvCatalogFilterSection.audioLanguage => MobileCatalogFilterSection.audioLanguage,
  TvCatalogFilterSection.year => MobileCatalogFilterSection.year,
  TvCatalogFilterSection.decade => MobileCatalogFilterSection.decade,
  TvCatalogFilterSection.contentRating => MobileCatalogFilterSection.contentRating,
  TvCatalogFilterSection.servers => MobileCatalogFilterSection.servers,
  TvCatalogFilterSection.libraries => MobileCatalogFilterSection.libraries,
  TvCatalogFilterSection.serverCategory => MobileCatalogFilterSection.serverCategory,
};

TvCatalogFilterSection _toShared(MobileCatalogFilterSection section) => switch (section) {
  MobileCatalogFilterSection.status => TvCatalogFilterSection.status,
  MobileCatalogFilterSection.genre => TvCatalogFilterSection.genre,
  MobileCatalogFilterSection.audioLanguage => TvCatalogFilterSection.audioLanguage,
  MobileCatalogFilterSection.year => TvCatalogFilterSection.year,
  MobileCatalogFilterSection.decade => TvCatalogFilterSection.decade,
  MobileCatalogFilterSection.contentRating => TvCatalogFilterSection.contentRating,
  MobileCatalogFilterSection.servers => TvCatalogFilterSection.servers,
  MobileCatalogFilterSection.libraries => TvCatalogFilterSection.libraries,
  MobileCatalogFilterSection.serverCategory => TvCatalogFilterSection.serverCategory,
};

class _MobileCatalogFiltersSheetState extends State<MobileCatalogFiltersSheet> {
  /// The model the TV side panel runs on, so both offer the same choices.
  late final TvCatalogFilterModel _model = TvCatalogFilterModel(
    selection: widget.selection,
    capabilities: widget.capabilities,
    libraries: widget.libraries,
    clientFor: widget.clientFor,
  );
  late String _activeId;
  List<String> _knownIds = const [];

  @override
  void initState() {
    super.initState();
    final entries = _entries;
    _knownIds = [for (final entry in entries) entry.id];
    _activeId = _knownIds.contains(widget.initialSection.name) ? widget.initialSection.name : _knownIds.first;
    _model.addListener(_modelChanged);
    if (widget.capabilities.supportsMetadataFilters) unawaited(_model.loadOptions());
  }

  @override
  void didUpdateWidget(MobileCatalogFiltersSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    // What the servers can do may change while the sheet is up.
    _model
      ..capabilities = widget.capabilities
      ..libraries = widget.libraries;
    _keepActiveRow();
    if (widget.capabilities.supportsMetadataFilters && !oldWidget.capabilities.supportsMetadataFilters) {
      unawaited(_model.loadOptions());
    }
  }

  @override
  void dispose() {
    _model
      ..removeListener(_modelChanged)
      ..dispose();
    super.dispose();
  }

  void _modelChanged() {
    if (mounted) setState(_keepActiveRow);
  }

  /// A placeholder row that turned out empty goes; if it was open, the nearest
  /// row above it opens instead.
  void _keepActiveRow() {
    final ids = [for (final entry in _entries) entry.id];
    if (!ids.contains(_activeId)) {
      final above = _knownIds.take(_knownIds.indexOf(_activeId).clamp(0, _knownIds.length));
      _activeId = above.lastWhere(ids.contains, orElse: () => ids.first);
    }
    _knownIds = ids;
  }

  /// The quick choices first, then the categories of the shared menu, then
  /// what the servers list beyond it: the order of the TV side panel.
  List<_RailEntry> get _entries => [
    if (_model.quickFilters.length + _model.extraQuickFilters.length > 1)
      const _RailEntry(MobileCatalogFilterSection.status),
    for (final section in _model.menuSections) _RailEntry(_fromShared(section)),
    for (final category in _model.serverCategories)
      _RailEntry(MobileCatalogFilterSection.serverCategory, server: category),
  ];

  void _showEntry(_RailEntry entry) {
    if (_activeId == entry.id) return;
    if (entry.server case final category?) unawaited(_model.loadServerCategory(category.key));
    setState(() => _activeId = entry.id);
  }

  List<_OptionRowSpec> _quickRows() => [
    for (final filter in _model.quickFilters)
      _OptionRowSpec(
        label: libraryQuickFilterLabel(filter),
        isSelected: _model.draft.extraFilter == null && _model.draft.quickFilter == filter,
        onPressed: () => _model.chooseQuickFilter(filter),
      ),
    for (final extra in _model.extraQuickFilters)
      _OptionRowSpec(
        label: extra.label,
        isSelected: _model.draft.extraFilter == extra.key,
        onPressed: () => _model.chooseExtraFilter(extra.key),
      ),
  ];

  List<_OptionRowSpec> _rowsFor(_RailEntry entry) {
    if (entry.section == MobileCatalogFilterSection.status) return _quickRows();
    final rows = entry.server != null
        ? _model.rowsForServerCategory(entry.server!.key)
        : _model.rowsFor(_toShared(entry.section));
    return [
      for (final row in rows)
        _OptionRowSpec(
          label: row.label,
          secondary: row.secondary,
          isSelected: row.isSelected,
          onPressed: row.onPressed,
        ),
    ];
  }

  int _activeCountFor(_RailEntry entry) {
    if (entry.server case final category?) return _model.activeCountForServerCategory(category.key);
    if (entry.section == MobileCatalogFilterSection.status) {
      final draft = _model.draft;
      return draft.extraFilter != null || draft.quickFilter != LibraryQuickFilter.all ? 1 : 0;
    }
    return _model.activeCountFor(_toShared(entry.section));
  }

  String _labelFor(_RailEntry entry) => entry.server?.label ?? tvCatalogFilterSectionLabel(_toShared(entry.section));

  bool _isLoading(_RailEntry entry) =>
      entry.server != null ? _model.isLoadingServerCategory(entry.server!.key) : _model.isLoadingOptions;

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    final active = entries.firstWhere((entry) => entry.id == _activeId, orElse: () => entries.first);
    final rows = _rowsFor(active);
    final tk = tokens(context);

    return AutomationNode(
      id: AutomationIds.sheetCatalogFilters,
      role: 'sheet',
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(tk),
              const SizedBox(height: 16),
              SizedBox(
                height: 320,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 112, child: _buildRail(entries, active, tk)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildOptions(active, rows, tk)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(MonoTokens tk) {
    final activeCount = _model.draft.activeCount;
    return Row(
      children: [
        Text(t.unifiedCatalog.filters.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const Spacer(),
        if (activeCount > 0)
          Text(
            t.unifiedCatalog.filters.activeCount(count: activeCount),
            style: TextStyle(color: tk.textMuted),
          ),
      ],
    );
  }

  Widget _buildRail(List<_RailEntry> entries, _RailEntry active, MonoTokens tk) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final entry in entries)
          AutomationNode(
            id: AutomationIds.sheetCatalogFiltersCategory,
            instance: entry.id,
            role: 'list.item',
            child: _CategoryRow(
              label: _labelFor(entry),
              count: _activeCountFor(entry),
              isActive: entry.id == active.id,
              onTap: () => _showEntry(entry),
            ),
          ),
      ],
    );
  }

  Widget _buildOptions(_RailEntry active, List<_OptionRowSpec> rows, MonoTokens tk) {
    if (rows.isEmpty) {
      return Center(
        child: Text(
          _isLoading(active) ? t.common.loading : t.unifiedCatalog.filters.noValues,
          style: TextStyle(color: tk.textMuted),
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        final row = rows[index];
        return AutomationNode(
          id: AutomationIds.sheetCatalogFiltersOption,
          instance: '${active.id}.$index',
          role: 'list.item',
          child: _OptionRow(spec: row),
        );
      },
    );
  }

  Widget _buildFooter() {
    return Row(
      children: [
        if (!_model.draft.isEmpty)
          AutomationNode(
            id: AutomationIds.sheetCatalogFiltersClear,
            role: 'button',
            child: TextButton(onPressed: _model.clearAll, child: Text(t.unifiedCatalog.filters.clearAll)),
          ),
        const Spacer(),
        AutomationNode(
          id: AutomationIds.sheetCatalogFiltersApply,
          role: 'button',
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
            onPressed: () => widget.onApply(_model.draft),
            child: Text(t.unifiedCatalog.filters.apply),
          ),
        ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.label, required this.count, required this.isActive, required this.onTap});

  final String label;
  final int count;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tk = tokens(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(tk.radiusSm),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? tk.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(tk.radiusSm),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: isActive ? FontWeight.w700 : FontWeight.w500, color: tk.text),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 4),
              Text('$count', style: TextStyle(color: tk.textMuted, fontSize: 13)),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionRowSpec {
  const _OptionRowSpec({required this.label, required this.isSelected, required this.onPressed, this.secondary});

  final String label;
  final String? secondary;
  final bool isSelected;
  final VoidCallback onPressed;
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.spec});

  final _OptionRowSpec spec;

  @override
  Widget build(BuildContext context) {
    final tk = tokens(context);
    return InkWell(
      onTap: spec.onPressed,
      borderRadius: BorderRadius.circular(tk.radiusSm),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: spec.isSelected ? tk.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(tk.radiusSm),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    spec.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: spec.isSelected ? FontWeight.w700 : FontWeight.w400, color: tk.text),
                  ),
                  if (spec.secondary != null)
                    Text(
                      spec.secondary!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: tk.textMuted),
                    ),
                ],
              ),
            ),
            if (spec.isSelected) AppIcon(Symbols.check_rounded, fill: 1, size: 20, color: tk.text),
          ],
        ),
      ),
    );
  }
}
