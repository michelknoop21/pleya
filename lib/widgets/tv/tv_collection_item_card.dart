/// One title inside a TV-native collection surface (MOC-24, PB-13, mockup 24).
///
/// The adapter half of [TvCatalogCard] for a concrete, single-server
/// [MediaItem]: a collection never merges across servers (PB-13's "geen
/// cross-server merge"), so unlike [TvUnifiedMediaCard] there is no group to
/// resolve and no source badge to draw. What is specific here is the position
/// number the mockup draws in the top-left corner. A held Select opens the
/// app's own title menu ([DEC-230] punt 4), which the screen wraps around it.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../media/media_item.dart';
import '../../media/media_item_types.dart';
import '../../media/media_kind.dart';
import '../../media/media_server_client.dart';
import '../../utils/layout_constants.dart';
import '../media_card.dart' show mediaCardPosterImage, mediaCardSemanticLabel, mediaCardSubtitleText;
import '../new_content_badge.dart';
import '../optimized_media_image.dart';
import '../unwatched_count_badge.dart';
import 'tv_catalog_card.dart';
import 'tv_catalog_meta.dart';

/// What Android TV's collection card already did before it got this one (A-27),
/// and keeps: null on Apple TV, which stays as it was.
class TvCollectionCardExtras {
  const TvCollectionCardExtras({required this.imageOnly, required this.unwatchedCount});

  /// Volledige tv-kaarten: the poster with its markers and no text under it.
  final bool imageOnly;

  /// Whether a series or season shows how many episodes are left.
  final bool unwatchedCount;
}

class TvCollectionItemCard extends StatelessWidget {
  const TvCollectionItemCard({
    super.key,
    required this.item,
    required this.position,
    required this.width,
    required this.onSelect,
    this.onContextMenu,
    this.extras,
    this.client,
    this.focusNode,
    this.autofocus = false,
    this.onNavigateUp,
    this.onNavigateDown,
    this.onNavigateLeft,
    this.onNavigateRight,
    this.onFocusChange,
  });

  final MediaItem item;

  /// 1-based order in the collection, drawn as the mockup's corner number.
  final int position;

  final double width;
  final VoidCallback onSelect;
  final VoidCallback? onContextMenu;
  final TvCollectionCardExtras? extras;

  final MediaServerClient? client;
  final FocusNode? focusNode;
  final bool autofocus;
  final VoidCallback? onNavigateUp;
  final VoidCallback? onNavigateDown;
  final VoidCallback? onNavigateLeft;
  final VoidCallback? onNavigateRight;
  final ValueChanged<bool>? onFocusChange;

  @override
  Widget build(BuildContext context) {
    final scale = TvLayoutConstants.scaleOf(context);
    final extras = this.extras;
    final counts = (extras?.unwatchedCount ?? false) && (item.kind == MediaKind.show || item.kind == MediaKind.season);
    final unwatched = counts ? item.unwatchedCount ?? 0 : 0;
    final meta = (extras == null ? null : mediaCardSubtitleText(context, item)) ?? tvCatalogMetaLine(item);
    final position = TvCatalogArtworkBadge(label: '${this.position}');

    return TvCatalogCard(
      width: width,
      artwork: TvCatalogArtworkFill(
        child: extras == null
            ? OptimizedMediaImage(
                client: client,
                imagePath: item.thumbPath,
                fit: BoxFit.cover,
                fallbackIcon: Symbols.movie_rounded,
              )
            : mediaCardPosterImage(context, item),
      ),
      topLeftMarker: extras == null
          ? position
          // The TV form of the new badge (DEC-095), under the number: the
          // unwatched count has the other corner.
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                position,
                Padding(
                  padding: EdgeInsets.only(top: 4 * scale),
                  child: NewContentDot(item: item, scale: scale),
                ),
              ],
            ),
      // Seen before and playing again: the bar alone, as the old card had it.
      topRightMarker: item.isWatched && (extras == null || !item.hasActiveProgress)
          ? TvCatalogWatchedBadge(scale: scale)
          : unwatched > 0
          ? UnwatchedCountBadge(count: unwatched)
          : null,
      progressFraction: _progressFraction(item, seasons: extras != null),
      title: item.displayTitle,
      // An empty line is a pixel taller than a filled one, and the grid counts
      // its rows by the first: further down the ring would lose its top.
      meta: meta.isEmpty ? '\u00A0' : meta,
      overlay: extras != null && extras.imageOnly ? const SizedBox.shrink() : null,
      titleRoomScale: MediaQuery.textScalerOf(context).scale(1),
      onSelect: onSelect,
      onContextMenu: onContextMenu,
      focusNode: focusNode,
      autofocus: autofocus,
      onNavigateUp: onNavigateUp,
      onNavigateDown: onNavigateDown,
      onNavigateLeft: onNavigateLeft,
      onNavigateRight: onNavigateRight,
      semanticLabel: extras == null ? item.displayTitle : mediaCardSemanticLabel(context, item),
      onFocusChange: onFocusChange,
    );
  }
}

/// Resume progress, or null when there is none worth drawing. Same rule
/// [tv_source_row_descriptor.dart]'s private helper uses: a bar drawn against
/// a guessed duration would be a lie the user can measure against the row
/// next to it. With [seasons] a season shows how much of it was seen.
double? _progressFraction(MediaItem item, {required bool seasons}) {
  if (seasons && item.isSeason && item.isPartiallyWatched) return item.viewedLeafCount! / item.leafCount!;
  final offset = item.viewOffsetMs;
  final duration = item.durationMs;
  if (offset == null || offset <= 0) return null;
  if (duration == null || duration <= 0) return null;
  return (offset / duration).clamp(0.0, 1.0);
}
