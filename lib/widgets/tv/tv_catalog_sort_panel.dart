/// The labels of the named sorts, and the option row of the centred tv sheets.
///
/// Until F1 (22 December 2026) this file also held a sort panel of its own, a
/// column of the named sorts. Sorting is now one page of [TvCatalogSidePanel],
/// on the catalog and in the wizard for custom rows alike; what stays here is
/// what the other sheets still use.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../focus/focusable_wrapper.dart';
import '../../i18n/strings.g.dart';
import '../../services/unified_catalog/unified_catalog_filters.dart';
import '../../theme/mono_tokens.dart';
import 'tv_catalog_sort_fields.dart';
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

/// One selectable row in a TV panel: a label, and a mark when it is chosen.
///
/// Shared by the centred tv sheets because a "chosen" state has to look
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
  /// centred sheets and the hoofdstuk-23 context menu, and only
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

  final bool isSelected;
  final bool enabled;
  final double scale;
  final VoidCallback onPressed;
  final FocusNode? focusNode;
  final VoidCallback? onNavigateUp;
  final VoidCallback? onNavigateDown;

  /// Sideways exits. A one-column sheet leaves both null; a sheet with two
  /// zones uses LEFT to hand focus back to its category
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
                Symbols.check_rounded,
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
