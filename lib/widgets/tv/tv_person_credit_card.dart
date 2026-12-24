/// One filmography title on a TV-native person surface (MOC-25, PB-14,
/// mockup 25).
///
/// The adapter half of [TvCatalogCard] for a plain, single-server
/// [MediaItem]: `fetchPersonMediaPage` returns no per-item character/role and
/// no provider id to group across servers (PB-14's `CanonicalPersonIdentity`
/// needs a per-person provider-id lookup neither backend mapper does today),
/// so unlike [TvUnifiedMediaCard] there is no group to resolve and no source
/// badge, and unlike [TvCollectionItemCard] there is no position to draw.
/// What remains is the shared catalog language: poster, watched badge, resume
/// bar, title, meta line.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_server_client.dart';
import '../../utils/layout_constants.dart';
import '../media_card.dart' show mediaCardSemanticLabel;
import '../new_content_badge.dart';
import '../optimized_media_image.dart';
import '../unwatched_count_badge.dart';
import 'tv_catalog_card.dart';
import 'tv_catalog_meta.dart';

class TvPersonCreditCard extends StatelessWidget {
  const TvPersonCreditCard({
    super.key,
    required this.item,
    required this.width,
    required this.onSelect,
    this.client,
    this.focusNode,
    this.autofocus = false,
    this.onNavigateUp,
    this.onNavigateDown,
    this.onNavigateLeft,
    this.onNavigateRight,
    this.onFocusChange,
    this.onContextMenu,
    this.titleLines = 2,
    this.autoScroll = true,
    this.centerFooter = false,
    this.imageOnly = false,
    this.markers = const TvPersonCreditMarkers(),
  });

  final MediaItem item;
  final double width;
  final VoidCallback onSelect;

  final MediaServerClient? client;
  final FocusNode? focusNode;
  final bool autofocus;
  final VoidCallback? onNavigateUp;
  final VoidCallback? onNavigateDown;
  final VoidCallback? onNavigateLeft;
  final VoidCallback? onNavigateRight;
  final ValueChanged<bool>? onFocusChange;
  final VoidCallback? onContextMenu;
  final int titleLines;
  final bool autoScroll;
  final bool centerFooter;

  /// Volledige tv-kaarten: the poster with its markers and no text under it.
  /// Its height is [TvCatalogLayout.posterOnlyCardHeight].
  final bool imageOnly;

  /// What the card says beyond the watched tick and the progress bar.
  final TvPersonCreditMarkers markers;

  @override
  Widget build(BuildContext context) {
    final scale = TvLayoutConstants.scaleOf(context);
    final counts = markers.unwatchedCount && (item.kind == MediaKind.show || item.kind == MediaKind.season);
    final unwatched = counts ? item.unwatchedCount ?? 0 : 0;

    return TvCatalogCard(
      width: width,
      artwork: TvCatalogArtworkFill(
        child: OptimizedMediaImage(
          client: client,
          imagePath: item.thumbPath,
          fit: BoxFit.cover,
          fallbackIcon: Symbols.movie_rounded,
        ),
      ),
      // The TV form of the new badge (DEC-095), in its own corner: the pill
      // would run under the count on a card this narrow.
      topLeftMarker: markers.newBadge ? NewContentDot(item: item, scale: scale) : null,
      topRightMarker: item.isWatched
          ? TvCatalogWatchedBadge(scale: scale)
          : unwatched > 0
          ? UnwatchedCountBadge(count: unwatched)
          : null,
      progressFraction: _progressFraction(item),
      title: item.displayTitle,
      meta: tvCatalogMetaLine(item),
      titleLines: titleLines,
      autoScroll: autoScroll,
      centerFooter: centerFooter,
      overlay: imageOnly ? const SizedBox.shrink() : null,
      onSelect: onSelect,
      onContextMenu: onContextMenu,
      focusNode: focusNode,
      autofocus: autofocus,
      onNavigateUp: onNavigateUp,
      onNavigateDown: onNavigateDown,
      onNavigateLeft: onNavigateLeft,
      onNavigateRight: onNavigateRight,
      semanticLabel: markers.fullLabel ? mediaCardSemanticLabel(context, item) : item.displayTitle,
      onFocusChange: onFocusChange,
    );
  }
}

/// Same rule [TvCollectionItemCard] uses: a bar drawn against a guessed
/// duration would be a lie the user can measure against the row next to it.
double? _progressFraction(MediaItem item) {
  final offset = item.viewOffsetMs;
  final duration = item.durationMs;
  if (offset == null || offset <= 0) return null;
  if (duration == null || duration <= 0) return null;
  return (offset / duration).clamp(0.0, 1.0);
}

/// The marks Android TV had on these cards before it got this one (A-27), and
/// keeps. All off on Apple TV, where the card never drew them.
class TvPersonCreditMarkers {
  const TvPersonCreditMarkers({this.newBadge = false, this.unwatchedCount = false, this.fullLabel = false});

  final bool newBadge;

  /// Unwatched episodes of a series or season.
  final bool unwatchedCount;

  /// The kind and watch state in the screen reader label.
  final bool fullLabel;
}
