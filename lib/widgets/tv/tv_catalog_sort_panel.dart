/// The sort panel of hoofdstuk 10.5, in the fase-4 panel language.
///
/// A single column of the named sorts, one focus stop each, with the current one
/// marked. Choosing applies immediately and closes, unlike the filter panel,
/// which batches behind Apply.
///
/// The asymmetry is deliberate and comes from hoofdstuk 10.6's own reason for
/// batching filters: "zodat de grid niet na elke remote-klik herlaadt en focus
/// steelt". A sort is one choice out of a short list, so there is no second click to
/// protect against; making the user press Apply after picking one radio option
/// would add a step to the most common adjustment on the page.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../focus/focusable_wrapper.dart';
import '../../i18n/strings.g.dart';
import '../../services/unified_catalog/unified_catalog_filters.dart';
import '../../services/unified_catalog/unified_catalog_query.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/layout_constants.dart';
import '../overlay_sheet.dart';
import '../overlay_sheet_geometry.dart';
import 'tv_catalog_sort_fields.dart';
import 'tv_panel_primitives.dart';
import 'tv_unified_layout.dart';

/// The label for one sort, from the single translated set.
///
/// A free function rather than a member on the enum: the enum lives in the
/// services layer, which has no business reading `strings.g.dart`.
String sortLabel(UnifiedCatalogSort sort) => switch (sort) {
  UnifiedCatalogSort.titleAsc => t.unifiedCatalog.sort.titleAsc,
  UnifiedCatalogSort.titleDesc => t.unifiedCatalog.sort.titleDesc,
  UnifiedCatalogSort.recentlyAdded => t.unifiedCatalog.sort.recentlyAdded,
  UnifiedCatalogSort.oldestAdded => t.unifiedCatalog.sort.oldestAdded,
  UnifiedCatalogSort.newestRelease => t.unifiedCatalog.sort.newestRelease,
  UnifiedCatalogSort.oldestRelease => t.unifiedCatalog.sort.oldestRelease,
  UnifiedCatalogSort.yearNewest => t.unifiedCatalog.sort.yearNewest,
  UnifiedCatalogSort.yearOldest => t.unifiedCatalog.sort.yearOldest,
  UnifiedCatalogSort.recentlyWatched => t.unifiedCatalog.sort.recentlyWatched,
  // The fields added with the sort page read as the row they are on; the arrow
  // says which way they run.
  _ => tvCatalogSortFieldLabel(sort.field),
};

/// Opens the panel and returns the chosen sort, or null on Menu/Back/Close.
///
/// `restoreLauncherFocus` is what returns focus to the header action that
/// opened it — the shared mechanism fase 5A lifted out of the source picker, so
/// there is one focus-restore contract on this platform and not three.
Future<UnifiedCatalogSort?> showTvCatalogSortPanel(
  BuildContext context, {
  required UnifiedCatalogSort selected,
  required UnifiedFilterCapabilities capabilities,
  bool asSubpage = false,
}) {
  final initialFocusNode = FocusNode(debugLabel: 'TvCatalogSortInitialFocus');
  return OverlaySheetController.showAdaptive<UnifiedCatalogSort>(
    context,
    presentation: OverlaySheetPresentation.panel,
    initialFocusNode: initialFocusNode,
    restoreLauncherFocus: true,
    asSubpage: asSubpage,
    builder: (sheetContext) => TvCatalogSortPanel(
      selected: selected,
      capabilities: capabilities,
      initialFocusNode: initialFocusNode,
      onSelect: (sort) => asSubpage
          ? OverlaySheetController.popAdaptive(sheetContext, sort)
          : OverlaySheetController.closeAdaptive(sheetContext, sort),
      onClose: () => asSubpage
          ? OverlaySheetController.popAdaptive(sheetContext, null)
          : OverlaySheetController.closeAdaptive(sheetContext, null),
    ),
  );
}

class TvCatalogSortPanel extends StatefulWidget {
  const TvCatalogSortPanel({
    super.key,
    required this.selected,
    required this.capabilities,
    required this.onSelect,
    required this.onClose,
    this.initialFocusNode,
  });

  final UnifiedCatalogSort selected;

  /// What every source taking part can run. The rest is not offered.
  final UnifiedFilterCapabilities capabilities;
  final ValueChanged<UnifiedCatalogSort> onSelect;
  final VoidCallback onClose;

  /// Focused by the overlay host on open. Carried by the row that is already
  /// selected, so the panel opens on the answer the user currently has rather
  /// than at the top of a list they have to walk down.
  final FocusNode? initialFocusNode;

  @override
  State<TvCatalogSortPanel> createState() => _TvCatalogSortPanelState();
}

class _TvCatalogSortPanelState extends State<TvCatalogSortPanel> {
  /// The fields of the shared menu that every source can run, as everywhere
  /// since F1 (22 December 2026): one row per field, and the row in force
  /// carries the direction. Until then this panel listed the named sorts, two
  /// rows per field.
  List<UnifiedCatalogSortField> get _options => tvCatalogSortFields.where(widget.capabilities.supportsSort).toList();

  /// Where the panel opens: the field in force, or the first row when the
  /// sources cannot run it.
  UnifiedCatalogSortField? get _focusField {
    final options = _options;
    if (options.contains(widget.selected.field)) return widget.selected.field;
    return options.isEmpty ? null : options.first;
  }

  @override
  void dispose() {
    widget.initialFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = tokens(context);
    final scale = TvLayoutConstants.scaleOf(context);
    final radius = tvPanelBorderRadius(MediaQuery.sizeOf(context));

    return DecoratedBox(
      decoration: tvPanelDecoration(mono, radius),
      child: Padding(
        padding: EdgeInsets.all(TvSourcePickerLayout.panelPadding * scale),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.unifiedCatalog.sort.title,
              style: TextStyle(
                fontSize: TvSourcePickerLayout.titleFontSize * scale,
                fontWeight: FontWeight.w700,
                color: mono.text,
                letterSpacing: -0.3,
              ),
            ),
            SizedBox(height: TvSourcePickerLayout.sectionGap * scale),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, field) in _options.indexed) ...[
                      if (i > 0) SizedBox(height: TvCatalogLayout.optionRowGap * scale),
                      TvCatalogOptionRow(
                        label: tvCatalogSortFieldLabel(field),
                        isSelected: field == widget.selected.field,
                        // The arrow says which way; choosing the row again
                        // turns it over ([tvCatalogSortAfterChoosing]).
                        trailingIcon: field == widget.selected.field ? tvCatalogDirectionIcon(widget.selected) : null,
                        scale: scale,
                        focusNode: _focusField == field ? widget.initialFocusNode : null,
                        onPressed: () => widget.onSelect(tvCatalogSortAfterChoosing(widget.selected, field)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(height: TvSourcePickerLayout.footerGap * scale),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [TvPanelButton(scale: scale, label: t.common.close, onPressed: widget.onClose, primary: false)],
            ),
          ],
        ),
      ),
    );
  }
}

/// One selectable row in a TV panel: a label, and a mark when it is chosen.
///
/// Shared by the sort and the filter panel because a "chosen" state has to look
/// the same in both, and because [DEC-053] is specifically about this: in
/// `monoTheme` a bare Material control with a selection state is invisible —
/// `secondaryContainer`, `primaryContainer` and `surfaceContainerHighest` all
/// resolve to `surface`, the same colour as the panel behind it. So selection
/// is drawn with a glyph and a fill this widget sets explicitly, and never left
/// to a theme role.
///
/// Selected and focused stay two different states, which is the other half of
/// DEC-053: the tick says "this is the answer", the white ring says "this is
/// where I am", and a row can be either, both or neither.
class TvCatalogOptionRow extends StatefulWidget {
  const TvCatalogOptionRow({
    super.key,
    required this.label,
    required this.isSelected,
    required this.scale,
    required this.onPressed,
    this.secondary,
    this.leadingIcon,
    this.trailingIcon,
    this.enabled = true,
    this.focusNode,
    this.onNavigateUp,
    this.onNavigateDown,
    this.onNavigateLeft,
    this.onNavigateRight,
    this.semanticLabel,
  });

  final String label;

  /// What a screen reader announces instead of [label].
  ///
  /// Optional, and defaulting to [label] on purpose: this row is shared by the
  /// sort panel, the filter panel and the hoofdstuk-23 context menu, and only
  /// the last of those needs to say anything else. The context menu passes the
  /// action's position and the count with it (J8) — VoiceOver on tvOS does not
  /// announce a row's place inside a `ListView.separated` on its own, so
  /// "Markeer als bekeken" gave a listener no idea whether there were two more
  /// actions below it or twelve. The other two call sites are unchanged, and
  /// deliberately: a sort option's position among the sort options is not
  /// information, its label is.
  final String? semanticLabel;

  /// A quieter second line — the server a library belongs to, for instance.
  final String? secondary;

  /// Een icoon vóór het label.
  ///
  /// CTX3: de rijen van het hoofdstuk-23-contextmenu dragen er een, het
  /// sorteer- en het filterpaneel niet. Daar is een rij een antwoord op een
  /// vraag en zegt het vinkje rechts al welk antwoord geldt; een icoon links
  /// zou daar een tweede statusas suggereren die er niet is. Default null, dus
  /// die twee aanroepers blijven letterlijk gelijk.
  final IconData? leadingIcon;

  /// Drawn in place of the tick on a selected row, for a row whose selection
  /// has a direction.
  final IconData? trailingIcon;

  final bool isSelected;
  final bool enabled;
  final double scale;
  final VoidCallback onPressed;
  final FocusNode? focusNode;
  final VoidCallback? onNavigateUp;
  final VoidCallback? onNavigateDown;

  /// Sideways exits. The sort panel is one column and leaves both null; the
  /// filter panel is two zones and uses LEFT to hand focus back to its category
  /// rail, which is the only way out of the options column on a remote.
  final VoidCallback? onNavigateLeft;
  final VoidCallback? onNavigateRight;

  @override
  State<TvCatalogOptionRow> createState() => _TvCatalogOptionRowState();
}

class _TvCatalogOptionRowState extends State<TvCatalogOptionRow> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final mono = tokens(context);
    final scale = widget.scale;
    final label = widget.label;
    final secondary = widget.secondary;
    final enabled = widget.enabled;
    final isSelected = widget.isSelected;
    final ink = enabled ? TvSourcePickerLayout.inkPrimary : TvSourcePickerLayout.inkDisabledPrimary;

    // Three tiers on one ladder, because selected and focused are independent:
    // the base says whether this is the answer, the sheen says whether this is
    // where the remote is, and a row carrying both has to read as both.
    final baseFill = isSelected ? TvCatalogLayout.optionSelectedFill : TvSourcePickerLayout.idleRowFill;
    final fill = _isFocused ? baseFill + TvCatalogLayout.optionFocusedSheen : baseFill;
    final outline = isSelected ? TvCatalogLayout.optionSelectedOutline : TvSourcePickerLayout.idleRowOutline;

    return FocusableWrapper(
      focusNode: widget.focusNode,
      canRequestFocus: enabled,
      onSelect: enabled ? widget.onPressed : null,
      onFocusChange: (focused) => setState(() => _isFocused = focused),
      onNavigateUp: widget.onNavigateUp,
      onNavigateDown: widget.onNavigateDown,
      onNavigateLeft: widget.onNavigateLeft,
      onNavigateRight: widget.onNavigateRight,
      borderRadius: TvSourcePickerLayout.rowRadius * scale,
      disableScale: true,
      semanticLabel: widget.semanticLabel ?? label,
      child: AnimatedContainer(
        duration: mono.fast,
        constraints: BoxConstraints(minHeight: TvCatalogLayout.optionRowMinHeight * scale),
        decoration: BoxDecoration(
          color: mono.text.withValues(alpha: enabled ? fill : TvSourcePickerLayout.idleRowFill),
          borderRadius: BorderRadius.circular(TvSourcePickerLayout.rowRadius * scale),
          border: Border.all(color: mono.text.withValues(alpha: outline), width: 1),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: TvCatalogLayout.optionRowPaddingHorizontal * scale,
          vertical: TvCatalogLayout.optionRowPaddingVertical * scale,
        ),
        child: Row(
          children: [
            if (widget.leadingIcon != null) ...[
              Icon(
                widget.leadingIcon,
                // Dezelfde maat als het vinkje rechts, zodat een rij met beide
                // symmetrisch leest.
                size: TvSourcePickerLayout.rowPrimaryFontSize * scale * 1.15,
                color: mono.text.withValues(alpha: ink),
              ),
              SizedBox(width: TvSourcePickerLayout.rowBadgeGap * scale),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: TvSourcePickerLayout.rowPrimaryFontSize * scale,
                      fontWeight: FontWeight.w600,
                      color: mono.text.withValues(alpha: ink),
                    ),
                  ),
                  if (secondary != null) ...[
                    SizedBox(height: TvSourcePickerLayout.rowLineGap * scale),
                    Text(
                      secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: TvSourcePickerLayout.rowSecondaryFontSize * scale,
                        color: mono.text.withValues(
                          alpha: enabled
                              ? TvSourcePickerLayout.inkSecondary
                              : TvSourcePickerLayout.inkDisabledSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isSelected)
              Icon(
                widget.trailingIcon ?? Symbols.check_rounded,
                size: TvSourcePickerLayout.rowPrimaryFontSize * scale * 1.15,
                // White, not the accent. Hoofdstuk 34 keeps red and amber for
                // progress, status and brand moments; "this option is on" is
                // none of those, and a grid of red ticks would make a filter
                // panel look like an error report.
                color: mono.text,
              ),
          ],
        ),
      ),
    );
  }
}
