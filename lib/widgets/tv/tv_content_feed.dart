/// The fase-8 TV Home: a rounded featured carousel with the content feed
/// beneath it (hoofdstuk 9 and 17 of docs/tvos-unified-experience.md, north
/// star 33.1/33.2).
///
/// ## What replaced what
///
/// This is the production owner of the surface `DiscoverScreen._buildTvContent`
/// used to compose out of a fullscreen `TvSpotlightBackground` and a
/// `TvBrowseRail` sliding up over it. Four things went with that composition,
/// and none of them is ported:
///
/// * the full-bleed billboard — 33.1 binds "afgeronde kaart ín de pagina …
///   nooit full bleed";
/// * `_tvRailRevealed` and the `AnimatedSlide` reveal — the rows are laid out
///   *under* the hero now, in one scrollable column, so there is nothing to
///   reveal;
/// * `_setSpotlightDebounced`, and with it the whole idea that row focus picks
///   the hero (hoofdstuk 7.3, DEC-066 punt 3, DEC-067 punt 3);
/// * `MediaHub`/`MediaItem` rows — the feed reads
///   `TvHomeProjectionProvider.continueWatching` and `.hubs`, the projected
///   rows `docs/tvos-unified-fase6-home-rows-deviation.md` built and then had
///   to leave without a consumer until this phase.
///
/// ## Hero and rows are two independent state machines
///
/// The carousel owns its active slide; this feed owns which row and card hold
/// the focus. Neither reads the other. The one signal that crosses is
/// deliberately not content: [_rowHasFocus] tells the carousel to hold its
/// rotation and to fade its text (33.2) — a *lifecycle* fact about where the
/// remote is, carrying no item, no group and no index. There is no path by
/// which focusing a card can change which film the billboard shows, and
/// `test/screens/tv/tv_content_feed_test.dart` asserts exactly that.
///
/// ## Everything a row shows has been through the identity pipeline
///
/// Rows arrive as [UnifiedMediaHub]s: one card per logical title, every
/// concrete source still on `group.sources`, visibility filtering applied
/// before grouping (the projection reads `DiscoverProvider`, which is already
/// hidden-library-filtered). Activation hands the whole group to the fase-4
/// coördinator. So the two deferred fase-6 requirements — no duplicate logical
/// title in a Home row, and Home-row activation through the coördinator — are
/// properties of the data this widget is given and of the one call it makes,
/// not of a check it performs.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../i18n/strings.g.dart';
import '../../media/ids.dart';
import '../../media/media_server_client.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_hub.dart';
import '../../media/media_kind.dart';
import '../../providers/discover_provider.dart';
import '../../providers/home_custom_rows_provider.dart';
import '../../focus/lost_focus.dart';
import '../../providers/home_extra_rows_provider.dart';
import '../../providers/home_layout_provider.dart';
import '../../providers/multi_server_provider.dart';
import '../../providers/tv_home_projection_provider.dart';
import '../../providers/unified_catalogs.dart';
import '../../screens/tv/tv_discovery_activation_mixin.dart';
import '../../screens/tv/tv_root_shell.dart' show TvShellSurface;
import '../../screens/tv/tv_continue_watching_screen.dart';
import '../../screens/tv/tv_unified_catalog_screen.dart';
import '../../media/unified/unified_route_context.dart';
import '../../navigation/tv/tv_content_route_registry.dart';
import '../../navigation/tv/tv_navigation_coordinator.dart';
import '../../services/settings_service.dart';
import '../../services/unified_catalog/home_custom_row_view_all.dart';
import '../../services/unified_catalog/home_custom_row.dart';
import '../../services/unified_catalog/unified_catalog_filters.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/layout_constants.dart';
import '../state_view.dart';
import 'tv_content_row.dart';
import 'tv_home_customize_controller.dart';
import 'tv_home_customize_footer.dart';
import 'tv_home_row_assembly.dart';
import 'tv_hero_billboard_card.dart' show TvHeroDimVeil;
import 'tv_hero_billboard_carousel.dart';
import 'tv_rail_stack.dart';
import 'tv_unified_layout.dart';

class TvContentFeed extends StatefulWidget {
  const TvContentFeed({super.key, this.onManageServers, this.onNavigateUp, this.onBack});

  /// Hoofdstuk 14.7's escape from a source picker with nothing reachable.
  final VoidCallback? onManageServers;

  /// UP out of the hero, into the active top-navigation destination.
  final VoidCallback? onNavigateUp;

  final VoidCallback? onBack;

  @override
  State<TvContentFeed> createState() => TvContentFeedState();
}

class TvContentFeedState extends State<TvContentFeed>
    with TvDiscoveryActivationMixin, WidgetsBindingObserver
    implements TvFocusRestoreHost {
  final _scroll = ScrollController();
  final _heroKey = GlobalKey<TvHeroBillboardCarouselState>();

  /// Who owns UP and DOWN between the rows (LAND4), and the keys they are
  /// reached by.
  ///
  /// Keyed on the stable `hubId` (hoofdstuk 17.5), never on an index: a
  /// re-projection that reorders rows must not hand a row's focus nodes and
  /// scroll position to a different row.
  final _rowStack = TvRailStack();
  final _continueWatchingAllKey = GlobalKey<TvContinueWatchingScreenState>();

  /// Hoofdstuk 7.6/19 restoration, by **group id** rather than by index. A row
  /// that gained a source, lost one, or came back shorter still returns the
  /// viewer to the title they left, or to its first card when that title is
  /// genuinely gone.
  final _focusedGroupIdByRowId = <String, String>{};
  String? _heroGroupId;

  /// A1a's footer row, one DOWN below the last content row.
  final _customizeFocus = FocusNode(debugLabel: 'tvHomeCustomizeFooter');

  HomeCustomRow? _pendingAddedRow;
  FocusNode? _addedRowLauncher;

  bool _rowHasFocus = false;
  bool _atTop = true;

  /// Whether the last build had a billboard at all, so [_focusHeroFromFirstRow]
  /// can tell "the hero is scrolled out of the viewport" from "there is no
  /// hero" without reading a provider off the focus path.
  bool _hasHero = false;
  bool _appResumed = true;

  /// Set by the shell when Home stops being the active destination. Read
  /// rather than inferred: an offstage `IndexedStack` child keeps building, so
  /// "am I on screen" is not something this widget can see for itself.
  bool _destinationActive = true;

  late DiscoverProvider _discover;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _discover = context.read<DiscoverProvider>();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _customizeFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed != _appResumed) setState(() => _appResumed = resumed);
  }

  void _onScroll() {
    final atTop = !_scroll.hasClients || _scroll.offset <= 0.5;
    if (atTop != _atTop) setState(() => _atTop = atTop);
  }

  /// Called by the shell on a destination switch. Stopping the rotation is the
  /// point (hoofdstuk 9.6, fase-8 brief §9: "Bij Home verlaten: timer
  /// stopt/pausert"), and it is a flag rather than a dispose so returning to
  /// Home finds the feed exactly as it was left — scroll position, focused
  /// card, active slide (§19).
  void setDestinationActive(bool active) {
    if (active == _destinationActive) return;
    setState(() => _destinationActive = active);
  }

  /// Hoofdstuk 7.1/7.3: DOWN out of the top navigation lands on Afspelen.
  /// Falls through to the first row for a Home with no hero at all, so the
  /// remote is never stranded.
  bool focusPrimary() {
    if (_focusHeroCta((hero) => hero.focusPlay())) return true;
    return _focusFirstRow();
  }

  /// Restoration entry point: the card the viewer was last on, else the hero.
  bool focusRestored() => _focusFirstRow() || focusPrimary();

  /// The first row that can actually take the focus, in **display** order.
  ///
  /// `focusCurrent` rather than "the first card": a row the viewer has already
  /// walked keeps its place, so going up to the hero and back down returns them
  /// to the title they were on. A row whose cards are scrolled out of the band
  /// has no focus node yet and reports false, and the next row down is then the
  /// honest answer.
  bool _focusFirstRow() => _rowStack.focusFirstCurrent();

  /// UP out of the first row (hoofdstuk 7.3: "terug naar de laatst gebruikte
  /// hero-CTA"). Falls through to the top navigation when there is no hero.
  ///
  /// The scroll is not a flourish, it is the fix for a real dead end. Focusing
  /// a content row scrolls the feed so the row is fully visible (33.2 draws
  /// exactly that), and a `ListView` disposes what it can no longer see — so by
  /// the time the viewer presses UP, the carousel is very often not in the tree
  /// and `_heroKey.currentState` is null. Without this the press fell through
  /// to the top navigation and the billboard became unreachable from below,
  /// which is precisely the traversal 7.3 specifies.
  ///
  /// `jumpTo`, not `animateTo`: the hero has to be *built* before its CTA can
  /// take the focus, and an animated scroll gives no frame at which that is
  /// guaranteed. The viewer reads this as the billboard coming back with the
  /// focus, not as a jump — and under reduced motion an instant change is the
  /// right answer anyway.
  ///
  /// **The scroll comes first, in both branches.** The earlier version tried
  /// `focusLastCta()` before restoring the offset and returned as soon as it
  /// succeeded. That reads as "the hero is still here, nothing to scroll" and
  /// it is not: a `ListView` keeps building for a whole `cacheExtent` past the
  /// viewport, `canRequestFocus` is true for a mounted-but-offscreen node, and
  /// a bare `requestFocus()` provokes no `ensureVisible` of its own — only the
  /// traversal policy does that, and this is not traversal. So on the ordinary
  /// case, one row down and straight back up, the CTA took the focus while the
  /// billboard was entirely off the top of the screen, and `jumpTo(0)` on the
  /// line below was skipped. The next press then left for the top navigation
  /// and the hero was unreachable from below — the exact dead end this method
  /// exists to close. The doc that defended the early return only reasoned
  /// about the *disposed* hero, which is the other half of the same case.
  void _focusHeroFromFirstRow() {
    if (!_hasHero) {
      widget.onNavigateUp?.call();
      return;
    }
    if (_focusHeroCta((hero) => hero.focusLastCta())) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_focusHeroCta((hero) => hero.focusLastCta())) return;
      widget.onNavigateUp?.call();
    });
  }

  /// The one place that hands the ring to the billboard, whichever press asked.
  ///
  /// Restoring the offset is not this method's flourish, it is its reason to
  /// exist, and the paragraphs above [_focusHeroFromFirstRow] are the long form
  /// of why. What made it a shared concern is HERO4: the same reasoning applies
  /// to `focusPrimary`, and `focusPrimary` did not do it. DOWN out of the top
  /// navigation focuses the hero without any traversal in between, so it never
  /// scrolled — and the feed is very often *not* at the top when it arrives,
  /// because leaving Home for another destination keeps the scroll position
  /// (hoofdstuk 9.6) and coming back from a pushed content route keeps it too.
  /// The CTA row then took the ring 721 px above the fold, drawn at y=19 under
  /// the opaque top band with no artwork behind it, which is the state that was
  /// photographed on hardware. Measured in the bundle
  /// `tvos-home-hero-return-probe-1788613144700`.
  bool _focusHeroCta(bool Function(TvHeroBillboardCarouselState hero) request) {
    if (!_hasHero) return false;
    _revealHero();
    final hero = _heroKey.currentState;
    return hero != null && request(hero);
  }

  /// The invariant, and the one place that keeps it: **the billboard holding
  /// the ring means the billboard is on screen.**
  ///
  /// Hardening the three entry points above was not enough, because the press
  /// the report was photographed on goes through none of them. Play something
  /// from a Home row and come back: `onPlaybackReturned` refreshes the item,
  /// Home re-projects, and the tile the push left from no longer exists — so
  /// the shared content scope has nothing remembered to restore and
  /// `FocusScopeNode.requestFocus` descends into the first focusable
  /// descendant of the content instead. Since DEC-095 the carousel is a layer
  /// beside the list rather than a child of it, so it is mounted at any offset
  /// and that first descendant is the Afspelen pill. The ring landed on it,
  /// `focusPrimary()` was never called, and the feed stayed 721 px down:
  /// artwork above the fold, the pill drawn at y=19 behind the opaque top band.
  /// That is the photograph, and `tvos.home.hero-return-after-playback`
  /// reproduces it over the real remote path (focus-trace hop 14,
  /// `play_button -> tvHeroPlay` on `key:Escape`).
  ///
  /// So this is wired to the carousel *gaining the focus*, not to any caller.
  /// `jumpTo` rather than `animateTo` for the same reason the CTA paths use it:
  /// there is no frame at which an animated scroll can promise the billboard is
  /// under the node that already holds the ring, and under reduced motion an
  /// instant change is the right answer anyway.
  void _revealHero() {
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
  }

  /// The feed's scroll offset, so a test can prove the hero is back *in view*
  /// and not merely focused — the two came apart, and only the second was ever
  /// asserted.
  @visibleForTesting
  double get scrollOffset => _scroll.hasClients ? _scroll.offset : 0;

  /// Every hoofdstuk 9.6 pause condition this widget owns, in one place.
  ///
  /// `ModalRoute.isCurrent` is what covers "een overlay open is" and "een
  /// source picker open is" without this widget having to know what an overlay
  /// is — a pushed picker, detail page or player makes Home's own route
  /// non-current, and reading it in `build` means a push rebuilds this. It is
  /// the same predicate the pre-fase-8 Home used for the same question.
  ///
  /// Deliberately *not* "does the feed hold the focus". That reads as the same
  /// thing and is not: the fase-7 top navigation is outside this widget, so
  /// resting on the bar would stop the carousel — and a viewer standing on the
  /// nav watching the billboard cycle is the case hoofdstuk 9.6 is describing,
  /// not one it excludes. A *content row* holding the focus is excluded, and
  /// that is a condition 9.6 names.
  ///
  /// PB-10's [SettingsService.tvHeroAutoAdvance] is a sixth condition, read
  /// here rather than through a listenable: this getter is already
  /// recomputed on every build, and this widget rebuilds on every one of the
  /// other five conditions changing, so Home does not need its own listener
  /// for a toggle the Appearance screen's switch tile already reacts to.
  bool get _autoplayEnabled =>
      _destinationActive &&
      _appResumed &&
      _routeIsCurrent &&
      !_rowHasFocus &&
      _atTop &&
      SettingsService.instance.read(SettingsService.tvHeroAutoAdvance);

  bool get _routeIsCurrent => ModalRoute.of(context)?.isCurrent ?? true;

  Future<void> _activate(UnifiedMediaGroup group, {String? containerId}) async {
    // A Nu op tv card tunes its channel; it has no detail page to open.
    if (await context.read<HomeExtraRowsProvider?>()?.activateLiveTv(context, group) ?? false) return;
    if (!mounted) return;
    await activateDiscoveryGroup(group, onManageServers: widget.onManageServers, containerId: containerId);
  }

  Future<void> _activateContinueWatching(UnifiedMediaGroup group, String containerId) => _openFromCard(
    group,
    containerId,
    () => activateContinueWatchingGroup(group, containerId: containerId, onManageServers: widget.onManageServers),
  );

  /// Opens the player or the menu from [group]. Its card can leave the row
  /// meanwhile (watched to the end, hidden); the remote then goes to the next.
  Future<void> _openFromCard(UnifiedMediaGroup group, String containerId, Future<void> Function() open) =>
      rescueAfterReturn(
        this,
        open: open,
        gone: () => !(_rowStack.keyFor(containerId).currentState?.hasGroup(group.groupId) ?? false),
        move: () {
          if (!restoreTvFocus(TvFocusRestoreTarget(itemId: group.groupId, containerId: containerId))) _focusNearRow(0);
        },
      );

  /// The row under the remote is gone (its last card was watched or hidden).
  void _focusNearRow(int index) {
    if (_rowStack.focusNear(index) || focusPrimary()) return;
    if (canTakeFocus(_customizeFocus)) {
      _customizeFocus.requestFocus();
    } else {
      widget.onNavigateUp?.call();
    }
  }

  /// HERO7: resolves a card by its stable rowId+groupId directly, instead of
  /// the ambient `contentFocusScope` history a detail route's own related-rail
  /// wipes on the way out. `false` (row gone, or the card scrolled out of a
  /// virtualized range) is the caller's cue to fall back further — see
  /// [TvDiscoveryRailState.focusGroup].
  @override
  bool restoreTvFocus(TvFocusRestoreTarget target) {
    final containerId = target.containerId;
    if (containerId == null) return false;
    // The rail reports the tile it lands on, which is another one than asked
    // for when the card went into another card in the meantime.
    return _rowStack.keyFor(containerId).currentState?.focusGroup(target.itemId) ?? false;
  }

  /// Hoofdstuk 23's menu on a Home row.
  ///
  /// [isInContinueWatching] is passed per row rather than derived from the
  /// group, because it is a fact about *where the card is*: the same title can
  /// sit in Verder kijken and in a recommendation row on one screen, and
  /// "Verwijder uit Verder kijken" only means something on the first.
  /// The sectioned overview behind Verder kijken (mockup 38 D, DEC-144 fase 2),
  /// as its own content route under the shell like a custom row's catalog.
  Future<void> _openContinueWatchingAll() {
    Widget builder(_) => TvContinueWatchingScreen(key: _continueWatchingAllKey);
    final nested = openTvContentRoute(
      id: 'tvContinueWatchingAll',
      builder: builder,
      screenKey: _continueWatchingAllKey,
    );
    if (nested != null) return nested.then((_) {});
    return Navigator.of(context).push(MaterialPageRoute(builder: builder));
  }

  Future<void> _openContextMenu(
    UnifiedMediaGroup group, {
    required bool isInContinueWatching,
    required String containerId,
  }) => _openFromCard(
    group,
    containerId,
    () => openDiscoveryContextMenu(
      group,
      isInContinueWatching: isInContinueWatching,
      containerId: containerId,
      onChanged: () => _refreshGroupSources(group),
      // A1b, the short way in: the same entry the footer offers, reachable
      // from any card on Home without walking past every row to the bottom
      // (DEC-100 (3)).
      extraAction: (label: t.unifiedCatalog.homeRows.customize, onSelected: _openCustomize),
    ),
  );

  /// ROW1c: a viewer-defined row's own "Alle N" tile opens the complete
  /// catalog with that row's exact filter and sort already applied, for this
  /// visit only (Michel, 6 September 2026) — see
  /// [TvUnifiedCatalogScreen.initialFilterOverride].
  ///
  /// [hubId] is the row's own [UnifiedMediaHub.hubId] (the same key the
  /// caller already matched `target` against in `viewAllTargets`), used only
  /// for the route id below. `HomeCustomRowViewAllTarget` itself carries no
  /// row id (see `home_custom_row_view_all.dart`) and its `count` is
  /// `content.loadedCount`, what has loaded so far and not a fixed row
  /// property, so keying the id on `target.hashCode` gave a second press on
  /// the same tile a new id the moment a background reload changed the count
  /// between two presses.
  Future<void> _openViewAll(String hubId, HomeCustomRowViewAllTarget target) {
    final catalogs = context.read<UnifiedCatalogs>();
    Widget builder(BuildContext _) => TvUnifiedCatalogScreen(
      catalog: catalogs.forKind(target.kind),
      title: target.kind == MediaKind.movie
          ? t.unifiedCatalog.discovery.allMovies
          : t.unifiedCatalog.discovery.allSeries,
      onManageServers: widget.onManageServers,
      initialFilterOverride: UnifiedCatalogPreferences(sort: target.sort, filters: target.filters),
    );
    // SYS-1d: same registry path `media_navigation_helper.dart`'s collection
    // opener uses, so the shell/top navigation stays up rather than a bare
    // push covering it. Off TV, or a test that never mounted the shell,
    // `openTvContentRoute` answers null and this falls back as before.
    final nested = openTvContentRoute(id: 'tvHomeRowViewAll_$hubId', builder: builder);
    if (nested != null) return nested.then((_) {});
    return Navigator.of(context).push(MaterialPageRoute(builder: builder));
  }

  /// Refreshes every source [group] carries after a hoofdstuk-23 write landed.
  ///
  /// **Not "the projection recomputes on its own" — that is true of Continue
  /// Watching alone, and this menu opens on every row, not only that one.**
  /// `ContinueWatchingRow.onWatchStateChanged` reacts to every mark and to
  /// the first and last progress report of a play (`ProgressRefreshGate`) and
  /// calls `refreshContinueWatching()`, whose own doc
  /// says it "never refetches hubs" — by design, it is a background poll of
  /// one row, not a general invalidation. A markeer bekeken/onbekeken done
  /// from a Top Picks or Recently Released card is exactly the case that
  /// misses: `_hubs` stays the list that was already there, so
  /// [TvHomeProjectionProvider]'s own change guard (element-identity
  /// `listEquals`) never fires and that card's watched badge — read straight
  /// off the projected `group.watchState`, hoofdstuk 12's groups carry no
  /// live patch of their own — is stale until the next full [DiscoverProvider.load].
  ///
  /// [DiscoverProvider.updateItem] is the same incremental refresh I19 already
  /// gives a playback return (`activateDiscoveryGroup`'s `onPlaybackReturned`):
  /// refetch one item, swap it into on-deck/hubs by id, notify. Looping every
  /// source rather than only the representative one is deliberate — "Alle
  /// bronnen" writes every membership, so every membership's card (a title can
  /// appear once per server it is on) needs the same refresh, not just the one
  /// the group happens to display first.
  void _refreshGroupSources(UnifiedMediaGroup group) {
    final discover = context.read<DiscoverProvider>();
    for (final source in group.sources) {
      unawaited(discover.updateItem(source.item.id, serverId: source.item.serverId));
    }
  }

  Future<void> _activateHero(
    UnifiedMediaGroup group, {
    required UnifiedActivationIntent intent,
    required bool playDirectly,
  }) => activateDiscoveryGroup(
    group,
    intent: intent,
    playDirectly: playDirectly,
    onManageServers: widget.onManageServers,
  );

  /// Continue Watching, then Recently Released, then the recommendation rows
  /// in `DiscoverProvider`'s own order.
  ///
  /// That is exactly the order the pre-fase-8 TV Home had (`_tvBrowseHubs`:
  /// continue watching, latest movies, hubs), and it is kept rather than
  /// re-derived from hoofdstuk 9.1's three-row sketch. 33.1 and 33.2 bind the
  /// *first* row as Continue Watching, which holds either way; 33.3 binds
  /// "de canonieke providervolgorde" for what follows, and reordering the rows
  /// of a shipped Home on the strength of a sketch would be a product change
  /// made silently.
  ///

  @override
  Widget build(BuildContext context) {
    final projection = context.watch<TvHomeProjectionProvider>();
    final discover = context.watch<DiscoverProvider>();
    final layout = context.watch<HomeLayoutProvider?>();
    final customRows = context.watch<HomeCustomRowsProvider?>();
    final extraRows = context.watch<HomeExtraRowsProvider?>();
    final rows = tvHomeFeedRows(projection: projection, layout: layout, customRows: customRows, extraRows: extraRows);
    // ROW1c. Built once per build rather than looked up per row: `viewAll`
    // hubIds move as the feed reorders, and matching by the same key the rows
    // are already keyed on is simpler than a second lookup per row.
    final viewAllTargets = customRows?.viewAllTargetsByHubId() ?? const <String, HomeCustomRowViewAllTarget>{};
    // Read off the projection's own row rather than matched against a slug
    // literal: the slug is a parameter of `projectContinueWatching`, so a
    // literal here would be a second definition that can drift from it.
    final continueWatchingHubId = projection.continueWatching?.hubId;

    final billboard = homeBillboardGroups(projection: projection, latestMovies: discover.latestMovies, rows: rows);
    final heroGroups = billboard.groups;
    final reserveHeroSpace = heroGroups.isEmpty && !billboard.settled;
    _hasHero = heroGroups.isNotEmpty;
    // In draw order, so "the row below this one" follows the page rather than
    // the order the keys were first created in — a Home-layout reorder or a
    // re-projection changes the former and not the latter.
    final lostRow = _rowStack.layOut(rows.map((row) => row.hubId));
    if (lostRow != null) rescueLostFocus(this, () => _focusNearRow(lostRow));
    if (_pendingAddedRow != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusAddedRow());
    }

    if (rows.isEmpty && heroGroups.isEmpty && !reserveHeroSpace) {
      return _emptyOrLoading(discover, hasSavedRows: customRows?.hasSavedRows ?? false);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = TvLayoutConstants.scaleOf(context);
        final viewportHeight = constraints.maxHeight;
        // DEC-095, mockup 30 A1. The *hero block* is what the landing shows
        // above the first rail's label, and it is a list child like the rows,
        // so the label, the peeking posters and the text scroll as one page.
        // The *backdrop* is taller than that block — it runs up behind the top
        // navigation and down behind the peeking rail — so it cannot live
        // inside the list's viewport; it is a layer under the list, translated
        // by the list's own offset, which reads as the same page scrolling.
        final heroBlock = TvHomeLayout.heroBlockHeight(viewportHeight, scale);
        final navBand = TvShellSurface.topBandHeightOf(context);
        final bleed = Size(constraints.maxWidth, navBand + viewportHeight);
        final textBottom = (viewportHeight - heroBlock) + TvHomeLayout.heroTextRailGap * scale;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (heroGroups.isNotEmpty)
              Positioned(
                top: -navBand,
                left: 0,
                right: 0,
                height: bleed.height,
                // Mirrors the rows' own `Focus` below: it carries no content,
                // takes no focus of its own and no traversal, and exists only
                // to hear its subtree gain the ring. See [_revealHero].
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onFocusChange: (has) {
                    if (has) _revealHero();
                  },
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedBuilder(
                          animation: _scroll,
                          builder: (context, child) => Transform.translate(
                            offset: Offset(0, -(_scroll.hasClients ? _scroll.offset : 0.0)),
                            child: child,
                          ),
                          child: TvHeroBillboardCarousel(
                            key: _heroKey,
                            groups: heroGroups,
                            size: bleed,
                            textBottom: textBottom,
                            clientFor: _clientFor,
                            autoplayEnabled: _autoplayEnabled,
                            // 33.2: the hero's text fades once a row has the focus.
                            // HERO6: and whenever the feed is scrolled. The CTA row
                            // then sits at y=19 under the top navigation, and Menu
                            // from a row puts the ring on that bar without touching
                            // the scroll. [_revealHero] brings `_atTop` back the
                            // moment a CTA takes the ring, so the text follows.
                            textOpacity: _rowHasFocus || !_atTop ? 0 : 1,
                            hideSpoilers: SettingsService.instance.read(SettingsService.hideSpoilers),
                            initialGroupId: _heroGroupId,
                            onActiveGroupChanged: (id) => _heroGroupId = id,
                            onActivate: _activateHero,
                            onNavigateDown: _focusFirstRow,
                            onNavigateUp: widget.onNavigateUp,
                            onBack: widget.onBack,
                          ),
                        ),
                        // Under full-bleed the picture steps back with the text
                        // (mockup 30 B). Screen-fixed over the scrolled card,
                        // see [TvHeroDimVeil].
                        TvHeroDimVeil(dim: _rowHasFocus ? 1 : 0),
                      ],
                    ),
                  ),
                ),
              ),
            ShaderMask(
              // Same treatment as the landings (33.3): the peeking row at the
              // bottom edge fades into the page instead of being cut off flat.
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: const [Color(0x00000000), Color(0xFF000000)],
                stops: [0, TvDiscoveryLayout.pageBottomFade * scale / bounds.height],
              ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: ListView(
                controller: _scroll,
                padding: EdgeInsets.only(bottom: TvHomeLayout.heroRowGap * scale),
                children: [
                  // The hero block, or 9.7's reserved space while the featured
                  // query is still out: "de billboardruimte wordt gereserveerd
                  // totdat de featured-query gereed is". Space, not a spinner —
                  // the rows below are already real, and a second loading
                  // indicator over live content reads as a fault.
                  if (reserveHeroSpace || heroGroups.isNotEmpty) SizedBox(height: heroBlock),
                  // One `Focus` around the rows and nothing else: this is the
                  // single bit the carousel is told about, and it carries no
                  // content — see the library doc.
                  Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onFocusChange: (has) {
                      if (has != _rowHasFocus) setState(() => _rowHasFocus = has);
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < rows.length; i++) ...[
                          if (i > 0) SizedBox(height: TvDiscoveryLayout.sectionGap * scale),
                          SizedBox(
                            height: TvContentRow.height(scale),
                            child: TvContentRow(
                              hub: rows[i],
                              isContinueWatching: rows[i].hubId == continueWatchingHubId,
                              continueWatchingCount: projection.continueWatchingCount,
                              onViewAllContinueWatching: _openContinueWatchingAll,
                              railKey: _rowStack.keyFor(rows[i].hubId),
                              clientFor: _clientFor,
                              initialFocusedGroupId: _focusedGroupIdByRowId[rows[i].hubId],
                              onFocusedGroupChanged: (id) => _focusedGroupIdByRowId[rows[i].hubId] = id,
                              successorOf: rows[i].hubId == continueWatchingHubId
                                  ? projection.continueWatchingSuccessorOf
                                  : null,
                              onActivate: (group) => rows[i].hubId == continueWatchingHubId
                                  ? _activateContinueWatching(group, rows[i].hubId)
                                  : _activate(group, containerId: rows[i].hubId),
                              // No menu on a Nu op tv card: every action in
                              // it is about a library title.
                              onContextMenu: (group) => extraRows?.isLiveTv(group) ?? false
                                  ? null
                                  : _openContextMenu(
                                      group,
                                      isInContinueWatching: rows[i].hubId == continueWatchingHubId,
                                      containerId: rows[i].hubId,
                                    ),
                              // Row to row, at the column the step leaves from
                              // (LAND4). UP that runs out of rows above goes back
                              // to the hero; DOWN off the last row has nothing
                              // below it.
                              onNavigateUp: _rowStack.up(
                                i,
                                whenExhausted: heroGroups.isEmpty ? null : _focusHeroFromFirstRow,
                              ),
                              onNavigateDown: _rowStack.down(i, whenExhausted: _customizeFocus.requestFocus),
                              // DEC-095 (3)/(4): a focused rail puts its label
                              // under the top navigation, first row and deeper
                              // rows alike, so the rail below it is wholly on
                              // screen and no band is held open for the hero.
                              tileScrollAlignment: TvHomeLayout.rowTileScrollAlignment(viewportHeight, scale),
                              automationRailIndex: i,
                              viewAllTarget: viewAllTargets[rows[i].hubId],
                              onViewAll: (t) => _openViewAll(rows[i].hubId, t),
                            ),
                          ),
                        ],
                        // A1a: one line over the full width under the last row,
                        // one DOWN away and never sideways. It is the only
                        // chrome ROW1 puts on the page, and it costs a row of
                        // its own precisely so the hero keeps every direction
                        // hoofdstuk 7.3 gave it.
                        SizedBox(height: TvDiscoveryLayout.sectionGap * scale),
                        TvHomeCustomizeFooter(
                          focusNode: _customizeFocus,
                          scale: scale,
                          onPressed: _openCustomize,
                          // One index past the last row, so the stack walks
                          // back up over any row that declines — an empty one,
                          // or one scrolled out of its band — instead of
                          // stopping dead on it.
                          onNavigateUp: () => _rowStack.up(rows.length, whenExhausted: _focusHeroFromFirstRow)?.call(0),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openCustomize() async {
    _pendingAddedRow = null;
    // The context-menu entry runs after its close future, before its launcher
    // restoration has committed. Capture the real Home launcher after it.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final launcher = FocusManager.instance.primaryFocus;
    final row = await openTvHomeCustomizePanel(context, clientFor: _clientFor);
    if (!mounted || row == null) return;
    // The overlay restores its launcher in a post-frame callback. Let that
    // focus transaction finish before checking ownership of the new intent.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() {
      _pendingAddedRow = row;
      _addedRowLauncher = launcher;
    });
  }

  void _focusAddedRow() {
    final row = _pendingAddedRow;
    if (!mounted || row == null) return;
    if (!_destinationActive || _addedRowLauncher?.hasPrimaryFocus != true) {
      _pendingAddedRow = null;
      return;
    }
    final layout = context.read<HomeLayoutProvider?>();
    final customRows = context.read<HomeCustomRowsProvider?>();
    final exists = layout?.customRowById(row.id) != null && !layout!.isRowHidden(row.layoutRowId);
    // Provider notifications rebuild Home when the request finishes. Keep the
    // launcher usable meanwhile; no polling or timing assumption is needed.
    if (exists && (customRows?.isLoading(row.id) ?? false)) return;
    _pendingAddedRow = null;
    if (exists && customRows?.contentFor(row.id)?.isEmpty == false) {
      final rail = _rowStack.keyFor(UnifiedMediaHub.synthesizedHubId(row.hubSlug)).currentState;
      if (rail?.focusColumn(0) ?? false) return;
    }
    // Removed, hidden, failed or empty: return to an existing Home control.
    if (canTakeFocus(_customizeFocus)) {
      _customizeFocus.requestFocus();
    } else {
      if (!focusPrimary()) widget.onNavigateUp?.call();
    }
  }

  MediaServerClient? Function(String serverId) get _clientFor =>
      (serverId) => context.read<MultiServerProvider>().serverManager.getClient(ServerId(serverId));

  /// The page with nothing on it.
  ///
  /// [hasSavedRows] puts the footer here too (ROW1j). It normally lives under
  /// the last row, and a profile whose servers went away has no rows, no cards
  /// and therefore no context menu either — so the rows it had saved became
  /// unreachable, exactly when a viewer would want to go and look at them.
  /// Without saved rows there is nothing to customise and the bare message
  /// stays bare.
  /// SYS-4: same fixed-size bug as `StateView` (`widgets/state_view.dart`),
  /// same fix, and the same reasoning: `TvLayoutConstants.scaleOf` alone, no
  /// extra multiplier (fix-round 1 removed a flat `2.0` that had no basis).
  /// Being TV-only code, this needs no `PlatformDetector.isTV()` gate.
  Widget _emptyOrLoading(DiscoverProvider discover, {required bool hasSavedRows}) {
    if (discover.isLoading || discover.areHubsLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (discover.errorMessage != null) {
      return StateView.error(
        title: discover.errorMessage!,
        icon: Symbols.error_outline_rounded,
        onRetry: () => unawaited(_discover.load()),
      );
    }
    final tk = tokens(context);
    final scale = TvLayoutConstants.scaleOf(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.movie_rounded, fill: 1, size: 64 * scale, color: tk.text.withValues(alpha: 0.3)),
          SizedBox(height: 16 * scale),
          Text(
            t.discover.noContentAvailable,
            style: TextStyle(color: tk.text, fontSize: (DefaultTextStyle.of(context).style.fontSize ?? 14.0) * scale),
          ),
          SizedBox(height: 8 * scale),
          Text(
            t.discover.addMediaToLibraries,
            style: TextStyle(
              color: tk.textMuted,
              fontSize: (DefaultTextStyle.of(context).style.fontSize ?? 14.0) * scale,
            ),
          ),
          if (hasSavedRows) ...[
            SizedBox(height: TvDiscoveryLayout.sectionGap * TvLayoutConstants.scaleOf(context)),
            TvHomeCustomizeFooter(
              focusNode: _customizeFocus,
              scale: TvLayoutConstants.scaleOf(context),
              onPressed: _openCustomize,
              // Nothing above it here, so UP is an end like the other three.
            ),
          ],
        ],
      ),
    );
  }
}
