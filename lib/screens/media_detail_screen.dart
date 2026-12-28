import '../utils/offline_playback_target.dart';
import '../providers/local_library_provider.dart';
import 'media_detail/offline_artwork_file.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import '../media/ids.dart';
import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import '../automation/automation_event_log.dart';
import '../automation/automation_ids.dart';
import '../automation/automation_node.dart';
import '../automation/automation_screen.dart';
import '../automation/pleya_verify.dart';
import '../navigation/profile_navigation_scope.dart';
import '../navigation/tv/tv_navigation_coordinator.dart';
import '../navigation/tv/tv_nested_surface.dart';
import 'tv/tv_root_shell.dart';
import '../services/device_performance.dart';
import '../services/image_cache_service.dart';
import 'package:flutter/services.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/app_icon.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../widgets/collapsible_text.dart';
import '../widgets/rating_bottom_sheet.dart';
import '../focus/directional_focus_history.dart';
import '../focus/dpad_navigator.dart';
import '../focus/focusable_action_bar.dart';
import '../focus/focusable_button.dart';
import '../focus/focusable_wrapper.dart';
import '../focus/focus_theme.dart';
import '../focus/key_event_utils.dart';
import '../focus/input_mode_tracker.dart';
import '../utils/detail_header_layout.dart';
import '../utils/index_order.dart';
import '../utils/media_server_http_client.dart' show AbortController;
import '../utils/media_server_timeouts.dart';
import '../media/item_watcher.dart';
import '../profiles/active_profile_provider.dart';
import '../profiles/plex_home_service.dart';
import '../profiles/plex_self_account.dart';
import '../providers/tautulli_provider.dart';
import '../media/media_watch_stats.dart';
import '../services/item_watchers_service.dart';
import '../services/media_watch_stats_service.dart';
import 'media_detail/watch_stats_row.dart';
import '../media/library_query.dart';
import '../media/media_hub.dart';
import '../media/media_file_info.dart';
import '../media/media_source_info.dart';
import '../mpv/models.dart';
import '../utils/provider_extensions.dart';
import '../utils/plex_season_display.dart';
import '../diagnostics/select_trace.dart';
import '../diagnostics/select_trace_recorder.dart';
import '../media/media_item.dart';
import '../media/media_backend.dart';
import '../media/episode_collection.dart';
import '../services/watch_target.dart';
import '../media/unified/unified_route_context.dart';
import '../theme/mono_theme.dart';
import '../theme/mono_tokens.dart';
import '../utils/media_navigation_helper.dart';
import '../media/media_item_types.dart';
import '../media/media_review.dart';
import '../media/media_kind.dart';
import '../media/media_role.dart';
import '../media/paged_media_list_state.dart';
import '../media/season_episode_pager.dart';
import '../utils/resume_probe_cooldown.dart';
import '../widgets/media_card.dart';
import '../widgets/media_rating_badge.dart';
import '../i18n/strings.g.dart';
import '../widgets/optimized_media_image.dart';
import '../utils/media_image_helper.dart';
import '../utils/media_quality_labels.dart';
import '../services/plex_client.dart';
import '../media/media_server_client.dart';
import '../providers/trakt_account_provider.dart';
import '../services/pleya_server_client.dart';
import '../services/trakt/trakt_comments_client.dart';
import '../services/media_list_playback_launcher.dart';
import '../utils/content_utils.dart';
import '../utils/rating_utils.dart';
import '../models/download_models.dart';
import '../services/download_storage_service.dart';
import '../utils/download_version_utils.dart';
import '../utils/download_utils.dart';
import '../services/recommendations/library_visibility.dart';
import '../services/recommendations/recommendation_service.dart';
import '../services/settings_service.dart';
import '../services/track_preference_store.dart';
import '../services/rating_actions.dart';
import '../services/unified_action_outcome.dart';
import '../services/unified_catalog/unified_title_discovery.dart';
import '../services/unified_catalog/unified_title_playback.dart';
import '../services/unified_catalog/unified_title_scope.dart';
import '../services/watch_actions.dart';
import '../widgets/settings_builder.dart';
import '../utils/grid_size_calculator.dart';
import '../utils/layout_constants.dart';
import '../utils/tv_hig.dart';
import '../providers/download_provider.dart';
import '../providers/multi_server_provider.dart';
import '../providers/hidden_libraries_provider.dart';
import 'media_detail/now_watching_line.dart';
import 'media_detail/watched_by_row.dart';
import '../providers/offline_watch_provider.dart';
import '../providers/seerr_provider.dart';
import '../providers/watch_state_store.dart';
import '../providers/watchlist_provider.dart';
import '../providers/watchlist_store.dart';
import '../services/watchlist_ui_actions.dart';
import '../models/seerr/seerr_media.dart';
import '../utils/external_ids.dart';
import '../widgets/seerr_request_sheet.dart';
import '../utils/app_logger.dart';
import '../utils/formatters.dart';
import '../utils/scroll_utils.dart';
import '../utils/dialogs.dart';
import '../utils/share_media_item.dart';
import '../utils/snackbar_helper.dart';
import '../utils/video_player_navigation.dart';
import '../widgets/app_bar_back_button.dart';
import '../utils/desktop_window_padding.dart';
import '../widgets/horizontal_scroll_with_arrows.dart';
import '../widgets/media_context_menu.dart';
import '../widgets/media_menu_action.dart';
import '../widgets/pressable.dart';
import 'libraries/state_messages.dart';
import '../widgets/state_view.dart';
import '../widgets/overlay_sheet.dart';
import '../widgets/overlay_sheet_geometry.dart';
import '../widgets/placeholder_container.dart';
import '../mixins/watch_state_aware.dart';
import '../mixins/deletion_aware.dart';
import '../mixins/follows_hidden_libraries.dart';
import '../mixins/mounted_set_state_mixin.dart';
import '../mixins/server_bound_media_mixin.dart';
import '../utils/watch_state_notifier.dart';
import '../utils/deletion_notifier.dart';
import '../utils/global_key_utils.dart';
import '../widgets/episode_card.dart';
import '../widgets/fitting_title_text.dart';
import 'big_p/big_p_detail_peek.dart';
import 'actor_media_screen.dart';
import 'hub_detail_screen.dart';
import 'media_detail/borrowed_cast.dart';
import 'media_detail/cast_section.dart';
import 'media_detail/detail_header_content_clip.dart';
import 'media_detail/detail_header_light_scrim.dart';
import 'media_detail/detail_track_preview.dart';
import 'media_detail/extras_section.dart';
import 'media_detail/mobile/detail_activity_card.dart';
import 'media_detail/mobile/detail_ambient_background.dart';
import 'media_detail/mobile/detail_dark_style.dart';
import 'media_detail/mobile/detail_primary_actions.dart';
import 'media_detail/mobile/detail_reviews_section.dart';
import 'media_detail/mobile/detail_score_row.dart';
import 'media_detail/mobile/detail_seasons_rail.dart';
import 'media_detail/mobile/detail_tech_table.dart';
import 'media_detail/mobile/mobile_poster_hero.dart';
import 'media_detail/mobile_detail_hero.dart';
import 'media_detail/tv/tv_detail_action_panel.dart';
import 'media_detail/tv/tv_detail_backdrop.dart';
import 'media_detail/tv/tv_detail_cards.dart';
import 'media_detail/tv/tv_detail_discussion_card.dart';
import 'media_detail/tv/tv_detail_episode_card.dart';
import 'media_detail/tv/tv_detail_hero_widgets.dart';
import 'media_detail/tv/tv_detail_layout.dart';
import 'media_detail/tv/tv_detail_page.dart';
import 'media_detail/tv/tv_detail_tab_pill.dart';
import '../widgets/focusable_tab_chip.dart';
import '../widgets/hub_section.dart';
import '../widgets/ios_status_bar_tap_scroll_to_top.dart';
import '../widgets/loading_indicator_box.dart';
import '../widgets/mobile/mobile_audio_track_picker_sheet.dart';
import '../widgets/mobile/mobile_subtitle_track_picker_sheet.dart';
import '../widgets/tv/tv_catalog_card.dart';
import '../widgets/tv/tv_media_source_picker.dart';
import '../widgets/tv/tv_panel_primitives.dart';
import '../widgets/tv/tv_person_credit_card.dart';
import '../widgets/tv/tv_unified_layout.dart';
import '../widgets/tv/tv_view_all_action.dart';
import '../widgets/tv_browse_rail.dart';
import '../widgets/tv_spotlight_background.dart';
import '../navigation/main_screen_scope.dart';
import '../utils/error_message_utils.dart';
import '../widgets/scroll_crown/scroll_crown.dart';

part 'media_detail/action_buttons.dart';
part 'media_detail/audio_selector.dart';
part 'media_detail/detail_actions.dart';
part 'media_detail/detail_download_button.dart';
part 'media_detail/detail_household_activity.dart';
part 'media_detail/mobile_detail_info.dart';
part 'media_detail/mobile_detail_view.dart';
part 'media_detail/mobile_episodes_section.dart';
part 'media_detail/synopsis_panel.dart';
part 'media_detail/tv/tv_detail_actions.dart';
part 'media_detail/tv/tv_detail_discussions.dart';
part 'media_detail/tv/tv_detail_foreground.dart';
part 'media_detail/tv/tv_detail_foreground_metrics.dart';
part 'media_detail/tv/tv_detail_hero.dart';
part 'media_detail/tv/tv_detail_more_actions.dart';
part 'media_detail/tv/tv_detail_rail.dart';
part 'media_detail/tv/tv_detail_reveal.dart';
part 'media_detail/tv/tv_detail_screen.dart';
part 'media_detail/tv/tv_detail_sections.dart';
part 'media_detail/tv/tv_detail_season.dart';
part 'media_detail/tv/tv_detail_series.dart';
part 'media_detail/tv/tv_detail_tabs.dart';
part 'media_detail/tv/tv_detail_track_line.dart';
part 'media_detail/unified_detail_source.dart';

enum _SyncRuleAction { edit, remove, delete }

/// Contract implemented by [_MediaDetailScreenState] for "the player closed"
/// and "the app resumed": the two cases where a background-added episode or
/// watch-state change needs to reach an already-mounted detail screen.
/// [playedItemId] is null when the screen doesn't know what was played (e.g.
/// shuffle over a whole show).
abstract class MediaDetailPlaybackRefresh {
  Future<void> refreshAfterPlayback({String? playedItemId});
}

class MediaDetailScreen extends StatefulWidget {
  final MediaItem metadata;
  final bool isOffline;

  /// If provided, auto-selects this season index when the screen loads.
  /// Used when navigating to a show from a season context.
  final int? initialSeasonIndex;
  final String? initialSeasonId;
  final String? initialEpisodeId;

  /// Test seam: what Select on an episode of the open series does on TV, in
  /// place of starting the player.
  @visibleForTesting
  static ValueChanged<MediaItem>? debugOnPlayEpisode;

  /// Hero tag flown from the tapped poster (pointer platforms only). Null on TV
  /// and from entry points without a source poster (deep links, context menu).
  final Object? heroTag;

  /// Correlation id of the Select press that opened this screen, handed down as
  /// an explicit parameter. Null for every entry point that is not a TV
  /// activation. See [SelectTraceRecorder].
  final String? traceId;

  /// The group this concrete item was reached through (hoofdstuk 15 of
  /// docs/tvos-unified-experience.md), when it was reached through one.
  ///
  /// The page shows one source: the main source, or the chosen one when that
  /// cannot be read. This adds the "Bron: NAS • Films 4K [ Wijzigen ]" line and
  /// what a play starts. It carries the other sources' items for that play and
  /// nothing on the page reads from them, so there is no half merged page with
  /// seasons from one server and metadata from another.
  final UnifiedMediaRouteContext? unifiedRouteContext;

  /// Reopens the picker in details mode. Supplied by the activation site,
  /// which is the only thing holding the live group; null when the caller
  /// cannot replace this route.
  final UnifiedSourceChangeCallback? onChangeSource;

  const MediaDetailScreen({
    super.key,
    required this.metadata,
    this.isOffline = false,
    this.initialSeasonIndex,
    this.initialSeasonId,
    this.initialEpisodeId,
    this.heroTag,
    this.traceId,
    this.unifiedRouteContext,
    this.onChangeSource,
  });

  @override
  State<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

/// The detail screen itself, without a route around it.
///
/// Split out of [mediaDetailRoute] for PB-1: nested inside the TV shell there
/// is no `PageRoute` at all — `TvNestedRoute` takes a `WidgetBuilder` — and the
/// two shapes have to build the *same* screen from the same arguments. A second
/// argument list at the nested call site is a second thing to forget when this
/// one grows a parameter.
MediaDetailScreen mediaDetailPage({
  Key? key,
  required MediaItem metadata,
  bool isOffline = false,
  int? initialSeasonIndex,
  String? initialSeasonId,
  String? initialEpisodeId,
  Object? heroTag,
  String? traceId,
  UnifiedMediaRouteContext? unifiedRouteContext,
  UnifiedSourceChangeCallback? onChangeSource,
}) => MediaDetailScreen(
  key: key,
  metadata: metadata,
  isOffline: isOffline,
  initialSeasonIndex: initialSeasonIndex,
  initialSeasonId: initialSeasonId,
  initialEpisodeId: initialEpisodeId,
  heroTag: heroTag,
  traceId: traceId,
  unifiedRouteContext: unifiedRouteContext,
  onChangeSource: onChangeSource,
);

PageRoute<bool> mediaDetailRoute({
  required MediaItem metadata,
  bool isOffline = false,
  int? initialSeasonIndex,
  String? initialSeasonId,
  String? initialEpisodeId,
  Object? heroTag,
  String? traceId,
  UnifiedMediaRouteContext? unifiedRouteContext,
  UnifiedSourceChangeCallback? onChangeSource,
}) {
  // Built here, not in a lazy builder: the id has to be on the widget before
  // [State.initState] runs, otherwise the first link the screen records would
  // already be a frame late.
  final page = mediaDetailPage(
    metadata: metadata,
    isOffline: isOffline,
    initialSeasonIndex: initialSeasonIndex,
    initialSeasonId: initialSeasonId,
    initialEpisodeId: initialEpisodeId,
    heroTag: heroTag,
    traceId: traceId,
    unifiedRouteContext: unifiedRouteContext,
    onChangeSource: onChangeSource,
  );
  // Big P peeks in over the page (39 H); without a Big P session (TV,
  // desktop, Android, the iOS app on a Mac) the peek is nothing. TV detail
  // opens nested in the shell through [mediaDetailPage] and never gets here.
  if (!PlatformDetector.isTV()) {
    return MaterialPageRoute<bool>(
      builder: (_) => Stack(fit: StackFit.expand, children: [page, const BigPDetailPeek()]),
    );
  }

  return PageRouteBuilder<bool>(
    opaque: false,
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, animation, _, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic),
        child: child,
      );
    },
    transitionDuration: AppDurations.animMedium,
    reverseTransitionDuration: AppDurations.animMedium,
  );
}

class _MediaDetailScreenState extends State<MediaDetailScreen>
    with
        WatchStateAware,
        DeletionAware,
        MountedSetStateMixin,
        ServerBoundMediaMixin,
        RouteAware,
        WidgetsBindingObserver,
        FollowsHiddenLibraries
    implements MediaDetailPlaybackRefresh, TvFocusRestoreHost {
  final _UnifiedDetailSource _unifiedSource = _UnifiedDetailSource();

  /// Public input alias — used as the live source of truth until the detail
  /// fetch returns. Holds backend-neutral [MediaItem] data.
  MediaItem get _metadata => _fullMetadata ?? widget.metadata;
  List<MediaItem> _seasons = [];
  bool _isLoadingSeasons = false;
  bool _seasonsLoadFailed = false; // the seasons fetch threw (vs. a genuinely empty show)
  Completer<void>? _seasonsCompleter;
  List<MediaItem> _episodes = [];
  PagedMediaListState<MediaItem> _allEpisodes = const PagedMediaListState<MediaItem>();
  int _episodesLoadGeneration = 0;
  bool _showEpisodesDirectly = false;
  MediaItem? _fullMetadata;
  BorrowedCast? _borrowedCast;
  ItemWatchers? _watchers;

  /// What the server said per item: the page's own, and each season tab that
  /// opened. An id in [_householdActivityAsked] is on its way or already here.
  final Map<String, List<ItemWatcher>> _householdActivity = {};
  final Set<String> _householdActivityAsked = {};
  MediaWatchStats? _watchStats;
  MediaItem? _onDeckEpisode;
  MediaItem? _serverOnDeckEpisode;
  AbortController? _deferredResumeAbort;
  Future<MediaItem?>? _deferredResume;
  bool _deferredResumeFailed = false;

  bool _isLoadingMetadata = true;
  String? _detailAudioRequest;
  MediaItem? _detailAudioTarget;
  ({String show, ExternalIds ids})? _detailSeriesIds;
  MediaFileInfo? _detailFileInfo;
  int? _selectedDetailAudioTrackId, _selectedDetailSubtitleTrackId, _detailAudioPickId, _detailSubtitlePickId;
  bool _detailSubtitlePicked = false, _detailPickRemembered = true;

  void _updateDetailAudioState(VoidCallback update) {
    setState(update);
    _tvDetailPanelRevision.value++;
  }

  /// Meer acties stands in the sheet host, out of reach of this page's rebuild,
  /// and reads what has changed through this.
  final ValueNotifier<int> _tvDetailPanelRevision = ValueNotifier<int>(0);

  /// F19/A14: the metadata fetch itself threw (network/server error), as
  /// distinct from succeeding with a fallback. [_loadFullMetadata]'s "no
  /// client" branch (the server is simply gone) is not this — that keeps its
  /// own existing silent-fallback behaviour, hoofdstuk 21.8's territory, not
  /// 21.7's "detail load faalt voor die source".
  bool _metadataLoadFailed = false;
  List<MediaItem>? _extras;
  List<MediaHub> _relatedHubs = [];
  List<GlobalKey<HubSectionState>> _relatedHubKeys = [];
  bool _hasLoadedExtras = false;
  bool _hasLoadedRelatedHubs = false;
  bool _relatedHubsRequested = false;

  /// What the profile hides on this title's server. Every title in the rows
  /// under the page is from there; an answer asked for under an older set is
  /// dropped.
  Set<String> _hiddenHere = const {};
  final _tvDetailRailKey = GlobalKey<TvBrowseRailState>();
  final _tvDetailPageKey = GlobalKey<TvDetailPageState>();
  final Map<String, GlobalKey<MediaContextMenuState>> _tvDetailMenuKeys = {};
  final Map<String, List<MediaItem>> _tvDetailPersonMedia = {};

  /// The card each season tab was left on, by season.
  final Map<String, String> _tvDetailSeasonFocus = {};
  bool _tvDetailSectionLoading = false;
  List<TraktComment> _tvDetailDiscussions = const [];
  bool _tvDetailDiscussionsRequested = false;

  /// HERO7: back from a route a section's card opened.
  @override
  bool restoreTvFocus(TvFocusRestoreTarget target) =>
      _tvDetailPageKey.currentState?.restoreFocus(sectionId: target.containerId, itemId: target.itemId) ?? false;
  PageRoute<dynamic>? _route;
  RouteObserver<PageRoute<dynamic>>? _routeObserver;
  late final ScrollController _scrollController;
  final ScrollController _extrasScrollController = ScrollController();
  bool _watchStateChanged = false;

  /// Records a watch-state change on both the local flag and, when this screen
  /// is a nested TV route, on the route itself.
  ///
  /// The two are not the same thing. `_dismissTvDetail` substitutes the flag
  /// for an omitted result, but it only runs when this screen closes itself.
  /// Back pressed while focus sits in the top bar pops the route through
  /// `MainScreen`, which knows nothing about this flag, so without the second
  /// write the change is dropped and the row this was opened from never
  /// refreshes.
  void _markWatchStateChanged() {
    _watchStateChanged = true;
    if (!mounted) return;
    TvNestedRouteScope.readOf(context)?.markResult(true);
  }

  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0);
  bool _suppressBackAfterPop = false;
  final FocusNode _loadingFocusNode = FocusNode(debugLabel: 'MediaDetailLoading');
  bool _tvDetailRevealed = false;
  bool _tvDetailRevealScheduled = false;

  /// Tracks the loading→ready flip for `media_detail.ready`, alongside — not
  /// instead of — `AutomationScreen`'s own generic `screen.ready`. Separate
  /// state so a lazy `/v1/screens` poll re-evaluating `_detailReadiness()`
  /// can't cause a spurious re-emit.
  bool _mediaDetailReadyEventEmitted = false;
  bool _hasLoadedSeasons = false;
  bool _hasLoadedEpisodes = false;
  double? _tvDetailPendingRailHeight;
  double? _tvDetailStableRailHeight;
  MediaItem? _tvDetailFocusedEpisode;
  bool _tvDetailActionRowHasFocus = false;

  /// Serie is the tab a series opens on, unless a deep link names a season or
  /// an episode.
  late bool _tvDetailSeriesTabActive = !_hasInitialDetailFocusTarget;
  bool _tvDetailInitialFocusPending = false;

  // Inline season tabs
  int _selectedSeasonIndex = 0;

  final _seasonEpisodePager = SeasonEpisodePager();
  // A lazy episode rail is not necessarily the full season. Resolve the
  // resume target separately, without appending pages or moving focus.
  String? _seasonPlaybackLookupKey;
  Future<MediaItem?>? _seasonPlaybackLookup;
  MediaItem? _seasonPlaybackResolved;

  List<FocusNode> _seasonTabFocusNodes = [];
  bool _flattenEpisodesRevalidationInFlight = false;

  /// Same cooldown shape `main.dart`'s own resume probe uses, see
  /// [ResumeProbeCooldown].
  final _resumeCooldown = ResumeProbeCooldown();

  PagedMediaListState<MediaItem> get _selectedSeasonEpisodeState {
    if (_selectedSeasonIndex < 0 || _selectedSeasonIndex >= _seasons.length) {
      return const PagedMediaListState<MediaItem>();
    }
    return _seasonEpisodePager.stateFor(_seasons[_selectedSeasonIndex].id);
  }

  bool get _isLoadingEpisodes => _allEpisodes.isInitialLoading;
  bool get _isLoadingAllEpisodes => _allEpisodes.isLoadingMore;
  int get _allEpisodesTotal => _allEpisodes.totalCount;
  bool get _allEpisodesPageError => _allEpisodes.initialLoadFailed || _allEpisodes.pageLoadFailed;
  bool get _isLoadingSeasonEpisodes => _selectedSeasonEpisodeState.isInitialLoading;
  bool get _isLoadingMoreSeasonEpisodes => _selectedSeasonEpisodeState.isLoadingMore;
  bool get _seasonEpisodesPageError => _selectedSeasonEpisodeState.pageLoadFailed;
  bool get _seasonEpisodesFirstPageError => _selectedSeasonEpisodeState.initialLoadFailed;

  MediaItem _withFallbackLibrary(MediaItem item, MediaItem fallback) {
    return item.copyWith(
      libraryId: item.libraryId ?? fallback.libraryId,
      libraryTitle: item.libraryTitle ?? fallback.libraryTitle,
    );
  }

  final Map<int, GlobalKey<MediaContextMenuState>> _seasonContextMenuKeys = {};
  final ScrollController _seasonTabsScrollController = ScrollController();
  final FocusNode _firstEpisodeFocusNode = FocusNode(debugLabel: 'first_episode');
  final FocusNode _lastEpisodeFocusNode = FocusNode(debugLabel: 'last_episode');
  final FocusNode _initialEpisodeFocusNode = FocusNode(debugLabel: 'initial_episode');
  String? _lastEpisodeFocusPinnedKey;
  bool _suppressNextLastEpisodeFocusLoad = false;
  bool _initialDetailFocusApplied = false;
  bool _initialEpisodePagingInFlight = false;
  bool _initialEpisodePagingDone = false;
  static const int _episodesPageSize = 200;
  // Sentinel at the end of the inline episode list; its viewport position drives
  // lazy paging (the list is shrink-wrapped, so it can't self-detect near-end).
  final GlobalKey _episodeTailKey = GlobalKey();

  late final FocusNode _playButtonFocusNode;
  late final FocusNode _ratingChipFocusNode;
  // DEC-109: the "Meer lezen" action, only ever attached to a widget when the
  // synopsis actually overflows. Unattached, `requestFocus` on it is a no-op.
  late final FocusNode _tvDetailReadMoreFocusNode;
  late final FocusNode _tvDetailSeriesTabFocusNode;
  late final FocusNode _tvDetailEpisodesTabFocusNode;
  bool _tvDetailReadMoreVisible = false;
  Timer? _selectKeyTimer;
  bool _isSelectKeyDown = false;
  bool _longPressTriggered = false;
  static const _longPressDuration = Duration(milliseconds: 500);

  // Context menu key for the three-dots button
  final _contextMenuKey = GlobalKey<MediaContextMenuState>();

  // Locked focus pattern for extras
  int _focusedExtraIndex = 0;
  late final FocusNode _extrasFocusNode;
  final Map<int, GlobalKey<MediaCardState>> _extraCardKeys = {};
  final _extrasSectionKey = GlobalKey();

  // Locked focus pattern for overview
  late final FocusNode _overviewFocusNode;
  final _overviewSectionKey = GlobalKey();

  // Locked focus pattern for cast
  int _focusedCastIndex = 0;
  late final FocusNode _castFocusNode;
  final ScrollController _castScrollController = ScrollController();
  final _castSectionKey = GlobalKey();
  final _seasonsSectionKey = GlobalKey();

  // Focus target for the trailing info rows (studio / contentRating)
  late final FocusNode _infoRowsFocusNode;
  final _infoRowsSectionKey = GlobalKey();

  @override
  MediaItem get serverBoundMetadata => _metadata;

  @override
  bool get isServerBoundOffline => widget.isOffline;

  // WatchStateAware: watch the show/movie and all season/episode ratingKeys
  @override
  Set<String>? get watchedIds {
    final keys = <String>{_metadata.id};
    for (final season in _seasons) {
      keys.add(season.id);
    }
    for (final ep in _episodes) {
      keys.add(ep.id);
    }
    return keys;
  }

  @override
  String? get watchStateServerId => serverBoundServerId;

  @override
  Set<String>? get watchedGlobalKeys {
    final serverId = serverBoundServerId;
    if (serverId == null) return null;

    final keys = <String>{toServerBoundGlobalKey(_metadata.id, serverId: ServerId(serverId))};
    for (final season in _seasons) {
      keys.add(toServerBoundGlobalKey(season.id, serverId: ServerId(season.serverId ?? serverId)));
    }
    for (final ep in _episodes) {
      keys.add(toServerBoundGlobalKey(ep.id, serverId: ServerId(ep.serverId ?? serverId)));
    }
    return keys;
  }

  @override
  void onWatchStateChanged(WatchStateEvent event) {
    _markWatchStateChanged();
    if (event.changeType == WatchStateChangeType.removedFromContinueWatching) return;

    // Lists keep their server snapshots untouched; cards and the hero resolve
    // them against [WatchStateStore] at build, so a rebuild is all the
    // visuals need.
    setStateIfMounted(() {});

    if (event.changeType == WatchStateChangeType.progressUpdate && event.isNowWatched != true) return;
    if (event.moreToCome) return;

    if (widget.isOffline) {
      if (_metadata.isShow) {
        unawaited(_loadOfflineOnDeckEpisode());
      }
      return;
    }

    // Online: refresh server-derived counters and on-deck state. A watched
    // episode can change the hero play target even when the episode row itself
    // was already visible.
    unawaited(_refreshWatchState());
  }

  /// Session-fresh view of [item]: server snapshot + newest watch-state patch.
  MediaItem _fresh(MediaItem item) => context.readFreshWatchState(item);

  List<MediaItem> _freshAll(List<MediaItem> items) => context.readFreshWatchStateAll(items);

  MediaItem _normalizeRefreshedItem(MediaItem item, MediaItem fallback) {
    return _withFallbackLibrary(
      item.copyWith(
        serverId: item.serverId ?? fallback.serverId ?? _metadata.serverId,
        serverName: item.serverName ?? fallback.serverName ?? _metadata.serverName,
      ),
      fallback,
    );
  }

  void _patchItemEverywhere(MediaItem item) {
    final base = _fullMetadata ?? widget.metadata;
    if (base.id == item.id) {
      _fullMetadata = _normalizeRefreshedItem(item, base);
    }

    final onDeckEpisode = _onDeckEpisode;
    if (onDeckEpisode != null && onDeckEpisode.id == item.id) {
      _onDeckEpisode = _normalizeRefreshedItem(item, onDeckEpisode);
    }

    _patchItemInList(_seasons, item);
    _patchItemInList(_episodes, item);
    _syncFlattenEpisodeState();
    _seasonEpisodePager.patchEpisode(item.id, (existing) => _normalizeRefreshedItem(item, existing));
    final extras = _extras;
    if (extras != null) {
      _patchItemInList(extras, item);
    }

    _relatedHubs = _patchItemInHubs(_relatedHubs, item);
  }

  void _patchItemInList(List<MediaItem> items, MediaItem item) {
    for (var i = 0; i < items.length; i++) {
      if (items[i].id == item.id) {
        items[i] = _normalizeRefreshedItem(item, items[i]);
      }
    }
  }

  List<MediaHub> _patchItemInHubs(List<MediaHub> hubs, MediaItem item) {
    var changed = false;
    final updatedHubs = <MediaHub>[];
    for (final hub in hubs) {
      var hubChanged = false;
      final items = List<MediaItem>.of(hub.items);
      for (var i = 0; i < items.length; i++) {
        if (items[i].id == item.id) {
          items[i] = _normalizeRefreshedItem(item, items[i]);
          hubChanged = true;
        }
      }
      changed = changed || hubChanged;
      updatedHubs.add(hubChanged ? hub.copyWith(items: items) : hub);
    }
    return changed ? updatedHubs : hubs;
  }

  Future<void> _refreshItemInPlace(String itemId) async {
    final client = _getMediaClientForMetadata(context);
    if (client == null) return;

    try {
      final refreshed = await client.fetchItem(itemId);
      if (refreshed == null || !mounted) return;
      setStateIfMounted(() {
        _patchItemEverywhere(refreshed);
      });
    } catch (e) {
      appLogger.d('Item refresh failed for $itemId', error: e);
    }
  }

  @override
  Set<String>? get deletionIds {
    final keys = <String>{_metadata.id};
    for (final season in _seasons) {
      keys.add(season.id);
    }
    for (final ep in _episodes) {
      keys.add(ep.id);
    }
    return keys;
  }

  /// All servers while the page plays from another one than it shows: the
  /// keys below still name exactly what this page cares about.
  @override
  String? get deletionServerId => _routeContext?.playItem == null ? serverBoundServerId : null;

  @override
  Set<String>? get deletionGlobalKeys {
    final serverId = serverBoundServerId;
    if (serverId == null) return null;

    final keys = <String>{toServerBoundGlobalKey(_metadata.id, serverId: ServerId(serverId))};
    for (final season in _seasons) {
      keys.add(toServerBoundGlobalKey(season.id, serverId: ServerId(season.serverId ?? serverId)));
    }
    for (final ep in _episodes) {
      keys.add(toServerBoundGlobalKey(ep.id, serverId: ServerId(ep.serverId ?? serverId)));
    }
    final chosen = _routeContext?.sourceKey;
    if (chosen != null) keys.add(chosen);
    return keys;
  }

  @override
  void onDeletionEvent(DeletionEvent event) {
    if (_dropDeletedSource(event)) return;
    // Download-only deletions should only remove items when viewing offline content
    if (event.isDownloadOnly && !widget.isOffline) return;
    if (!event.isDownloadOnly && widget.isOffline) return;

    // Drop the episode from any visible/cached list. This fires whether we're
    // showing a flattened episode list or a season-tabs view of a show.
    final epIndex = _episodes.indexWhere((e) => e.id == event.itemId);
    if (epIndex != -1) {
      setState(() {
        if (_isFlattenEpisodeList) {
          _allEpisodes = _allEpisodes.removeWhere((episode) => episode.id == event.itemId);
          _episodes = _allEpisodes.items;
        } else {
          _episodes.removeAt(epIndex);
        }
      });
    }
    _seasonEpisodePager.removeEpisode(event.itemId);

    if (epIndex != -1 && _showEpisodesDirectly) {
      if (_episodes.isEmpty && (_metadata.isSeason || _metadata.isShow) && mounted) {
        _closeAfterContentGone();
      }
      return;
    }

    // If we have a season that matches the rating key exactly, then remove it from our list
    final seasonIndex = _seasons.indexWhere((s) => s.id == event.itemId);
    if (seasonIndex != -1) {
      setState(() {
        _seasons.removeAt(seasonIndex);
      });

      // If the show has no more seasons, navigate back up to the library
      if (_seasons.isEmpty && mounted) {
        _closeAfterContentGone();
        return;
      }
      _refreshWatchState();
      return;
    }

    // If a child item was delete, then update our list to reflect that.
    // If all children were deleted, remove our item.
    // Otherwise, just update the counts.
    for (final parentKey in event.parentChain) {
      final idx = _seasons.indexWhere((s) => s.id == parentKey);
      if (idx != -1) {
        final season = _seasons[idx];
        final newLeafCount = (season.leafCount ?? 1) - 1;
        if (newLeafCount <= 0) {
          // Season is now empty, remove it
          setState(() {
            _seasons.removeAt(idx);
          });

          // Otherwise we have no more seasons, so navigate up
          if (_seasons.isEmpty && mounted) {
            _closeAfterContentGone();
            return;
          }
        } else {
          setState(() {
            // Otherwise just update the counts
            _seasons[idx] = season.copyWith(leafCount: newLeafCount);
          });
        }
        _refreshWatchState();
        return;
      }
    }
  }

  /// Pleya's per-title resume lookup walks paged children. Keep metadata and
  /// focus available independently; a failed/aborted lookup cannot choose E1.
  void _startDeferredResume(PleyaServerClient client, MediaItem item) {
    _deferredResumeAbort?.abort();
    final abort = AbortController();
    _deferredResumeAbort = abort;
    _deferredResumeFailed = false;
    final key = item.globalKey;
    bool stillCurrent() => mounted && _deferredResumeAbort == abort && (_fullMetadata ?? _metadata).globalKey == key;
    _deferredResume = client
        .fetchResumeEpisode(item, abort: abort)
        .timeout(
          MediaServerTimeouts.interactive,
          onTimeout: () {
            abort.abort(timedOut: true);
            throw TimeoutException('Resume target lookup timed out');
          },
        )
        .then(
          (episode) {
            if (stillCurrent()) {
              setStateIfMounted(() {
                _serverOnDeckEpisode = episode;
                _onDeckEpisode = episode;
                _deferredResume = null;
                _seasonPlaybackLookupKey = null;
              });
              if (episode == null) _ensureFallbackOnDeckEpisode();
              unawaited(_syncUnifiedOnDeck());
            }
            return episode;
          },
          onError: (Object error, StackTrace stack) {
            if (stillCurrent()) {
              setStateIfMounted(() {
                _deferredResume = null;
                _deferredResumeFailed = true;
              });
              appLogger.d('Deferred resume lookup failed', error: error, stackTrace: stack);
            }
            return null;
          },
        );
  }

  /// Lightweight refresh for watch state changes - no loader, preserves scroll
  Future<void> _refreshWatchState() async {
    // Backend-neutral. Plex bundles metadata + on-deck in one round-trip
    // (`?includeOnDeck=1`); Jellyfin's [fetchItemWithOnDeck] chains a second
    // request to `/Shows/NextUp` for shows, so this costs one request on
    // Plex and two on Jellyfin, still far lighter than [_loadFullMetadata].
    final mediaClient = _getMediaClientForMetadata(context);
    if (mediaClient == null) return;
    final serverId = _metadata.serverId;
    if (serverId == null) return;
    final serverName = _metadata.serverName;

    try {
      final result = await (mediaClient is PleyaServerClient
          ? mediaClient.fetchItem(_metadata.id).then((item) => (item: item, onDeckEpisode: null as MediaItem?))
          : mediaClient.fetchItemWithOnDeck(_metadata.id));
      final metadata = result.item;
      final onDeckEpisode = result.onDeckEpisode;
      if (metadata != null) {
        final refreshedMetadata = _withFallbackLibrary(
          metadata.copyWith(serverId: serverId, serverName: serverName ?? metadata.serverName),
          _metadata,
        );
        final refreshedOnDeck = onDeckEpisode == null
            ? null
            : _withFallbackLibrary(
                onDeckEpisode.copyWith(serverId: serverId, serverName: serverName ?? onDeckEpisode.serverName),
                refreshedMetadata,
              );
        setStateIfMounted(() {
          _fullMetadata = refreshedMetadata;
          _onDeckEpisode = refreshedOnDeck;
          _serverOnDeckEpisode = refreshedOnDeck;
          _seasonPlaybackLookupKey = null;
        });
        if (mediaClient is PleyaServerClient && (refreshedMetadata.isShow || refreshedMetadata.isSeason)) {
          _startDeferredResume(mediaClient, refreshedMetadata);
        } else {
          unawaited(_syncUnifiedOnDeck());
        }
      }

      // Do not refresh seasons/episodes here. The watch event has already
      // patched loaded rows, and rebuilding those lists causes visible rail
      // churn on TV/detail layouts.
    } catch (e) {
      appLogger.d('Watch-state refresh failed', error: e);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
    _lastEpisodeFocusNode.addListener(_onLastEpisodeFocusChanged);
    _extrasFocusNode = FocusNode(debugLabel: 'extras_row');
    _extrasFocusNode.addListener(_handleExtrasFocusChange);
    _playButtonFocusNode = FocusNode(debugLabel: 'play_button');
    _tvDetailReadMoreFocusNode = FocusNode(debugLabel: 'detail_read_more');
    _tvDetailSeriesTabFocusNode = FocusNode(debugLabel: 'detail_tab_series');
    _tvDetailEpisodesTabFocusNode = FocusNode(debugLabel: 'detail_tab_episodes');
    _ratingChipFocusNode = FocusNode(debugLabel: 'rating_chip');
    _overviewFocusNode = FocusNode(debugLabel: 'overview');
    _castFocusNode = FocusNode(debugLabel: 'cast_row');
    _infoRowsFocusNode = FocusNode(debugLabel: 'info_rows');
    _hiddenHere = _hiddenOnThisServer(context.read<HiddenLibrariesProvider?>()?.hiddenLibraryKeys ?? const {});
    SelectTraceRecorder.instance.link(widget.traceId, SelectTraceLink.detailTarget, widget.metadata);
    _loadFullMetadata();
  }

  void _onScroll() {
    final positions = _scrollController.positions;
    if (positions.length != 1) return;
    _scrollOffset.value = positions.first.pixels;
    _maybeTriggerEpisodePaging();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final routeObserver = ProfileNavigationScope.of(context).routeObserver;
    final route = ModalRoute.of(context);
    if (route is! PageRoute<dynamic>) return;
    if (route == _route && routeObserver == _routeObserver) return;
    _routeObserver?.unsubscribe(this);
    _route = route;
    _routeObserver = routeObserver;
    routeObserver.subscribe(this, route);
  }

  /// Guards against the *same physical Back/Menu press* that closed a child
  /// route (e.g. the video player) leaking its own stray KeyUp into this
  /// screen once it's visible again — not a delayed, independent second
  /// press, which is ordinary new input and must never be swallowed.
  ///
  /// Two conditions make that stray KeyUp possible, and only that
  /// combination arms this:
  /// - The pop actually happened while a back key was physically down
  ///   ([BackKeyPressTracker.isBackKeyDown]). A route that closes for any
  ///   other reason (playback reaching its natural end, a UI close button,
  ///   `Navigator.pop` called from code) has no orphaned key event trailing
  ///   it, so arming here would only ever eat a *later, unrelated* press —
  ///   exactly the bug an earlier version of this guard had, using a blind
  ///   multi-second window instead of this check.
  /// - We are not on AppleTV. There, `handleBackKeyAction` only ever calls
  ///   `onBack` on `KeyDownEvent` and silently swallows every `KeyUpEvent`
  ///   regardless of origin (see its own doc comment), so the orphaned KeyUp
  ///   this guard exists for is structurally harmless already — arming
  ///   would add nothing but a window in which a genuine, fast follow-up
  ///   press could be eaten. [BackKeySuppressorObserver] draws exactly this
  ///   same line for the identical reason.
  ///
  /// Scoped to a couple of frames (not a duration) because the race is
  /// "this key event's pair, still in flight" — a real subsequent press
  /// cannot physically land within that window.
  @override
  void didPopNext() {
    if (PlatformDetector.isAppleTV()) return;
    if (!BackKeyPressTracker.isBackKeyDown) return;
    _suppressBackAfterPop = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _suppressBackAfterPop = false;
      });
    });
  }

  /// Same trigger as a player return, minus the played-item id: an app resume
  /// can only mean "something may have changed server-side while we were
  /// away", never "this specific item was just played". Routes through
  /// [refreshAfterPlayback] rather than calling [_revalidateVisibleEpisodes]
  /// directly, so on-deck/watch-state also gets a chance to catch up (e.g.
  /// watching further on another device while this app was backgrounded).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (widget.isOffline) return;
    // A detail screen sitting under an open player/route isn't the active
    // screen: its own return path (refreshAfterPlayback) already covers it.
    if (_route?.isCurrent != true) return;
    if (!_resumeCooldown.shouldProbe()) return;
    unawaited(refreshAfterPlayback());
  }

  bool _consumeBackAfterChildPop(KeyEvent event) {
    if (!_suppressBackAfterPop || !event.logicalKey.isBackKey) return false;
    if (event is KeyUpEvent) _suppressBackAfterPop = false;
    return true;
  }

  KeyEventResult _handleMediaDetailBackKey(FocusNode _, KeyEvent event) {
    if (_consumeBackAfterChildPop(event)) return KeyEventResult.handled;
    if (_tvDetailMenuLeavesSeason) return handleBackKeyAction(event, _tvDetailLeaveSeasonTab);
    // Nested (PB-1): there is no local route to pop, so `handleBackKeyNavigation`'s
    // own `Navigator.canPop` guard would answer false and this handler would
    // stand down for no reason — Back on a nested detail screen is a real
    // dismissal (DEC-088), and a real dismissal keeps priority over the shell.
    if (TvNestedRouteScope.of(context) != null) {
      return handleBackKeyAction(event, _dismissTvDetail);
    }
    return handleBackKeyNavigation(context, event, result: _watchStateChanged);
  }

  /// Closes the detail screen, whichever way it was opened.
  ///
  /// Nested inside the TV shell (PB-1 of
  /// `docs/tvos-redesign-implementatiecontract.md`), [TvNestedRouteScope.of]
  /// completes and pops the route through the coordinator with the same focus
  /// restoration Back gets. Anything else — the profile navigator's pushed
  /// route, which every platform still uses until SYS-1b flips detail's own
  /// call sites — pops through `Navigator` as before. A screen has to ask
  /// which one applies *here*: `Navigator.pop` alone breaks the moment this
  /// screen is nested, because there is no local route for it to find.
  void _dismissTvDetail([Object? result]) {
    final nested = TvNestedRouteScope.of(context);
    if (nested != null) {
      nested.dismiss(result ?? _watchStateChanged);
      return;
    }
    Navigator.pop(context, result ?? _watchStateChanged);
  }

  /// Closes the screen because what it was showing no longer exists — the last
  /// episode or the last season was deleted under it.
  ///
  /// Separate from [_dismissTvDetail] for its *result*, not its mechanism. That
  /// one substitutes `_watchStateChanged` for an omitted result, which is right
  /// for an ordinary close; here the old `Navigator.pop()` carried no result at
  /// all, so the caller ran no refresh on an item that is gone. Nested, the
  /// same has to be true, and `dismiss()` without an argument would quietly
  /// start passing one.
  void _closeAfterContentGone() {
    final nested = TvNestedRouteScope.of(context);
    if (nested != null) {
      nested.dismiss(null);
      return;
    }
    Navigator.of(context).pop();
  }

  /// Escape hatch out of the metadata loading state. Leaves the pending fetch
  /// to finish (or not) on its own — the state guards are all `mounted`-checked.
  void _cancelMetadataLoad() {
    if (!mounted) return;
    _dismissTvDetail();
  }

  void _popMediaDetailIfBackNotSuppressed() {
    if (_suppressBackAfterPop) {
      _suppressBackAfterPop = false;
      return;
    }
    _dismissTvDetail();
  }

  @override
  void dispose() {
    _deferredResumeAbort?.abort();
    WidgetsBinding.instance.removeObserver(this);
    _routeObserver?.unsubscribe(this);
    _loadingFocusNode.dispose();
    _scrollController.dispose();
    _scrollOffset.dispose();
    _extrasScrollController.dispose();
    _extrasFocusNode.removeListener(_handleExtrasFocusChange);
    _extrasFocusNode.dispose();
    _playButtonFocusNode.dispose();
    _unifiedSource.dispose();
    _tvDetailReadMoreFocusNode.dispose();
    _tvDetailPanelRevision.dispose();
    _tvDetailSeriesTabFocusNode.dispose();
    _tvDetailEpisodesTabFocusNode.dispose();
    _ratingChipFocusNode.dispose();
    _overviewFocusNode.dispose();
    _castFocusNode.dispose();
    _infoRowsFocusNode.dispose();
    _castScrollController.dispose();
    _selectKeyTimer?.cancel();
    for (final node in _seasonTabFocusNodes) {
      node.dispose();
    }
    _seasonTabsScrollController.dispose();
    _firstEpisodeFocusNode.dispose();
    _lastEpisodeFocusNode.removeListener(_onLastEpisodeFocusChanged);
    _lastEpisodeFocusNode.dispose();
    _initialEpisodeFocusNode.dispose();
    SelectTraceRecorder.instance.close(widget.traceId, SelectTraceOutcome.detail);
    super.dispose();
  }

  /// Build title text widget for clear logo fallback.
  Widget _buildDetailTitle(
    BuildContext context,
    String title, {
    double? fontSize,
    FontWeight fontWeight = FontWeight.bold,
    double shadowBlur = 8,
    Color? color,
    Color? shadowColor,
    AlignmentGeometry alignment = Alignment.centerLeft,
  }) {
    final baseStyle = (Theme.of(context).textTheme.displaySmall ?? const TextStyle()).copyWith(
      color: color ?? Colors.white,
      fontWeight: fontWeight,
      fontSize: fontSize,
      shadows: [Shadow(color: shadowColor ?? Colors.black.withValues(alpha: 0.5), blurRadius: shadowBlur)],
    );

    return FittingTitleText(title, style: baseStyle, alignment: alignment);
  }

  /// Build radial progress indicator for download button
  /// If progressPercent is null or 0, shows indeterminate spinner
  Widget _buildRadialProgress(double? progressPercent) {
    final colorScheme = Theme.of(context).colorScheme;
    final size = PlatformDetector.isTV() ? 26.0 : 20.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: .center,
        children: [
          // Background circle (only show if we have determinate progress)
          if (progressPercent != null && progressPercent > 0)
            CircularProgressIndicator(
              value: 1.0,
              strokeWidth: 2.0,
              valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary.withValues(alpha: 0.2)),
            ),
          // Progress circle (indeterminate if no progress, determinate otherwise)
          CircularProgressIndicator(
            value: (progressPercent != null && progressPercent > 0) ? progressPercent : null, // null = indeterminate
            strokeWidth: 2.0,
            valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
          ),
        ],
      ),
    );
  }

  /// Build action buttons row (play, shuffle, download, mark watched)
  TextStyle _metadataChipTextStyle(BuildContext context) => TextStyle(
    color: Theme.of(context).colorScheme.onSurfaceVariant,
    fontSize: PlatformDetector.isTV() ? 16 : 13,
    fontWeight: .w600,
  );

  double get _metadataChipVerticalPadding => PlatformDetector.isTV() ? 8 : 6;

  /// How tall a row of [_buildMetadataChip] with [labels] is at the user's text
  /// size. Measured on the labels themselves: another script can be taller.
  double _metadataChipRowHeight(BuildContext context, Iterable<String> labels) {
    final style = DefaultTextStyle.of(context).style.merge(_metadataChipTextStyle(context));
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    var lineHeight = 0.0;
    for (final label in labels) {
      painter
        ..text = TextSpan(text: label, style: style)
        ..layout();
      lineHeight = math.max(lineHeight, painter.height);
    }
    painter.dispose();
    // Plus the 1 pixel border above and below.
    return lineHeight + 2 * _metadataChipVerticalPadding + 2;
  }

  /// Build a metadata chip with optional leading icon or widget
  Widget _buildMetadataChip(String text, {IconData? icon, Widget? leading}) {
    final colorScheme = Theme.of(context).colorScheme;
    final isTv = PlatformDetector.isTV();
    final textWidget = Text(text, style: _metadataChipTextStyle(context));

    final hasLeading = leading != null || icon != null;

    return Container(
      padding: .symmetric(horizontal: isTv ? 14 : 12, vertical: _metadataChipVerticalPadding),
      decoration: BoxDecoration(
        border: Border.all(color: colorScheme.outline),
        borderRadius: const BorderRadius.all(Radius.circular(4)),
      ),
      child: hasLeading
          ? Row(
              mainAxisSize: .min,
              children: [
                if (leading != null)
                  leading
                else
                  AppIcon(icon!, fill: 1, color: colorScheme.onSurfaceVariant, size: isTv ? 20 : 16),
                SizedBox(width: isTv ? 6 : 4),
                textWidget,
              ],
            )
          : textWidget,
    );
  }

  /// Build a rating chip that shows a source icon when available,
  /// falling back to a generic Material icon.
  Widget _buildRatingChip(String? imageUri, double value, IconData fallbackIcon) {
    final colorScheme = Theme.of(context).colorScheme;
    final isTv = PlatformDetector.isTV();
    return MediaRatingBadge.chip(
      imageUri: imageUri,
      value: value,
      fallbackIcon: fallbackIcon,
      foregroundColor: colorScheme.onSecondaryContainer,
      backgroundColor: colorScheme.secondaryContainer.withValues(alpha: 0.8),
      iconSize: isTv ? 20 : 16,
      spacing: isTv ? 6 : 4,
      padding: EdgeInsets.symmetric(horizontal: isTv ? 14 : 12, vertical: isTv ? 8 : 6),
      textStyle: TextStyle(color: colorScheme.onSecondaryContainer, fontSize: isTv ? 16 : 13, fontWeight: .w600),
    );
  }

  /// Build all rating chips for the metadata.
  /// When both critic and audience ratings are from Rotten Tomatoes,
  /// they are combined into a single badge.
  List<Widget> _buildRatingChips(MediaItem metadata, {bool includeUserRating = true}) {
    final chips = <Widget>[];
    // Plex-only fields (audienceRating / ratingImage / audienceRatingImage)
    // — Jellyfin lacks rating-source attribution. Pull them via a typed
    // narrow so the rest of the chip layout stays backend-neutral.
    final plex = metadata is PlexMediaItem ? metadata : null;
    final audienceRating = plex?.audienceRating;
    final ratingImage = plex?.ratingImage;
    final audienceRatingImage = plex?.audienceRatingImage;
    final bothRT =
        metadata.rating != null &&
        audienceRating != null &&
        isRottenTomatoes(ratingImage) &&
        isRottenTomatoes(audienceRatingImage);

    if (bothRT) {
      chips.add(_buildCombinedRtChip(ratingImage, metadata.rating!, audienceRatingImage, audienceRating));
    } else {
      if (metadata.rating != null) {
        chips.add(_buildRatingChip(ratingImage, metadata.rating!, Symbols.star_rounded));
      }
      if (audienceRating != null) {
        chips.add(_buildRatingChip(audienceRatingImage, audienceRating, Symbols.people_rounded));
      }
    }

    // User rating chip (tappable)
    if (includeUserRating && !widget.isOffline) {
      chips.add(_buildUserRatingChip(metadata));
    }

    return chips;
  }

  Widget _buildUserRatingChip(MediaItem metadata) {
    final mediaClient = _getMediaClientForMetadata(context);
    final isNumeric = mediaClient?.capabilities.numericUserRating ?? true;
    final hasRating = metadata.userRating != null && metadata.userRating! > 0;
    final starValue = hasRating ? metadata.userRating! / 2.0 : 0.0;

    final iconData = isNumeric ? Symbols.star_rounded : Symbols.thumb_up_rounded;
    final activeIconColor = isNumeric ? Colors.amber : Colors.teal;
    // Numeric backends show the formatted rating when set; binary backends
    // rely on the filled icon to communicate the like state and keep the
    // "Rate" label as the action prompt either way.
    final label = isNumeric && hasRating ? formatRating(starValue) : t.mediaMenu.rate;

    return ListenableBuilder(
      listenable: _ratingChipFocusNode,
      builder: (context, _) {
        void activate() => unawaited(_showRatingDialog(context, metadata));
        final colorScheme = Theme.of(context).colorScheme;
        final isKeyboardMode = InputModeTracker.isKeyboardMode(context);
        final showFocus = _ratingChipFocusNode.hasFocus && isKeyboardMode;
        final bgColor = showFocus ? colorScheme.inverseSurface : colorScheme.secondaryContainer.withValues(alpha: 0.8);
        final fgColor = showFocus ? colorScheme.onInverseSurface : colorScheme.onSecondaryContainer;

        return FocusableWrapper(
          focusNode: _ratingChipFocusNode,
          onSelect: activate,
          borderRadius: 100,
          disableScale: true,
          // Colors swap on the chip's own focus listener above, so the
          // wrapper delegates instead of drawing a fill of its own.
          mode: FocusIndicatorMode.delegated,
          onKeyEvent: (_, event) {
            if (!event.isActionable) return KeyEventResult.ignored;
            final key = event.logicalKey;
            if (key.isDownKey) {
              _playButtonFocusNode.requestFocus();
              return KeyEventResult.handled;
            }
            if (key.isUpKey) {
              return KeyEventResult.handled; // consume — nothing above
            }
            if (key.isLeftKey || key.isRightKey) {
              return KeyEventResult.handled; // consume — single chip, nothing beside it (#1181)
            }
            return KeyEventResult.ignored;
          },
          child: GestureDetector(
            onTap: activate,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: bgColor, borderRadius: const BorderRadius.all(Radius.circular(100))),
              child: Row(
                mainAxisSize: .min,
                children: [
                  AppIcon(
                    iconData,
                    fill: hasRating ? 1 : 0,
                    color: showFocus ? fgColor : (hasRating ? activeIconColor : fgColor),
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(color: fgColor, fontSize: 13, fontWeight: .w500),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Opens the rating sheet, and since [DEC-075](../../docs/DECISIONS.md#dec-075)
  /// writes what the user settles on to every other membership of this title.
  ///
  /// The sheet stays bound to *this* page's source, unlike the TV menu which
  /// picks one. The page is source-bound by hoofdstuk 4.1 and 15: the chip, the
  /// "Bron: …" line and the sheet all describe the same server, and rebinding
  /// the sheet to a sibling would make them disagree about which one. On TV
  /// nothing is bound yet when the menu opens, so there is a choice to make;
  /// here there is not.
  Future<void> _showRatingDialog(BuildContext sheetContext, MediaItem metadata) async {
    final mirror = _buildRatingMirror(metadata);

    await OverlaySheetController.showAdaptive(
      sheetContext,
      builder: (context) => RatingBottomSheet(
        item: metadata,
        serverClient: _getMediaClientForMetadata(this.context),
        onServerRatingChanged: (rating) {
          setStateIfMounted(() {
            _fullMetadata = (_fullMetadata ?? widget.metadata).copyWith(userRating: rating);
          });
        },
        onServerRatingWritten: mirror?.write,
      ),
    );

    if (mirror == null) return;
    // Awaited after the sheet, not inside it: the sheet flushes a pending
    // rating from `dispose()`, so the last write starts as the route pops and
    // this screen is what outlives it.
    await mirror.settled;
    if (!mounted || mirror.doneCount >= mirror.intendedTargetCount) return;
    final message = unifiedActionOutcomeMessage(done: mirror.doneCount, total: mirror.intendedTargetCount, queued: 0);
    if (message != null) showAppSnackBar(this.context, message);
  }

  /// The fan-out target list for this page, or null when there is nothing to
  /// fan out to.
  ///
  /// `availableSourceKeys` names *title*-level memberships, so the guard is not
  /// decoration: rating an episode against them would put the rating on the
  /// show on every sibling server. No route in this screen pushes an episode
  /// carrying its parent's context today, which is exactly why the guard is
  /// worth a line now rather than after a refactor makes it live.
  RatingMirror? _buildRatingMirror(MediaItem metadata) {
    final routeContext = _routeContext;
    if (routeContext == null || !routeContext.hasAlternativeSources) return null;
    if (parseGlobalKey(routeContext.pageSourceKey)?.ratingKey != metadata.id) return null;

    final mirror = RatingMirror.fromSourceKeys(
      context,
      sourceKeys: routeContext.availableSourceKeys,
      originSourceKey: routeContext.pageSourceKey,
    );
    return mirror.intendedTargetCount > 1 ? mirror : null;
  }

  /// Build a combined RT chip showing critic + audience side by side.
  Widget _buildCombinedRtChip(
    String? criticImageUri,
    double criticValue,
    String? audienceImageUri,
    double audienceValue,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = TextStyle(color: colorScheme.onSecondaryContainer, fontSize: 13, fontWeight: .w500);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer.withValues(alpha: 0.8),
        borderRadius: const BorderRadius.all(Radius.circular(100)),
      ),
      child: Row(
        mainAxisSize: .min,
        children: [
          MediaRatingBadge.inline(
            imageUri: criticImageUri,
            value: criticValue,
            fallbackIcon: Symbols.star_rounded,
            foregroundColor: colorScheme.onSecondaryContainer,
            iconSize: 16,
            spacing: 4,
            textStyle: textStyle,
          ),
          const SizedBox(width: 10),
          MediaRatingBadge.inline(
            imageUri: audienceImageUri,
            value: audienceValue,
            fallbackIcon: Symbols.people_rounded,
            foregroundColor: colorScheme.onSecondaryContainer,
            iconSize: 16,
            spacing: 4,
            textStyle: textStyle,
          ),
        ],
      ),
    );
  }

  /// Backend-neutral counterpart of [getServerBoundPlexClient]. Returns a
  /// [MediaServerClient] for Jellyfin items too, so image URLs use the
  /// right server's transcoder.
  MediaServerClient? _getMediaClientForMetadata(BuildContext context) {
    return getServerBoundMediaClient(context);
  }

  MediaServerClient? _getArtworkMediaClient(BuildContext context) {
    if (!widget.isOffline) return _getMediaClientForMetadata(context);
    return context.tryGetMediaClientForServer(serverIdOrNull(_metadata.serverId));
  }

  Widget? _buildOfflineArtworkIfAvailable(
    BuildContext context, {
    required Iterable<String?> artworkPaths,
    required BoxFit fit,
    required ImageType imageType,
    Alignment alignment = Alignment.center,
    Widget Function(BuildContext, String, dynamic)? errorWidget,
  }) {
    if (!widget.isOffline || _metadata.serverId == null) return null;

    for (final artworkPath in artworkPaths) {
      final localPath = _offlineArtworkLocalPath(context, artworkPath);
      if (localPath == null) continue;

      return OptimizedMediaImage(
        client: null,
        imagePath: null,
        localFilePath: localPath,
        fit: fit,
        alignment: alignment,
        imageType: imageType,
        errorWidget: errorWidget,
      );
    }

    return null;
  }

  String? _offlineArtworkLocalPath(BuildContext context, String? artworkPath) {
    if (!widget.isOffline || _metadata.serverId == null) return null;
    return offlineArtworkFile(
      context.read<LocalLibraryProvider?>()?.posterPath(_metadata.serverId, artworkPath),
      () => context.read<DownloadProvider>().getArtworkLocalPath(ServerId(_metadata.serverId!), artworkPath),
    );
  }

  Widget _buildHeroNetworkArtwork(
    BuildContext context, {
    required MediaServerClient? client,
    required List<String> artworkPaths,
    required Size mediaSize,
    required double dpr,
    required int memCacheHeight,
    int index = 0,
  }) {
    if (index >= artworkPaths.length) return const PlaceholderContainer();

    final imageUrl = MediaImageHelper.getOptimizedImageUrl(
      client: client,
      thumbPath: artworkPaths[index],
      maxWidth: mediaSize.width,
      maxHeight: mediaSize.height * 0.6,
      devicePixelRatio: dpr,
      imageType: ImageType.art,
    );
    if (imageUrl.isEmpty) {
      return _buildHeroNetworkArtwork(
        context,
        client: client,
        artworkPaths: artworkPaths,
        mediaSize: mediaSize,
        dpr: dpr,
        memCacheHeight: memCacheHeight,
        index: index + 1,
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      cacheManager: PlexImageCacheManager.instance,
      fit: BoxFit.cover,
      memCacheHeight: memCacheHeight,
      placeholder: (context, url) => const PlaceholderContainer(),
      errorBuilder: (context, error, stackTrace) => _buildHeroNetworkArtwork(
        context,
        client: client,
        artworkPaths: artworkPaths,
        mediaSize: mediaSize,
        dpr: dpr,
        memCacheHeight: memCacheHeight,
        index: index + 1,
      ),
    );
  }

  String _syncRuleKeyForMetadata(BuildContext context, DownloadProvider downloadProvider, MediaItem metadata) {
    final serverId = metadata.serverId;
    final client = _getMediaClientForMetadata(context);
    if (client == null || serverId == null) return metadata.globalKey;
    return downloadProvider.syncRuleKeyForClient(client, metadata.id, serverId: ServerId(serverId));
  }

  /// See [BorrowedCast]: pictures for a cast list that came without any.
  Future<void> _borrowCastPhotos(MediaItem metadata) async {
    _borrowedCast = null;
    final route = _routeContext;
    if (route == null || !route.hasAlternativeSources || widget.isOffline) return;
    if (parseGlobalKey(route.pageSourceKey)?.ratingKey != metadata.id) return;
    final borrowed = await borrowCastPhotos(
      pageRoles: metadata.roles ?? const <MediaRole>[],
      pageSourceKey: route.pageSourceKey,
      sourceKeys: route.availableSourceKeys,
      clientFor: (serverId) => mounted ? context.tryGetMediaClientForServer(serverId) : null,
    );
    if (borrowed == null || !mounted || _fullMetadata?.id != metadata.id) return;
    setState(() => _borrowedCast = borrowed);
  }

  void _navigateToActorMedia(MediaRole actor, {TvFocusRestoreTarget? restoreTarget}) {
    final personId = actor.id;
    if (personId == null || _metadata.serverId == null) return;

    final serverId = _metadata.serverId!;
    ActorMediaScreen buildPerson(Key? key) => ActorMediaScreen(
      key: key,
      actorName: actor.tag,
      personId: personId,
      actorThumb: actor.thumbPath,
      characterName: actor.role,
      serverId: serverId,
      serverName: _metadata.serverName,
      backend: _metadata.backend,
    );

    // PB-1/SYS-1b: person (mockup 25) keeps the top navigation, so on TV it
    // opens inside the shell. The id is the person on their server and not the
    // title they were reached through — the same actor opened twice from the
    // same page is one screen, and a re-push of it needs one Back.
    final nested = openTvPersonRoute(
      serverId: serverId,
      personId: personId,
      build: buildPerson,
      restoreTarget: restoreTarget,
    );
    if (nested != null) return;

    Navigator.push(context, MaterialPageRoute(builder: (_) => buildPerson(null)));
  }

  /// Resolve version selection for download using shared utility.
  Future<DownloadVersionConfig?> _resolveDownloadVersion(
    BuildContext context,
    MediaItem metadata,
    MediaServerClient client,
  ) {
    final fallback = _fullMetadata?.mediaVersions;
    return resolveDownloadVersion(context, metadata, client, fallbackVersions: fallback);
  }

  /// Shows actions for a synced item: edit count, remove rule, delete downloads.
  Future<void> _showSyncRuleActions(
    BuildContext context,
    DownloadProvider downloadProvider,
    MediaItem metadata, {
    required String ruleKey,
    required String downloadGlobalKey,
  }) async {
    final syncRule = downloadProvider.getSyncRule(ruleKey);
    if (syncRule == null) return;

    final selected = await showOptionPickerDialog<_SyncRuleAction>(
      context,
      title: t.downloads.manageSyncRule,
      options: [
        (icon: Symbols.edit_rounded, label: t.downloads.editSyncRule, value: _SyncRuleAction.edit),
        (icon: Symbols.sync_disabled_rounded, label: t.downloads.removeSyncRule, value: _SyncRuleAction.remove),
        (icon: Symbols.delete_rounded, label: t.downloads.deleteDownload, value: _SyncRuleAction.delete),
      ],
    );

    if (selected == null || !context.mounted) return;

    switch (selected) {
      case _SyncRuleAction.edit:
        final updated = await editSyncRuleCount(
          context,
          downloadProvider: downloadProvider,
          globalKey: ruleKey,
          currentCount: syncRule.episodeCount,
          displayTitle: metadata.displayTitle,
        );
        if (updated && context.mounted) {
          showSuccessSnackBar(context, t.downloads.syncRuleUpdated);
        }

      case _SyncRuleAction.remove:
        final removed = await confirmAndRemoveSyncRule(
          context,
          downloadProvider: downloadProvider,
          globalKey: ruleKey,
          displayTitle: metadata.displayTitle,
        );
        if (removed && context.mounted) {
          showSuccessSnackBar(context, t.downloads.syncRuleRemoved);
        }

      case _SyncRuleAction.delete:
        final confirmed = await showDeleteConfirmation(
          context,
          title: t.downloads.deleteDownload,
          message: t.downloads.deleteConfirm(title: metadata.displayTitle),
        );
        if (confirmed && context.mounted) {
          await downloadProvider.deleteSyncRule(ruleKey);
          await downloadProvider.deleteDownload(downloadGlobalKey);
          if (context.mounted) {
            showSuccessSnackBar(context, t.downloads.downloadDeleted);
          }
        }
    }
  }

  /// Last link in the chain: what the server actually handed back for the item
  /// the row said it was opening. All four exits of [_loadFullMetadata] go
  /// through here, so a trace never leaks past the screen that owns it.
  void _closeSelectTrace({String? note}) {
    final recorder = SelectTraceRecorder.instance;
    recorder.link(widget.traceId, SelectTraceLink.metadataTarget, _metadata, note: note);
    recorder.close(widget.traceId, SelectTraceOutcome.detail);
  }

  Future<void> _loadFullMetadata() async {
    final stored = _metadata.serverId == null
        ? null
        : context.read<LocalLibraryProvider?>()?.item(_metadata.serverId!, _metadata.id);
    setState(() {
      _fullMetadata = stored ?? _fullMetadata;
      _isLoadingMetadata = stored == null;
      _metadataLoadFailed = false;
      _hasLoadedExtras = false;
      _hasLoadedRelatedHubs = false;
    });

    // Offline mode: try to load full metadata from cache (has clearLogo, summary, etc.)
    if (widget.isOffline) {
      final serverId = serverIdOrNull(_metadata.serverId);
      final cachedMetadata =
          stored ??
          (serverId == null
              ? null
              : await context.read<DownloadProvider>().lookupOfflineMetadata(serverId, _metadata.id));
      if (!mounted) return;
      setState(() {
        _fullMetadata = cachedMetadata ?? _metadata;
        _isLoadingMetadata = false;
        _hasLoadedExtras = true;
        _hasLoadedRelatedHubs = true;
      });
      _closeSelectTrace(note: 'offline-cache');

      if (_metadata.isShow) {
        _loadSeasonsFromDownloads();
        // Get offline OnDeck episode
        unawaited(_loadOfflineOnDeckEpisode());
      } else if (_metadata.isSeason) {
        _seasons = [_metadata];
        _showEpisodesDirectly = true;
        _loadEpisodesFromDownloads();
      }
      return;
    }

    try {
      // Backend-neutral lookup. Plex returns the OnDeck episode bundled in
      // the same response (`?includeOnDeck=1`); Jellyfin's
      // [fetchItemWithOnDeck] chains a second request to `/Shows/NextUp`.
      final client = getServerBoundMediaClient(context);
      if (client == null) {
        // Truly orphaned item (server gone) — fall back to widget metadata
        // and let downstream loaders no-op gracefully.
        setState(() {
          _fullMetadata = _metadata;
          _isLoadingMetadata = false;
          _hasLoadedSeasons = true;
          _hasLoadedEpisodes = true;
          _hasLoadedExtras = true;
          _hasLoadedRelatedHubs = true;
        });
        _closeSelectTrace(note: 'no-client');
        return;
      }

      // Interactive budget, not the 120s background ceiling: the whole screen
      // is a blocking spinner until this resolves.
      final result =
          await (client is PleyaServerClient
                  ? client.fetchItem(_metadata.id).then((item) => (item: item, onDeckEpisode: null as MediaItem?))
                  : client.fetchItemWithOnDeck(_metadata.id))
              .timeout(MediaServerTimeouts.interactive);
      final metadata = result.item;
      final onDeckEpisode = result.onDeckEpisode;

      if (!mounted) return;

      // Preserve serverId from original metadata
      final serverId = _metadata.serverId;
      final serverName = _metadata.serverName;
      final source = metadata ?? _metadata;
      final base = _withFallbackLibrary(
        source.copyWith(serverId: serverId ?? source.serverId, serverName: serverName ?? source.serverName),
        _metadata,
      );
      final onDeckWithServerId = onDeckEpisode == null
          ? null
          : _withFallbackLibrary(
              onDeckEpisode.copyWith(
                serverId: serverId ?? onDeckEpisode.serverId,
                serverName: serverName ?? onDeckEpisode.serverName,
              ),
              base,
            );

      setState(() {
        _fullMetadata = base;
        _onDeckEpisode = onDeckWithServerId;
        _serverOnDeckEpisode = onDeckWithServerId;
        _isLoadingMetadata = false;
      });
      _closeSelectTrace();
      unawaited(_borrowCastPhotos(base));
      if (client is PleyaServerClient && (base.isShow || base.isSeason)) {
        _startDeferredResume(client, base);
      } else {
        unawaited(_syncUnifiedOnDeck());
      }

      if (base.isShow) {
        unawaited(_loadSeasons());
      } else if (base.isSeason) {
        _seasons = [base];
        _showEpisodesDirectly = true;
        unawaited(_fetchAllEpisodes());
      }

      // [_loadExtras] and [_loadRelatedHubs] short-circuit for non-Plex
      // backends; safe to call unconditionally.
      // The film page's related rows load on approach. Extras stay here: the ⋮
      // menu needs the primary trailer from the first frame on.
      unawaited(_loadExtras());
      if (!PlatformDetector.isTV() || !_tvDetailUsesPage(base)) unawaited(_loadRelatedHubs());
      unawaited(_loadWatchers());
    } catch (e) {
      // Fallback to passed metadata on error
      if (!mounted) return;
      setState(() {
        _fullMetadata = _metadata;
        _isLoadingMetadata = false;
        // F19/A14, hoofdstuk 21.7: the fallback above stays exactly as it
        // was — "bestaande foutafhandeling" — this flag only adds the
        // explicit recovery offer on top of it, when there is one to offer.
        _metadataLoadFailed = true;
        _hasLoadedExtras = true;
        _hasLoadedRelatedHubs = true;
      });
      _closeSelectTrace(note: 'fetch-failed');
      _offerAlternativeSourceAfterDetailLoadFailure();

      if (_metadata.isShow) {
        unawaited(_loadSeasons());
      } else if (_metadata.isSeason) {
        _seasons = [_metadata];
        _showEpisodesDirectly = true;
        unawaited(_fetchAllEpisodes());
      }
    }
  }

  /// F19/A14: "detail load faalt voor die source, en er bestaat minimaal één
  /// andere usable source in dezelfde group" → explicit "Andere bron kiezen",
  /// via [widget.onChangeSource] — the exact hoofdstuk 15 "[ Wijzigen ]"
  /// callback the picker already reaches through, never a silent switch and
  /// never a second picker of our own.
  ///
  /// [widget.onChangeSource] is only ever non-null when this route was opened
  /// through the unified TV activation path with more than one source
  /// (`UnifiedMediaRouteContext.hasAlternativeSources`) — the same gate
  /// hoofdstuk 15's always-visible source chip already uses. No alternative
  /// means nothing to offer here; hoofdstuk 21.7 leaves that case to the
  /// existing offline/auth/not-found handling, unchanged by this method.
  void _offerAlternativeSourceAfterDetailLoadFailure() {
    if (widget.onChangeSource == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_metadataLoadFailed) return;
      unawaited(
        OverlaySheetController.showAdaptive<void>(
          context,
          presentation: OverlaySheetPresentation.panel,
          builder: (sheetContext) => TvPlaybackFailureAlternative(
            title: t.sourcePicker.detailLoadFailedTitle,
            onChooseAnother: () {
              OverlaySheetController.closeAdaptive(sheetContext, null);
              unawaited(_changeUnifiedSource(context, pageFailed: true));
            },
            onClose: () => OverlaySheetController.closeAdaptive(sheetContext, null),
          ),
        ),
      );
    });
  }

  Future<void> _loadSeasons() async {
    _seasonsCompleter = Completer<void>();
    setStateIfMounted(() {
      _isLoadingSeasons = true;
      _seasonsLoadFailed = false;
      _hasLoadedSeasons = false;
    });

    final serverId = _metadata.serverId;
    final client = serverId == null ? null : context.tryGetMediaClientForServer(ServerId(serverId));
    if (client == null) {
      setStateIfMounted(() {
        _isLoadingSeasons = false;
        _hasLoadedSeasons = true;
      });
      if (!(_seasonsCompleter?.isCompleted ?? true)) _seasonsCompleter?.complete();
      return;
    }

    try {
      // Plex has a server-side "flatten seasons" preference;
      // Jellyfin has no equivalent, so fetch the prefs only when we have
      // a Plex client and a section id. The library section id came from
      // Plex as an int but lands in [MediaItem.libraryId] as the string
      // form (or null on Jellyfin items).
      final sectionId = (_fullMetadata ?? _metadata).libraryId;
      final seasonsFuture = client.fetchChildren(_metadata.id);
      // Prefs are a per-library nicety (Plex "flatten seasons"); a failure here
      // must never take down the seasons list, so degrade to defaults.
      final prefsFuture = (client is PlexClient && sectionId != null)
          ? client.getLibrarySectionPrefs(sectionId).catchError((_) => <String, dynamic>{})
          : Future.value(<String, dynamic>{});

      final results = await Future.wait([seasonsFuture, prefsFuture]);
      final seasons = results.first as List<MediaItem>;
      final prefs = results[1] as Map<String, dynamic>;

      // Preserve serverId for each season.
      final seasonsWithServerId = seasons
          .map(
            (season) => _withFallbackLibrary(
              season.copyWith(serverId: serverId, serverName: _metadata.serverName ?? season.serverName),
              _metadata,
            ),
          )
          .toList();

      // Plex can override the library season mode per show; Jellyfin falls
      // through to "flatten when there's a single season".
      bool shouldShowEpisodesDirectly;
      if (client is PlexClient) {
        shouldShowEpisodesDirectly = shouldShowPlexEpisodesDirectly(
          show: _metadata,
          seasons: seasonsWithServerId,
          libraryPrefs: prefs,
        );
      } else {
        shouldShowEpisodesDirectly = seasonsWithServerId.length <= 1;
      }

      // Create focus nodes for season tabs
      _updateSeasonTabFocusNodes(seasonsWithServerId.length);

      // Auto-select the on-deck season
      final onDeckSeasonIndex = _findOnDeckSeasonIndex(seasonsWithServerId);

      setStateIfMounted(() {
        _seasons = seasonsWithServerId;
        _isLoadingSeasons = false;
        _hasLoadedSeasons = true;
        _showEpisodesDirectly = shouldShowEpisodesDirectly;
        _selectedSeasonIndex = onDeckSeasonIndex;
      });

      if (shouldShowEpisodesDirectly) {
        await _fetchAllEpisodes();
        _ensureFallbackOnDeckEpisode();
      } else if (seasonsWithServerId.isNotEmpty) {
        // Load only the on-deck season's first page; other seasons load lazily
        // when focused (strict on-demand — no whole-show pre-warm). Once the
        // on-deck season is loaded, synthesize on-deck if the backend omitted it.
        final fetchOnDeckSeason = _fetchSeasonEpisodes(onDeckSeasonIndex).then((_) => _ensureFallbackOnDeckEpisode());
        if (PlatformDetector.isTV()) {
          await fetchOnDeckSeason;
        } else {
          unawaited(fetchOnDeckSeason);
        }
      }
    } catch (e, st) {
      appLogger.w('Seasons load failed', error: e, stackTrace: st);
      setStateIfMounted(() {
        _isLoadingSeasons = false;
        _seasonsLoadFailed = true;
        _hasLoadedSeasons = true;
      });
    } finally {
      if (!(_seasonsCompleter?.isCompleted ?? true)) {
        _seasonsCompleter?.complete();
      }
    }
  }

  List<MediaItem> _storedOfflineEpisodes() => {
    for (final item in context.read<LocalLibraryProvider?>()?.episodes(_metadata) ?? <MediaItem>[])
      item.globalKey: item,
    for (final item in context.read<DownloadProvider>().getDownloadedEpisodesForShow(_metadata.id))
      if (item.serverId == _metadata.serverId) item.globalKey: item,
  }.values.toList();

  /// Load seasons from downloaded episodes (offline mode)
  void _loadSeasonsFromDownloads() {
    _seasonsCompleter = Completer<void>();
    setState(() {
      _isLoadingSeasons = true;
    });

    final downloadProvider = context.read<DownloadProvider>();
    final episodes = _storedOfflineEpisodes();

    // Group episodes by season
    final Map<int, List<MediaItem>> seasonMap = {};
    for (final episode in episodes) {
      final seasonNum = episode.parentIndex ?? 0;
      seasonMap.putIfAbsent(seasonNum, () => []).add(episode);
    }

    // Create synthetic season MediaItems from the grouped episodes.
    final downloadSeasons = seasonMap.entries.map((entry) {
      final firstEp = entry.value.first;
      final seasonId = firstEp.parentId ?? '';
      final seasonGlobalKey = _metadata.serverId == null || seasonId.isEmpty
          ? null
          : buildGlobalKey(ServerId(_metadata.serverId!), seasonId);
      final storedSeason =
          (_metadata.serverId == null
              ? null
              : context.read<LocalLibraryProvider?>()?.item(_metadata.serverId!, seasonId)) ??
          (seasonGlobalKey == null ? null : downloadProvider.getMetadata(seasonGlobalKey));
      if (storedSeason != null && storedSeason.isSeason) {
        return _withFallbackLibrary(
          storedSeason.copyWith(
            serverId: _metadata.serverId,
            serverName: _metadata.serverName ?? storedSeason.serverName,
            leafCount: storedSeason.leafCount ?? entry.value.length,
          ),
          _metadata,
        );
      }
      return MediaItem(
        id: seasonId,
        backend: _metadata.backend,
        kind: MediaKind.season,
        title: firstEp.parentTitle?.isNotEmpty == true ? firstEp.parentTitle : t.common.seasonNumber(number: entry.key),
        index: entry.key,
        leafCount: entry.value.length,
        thumbPath: firstEp.parentThumbPath,
        parentId: firstEp.grandparentId,
        libraryId: firstEp.libraryId ?? _metadata.libraryId,
        libraryTitle: firstEp.libraryTitle ?? _metadata.libraryTitle,
        serverId: _metadata.serverId,
        serverName: _metadata.serverName,
      );
    }).toList()..sort(compareByIndexNullsLast);

    // Create focus nodes for season tabs and cache episodes per season
    final seasons = <String, MediaItem>{
      for (final season in downloadSeasons) season.id: season,
      for (final season in context.read<LocalLibraryProvider?>()?.children(_metadata) ?? <MediaItem>[])
        if (season.isSeason) season.id: season,
    }.values.toList()..sort(compareByIndexNullsLast);
    _updateSeasonTabFocusNodes(seasons.length);
    for (final entry in seasonMap.entries) {
      final seasonRatingKey = entry.value.first.parentId ?? '';
      final sortedEpisodes = entry.value..sort(compareByIndexNullsLast);
      _seasonEpisodePager.completeFirstPage(seasonRatingKey, sortedEpisodes, sortedEpisodes.length);
    }

    final onDeckSeasonIndex = _findOnDeckSeasonIndex(seasons);

    setState(() {
      _seasons = seasons;
      _isLoadingSeasons = false;
      _hasLoadedSeasons = true;
      _selectedSeasonIndex = onDeckSeasonIndex;
    });

    // Load episodes for the selected season from cache
    if (seasons.isNotEmpty) {
      _fetchSeasonEpisodes(onDeckSeasonIndex);
    }

    if (!(_seasonsCompleter?.isCompleted ?? true)) {
      _seasonsCompleter?.complete();
    }
  }

  /// Load episodes from downloaded content for a season
  void _loadEpisodesFromDownloads() {
    final downloadProvider = context.read<DownloadProvider>();
    final allEpisodes = {
      for (final item in context.read<LocalLibraryProvider?>()?.episodes(_metadata) ?? <MediaItem>[])
        item.globalKey: item,
      for (final item in downloadProvider.getDownloadedEpisodesForShow(_metadata.parentId ?? ''))
        if (item.serverId == _metadata.serverId) item.globalKey: item,
    }.values.toList();
    final seasonEpisodes = allEpisodes.where((ep) => ep.parentIndex == _metadata.index).toList()
      ..sort(compareByIndexNullsLast);

    setState(() {
      _allEpisodes = _allEpisodes.completeInitialLoad(seasonEpisodes, seasonEpisodes.length);
      _episodes = _allEpisodes.items;
      _hasLoadedEpisodes = true;
    });
  }

  /// Create or update focus nodes for season tab chips
  void _updateSeasonTabFocusNodes(int count) {
    if (_seasonTabFocusNodes.length != count) {
      for (final node in _seasonTabFocusNodes) {
        node.dispose();
      }
      _seasonTabFocusNodes = List.generate(count, (i) => FocusNode(debugLabel: 'season_tab_$i'));
      _seasonContextMenuKeys.clear();
    }
  }

  /// Find the season index matching the initial selection or on-deck episode,
  /// then fall back to the same season the Play button would use.
  int _findOnDeckSeasonIndex(List<MediaItem> seasons) {
    return preferredSeasonIndex(
      seasons,
      initialSeasonId: widget.initialSeasonId,
      initialSeasonIndex: widget.initialSeasonIndex,
      onDeckEpisode: _onDeckEpisode,
    );
  }

  /// Fetch episodes for a specific season by index, using cache when available
  /// Load (or restore) the FIRST page of a season's episodes. The rest loads
  /// lazily via [_loadMoreSeasonEpisodes] as the user scrolls/navigates toward
  /// the end, so a 1000+ episode season never blocks on one giant request.
  Future<void> _fetchSeasonEpisodes(int seasonIndex) async {
    if (seasonIndex < 0 || seasonIndex >= _seasons.length) return;
    final season = _seasons[seasonIndex];
    final seasonId = season.id;

    // Restore from cache (which may hold only a partial page — more loads on
    // demand) and clear any prior per-season loading/error state.
    final cached = _seasonEpisodePager.stateFor(seasonId);
    if (_seasonEpisodePager.hasState(seasonId) && !cached.isInitialLoading && !cached.initialLoadFailed) {
      _seasonEpisodePager.completeFirstPage(seasonId, cached.items, cached.totalCount);
      setStateIfMounted(() {
        if (_isSelectedSeason(seasonIndex, seasonId)) {
          _episodes = List.of(_seasonEpisodePager.stateFor(seasonId).items);
        }
      });
      unawaited(_prefetchAdjacentSeasonEpisodePages(seasonIndex));
      return;
    }

    if (!_seasonEpisodePager.beginFirstPageLoad(seasonId)) {
      setStateIfMounted(() {
        if (_isSelectedSeason(seasonIndex, seasonId)) {
          _seasonEpisodePager.markFirstPageLoading(seasonId);
        }
      });
      return;
    }

    final generation = ++_episodesLoadGeneration;
    setStateIfMounted(() {
      if (_isSelectedSeason(seasonIndex, seasonId)) {
        _seasonEpisodePager.markFirstPageLoading(seasonId);
      }
    });

    try {
      if (widget.isOffline) {
        // Offline: load from downloads (already the complete set).
        final allEpisodes = _storedOfflineEpisodes();
        final seasonEpisodes = allEpisodes.where((ep) => ep.parentIndex == season.index).toList()
          ..sort(compareByIndexNullsLast);
        _completeSeasonEpisodesLoad(
          seasonIndex: seasonIndex,
          seasonId: seasonId,
          episodes: seasonEpisodes,
          total: seasonEpisodes.length,
          generation: generation,
        );
      } else {
        // Resolve the right backend client so Jellyfin (where the typed
        // PlexClient helper returns null) loads episodes too.
        final mediaClient = _getMediaClientForMetadata(context);
        if (mediaClient == null) {
          _completeSeasonEpisodesLoad(
            seasonIndex: seasonIndex,
            seasonId: seasonId,
            episodes: const <MediaItem>[],
            total: 0,
            generation: generation,
          );
          return;
        }
        final page = await fetchSeasonEpisodePage(
          mediaClient,
          show: _metadata,
          season: season,
          start: 0,
          size: _episodesPageSize,
        );
        if (!mounted || !_seasonPageStillAwaited(seasonId, generation)) return;
        _completeSeasonEpisodesLoad(
          seasonIndex: seasonIndex,
          seasonId: seasonId,
          episodes: page.items,
          total: page.totalCount,
          generation: _episodesLoadGeneration,
        );
      }
    } catch (e, st) {
      appLogger.w('Season episodes load failed', error: e, stackTrace: st);
      // Whoever started it: this season was left waiting for this answer, and a
      // tab that stays on "loading" has no retry.
      if (mounted && _isSelectedSeason(seasonIndex, seasonId)) {
        setStateIfMounted(() {
          _seasonEpisodePager.failFirstPage(seasonId);
        });
      }
    } finally {
      _seasonEpisodePager.endFirstPageLoad(seasonId);
    }
  }

  /// Whether an answer may still land. A newer generation only overtakes a season
  /// that has something to show: one still on its first page is waiting for
  /// exactly this answer, and walking the tabs fast must not leave it empty.
  bool _seasonPageStillAwaited(String seasonId, int generation) =>
      generation == _episodesLoadGeneration || _seasonEpisodePager.stateFor(seasonId).isInitialLoading;

  /// TV-only quality-of-life prefetch: warm just the first page of the adjacent
  /// seasons so horizontal season rail changes feel instant without reverting to
  /// whole-show or whole-season eager loading.
  Future<void> _prefetchAdjacentSeasonEpisodePages(int centerIndex) async {
    if (!PlatformDetector.isTV() || widget.isOffline || _showEpisodesDirectly || _seasons.isEmpty) return;
    for (final index in [centerIndex - 1, centerIndex + 1]) {
      if (index < 0 || index >= _seasons.length) continue;
      unawaited(_prefetchSeasonEpisodeFirstPage(index));
    }
  }

  Future<void> _prefetchSeasonEpisodeFirstPage(int seasonIndex) async {
    if (seasonIndex < 0 || seasonIndex >= _seasons.length) return;
    final season = _seasons[seasonIndex];
    final seasonId = season.id;
    if (_seasonEpisodePager.hasState(seasonId)) return;
    if (!_seasonEpisodePager.beginFirstPageLoad(seasonId)) return;

    try {
      final mediaClient = _getMediaClientForMetadata(context);
      if (mediaClient == null) return;
      final page = await fetchSeasonEpisodePage(
        mediaClient,
        show: _metadata,
        season: season,
        start: 0,
        size: _episodesPageSize,
      );
      if (!mounted || _showEpisodesDirectly || seasonIndex >= _seasons.length || _seasons[seasonIndex].id != seasonId) {
        return;
      }
      setStateIfMounted(() {
        final current = _seasonEpisodePager.stateFor(seasonId);
        if (_seasonEpisodePager.hasState(seasonId) && !(current.isInitialLoading && !current.hasItems)) return;
        _seasonEpisodePager.completeFirstPage(seasonId, page.items, page.totalCount);
        if (_isSelectedSeason(seasonIndex, seasonId)) {
          _episodes = List.of(_seasonEpisodePager.stateFor(seasonId).items);
        }
      });
      if (_isSelectedSeason(seasonIndex, seasonId)) unawaited(_prefetchAdjacentSeasonEpisodePages(seasonIndex));
    } catch (e, st) {
      appLogger.d('TV adjacent season episode prefetch failed', error: e, stackTrace: st);
      if (mounted && _isSelectedSeason(seasonIndex, seasonId)) {
        setStateIfMounted(() {
          _seasonEpisodePager.failFirstPage(seasonId);
        });
      }
    } finally {
      _seasonEpisodePager.endFirstPageLoad(seasonId);
    }
  }

  /// Load the next page of the selected season's episodes and append it.
  /// No-op when nothing more remains, offline, or a page is already in flight.
  Future<void> _loadMoreSeasonEpisodes() async {
    final seasonIndex = _selectedSeasonIndex;
    if (widget.isOffline || seasonIndex < 0 || seasonIndex >= _seasons.length) return;
    final season = _seasons[seasonIndex];
    final seasonId = season.id;
    final state = _seasonEpisodePager.stateFor(seasonId);
    final loaded = state.items.length;
    if (!state.hasMore) return;
    if (!_seasonEpisodePager.beginMoreLoad(seasonId)) return;
    final generation = _episodesLoadGeneration;

    setStateIfMounted(() {
      if (_isSelectedSeason(seasonIndex, seasonId)) {
        _seasonEpisodePager.markMoreLoading(seasonId);
      }
    });

    try {
      final mediaClient = _getMediaClientForMetadata(context);
      if (mediaClient == null) {
        setStateIfMounted(() {
          if (_isSelectedSeason(seasonIndex, seasonId)) {
            _seasonEpisodePager.completeMoreLoad(seasonId, expectedOffset: loaded, episodes: const [], total: loaded);
          }
        });
        return;
      }
      final page = await fetchSeasonEpisodePage(
        mediaClient,
        show: _metadata,
        season: season,
        start: loaded,
        size: _episodesPageSize,
      );
      if (!mounted || generation != _episodesLoadGeneration) return;
      setStateIfMounted(() {
        _seasonEpisodePager.completeMoreLoad(
          seasonId,
          expectedOffset: loaded,
          episodes: page.items,
          total: page.totalCount,
        );
        if (_isSelectedSeason(seasonIndex, seasonId)) _episodes = List.of(_seasonEpisodePager.stateFor(seasonId).items);
      });
    } catch (e, st) {
      appLogger.w('Season episodes page load failed', error: e, stackTrace: st);
      if (mounted && generation == _episodesLoadGeneration && _isSelectedSeason(seasonIndex, seasonId)) {
        setStateIfMounted(() {
          _seasonEpisodePager.failMoreLoad(seasonId);
        });
      }
    } finally {
      _seasonEpisodePager.endMoreLoad(seasonId);
    }
  }

  /// Whether the selected season has more episodes to page in.
  bool get _selectedSeasonHasMore {
    if (_selectedSeasonIndex < 0 || _selectedSeasonIndex >= _seasons.length) return false;
    return _selectedSeasonEpisodeState.hasMore;
  }

  bool _isSelectedSeason(int seasonIndex, String seasonId) {
    return _selectedSeasonIndex == seasonIndex &&
        seasonIndex >= 0 &&
        seasonIndex < _seasons.length &&
        _seasons[seasonIndex].id == seasonId;
  }

  /// Returns whether the page was actually applied: false when a newer
  /// generation superseded this one in the meantime (season switch, or
  /// another load starting mid-flight).
  bool _completeSeasonEpisodesLoad({
    required int seasonIndex,
    required String seasonId,
    required List<MediaItem> episodes,
    required int total,
    required int generation,
    bool prefetchAdjacent = true,
  }) {
    if (generation != _episodesLoadGeneration) return false;
    setStateIfMounted(() {
      _seasonEpisodePager.completeFirstPage(seasonId, episodes, total);
      if (_isSelectedSeason(seasonIndex, seasonId)) {
        _episodes = List.of(_seasonEpisodePager.stateFor(seasonId).items);
      }
    });
    if (prefetchAdjacent && _isSelectedSeason(seasonIndex, seasonId)) {
      unawaited(_prefetchAdjacentSeasonEpisodePages(seasonIndex));
    }
    return true;
  }

  /// Load extras (trailers, featurettes, behind-the-scenes, etc.).
  Future<void> _loadExtras() async {
    void markLoaded() {
      setStateIfMounted(() {
        _hasLoadedExtras = true;
      });
    }

    // Only load extras for movies and shows
    if (!_metadata.isMovie && !_metadata.isShow) {
      markLoaded();
      return;
    }

    // Skip in offline mode (no server available)
    if (widget.isOffline) {
      markLoaded();
      return;
    }

    try {
      final client = getServerBoundMediaClient(context);
      if (client == null) {
        markLoaded();
        return;
      }

      final extras = await client.fetchExtras(_metadata.id);

      // Preserve serverId for each extra (needed for multi-server setups).
      final extrasWithServerId = extras
          .map(
            (extra) => extra.copyWith(
              serverId: _metadata.serverId ?? extra.serverId,
              serverName: _metadata.serverName ?? extra.serverName,
            ),
          )
          .toList();

      setStateIfMounted(() {
        _extras = extrasWithServerId;
        _hasLoadedExtras = true;
      });
    } catch (e) {
      // Silently fail - extras section won't appear if fetch fails
      markLoaded();
    }
  }

  /// Plex-only "Watched by …" row, served by Tautulli when it is configured and
  /// by the server-wide Plex history otherwise. Both are admin data, so this is
  /// gated on server ownership and silently skips for Jellyfin, shared and
  /// non-owned servers.
  Future<void> _loadWatchers() async {
    if (widget.isOffline) return;
    if (_readsHouseholdActivity) return _loadHouseholdActivity(_metadata);
    if (!_metadata.isMovie && !_metadata.isShow) return;

    final serverId = serverIdOrNull(_metadata.serverId);
    if (serverId == null) return;
    final plexClient = getServerBoundPlexClient(context);
    if (plexClient == null) return; // Jellyfin / not registered

    final manager = context.read<MultiServerProvider>().serverManager;
    if (!manager.isOwnerOrAdmin(serverId)) return; // admin-only either way
    final ownerToken = manager.getPlexServer(serverId)?.accessToken;
    // The history endpoint 403s on a non-owner token; without a real owner
    // token the call would silently fall back to the (possibly restricted)
    // client token — skip rather than fail quietly or poison the roster cache.
    if (ownerToken == null || ownerToken.isEmpty) return;

    final watchers = await const ItemWatchersService().resolve(
      _metadata,
      tautulli: context.read<TautulliProvider?>()?.clientForServer(serverId),
      plex: plexClient,
      plexOwnerToken: ownerToken,
      selfPlexAccountId: _selfPlexAccountId(),
    );
    // Assign unconditionally (mounted-guarded): an empty result clears any
    // stale row from a prior load; the render sites hide on empty.
    if (!mounted) return;
    setState(() => _watchers = watchers);

    // Tautulli-only, so this stays null (and the row absent) on servers without
    // it. Loaded after the watchers rather than alongside, because it is the
    // less interesting of the two and should not delay the avatars.
    final tautulli = context.read<TautulliProvider?>()?.clientForServer(serverId);
    if (tautulli == null) return;
    final stats = await const MediaWatchStatsService().resolve(_metadata, tautulli: tautulli);
    if (!mounted) return;
    setState(() => _watchStats = stats);
  }

  /// plex.tv account id of the active profile, which is the id space Tautulli
  /// reports in.
  int? _selfPlexAccountId() =>
      plexSelfAccountId(context.read<ActiveProfileProvider>().activeId, context.read<PlexHomeService>());

  /// Load related hubs (collections, similar, "more from" director/actor).
  /// Backend-neutral — both Plex and Jellyfin implement
  /// [MediaServerClient.fetchRelatedHubs].
  Future<void> _loadRelatedHubs() async {
    _relatedHubsRequested = true;
    final hidden = _hiddenHere;
    List<MediaHub>? hubs;
    try {
      hubs = await _fetchRelatedHubs();
    } catch (e) {
      // Silently fail - related sections won't appear if fetch fails
    }
    setStateIfMounted(() {
      _hasLoadedRelatedHubs = true;
      if (hubs != null && identical(hidden, _hiddenHere)) _showRelatedHubs(hubs);
    });
  }

  /// The related rows this profile may see, or null where there are none to ask
  /// for.
  Future<List<MediaHub>?> _fetchRelatedHubs() async {
    if (widget.isOffline || (!_metadata.isMovie && !_metadata.isShow)) return null;
    final serverId = _metadata.serverId;
    final client = serverId == null ? null : context.tryGetMediaClientForServer(ServerId(serverId));
    if (client == null) return null;

    final recommendations = context.read<RecommendationService?>();
    final service = context.read<MultiServerProvider>().aggregationService;
    final fetched = await client.fetchRelatedHubs(_metadata.id);
    final filter = fetched.isEmpty ? null : await recommendations?.libraryFilter([client]);
    return [
      if (filter == null)
        ...fetched
      else if (client is LibraryLookupClient && hiddenKeysOf(serverId!, filter.hiddenKeys).isNotEmpty) ...[
        for (final hub in fetched)
          if (await service.admittedTitles(client, hub.items, filter) case final items when items.isNotEmpty)
            hub.copyWith(items: items, size: items.length),
      ] else
        ...filter.admittedHubs(fetched),
    ];
  }

  /// A row that stays keeps its key, and with it its place and its focus.
  void _showRelatedHubs(List<MediaHub> hubs) {
    final keys = {for (final (i, hub) in _relatedHubs.indexed) hub.id: _relatedHubKeys[i]};
    _relatedHubs = hubs;
    _relatedHubKeys = [for (final hub in hubs) keys.remove(hub.id) ?? GlobalKey<HubSectionState>()];
  }

  Set<String> _hiddenOnThisServer(Set<String> hiddenKeys) =>
      _metadata.serverId == null ? const {} : hiddenKeysOf(_metadata.serverId!, hiddenKeys);

  @override
  void onHiddenLibrariesChanged(Set<String> hiddenKeys) {
    final hidden = _hiddenOnThisServer(hiddenKeys);
    if (setEquals(hidden, _hiddenHere)) return;
    _hiddenHere = hidden;
    unawaited(_refreshTitleRows());
  }

  /// Asks again for the rows that were asked for, and swaps them in one go: the
  /// row under the remote stays up until its successor is there. Where no answer
  /// comes, only what surely may stay does.
  Future<void> _refreshTitleRows() async {
    final hidden = _hiddenHere;
    final service = context.read<MultiServerProvider>().aggregationService;
    final people = _tvDetailPersonMedia.keys.toList();
    List<MediaHub>? hubs;
    Future<void> askHubs() async {
      try {
        hubs = await _fetchRelatedHubs();
      } catch (e) {
        hubs = service.libraryFilterAtHand(hidden).admittedHubs(_relatedHubs);
      }
    }

    final media = <String, List<MediaItem>>{};
    Future<void> askPerson(String id) async {
      media[id] =
          await _fetchTvDetailPersonMedia(id) ??
          _tvDetailPersonMedia[id]!.where(service.libraryFilterAtHand(hidden).admits).toList();
    }

    await Future.wait([if (_relatedHubsRequested) askHubs(), ...people.map(askPerson)]);
    if (!mounted || !identical(hidden, _hiddenHere)) return;
    setState(() {
      if (hubs case final hubs?) _showRelatedHubs(hubs);
      _tvDetailPersonMedia.addAll(media);
    });
  }

  /// "View all" of a related row, with the same titles left out. Null, for the
  /// page's own paged loading, when this profile hides nothing on the server.
  Future<List<MediaItem>> Function()? _relatedHubLoader(MediaHub hub) {
    final serverId = hub.serverId ?? _metadata.serverId;
    final recommendations = context.read<RecommendationService?>();
    final client = serverId == null ? null : context.tryGetMediaClientForServer(ServerId(serverId));
    final hiddenKeys = context.read<HiddenLibrariesProvider?>()?.hiddenLibraryKeys ?? const <String>{};
    if (recommendations == null || client == null || hiddenKeysOf(serverId!, hiddenKeys).isEmpty) return null;
    return () async {
      final items = await client.fetchMoreHubItems(hub.id);
      return items.where((await recommendations.libraryFilter([client])).admits).toList();
    };
  }

  /// Focus the first visible section above cast: season tabs → overview → play button.
  /// Shared by cast UP, extras UP, and related hub UP handlers.
  void _focusSectionAboveCast() {
    final metadata = _fullMetadata ?? _metadata;
    if (metadata.isShow && !_showEpisodesDirectly && _seasons.isNotEmpty && _seasonTabFocusNodes.isNotEmpty) {
      _seasonTabFocusNodes[_selectedSeasonIndex].requestFocus();
      _scrollSectionIntoView(_seasonsSectionKey);
    } else if (!PlatformDetector.isTV() && metadata.summary != null && metadata.summary!.isNotEmpty) {
      _overviewFocusNode.requestFocus();
      _scrollSectionIntoView(_overviewSectionKey);
    } else {
      _scrollController.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      _playButtonFocusNode.requestFocus();
    }
  }

  /// Focus the first visible section above extras: cast → season tabs → overview → play button.
  void _focusSectionAboveExtras() {
    final metadata = _fullMetadata ?? _metadata;
    if (metadata.roles != null && metadata.roles!.isNotEmpty) {
      _castFocusNode.requestFocus();
      _scrollSectionIntoView(_castSectionKey);
    } else {
      _focusSectionAboveCast();
    }
  }

  bool get _hasInfoRows {
    final metadata = _fullMetadata ?? _metadata;
    return metadata.studio != null || metadata.contentRating != null;
  }

  /// Focus the trailing info rows (studio / contentRating) and scroll them into view.
  void _focusInfoRows() {
    _infoRowsFocusNode.requestFocus();
    _scrollSectionIntoView(_infoRowsSectionKey);
  }

  /// Focus the first visible focusable section above info rows: related hubs → extras → cast → …
  void _focusSectionAboveInfoRows() {
    if (_relatedHubs.isNotEmpty) {
      _relatedHubKeys.last.currentState?.requestFocusFromMemory();
    } else if (_extras != null && _extras!.isNotEmpty) {
      _extrasFocusNode.requestFocus();
      _scrollSectionIntoView(_extrasSectionKey);
    } else {
      _focusSectionAboveExtras();
    }
  }

  /// Scroll the main scroll view so the section with the given key is centered
  void _scrollSectionIntoView(GlobalKey key) {
    scrollContextToCenter(key.currentContext);
  }

  bool get _hasInitialDetailFocusTarget =>
      widget.initialEpisodeId != null || widget.initialSeasonId != null || widget.initialSeasonIndex != null;

  bool get _episodesContainInitialTarget {
    final targetEpisodeId = widget.initialEpisodeId;
    return targetEpisodeId != null && _episodes.any((episode) => episode.id == targetEpisodeId);
  }

  void _scheduleInitialMobileDetailFocus(MediaItem metadata) {
    if (_initialDetailFocusApplied || PlatformDetector.isTV() || !_hasInitialDetailFocusTarget) return;

    if (widget.initialEpisodeId != null) {
      if (_episodesContainInitialTarget) {
        _applyInitialMobileFocus(_initialTargetEpisodeFocusNode(), _seasonsSectionKey);
        return;
      }
      _maybeLoadMoreForInitialEpisode();
      // Target never materialized (stale/deleted id) — fall back to the
      // season anchors below instead of retrying forever.
      if (!_initialEpisodePagingDone) return;
    }

    if (metadata.isShow &&
        !_showEpisodesDirectly &&
        _seasons.isNotEmpty &&
        _seasonTabFocusNodes.length > _selectedSeasonIndex) {
      _applyInitialMobileFocus(_seasonTabFocusNodes[_selectedSeasonIndex], _seasonsSectionKey);
      return;
    }

    if (((metadata.isShow && _showEpisodesDirectly) || metadata.isSeason) && _episodes.isNotEmpty) {
      _applyInitialMobileFocus(_firstEpisodeFocusNode, _seasonsSectionKey);
    }
  }

  void _applyInitialMobileFocus(FocusNode node, GlobalKey sectionKey) {
    _initialDetailFocusApplied = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      node.requestFocus();
      _scrollSectionIntoView(sectionKey);
    });
  }

  void _maybeLoadMoreForInitialEpisode() {
    if (_initialEpisodePagingDone || _initialEpisodePagingInFlight) return;
    if (_episodesContainInitialTarget) {
      _initialEpisodePagingDone = true;
      return;
    }

    final hasMore = _isFlattenEpisodeList ? _allEpisodes.hasMore : _selectedSeasonHasMore;
    final pageError = _isFlattenEpisodeList ? _allEpisodesPageError : _seasonEpisodesPageError;
    if (!hasMore || pageError) {
      // All pages loaded (or paging failed) without the target appearing.
      _initialEpisodePagingDone = true;
      return;
    }
    if (_isFlattenEpisodeList ? _isLoadingAllEpisodes : _isLoadingMoreSeasonEpisodes) return;

    _initialEpisodePagingInFlight = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _episodesContainInitialTarget) {
        _initialEpisodePagingInFlight = false;
        return;
      }

      Future<void>? load;
      if (_isFlattenEpisodeList) {
        if (_allEpisodes.hasMore && !_isLoadingAllEpisodes && !_allEpisodesPageError) {
          load = _loadMoreAllEpisodes();
        }
      } else if (_selectedSeasonHasMore && !_isLoadingMoreSeasonEpisodes && !_seasonEpisodesPageError) {
        load = _loadMoreSeasonEpisodes();
      }

      if (load == null) {
        _initialEpisodePagingInFlight = false;
        return;
      }

      // The loaders setState on success and failure, so the resulting rebuild
      // re-enters this method for the next page (or marks paging done).
      unawaited(load.whenComplete(() => _initialEpisodePagingInFlight = false));
    });
  }

  /// Focus the first available section above the primary action row.
  void _focusAboveActionRow() {
    if (PlatformDetector.isTV()) {
      // DEC-109: only a stop here when the synopsis actually overflows.
      // Otherwise this stays a no-op, same as before that action existed —
      // no empty focus position appears in its place.
      if (_tvDetailShowsSeasonTab) {
        _tvDetailPageKey.currentState?.focusFirstSection();
      } else if (_tvDetailReadMoreVisible) {
        _tvDetailReadMoreFocusNode.requestFocus();
      } else {
        _focusAboveTvDetailHero();
      }
      return;
    }
    if (!widget.isOffline) _ratingChipFocusNode.requestFocus();
  }

  /// Focus the first available section below the primary action row.
  void _focusBelowActionRow() {
    if (!_focusUnifiedSourceLine()) _focusBelowSourceLine();
  }

  void _focusBelowSourceLine() {
    final metadata = _fullMetadata ?? _metadata;

    if (PlatformDetector.isTV()) {
      // The actions close a season tab: nothing is left under them.
      if (_tvDetailShowsSeasonTab) return;
      if (_tvDetailUsesPage(metadata)) {
        _tvDetailPageKey.currentState?.focusFirstSection();
        return;
      }
      _tvDetailRailKey.currentState?.requestFocus();
      return;
    }

    // DOWN order: overview → seasons → cast → extras
    if (!PlatformDetector.isTV() && metadata.summary != null && metadata.summary!.isNotEmpty) {
      _overviewFocusNode.requestFocus();
      _scrollSectionIntoView(_overviewSectionKey);
      return;
    }

    if (metadata.isShow && !_showEpisodesDirectly && _seasons.isNotEmpty && _seasonTabFocusNodes.isNotEmpty) {
      // Focus the selected season tab chip
      _seasonTabFocusNodes[_selectedSeasonIndex].requestFocus();
      _scrollSectionIntoView(_seasonsSectionKey);
      return;
    }

    if (_episodes.isNotEmpty) {
      _firstEpisodeFocusNode.requestFocus();
      _scrollSectionIntoView(_seasonsSectionKey);
      return;
    }

    if (metadata.roles != null && metadata.roles!.isNotEmpty) {
      _castFocusNode.requestFocus();
      _scrollSectionIntoView(_castSectionKey);
      return;
    }

    _focusFirstSectionBelowCast();
  }

  /// The phone page puts the related rows right under the cast (I2); every
  /// other layout has the extras first.
  bool get _relatedBeforeExtras => PlatformDetector.isPhone(context);

  bool _focusExtrasSection() {
    if (_extras?.isEmpty ?? true) return false;
    _extrasFocusNode.requestFocus();
    _scrollSectionIntoView(_extrasSectionKey);
    return true;
  }

  bool _focusRelatedRow({bool last = false}) {
    if (_relatedHubs.isEmpty) return false;
    (last ? _relatedHubKeys.last : _relatedHubKeys.first).currentState?.requestFocusFromMemory();
    return true;
  }

  bool _focusFirstSectionBelowCast() =>
      _relatedBeforeExtras ? _focusRelatedRow() || _focusExtrasSection() : _focusExtrasSection() || _focusRelatedRow();

  /// Get the responsive card width used by seasons/extras/cast rows.
  /// Uses the shared grid size calculator for consistency with library grids.
  double _getResponsiveCardWidth() {
    final density = SettingsService.instance.read(SettingsService.libraryDensity);
    final availableWidth = MediaQuery.sizeOf(context).width;
    return GridSizeCalculator.getCellWidth(availableWidth, context, density);
  }

  /// Handle key events for the overview section
  KeyEventResult _handleOverviewKeyEvent(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;
    if (key.isBackKey) return KeyEventResult.ignored;
    if (!event.isActionable) return KeyEventResult.ignored;

    final metadata = _fullMetadata ?? _metadata;

    // UP: always play button (overview is directly below play)
    if (key.isUpKey) {
      _scrollController.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      _playButtonFocusNode.requestFocus();
      return KeyEventResult.handled;
    }

    if (key.isDownKey) {
      if (metadata.isShow && !_showEpisodesDirectly && _seasons.isNotEmpty && _seasonTabFocusNodes.isNotEmpty) {
        _seasonTabFocusNodes[_selectedSeasonIndex].requestFocus();
        _scrollSectionIntoView(_seasonsSectionKey);
      } else if (_episodes.isNotEmpty) {
        _firstEpisodeFocusNode.requestFocus();
        _scrollSectionIntoView(_seasonsSectionKey);
      } else if (metadata.roles != null && metadata.roles!.isNotEmpty) {
        _castFocusNode.requestFocus();
        _scrollSectionIntoView(_castSectionKey);
      } else if (!_focusFirstSectionBelowCast() && _hasInfoRows) {
        _focusInfoRows();
      }
      return KeyEventResult.handled;
    }

    // LEFT/RIGHT/SELECT: consume to prevent unwanted traversal
    if (key.isLeftKey || key.isRightKey || key.isSelectKey) {
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  /// Show context menu for a season tab
  void _showSeasonTabContextMenu(int index, {Offset? position}) {
    final key = _seasonContextMenuKeys.putIfAbsent(index, () => GlobalKey<MediaContextMenuState>());
    key.currentState?.showContextMenu(context, position: position);
  }

  /// Focus the currently selected season tab
  void _focusSelectedSeasonTab() {
    if (_seasonTabFocusNodes.length > _selectedSeasonIndex) {
      _seasonTabFocusNodes[_selectedSeasonIndex].requestFocus();
    }
  }

  /// Scroll a season tab into view within the horizontal scroll
  void _scrollSeasonTabIntoView(int index) {
    if (index < 0 || index >= _seasonTabFocusNodes.length) return;
    scrollContextToCenter(_seasonTabFocusNodes[index].context);
  }

  /// Build inline season tab chips with LEFT/RIGHT/DOWN focus navigation
  Widget _buildSeasonTabs() {
    return SettingValueBuilder<bool>(
      pref: SettingsService.showSeasonPostersOnTabs,
      builder: (context, showPosters, _) => _buildSeasonTabsContent(context, showPosters),
    );
  }

  Widget _buildSeasonTabsContent(BuildContext context, bool showPosters) {
    final showSeasonPosters = showPosters && !PlatformDetector.isTV();

    return HorizontalScrollWithArrows(
      controller: _seasonTabsScrollController,
      builder: (scrollController) => SingleChildScrollView(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(_seasons.length, (index) {
            final season = _seasons[index];
            final contextMenuKey = _seasonContextMenuKeys.putIfAbsent(index, () => GlobalKey<MediaContextMenuState>());
            Offset? tapPosition;
            final posterPath = season.thumbPath;
            Widget? topImage;
            if (showSeasonPosters && posterPath != null && posterPath.isNotEmpty) {
              const posterWidth = 72.0;
              const posterHeight = 108.0;
              final localArtwork = _buildOfflineArtworkIfAvailable(
                context,
                artworkPaths: [posterPath],
                fit: BoxFit.cover,
                imageType: ImageType.poster,
                errorWidget: (context, url, error) => const PlaceholderContainer(),
              );
              topImage = SizedBox(
                width: posterWidth,
                height: posterHeight,
                child:
                    localArtwork ??
                    (widget.isOffline
                        ? const PlaceholderContainer()
                        : Builder(
                            builder: (context) {
                              final dpr = MediaImageHelper.effectiveDevicePixelRatio(context);
                              final client = _getMediaClientForMetadata(context);
                              final imageUrl = MediaImageHelper.getOptimizedImageUrl(
                                client: client,
                                thumbPath: posterPath,
                                maxWidth: posterWidth,
                                maxHeight: posterHeight,
                                devicePixelRatio: dpr,
                                imageType: ImageType.poster,
                              );
                              final (memWidth, _) = MediaImageHelper.getMemCacheDimensions(
                                displayWidth: (posterWidth * dpr).round(),
                                displayHeight: (posterHeight * dpr).round(),
                                imageType: ImageType.poster,
                              );
                              return CachedNetworkImage(
                                imageUrl: imageUrl,
                                cacheManager: PlexImageCacheManager.instance,
                                fit: BoxFit.cover,
                                memCacheWidth: memWidth,
                                placeholder: (context, url) => const PlaceholderContainer(),
                                errorBuilder: (context, error, stackTrace) => const PlaceholderContainer(),
                              );
                            },
                          )),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: MediaContextMenu(
                key: contextMenuKey,
                item: season,
                onRefresh: (itemId) {
                  _markWatchStateChanged();
                  unawaited(_refreshItemInPlace(itemId));
                },
                onListRefresh: () {
                  if (widget.isOffline) {
                    _loadSeasonsFromDownloads();
                  } else {
                    _loadSeasons();
                  }
                },
                child: GestureDetector(
                  onTapDown: (details) => tapPosition = details.globalPosition,
                  onLongPress: () => _showSeasonTabContextMenu(index, position: tapPosition),
                  onSecondaryTapDown: (details) => tapPosition = details.globalPosition,
                  onSecondaryTap: () => _showSeasonTabContextMenu(index, position: tapPosition),
                  child: FocusableTabChip(
                    style: TabChipStyle.segmented,
                    label: season.title!,
                    isSelected: index == _selectedSeasonIndex,
                    topImage: topImage,
                    focusNode: _seasonTabFocusNodes.length > index ? _seasonTabFocusNodes[index] : null,
                    onSelect: () {
                      if (index == _selectedSeasonIndex) return;
                      setState(() => _selectedSeasonIndex = index);
                      _fetchSeasonEpisodes(index);
                    },
                    onNavigateLeft: index > 0
                        ? () {
                            final newIndex = index - 1;
                            setState(() => _selectedSeasonIndex = newIndex);
                            _seasonTabFocusNodes[newIndex].requestFocus();
                            _scrollSeasonTabIntoView(newIndex);
                            _fetchSeasonEpisodes(newIndex);
                          }
                        : null,
                    onNavigateRight: index < _seasons.length - 1
                        ? () {
                            final newIndex = index + 1;
                            setState(() => _selectedSeasonIndex = newIndex);
                            _seasonTabFocusNodes[newIndex].requestFocus();
                            _scrollSeasonTabIntoView(newIndex);
                            _fetchSeasonEpisodes(newIndex);
                          }
                        : null,
                    onNavigateDown: () {
                      if (PlatformDetector.isTV()) {
                        _tvDetailRailKey.currentState?.requestFocus();
                        return;
                      }
                      _firstEpisodeFocusNode.requestFocus();
                    },
                    onLongPress: () => _showSeasonTabContextMenu(index),
                    onBack: () {
                      Navigator.of(context).maybePop();
                    },
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  /// Handle key events for the extras row (locked focus pattern)
  KeyEventResult _handleExtrasKeyEvent(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;

    if (key.isBackKey) return KeyEventResult.ignored;

    // Handle SELECT with long-press detection
    if (key.isSelectKey) {
      if (event is KeyDownEvent) {
        _selectKeyTimer?.cancel();
        _isSelectKeyDown = true;
        _longPressTriggered = false;
        _selectKeyTimer = Timer(_longPressDuration, () {
          if (!mounted) return;
          if (_isSelectKeyDown) {
            _longPressTriggered = true;
            SelectKeyUpSuppressor.suppressSelectUntilKeyUp();
            _extraCardKeys[_focusedExtraIndex]?.currentState?.showContextMenu();
          }
        });
        return KeyEventResult.handled;
      } else if (event is KeyRepeatEvent) {
        return KeyEventResult.handled;
      } else if (event is KeyUpEvent) {
        final timerWasActive = _selectKeyTimer?.isActive ?? false;
        _selectKeyTimer?.cancel();
        if (!_longPressTriggered && timerWasActive && _isSelectKeyDown) {
          if (_focusedExtraIndex < _extras!.length) {
            navigateToVideoPlayer(context, metadata: _extras![_focusedExtraIndex]);
          }
        }
        _isSelectKeyDown = false;
        _longPressTriggered = false;
        return KeyEventResult.handled;
      }
    }

    if (!event.isActionable) return KeyEventResult.ignored;
    if (_extras == null || _extras!.isEmpty) return KeyEventResult.ignored;

    // LEFT: previous extra
    if (key.isLeftKey) {
      if (_focusedExtraIndex > 0) {
        setState(() => _focusedExtraIndex--);
        scrollListToIndex(
          _extrasScrollController,
          _focusedExtraIndex,
          itemExtent: _getResponsiveCardWidth() + 4,
          leadingPadding: 0,
        );
      }
      return KeyEventResult.handled;
    }

    // RIGHT: next extra
    if (key.isRightKey) {
      if (_focusedExtraIndex < _extras!.length - 1) {
        setState(() => _focusedExtraIndex++);
        scrollListToIndex(
          _extrasScrollController,
          _focusedExtraIndex,
          itemExtent: _getResponsiveCardWidth() + 4,
          leadingPadding: 0,
        );
      }
      return KeyEventResult.handled;
    }

    if (key.isUpKey) {
      if (!(_relatedBeforeExtras && _focusRelatedRow(last: true))) _focusSectionAboveExtras();
      return KeyEventResult.handled;
    }

    // DOWN: related hubs → info rows → consume
    if (key.isDownKey) {
      if (!(!_relatedBeforeExtras && _focusRelatedRow()) && _hasInfoRows) {
        _focusInfoRows();
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _handleExtrasFocusChange() {
    if (!_extrasFocusNode.hasFocus) _resetExtrasLongPressState();
  }

  void _resetExtrasLongPressState() {
    _selectKeyTimer?.cancel();
    _isSelectKeyDown = false;
    _longPressTriggered = false;
  }

  /// Handle key events for the cast row (locked focus pattern)
  KeyEventResult _handleCastKeyEvent(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;
    if (key.isBackKey) return KeyEventResult.ignored;
    if (!event.isActionable) return KeyEventResult.ignored;

    final metadata = _fullMetadata ?? _metadata;
    final roleCount = metadata.roles?.length ?? 0;

    // LEFT: previous cast member
    if (key.isLeftKey) {
      if (_focusedCastIndex > 0) {
        setState(() => _focusedCastIndex--);
        scrollListToIndex(
          _castScrollController,
          _focusedCastIndex,
          itemExtent: _getResponsiveCardWidth() + 6 + 4,
          leadingPadding: 0,
        );
      }
      return KeyEventResult.handled;
    }

    // RIGHT: next cast member
    if (key.isRightKey) {
      if (_focusedCastIndex < roleCount - 1) {
        setState(() => _focusedCastIndex++);
        scrollListToIndex(
          _castScrollController,
          _focusedCastIndex,
          itemExtent: _getResponsiveCardWidth() + 6 + 4,
          leadingPadding: 0,
        );
      }
      return KeyEventResult.handled;
    }

    if (key.isUpKey) {
      // If episodes are visible, focus the last episode (cast is right below episodes)
      if (_episodes.isNotEmpty) {
        final useLastEpisode = _episodes.length > 1;
        if (useLastEpisode) _suppressNextLastEpisodeFocusLoad = true;
        final target = useLastEpisode ? _lastEpisodeFocusNode : _firstEpisodeFocusNode;
        target.requestFocus();
      } else {
        _focusSectionAboveCast();
      }
      return KeyEventResult.handled;
    }

    // DOWN: extras and related hubs, in the page's order → info rows → consume
    if (key.isDownKey) {
      if (!_focusFirstSectionBelowCast() && _hasInfoRows) _focusInfoRows();
      return KeyEventResult.handled;
    }

    // SELECT: navigate to actor media
    if (key.isSelectKey) {
      final metadata = _fullMetadata ?? _metadata;
      if (_focusedCastIndex < (metadata.roles?.length ?? 0)) {
        _navigateToActorMedia(metadata.roles![_focusedCastIndex]);
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  /// Handle vertical navigation between related hub sections
  bool _handleRelatedHubNavigation(int hubIndex, bool isUp) {
    if (_relatedHubKeys.isEmpty) return false;

    if (isUp && hubIndex == 0) {
      if (_relatedBeforeExtras || !_focusExtrasSection()) _focusSectionAboveExtras();
      return true;
    }

    final targetIndex = isUp ? hubIndex - 1 : hubIndex + 1;
    if (targetIndex < 0 || targetIndex >= _relatedHubKeys.length) {
      if (!isUp && !(_relatedBeforeExtras && _focusExtrasSection()) && _hasInfoRows) _focusInfoRows();
      return true; // at boundary, consume
    }

    _relatedHubKeys[targetIndex].currentState?.requestFocusFromMemory();
    return true;
  }

  /// Handle key events for the trailing info rows (studio / contentRating).
  /// UP returns to the previous focusable section; all other directions consume.
  KeyEventResult _handleInfoRowsKeyEvent(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;
    if (key.isBackKey) return KeyEventResult.ignored;
    if (!event.isActionable) return KeyEventResult.ignored;

    if (key.isUpKey) {
      _focusSectionAboveInfoRows();
      return KeyEventResult.handled;
    }

    // DOWN / LEFT / RIGHT / SELECT: consume — info rows are the terminal row.
    return KeyEventResult.handled;
  }

  IconData _getRelatedHubIcon(MediaHub hub) {
    final lower = hub.title.toLowerCase();
    if (lower.contains('collection')) return Symbols.video_library_rounded;
    if (lower.contains('similar')) return Symbols.auto_awesome_rounded;
    if (lower.contains('more from') || lower.contains('more with')) return Symbols.person_rounded;
    if (lower.contains('genre') || lower.contains('director')) return Symbols.movie_rounded;
    return Symbols.recommend_rounded;
  }

  static const Widget _sectionLoading = Center(
    child: Padding(padding: .all(32), child: CircularProgressIndicator()),
  );

  Widget _sectionEmpty(BuildContext context, String message) {
    return Center(child: StateView.empty(title: message, compact: true));
  }

  /// Retryable error for a section whose fetch threw (vs. [_sectionEmpty], which
  /// means a successful-but-empty result). Reuses the app-wide [StateView]
  /// so the Retry button is dpad-focusable.
  Widget _sectionError(String message, VoidCallback onRetry) {
    return Center(
      child: StateView.error(
        title: message,
        icon: Symbols.error_outline_rounded,
        onRetry: onRetry,
        retryLabel: t.common.retry,
        compact: true,
      ),
    );
  }

  /// Build episode list directly when the library hides seasons for single-season shows
  Widget _buildEpisodesList() {
    final client = _getMediaClientForMetadata(context);
    final hasPinnedLastEpisode = _hasPinnedLastEpisodeInList;
    return AutomationNode(
      id: AutomationIds.mediaDetailEpisodeList,
      role: 'list',
      state: () => {'child_count': _episodes.length},
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: .zero,
        itemCount: _episodes.length + (_episodeListHasMore || _episodeListLoadingMore || _episodeListPageError ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == _episodes.length) {
            return _buildEpisodeListTail();
          }
          final episode = _episodes[index];
          String? localPosterPath;
          if (widget.isOffline && episode.serverId != null) {
            final artworkRef = context.read<DownloadProvider>().getArtworkPaths(episode.globalKey);
            localPosterPath = artworkRef?.getLocalPath(DownloadStorageService.instance, ServerId(episode.serverId!));
          }
          return EpisodeCard(
            episode: episode,
            client: client,
            isOffline: widget.isOffline,
            autofocus: false,
            focusNode: _episodeListFocusNode(
              episode: episode,
              index: index,
              hasPinnedLastEpisode: hasPinnedLastEpisode,
            ),
            onNavigateUp: index == 0
                ? () {
                    if (!_showEpisodesDirectly) {
                      _focusSelectedSeasonTab();
                    } else if (!PlatformDetector.isTV() && (_fullMetadata ?? _metadata).summary?.isNotEmpty == true) {
                      _overviewFocusNode.requestFocus();
                      _scrollSectionIntoView(_overviewSectionKey);
                    } else {
                      _scrollController.animateTo(
                        0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                      );
                      _playButtonFocusNode.requestFocus();
                    }
                  }
                : null,
            localPosterPath: localPosterPath,
            canPlay: !widget.isOffline || _offlinePlaybackTarget(episode) != null,
            onTap: () async {
              if (widget.isOffline && _offlinePlaybackTarget(episode) == null) {
                await navigateToMediaItemDetails(context, episode, isOffline: true);
              } else {
                await _handlePlayPressed(episode);
              }
            },
            onRefresh: widget.isOffline ? null : _refreshItemInPlace,
            onListRefresh: widget.isOffline ? null : _refreshCurrentEpisodes,
            automationId: AutomationIds.mediaDetailEpisodeListItem,
            automationInstance: '$index',
          );
        },
      ),
    );
  }

  bool _shouldUseLastEpisodeFocusNode({
    required MediaItem episode,
    required int index,
    required bool hasPinnedLastEpisode,
  }) {
    if (_episodes.length <= 1) return false;
    if (hasPinnedLastEpisode) return episode.globalKey == _lastEpisodeFocusPinnedKey;
    return index == _episodes.length - 1;
  }

  bool get _hasPinnedLastEpisodeInList {
    final pinnedKey = _lastEpisodeFocusPinnedKey;
    return pinnedKey != null && _episodes.any((episode) => episode.globalKey == pinnedKey);
  }

  /// Resolve the focus node for an inline episode list item. Role nodes
  /// (first/last) take priority so their consumers always find them attached;
  /// the initial navigation target only claims a node when no role applies.
  FocusNode? _episodeListFocusNode({
    required MediaItem episode,
    required int index,
    required bool hasPinnedLastEpisode,
  }) {
    if (index == 0) return _firstEpisodeFocusNode;
    if (_shouldUseLastEpisodeFocusNode(episode: episode, index: index, hasPinnedLastEpisode: hasPinnedLastEpisode)) {
      return _lastEpisodeFocusNode;
    }
    if (widget.initialEpisodeId == episode.id) return _initialEpisodeFocusNode;
    return null;
  }

  /// The node the initial target episode's card actually holds.
  FocusNode _initialTargetEpisodeFocusNode() {
    final index = _episodes.indexWhere((episode) => episode.id == widget.initialEpisodeId);
    if (index == -1) return _initialEpisodeFocusNode;
    return _episodeListFocusNode(
          episode: _episodes[index],
          index: index,
          hasPinnedLastEpisode: _hasPinnedLastEpisodeInList,
        ) ??
        _initialEpisodeFocusNode;
  }

  /// Tail of the inline episode list: a retry tile when a page failed, otherwise
  /// a spinner. Carries [_episodeTailKey] so the scroll listener can detect when
  /// it nears the viewport and page the next batch in.
  Widget _buildEpisodeListTail() {
    if (_episodeListPageError) {
      return Padding(
        key: _episodeTailKey,
        padding: const EdgeInsets.all(16),
        child: ErrorStateWidget(
          message: t.messages.episodesLoadFailed,
          icon: Symbols.error_outline_rounded,
          onRetry: () => unawaited(_loadMoreEpisodeList()),
          retryLabel: t.common.retry,
        ),
      );
    }
    return Padding(
      key: _episodeTailKey,
      padding: const EdgeInsets.all(24),
      child: const Center(child: CircularProgressIndicator()),
    );
  }

  void _syncFlattenEpisodeState() {
    if (_isFlattenEpisodeList) _allEpisodes = _allEpisodes.replaceItems(_episodes);
  }

  /// Refresh episodes for the current context (inline season or all flattened)
  Future<void> _refreshCurrentEpisodes() async {
    if (_showEpisodesDirectly) {
      await _fetchAllEpisodes();
    } else if (_seasons.isNotEmpty) {
      // Clear cache for current season and re-fetch
      final season = _seasons[_selectedSeasonIndex];
      _seasonEpisodePager.resetSeason(season.id);
      await _fetchSeasonEpisodes(_selectedSeasonIndex);
    }
  }

  /// The screen's single refresh contract for "the player closed" and "the
  /// app resumed": see [MediaDetailPlaybackRefresh]. Three steps, cheapest
  /// and most-likely-to-matter first:
  ///
  /// 1. [_revalidateVisibleEpisodes] re-fetches the visible episode window in
  ///    place (atomic swap, no spinner, no season jump) so a server-side
  ///    addition shows up without a full reload. Runs alongside step 3, not
  ///    before it: the two touch disjoint state, so there's no reason to pay
  ///    for two sequential round-trips.
  /// 2. [_refreshItemInPlace] is a safety net, only for [playedItemId] and only
  ///    when step 1 didn't already cover it: a failed/skipped revalidation
  ///    (offline, mid-flight load, network error) must not silently drop the
  ///    watch-state update for the item that was actually just played.
  /// 3. [_refreshWatchState] is already lightweight (show metadata, on-deck,
  ///    counters) and deliberately leaves the lists alone.
  @override
  Future<void> refreshAfterPlayback({String? playedItemId}) async {
    if (!mounted) return;
    final revalidationFuture = _revalidateVisibleEpisodes();
    final watchStateFuture = _refreshWatchState();
    final revalidatedIds = await revalidationFuture;
    await watchStateFuture;
    if (!mounted) return;
    if (playedItemId != null && (revalidatedIds == null || !revalidatedIds.contains(playedItemId))) {
      await _refreshItemInPlace(playedItemId);
    }
  }

  /// Re-fetches the currently visible episode window (selected season, or the
  /// flattened all-episodes list) in place: no `resetSeason`, no loading
  /// state, no season-index rewrite. Returns the ids present in the freshly
  /// applied page, or null when the revalidation was skipped (offline, a
  /// paging op already in flight) or failed, so callers can tell "definitely
  /// fresh" from "unknown, fall back".
  Future<Set<String>?> _revalidateVisibleEpisodes() async {
    if (widget.isOffline) return null;
    return _isFlattenEpisodeList ? _revalidateFlattenedEpisodes() : _revalidateSeasonEpisodes();
  }

  /// Growth window for a revalidation request: if the current page already
  /// knows there's more beyond it, re-fetching the same window is enough,
  /// since forcing an extra page every time would make a post-playback
  /// refresh on a 200/1000-loaded list balloon to 400 unprompted. Once the
  /// window is known to be complete (`!hasMore`), grow by one page so a newly
  /// appended episode just past the old total is actually visible in the
  /// response.
  int _revalidationPageSize({required int loaded, required bool hasMore}) {
    if (hasMore) return loaded < _episodesPageSize ? _episodesPageSize : loaded;
    return loaded + _episodesPageSize;
  }

  Future<Set<String>?> _revalidateSeasonEpisodes() async {
    final seasonIndex = _selectedSeasonIndex;
    if (seasonIndex < 0 || seasonIndex >= _seasons.length) return null;
    final season = _seasons[seasonIndex];
    final seasonId = season.id;
    final state = _seasonEpisodePager.stateFor(seasonId);
    // A page (initial or "more") already in flight for this season owns the
    // next generation bump; piling another one on top is how a load-more
    // response ends up permanently stuck on `isLoadingMore: true` (its
    // generation check fails and it returns before resetting the flag).
    if (state.isLoadingMore) return null;
    if (!_seasonEpisodePager.beginFirstPageLoad(seasonId)) return null;
    // Also hold the "more load" slot for this season while revalidating.
    // completeFirstPage below replaces the item list wholesale (atomic swap,
    // by design, see the class doc). Without this, a load-more that starts
    // after this check but resolves before this fetch does would append its
    // page, and that append would then be silently discarded the moment this
    // revalidation's stale, from-offset-0 response lands.
    if (!_seasonEpisodePager.beginMoreLoad(seasonId)) {
      _seasonEpisodePager.endFirstPageLoad(seasonId);
      return null;
    }

    final generation = ++_episodesLoadGeneration;
    try {
      final mediaClient = _getMediaClientForMetadata(context);
      if (mediaClient == null) return null;
      final size = _revalidationPageSize(loaded: state.items.length, hasMore: state.hasMore);
      final page = await fetchSeasonEpisodePage(mediaClient, show: _metadata, season: season, start: 0, size: size);
      if (!mounted) return null;
      final applied = _completeSeasonEpisodesLoad(
        seasonIndex: seasonIndex,
        seasonId: seasonId,
        episodes: page.items,
        total: page.totalCount,
        generation: generation,
        prefetchAdjacent: false,
      );
      return applied ? page.items.map((episode) => episode.id).toSet() : null;
    } catch (e) {
      appLogger.d('Episode revalidation failed for season $seasonId', error: e);
      return null;
    } finally {
      _seasonEpisodePager.endFirstPageLoad(seasonId);
      _seasonEpisodePager.endMoreLoad(seasonId);
    }
  }

  Future<Set<String>?> _revalidateFlattenedEpisodes() async {
    if (_flattenEpisodesRevalidationInFlight) return null;
    if (_allEpisodes.isInitialLoading || _allEpisodes.isLoadingMore) return null;
    if (_seasons.isEmpty) return null;
    final serverId = _metadata.serverId;
    if (serverId == null) return null;
    final client = context.tryGetMediaClientForServer(ServerId(serverId));
    if (client == null) return null;

    _flattenEpisodesRevalidationInFlight = true;
    final generation = ++_episodesLoadGeneration;
    try {
      final size = _revalidationPageSize(loaded: _allEpisodes.items.length, hasMore: _allEpisodes.hasMore);
      final page = await _fetchFlattenedEpisodePage(client, ServerId(serverId), start: 0, size: size);
      if (!mounted || generation != _episodesLoadGeneration) return null;
      setStateIfMounted(() {
        _allEpisodes = _allEpisodes.completeInitialLoad(page.items, page.totalCount);
        _episodes = _allEpisodes.items;
      });
      return page.items.map((episode) => episode.id).toSet();
    } catch (e) {
      appLogger.d('Flattened episode revalidation failed', error: e);
      return null;
    } finally {
      _flattenEpisodesRevalidationInFlight = false;
    }
  }

  Future<void> _fetchAllEpisodes() async {
    final generation = ++_episodesLoadGeneration;
    if (_seasons.isEmpty) {
      setStateIfMounted(() {
        _allEpisodes = const PagedMediaListState<MediaItem>();
        _episodes = const <MediaItem>[];
        _hasLoadedEpisodes = true;
      });
      return;
    }
    final serverId = _metadata.serverId;
    if (serverId == null) {
      setStateIfMounted(() {
        _allEpisodes = const PagedMediaListState<MediaItem>();
        _episodes = const <MediaItem>[];
        _hasLoadedEpisodes = true;
      });
      return;
    }
    final client = context.tryGetMediaClientForServer(ServerId(serverId));
    if (client == null) {
      setStateIfMounted(() {
        _allEpisodes = const PagedMediaListState<MediaItem>();
        _episodes = const <MediaItem>[];
        _hasLoadedEpisodes = true;
      });
      return;
    }
    setStateIfMounted(() {
      _allEpisodes = const PagedMediaListState<MediaItem>().startInitialLoad();
      _episodes = const <MediaItem>[];
      _hasLoadedEpisodes = false;
    });
    try {
      final firstPage = await _fetchFlattenedEpisodePage(client, ServerId(serverId), start: 0, size: _episodesPageSize);
      if (!mounted || generation != _episodesLoadGeneration) return;
      setStateIfMounted(() {
        _allEpisodes = _allEpisodes.completeInitialLoad(firstPage.items, firstPage.totalCount);
        _episodes = _allEpisodes.items;
        _hasLoadedEpisodes = true;
      });
    } catch (e, st) {
      appLogger.w('Failed to load episodes for all seasons', error: e, stackTrace: st);
      setStateIfMounted(() {
        _allEpisodes = _allEpisodes.failInitialLoad();
        _hasLoadedEpisodes = true;
      });
    }
  }

  MediaItem? get _flattenedSeasonForDirectEpisodePaging {
    if (_metadata.isSeason) {
      if (_seasons.length == 1 && _seasons.first.isSeason) return _seasons.first;
      final full = _fullMetadata;
      if (full != null && full.isSeason) return full;
      return _metadata;
    }
    if (_showEpisodesDirectly && _seasons.length == 1 && _seasons.first.isSeason) {
      return _seasons.first;
    }
    return null;
  }

  String? _seriesIdForSeason(MediaItem season) {
    if (_metadata.isShow) return (_fullMetadata ?? _metadata).id;
    return season.grandparentId ?? season.parentId ?? _metadata.grandparentId ?? _metadata.parentId;
  }

  Future<LibraryPage<MediaItem>> _fetchFlattenedEpisodePage(
    MediaServerClient client,
    ServerId serverId, {
    required int start,
    required int size,
  }) async {
    final season = _flattenedSeasonForDirectEpisodePaging;
    if (season != null) {
      final seriesId = _seriesIdForSeason(season);
      // Vals alarm: de linter ziet alleen het statische type. Concrete
      // clients implementeren dit capability-contract wel, dus de check is
      // niet altijd false.
      // ignore: avoid-unrelated-type-assertions
      final seasonPagingClient = client is SeasonEpisodePagingClient ? client as SeasonEpisodePagingClient : null;
      final page = seriesId != null && seasonPagingClient != null
          ? await seasonPagingClient.fetchSeasonEpisodesPage(seriesId, season.id, start: start, size: size)
          : await client.fetchChildrenPage(season.id, start: start, size: size);
      return LibraryPage<MediaItem>(
        items: _enrichDirectSeasonEpisodes(page.items, season: season, serverId: serverId),
        totalCount: page.totalCount,
        offset: page.offset,
      );
    }

    final page = await client.fetchPlayableDescendantsPage(_metadata.id, start: start, size: size);
    return LibraryPage<MediaItem>(
      items: _enrichPlayableEpisodes(page.items, serverId),
      totalCount: page.totalCount,
      offset: page.offset,
    );
  }

  List<MediaItem> _enrichDirectSeasonEpisodes(
    List<MediaItem> episodes, {
    required MediaItem season,
    required ServerId serverId,
  }) {
    if (_metadata.isShow) {
      return normalizeSeasonEpisodes(episodes, show: _fullMetadata ?? _metadata, season: season);
    }

    return _enrichPlayableEpisodes(episodes, serverId)
        .map(
          (episode) => _withFallbackLibrary(
            episode.copyWith(
              parentId: episode.parentId ?? season.id,
              parentTitle: episode.parentTitle ?? season.title,
              parentIndex: episode.parentIndex ?? season.index,
              grandparentId: episode.grandparentId ?? season.grandparentId ?? season.parentId,
              grandparentTitle: episode.grandparentTitle ?? season.grandparentTitle ?? season.parentTitle,
            ),
            season,
          ),
        )
        .toList();
  }

  List<MediaItem> _enrichPlayableEpisodes(List<MediaItem> episodes, ServerId serverId) {
    // Enrich each episode with serverId/serverName/parent fields — backends
    // don't always populate them on recursive queries, and hierarchy-aware
    // watch-state resolution needs the parentChain intact. The copy is a no-op
    // where the mapper already did.
    final fallbackParentId = _metadata.isSeason ? _metadata.id : null;
    final fallbackGrandparentId = _metadata.isSeason ? (_metadata.grandparentId ?? _metadata.parentId) : _metadata.id;
    final fallbackGrandparentTitle = _metadata.isSeason
        ? (_metadata.grandparentTitle ?? _metadata.parentTitle)
        : _metadata.title;
    return episodes
        .map(
          (e) => _withFallbackLibrary(
            e.copyWith(
              serverId: serverId,
              serverName: _metadata.serverName ?? e.serverName,
              parentId: e.parentId ?? fallbackParentId,
              grandparentId: e.grandparentId ?? fallbackGrandparentId,
              grandparentTitle: e.grandparentTitle ?? fallbackGrandparentTitle,
            ),
            _metadata,
          ),
        )
        .toList();
  }

  /// Load the next page of the flatten/all-episodes list (single-season show or
  /// season detail) on demand and append it.
  Future<void> _loadMoreAllEpisodes() async {
    // The revalidation-in-flight guard also blocks a load-more from starting
    // here: _revalidateFlattenedEpisodes's completeInitialLoad replaces the
    // item list wholesale, which would silently discard whatever a
    // concurrent load-more just appended.
    if (widget.isOffline ||
        !_allEpisodes.hasMore ||
        _allEpisodes.isLoadingMore ||
        _flattenEpisodesRevalidationInFlight) {
      return;
    }
    final serverId = _metadata.serverId;
    final client = serverId == null ? null : context.tryGetMediaClientForServer(ServerId(serverId));
    if (serverId == null || client == null) return;
    final generation = _episodesLoadGeneration;
    final offset = _allEpisodes.items.length;
    setStateIfMounted(() {
      _allEpisodes = _allEpisodes.startLoadMore();
    });
    try {
      final page = await _fetchFlattenedEpisodePage(client, ServerId(serverId), start: offset, size: _episodesPageSize);
      if (!mounted || generation != _episodesLoadGeneration) return;
      setStateIfMounted(() {
        _allEpisodes = _allEpisodes.completeLoadMore(
          expectedOffset: offset,
          pageItems: page.items,
          total: page.totalCount,
        );
        _episodes = _allEpisodes.items;
      });
    } catch (e, st) {
      appLogger.w('Failed to load more episodes', error: e, stackTrace: st);
      if (mounted && generation == _episodesLoadGeneration) {
        setStateIfMounted(() {
          _allEpisodes = _allEpisodes.failLoadMore();
        });
      }
    }
  }

  /// The inline episode list renders in two modes: the flatten/all-episodes list
  /// (single-season show or season detail) and the per-season list. These
  /// getters unify lazy-paging state across both so [_buildEpisodesList] and the
  /// scroll/focus triggers don't have to branch on the mode.
  bool get _isFlattenEpisodeList => _showEpisodesDirectly || _metadata.isSeason;
  bool get _episodeListHasMore => _isFlattenEpisodeList ? _allEpisodes.hasMore : _selectedSeasonHasMore;
  bool get _episodeListLoadingMore => _isFlattenEpisodeList ? _isLoadingAllEpisodes : _isLoadingMoreSeasonEpisodes;
  bool get _episodeListPageError => _isFlattenEpisodeList ? _allEpisodesPageError : _seasonEpisodesPageError;
  Future<void> _loadMoreEpisodeList() => _isFlattenEpisodeList ? _loadMoreAllEpisodes() : _loadMoreSeasonEpisodes();

  /// Trigger lazy paging when the tail sentinel nears the viewport. Read-only —
  /// must never scroll (it runs inside the scroll listener).
  void _maybeTriggerEpisodePaging() {
    if (!_episodeListHasMore || _episodeListLoadingMore || _episodeListPageError) return;
    final tailContext = _episodeTailKey.currentContext;
    if (tailContext == null) return;
    final render = tailContext.findRenderObject();
    if (render is! RenderBox || !render.hasSize) return;
    final tailTop = render.localToGlobal(Offset.zero).dy;
    final viewportHeight = MediaQuery.of(context).size.height;
    // Prefetch once the tail is within ~one viewport of the visible bottom.
    if (tailTop <= viewportHeight * 2) unawaited(_loadMoreEpisodeList());
  }

  void _onLastEpisodeFocusChanged() {
    if (!_lastEpisodeFocusNode.hasFocus) {
      _suppressNextLastEpisodeFocusLoad = false;
      if (_lastEpisodeFocusPinnedKey != null) {
        setStateIfMounted(() => _lastEpisodeFocusPinnedKey = null);
      }
      return;
    }

    if (_episodes.isNotEmpty) _lastEpisodeFocusPinnedKey ??= _episodes.last.globalKey;

    if (_suppressNextLastEpisodeFocusLoad) {
      _suppressNextLastEpisodeFocusLoad = false;
      return;
    }

    // dpad/keyboard equivalent of scrolling to the end of the loaded episodes.
    if (!_episodeListPageError) unawaited(_loadMoreEpisodeList());
  }

  /// Load the next unwatched episode for offline mode (offline OnDeck)
  Future<void> _loadOfflineOnDeckEpisode() async {
    final offlineWatchProvider = context.read<OfflineWatchProvider>();
    final nextEpisode = await offlineWatchProvider.getNextUnwatchedEpisode(_metadata.id);

    setStateIfMounted(() {
      _onDeckEpisode = nextEpisode;
    });

    if (nextEpisode != null) {
      appLogger.d('Offline OnDeck: S${nextEpisode.parentIndex}E${nextEpisode.index} - ${nextEpisode.title}');
    }
  }

  /// Online counterpart to [_loadOfflineOnDeckEpisode]: when the backend
  /// omitted an on-deck episode (e.g. the show was removed from Continue
  /// Watching) synthesize one from the on-deck season's already-loaded episodes
  /// so the next unwatched episode is highlighted/focused and the Play button
  /// resumes it. No-op once a backend on-deck episode exists, or when every
  /// loaded episode is watched (keep the default S1E1 for a rewatch).
  void _ensureFallbackOnDeckEpisode() {
    if (_onDeckEpisode != null || _deferredResume != null || _deferredResumeFailed) return;
    final next = episodeToContinue(_freshAll(_episodes));
    if (next == null) return;
    setStateIfMounted(() {
      _onDeckEpisode = next;
    });
    // The read that started with no episode in hand stops at this change.
    unawaited(_syncUnifiedOnDeck());
  }

  Future<void> _playFirstEpisode() async {
    try {
      // If seasons aren't loaded yet, wait for them or load them
      if (_seasons.isEmpty && !_isLoadingSeasons) {
        if (widget.isOffline) {
          _loadSeasonsFromDownloads();
        } else {
          await _loadSeasons();
        }
      }

      // Wait for seasons to finish loading if they're currently loading
      if (_isLoadingSeasons && _seasonsCompleter != null) {
        await _seasonsCompleter!.future.timeout(const Duration(seconds: 10), onTimeout: () {});
      }

      if (!mounted) return;

      if (_seasons.isEmpty) {
        if (mounted) {
          showErrorSnackBar(context, t.messages.noSeasonsFound);
        }
        return;
      }

      final firstSeason = defaultPlaybackSeason(_seasons)!;

      // Get the first episode of the first season.
      MediaItem? firstEpisode;
      if (!mounted) return;
      if (widget.isOffline) {
        // Playback continues to use actual video downloads, not metadata-only rows.
        final downloadProvider = context.read<DownloadProvider>();
        final allEpisodes = downloadProvider.getDownloadedEpisodesForShow(_metadata.id);
        // Filter to episodes of this season
        final episodes = allEpisodes.where((ep) => ep.parentIndex == firstSeason.index).toList()
          ..sort(compareByIndexNullsLast);
        firstEpisode = episodes.isEmpty ? null : episodes.first;
      } else {
        final client = getServerBoundMediaClient(context);
        if (client == null) return;
        firstEpisode = await fetchFirstEpisodeForSeason(
          client,
          firstSeason.id,
          seriesId: _seriesIdForSeason(firstSeason),
        );
      }

      if (firstEpisode == null) {
        if (mounted) {
          showErrorSnackBar(context, t.messages.noEpisodesFound);
        }
        return;
      }

      // Play the first episode
      // Preserve serverId for the episode
      final episodeWithServerId = firstEpisode.copyWith(
        serverId: _metadata.serverId ?? firstEpisode.serverId,
        serverName: _metadata.serverName ?? firstEpisode.serverName,
        libraryId: firstEpisode.libraryId ?? _metadata.libraryId,
        libraryTitle: firstEpisode.libraryTitle ?? _metadata.libraryTitle,
      );
      if (mounted) {
        appLogger.d('Playing first episode: ${episodeWithServerId.title}');
        // Carries the pick when the tech table describes this episode.
        await _playWithDetailPick(episodeWithServerId);
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(context, friendlyError(e));
      }
    }
  }

  /// Handle shuffle play. Routes through [MediaListPlaybackLauncher.forItem]
  /// so Plex uses its server-side `/playQueues` and Jellyfin builds a local
  /// shuffled queue from `fetchClientSideEpisodeQueue`.
  Future<void> _handleShufflePlayWithQueue(BuildContext context, MediaItem metadata) async {
    if (widget.isOffline) {
      if (context.mounted) {
        showErrorSnackBar(context, t.mediaMenu.shuffleNotAvailableOffline);
      }
      return;
    }

    final launcher = MediaListPlaybackLauncher.forItem(context, metadata);
    final result = await launcher.launchShuffledShow(metadata: metadata);
    if (result is PlayQueueSuccess && mounted) {
      // Shuffle over a whole show: this screen never learns which episode the
      // queue actually landed on, so refreshAfterPlayback runs without a
      // playedItemId. The episode-list revalidation plus watch-state refresh
      // is the most it can target.
      unawaited(refreshAfterPlayback());
    }
  }

  AutomationReadiness _detailReadiness() {
    if (_isLoadingMetadata) return const AutomationReadiness.loading('metadata');
    final metadata = _fresh(_fullMetadata ?? _metadata);
    final ready = _isTvDetailReadyToReveal(metadata);
    if (kPleyaVerify && ready && !_mediaDetailReadyEventEmitted) {
      _mediaDetailReadyEventEmitted = true;
      AutomationEventLog.instance.emit('media_detail.ready', {'id': AutomationIds.screenMediaDetail});
    }
    if (!ready) return const AutomationReadiness.loading('sections');
    return const AutomationReadiness.ready();
  }

  @override
  Widget build(BuildContext context) {
    return UnifiedTitleScope(
      title: _unifiedTitle,
      child: AutomationScreen(
        id: AutomationIds.screenMediaDetail,
        readiness: _detailReadiness,
        child: _buildInner(context),
      ),
    );
  }

  Widget _buildInner(BuildContext context) {
    // Session-fresh hero: server snapshot resolved against the watch-state
    // store (onWatchStateChanged rebuilds on relevant events).
    final metadata = _fresh(_fullMetadata ?? _metadata);
    final isShow = metadata.isShow;
    final isMobile = PlatformDetector.isMobile(context);
    final isTv = PlatformDetector.isTV();
    final theme = Theme.of(context);
    final sectionTitleStyle = theme.textTheme.titleLarge?.copyWith(fontWeight: .bold, fontSize: isTv ? 28 : null);

    // Show loading state while fetching full metadata
    if (_isLoadingMetadata) {
      // The Focus needs its own node AND autofocus, otherwise nothing in this
      // subtree ever holds focus and _handleMediaDetailBackKey is never
      // reached — which combined with shouldBlockSystemBack left the user
      // stuck here for the full network timeout.
      final loading = Focus(
        focusNode: _loadingFocusNode,
        autofocus: true,
        onKeyEvent: _handleMediaDetailBackKey,
        child: Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 24),
                FocusableButton(
                  autofocus: true,
                  onPressed: _cancelMetadataLoad,
                  child: TextButton(onPressed: _cancelMetadataLoad, child: Text(t.common.cancel)),
                ),
              ],
            ),
          ),
        ),
      );
      final blockSystemBack = InputModeTracker.shouldBlockSystemBack(context);
      if (!blockSystemBack) {
        return loading;
      }
      return PopScope(
        canPop: false, // Prevent system back from double-popping on Android keyboard/TV
        onPopInvokedWithResult: (didPop, result) {
          // Blocking system back is only about avoiding a double pop — it must
          // still result in an actual pop, or this screen is a dead end.
          if (!didPop) _cancelMetadataLoad();
        },
        child: loading,
      );
    }

    // TV fills the viewport. Desktop and tablet each get a capped header
    // (F-D1) instead of a flat 60% that kept growing with the window.
    final size = MediaQuery.sizeOf(context);
    final headerHeight = isTv
        ? size.height
        : PlatformDetector.isDesktop(context)
        ? desktopDetailHeaderHeight(size.width, size.height)
        : tabletDetailHeaderHeight(size.width, size.height);

    if (isTv) {
      return _buildTvDetailScreen(context, metadata, _handleMediaDetailBackKey);
    }

    // Northstar 06/07 (iOS Unified 2026 workitem 5/I6). Phone only: the iPad
    // keeps its existing presentation (DEC-103), and desktop is out of scope
    // for this workitem.
    if (PlatformDetector.isPhone(context)) {
      _scheduleInitialMobileDetailFocus(metadata);
      return _buildMobileDetailScreen(context, metadata);
    }

    _scheduleInitialMobileDetailFocus(metadata);

    final blockSystemBack = InputModeTracker.shouldBlockSystemBack(context);
    final content = PrimaryScrollController(
      controller: _scrollController,
      child: IosStatusBarTapScrollToTop(
        controller: _scrollController,
        child: OverlaySheetHost(
          // blockSystemBack keeps the route from double-popping on Android
          // keyboard/TV (the key handler owns dpad back); elsewhere canPop:true
          // keeps the iOS swipe-back. The host also closes an open sheet on back.
          canPop: !blockSystemBack,
          child: Focus(
            onKeyEvent: _handleMediaDetailBackKey,
            child: Scaffold(
              // Transparent so the frosted backdrop shows behind the scroll.
              // Falls back to the theme background on the reduced tier / TV.
              backgroundColor: _frostedBackdropEnabled(isTv) ? Colors.transparent : null,
              body: Stack(
                children: [
                  if (_frostedBackdropEnabled(isTv)) Positioned.fill(child: _buildFrostedBackdrop(context, metadata)),
                  CustomScrollView(
                    primary: true,
                    slivers: [
                      // Hero header with background art
                      SliverToBoxAdapter(child: _buildHeroHeader(context, metadata, size, headerHeight)),

                      // Main content
                      SliverToBoxAdapter(
                        child: Padding(
                          // Reduced top inset keeps the Overview/first section
                          // tight under the hero's action row (the hero already
                          // contributes its own bottom inset above this).
                          padding: .fromLTRB(
                            isTv ? TvLayoutConstants.horizontalInset : 16,
                            isTv ? 8 : 4,
                            isTv ? TvLayoutConstants.horizontalInset : 16,
                            isTv ? 8 : 16,
                          ),
                          child: Column(
                            crossAxisAlignment: .start,
                            children: [
                              // Summary
                              if (!isTv && metadata.summary != null && metadata.summary!.isNotEmpty) ...[
                                Text(key: _overviewSectionKey, t.discover.overview, style: sectionTitleStyle),
                                const SizedBox(height: 12),
                                Focus(
                                  focusNode: _overviewFocusNode,
                                  onKeyEvent: _handleOverviewKeyEvent,
                                  child: ListenableBuilder(
                                    listenable: _overviewFocusNode,
                                    builder: (context, _) {
                                      final showFocus =
                                          _overviewFocusNode.hasFocus && InputModeTracker.isKeyboardMode(context);
                                      return AnimatedContainer(
                                        duration: const Duration(milliseconds: 150),
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          borderRadius: const BorderRadius.all(Radius.circular(8)),
                                          border: Border.all(
                                            color: showFocus
                                                ? theme.colorScheme.primary.withValues(alpha: 0.5)
                                                : Colors.transparent,
                                            width: 2,
                                          ),
                                        ),
                                        child: () {
                                          final summaryStyle = theme.textTheme.bodyLarge?.copyWith(height: 1.6);
                                          if (isTv) {
                                            return Text(metadata.summary!, style: summaryStyle);
                                          }
                                          return CollapsibleText(
                                            text: metadata.summary!,
                                            maxLines: isMobile ? 6 : 4,
                                            style: summaryStyle,
                                          );
                                        }(),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],

                              // Seasons / Episodes (for TV shows and seasons)
                              if (isShow && !_showEpisodesDirectly) ...[
                                // Season tabs + inline episodes
                                if (_isLoadingSeasons)
                                  _sectionLoading
                                else if (_seasonsLoadFailed)
                                  _sectionError(t.messages.seasonsLoadFailed, () => unawaited(_loadSeasons()))
                                else if (_seasons.isEmpty)
                                  _sectionEmpty(context, t.messages.noSeasonsFound)
                                else ...[
                                  Text(
                                    key: _seasonsSectionKey,
                                    t.libraries.groupings.episodes,
                                    style: sectionTitleStyle,
                                  ),
                                  const SizedBox(height: 12),
                                  _buildSeasonTabs(),
                                  const SizedBox(height: 16),
                                  if (_isLoadingSeasonEpisodes)
                                    _sectionLoading
                                  else if (_seasonEpisodesFirstPageError && _episodes.isEmpty)
                                    _sectionError(
                                      t.messages.episodesLoadFailed,
                                      () => unawaited(_fetchSeasonEpisodes(_selectedSeasonIndex)),
                                    )
                                  else if (_episodes.isNotEmpty)
                                    _buildEpisodesList()
                                  else
                                    _sectionEmpty(context, t.messages.noEpisodesFoundGeneral),
                                ],
                                const SizedBox(height: 24),
                              ] else if ((isShow && _showEpisodesDirectly) || metadata.isSeason) ...[
                                // Server says flatten — existing behavior unchanged
                                Text(key: _seasonsSectionKey, t.libraries.groupings.episodes, style: sectionTitleStyle),
                                const SizedBox(height: 12),
                                if (_isLoadingSeasons || _isLoadingEpisodes)
                                  _sectionLoading
                                else if (_allEpisodesPageError && _episodes.isEmpty)
                                  _sectionError(t.messages.episodesLoadFailed, () => unawaited(_fetchAllEpisodes()))
                                else if (_episodes.isNotEmpty)
                                  _buildEpisodesList()
                                else
                                  _sectionEmpty(context, t.messages.noEpisodesFoundGeneral),
                                const SizedBox(height: 24),
                              ],

                              // Cast
                              if (metadata.roles != null && metadata.roles!.isNotEmpty) ...[
                                Text(key: _castSectionKey, t.discover.cast, style: sectionTitleStyle),
                                const SizedBox(height: 12),
                                _buildCastSection(metadata),
                                const SizedBox(height: 24),
                              ],

                              // Trailers & Extras Section
                              if (!widget.isOffline && _extras != null && _extras!.isNotEmpty) ...[
                                Text(key: _extrasSectionKey, t.discover.extras, style: sectionTitleStyle),
                                const SizedBox(height: 12),
                                _buildExtrasSection(),
                                const SizedBox(height: 24),
                              ],

                              // Related Hubs (Collections, Similar, More From...)
                              for (int i = 0; i < _relatedHubs.length; i++) ...[
                                HubSection(
                                  key: _relatedHubKeys[i],
                                  hub: _relatedHubs[i],
                                  loadMoreItems: _relatedHubLoader(_relatedHubs[i]),
                                  icon: _getRelatedHubIcon(_relatedHubs[i]),
                                  inset: true,
                                  onVerticalNavigation: (isUp) => _handleRelatedHubNavigation(i, isUp),
                                ),
                                SizedBox(height: isTv ? 28 : 8),
                              ],

                              // Someone streaming this title right now, then
                              // "Watched by …" and the server statistics under
                              // it. All three are admin-only and all three
                              // arrive after the page, so each hides itself
                              // when empty.
                              NowWatchingLine(ratingKey: _metadata.id, serverId: serverIdOrNull(_metadata.serverId)),
                              if (_watchers?.watchers.isNotEmpty ?? false)
                                WatchedByRow(watchers: _watchers!.watchers, scope: _watchers!.scope),
                              if (_watchStats?.isNotEmpty ?? false) ...[
                                const SizedBox(height: 8),
                                WatchStatsRow(stats: _watchStats!),
                              ],
                              if ((_watchers?.watchers.isNotEmpty ?? false) || (_watchStats?.isNotEmpty ?? false))
                                const SizedBox(height: 24),

                              // Additional info — wrapped in Focus so DPAD DOWN from the
                              // last focusable section lands here and scrolls it into view.
                              if (_hasInfoRows)
                                Focus(
                                  focusNode: _infoRowsFocusNode,
                                  onKeyEvent: _handleInfoRowsKeyEvent,
                                  child: Column(
                                    key: _infoRowsSectionKey,
                                    crossAxisAlignment: .start,
                                    children: [
                                      if (metadata.studio != null) ...[
                                        _buildInfoRow(t.discover.studio, metadata.studio!),
                                        const SizedBox(height: 12),
                                      ],
                                      if (metadata.contentRating != null) ...[
                                        _buildInfoRow(t.discover.rating, formatContentRating(metadata.contentRating!)),
                                        const SizedBox(height: 12),
                                      ],
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      SliverPadding(padding: .only(bottom: MediaQuery.paddingOf(context).bottom)),
                    ],
                  ),
                  // Sticky top bar with fading background
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _scrollOffset,
                      builder: (context, offset, child) => IgnorePointer(
                        ignoring: offset < 50,
                        child: AnimatedOpacity(
                          opacity: (offset / 100).clamp(0.0, 1.0),
                          duration: const Duration(milliseconds: 150),
                          child: child!,
                        ),
                      ),
                      child: Container(
                        height: MediaQuery.paddingOf(context).top + 58,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            // Carries the back button over the hero artwork;
                            // in light mode the fade is white, so it needs to
                            // hold longer for a near-black glyph to read.
                            colors: [
                              theme.scaffoldBackgroundColor.withValues(
                                alpha: theme.brightness == Brightness.light ? 0.95 : 0.8,
                              ),
                              theme.scaffoldBackgroundColor.withValues(
                                alpha: theme.brightness == Brightness.light ? 0.75 : 0.5,
                              ),
                              theme.scaffoldBackgroundColor.withValues(alpha: 0),
                            ],
                            stops: const [0.0, 0.3, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Back button (always visible)
                  Positioned(
                    top: 0,
                    left: 0,
                    child: DesktopAppBarHelper.buildAdjustedLeading(
                      AppBarBackButton(
                        style: BackButtonStyle.circular,
                        onPressed: () => Navigator.pop(context, _watchStateChanged),
                      ),
                      context: context,
                    )!,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return content;
  }

  /// Frosted full-bleed backdrop behind the whole detail scroll. Off on the
  /// reduced-performance tier (a full-screen blur is expensive on old Apple TVs)
  /// and on TV, where the hero already fills the screen.
  bool _frostedBackdropEnabled(bool isTv) => !isTv && !DevicePerformance.isReduced;

  Widget _buildFrostedBackdrop(BuildContext context, MediaItem metadata) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final size = MediaQuery.sizeOf(context);
    final containerAspect = size.width / size.height;
    final artPaths = metadata.heroArtCandidates(containerAspectRatio: containerAspect);
    if (artPaths.isEmpty) return ColoredBox(color: bg);

    final client = _getArtworkMediaClient(context);
    final dpr = MediaImageHelper.effectiveDevicePixelRatio(context);
    final (_, memHeight) = MediaImageHelper.getMemCacheDimensions(
      displayWidth: (size.width * dpr).round(),
      displayHeight: (size.height * dpr).round(),
      imageType: ImageType.art,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: _buildHeroNetworkArtwork(
            context,
            client: client,
            artworkPaths: artPaths,
            mediaSize: size,
            dpr: dpr,
            memCacheHeight: memHeight,
          ),
        ),
        // Heavy scrim keeps body text readable over the busy art; it also masks
        // the seam where the hero's opaque gradient bottom meets this layer.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              // The whole detail body — theme-coloured text — scrolls over
              // this. In light mode the haze is white and only brightens the
              // blurred artwork, so it has to be much more opaque before that
              // near-black text is legible.
              colors: isLight
                  ? [bg.withValues(alpha: 0.90), bg.withValues(alpha: 0.97), bg]
                  : [bg.withValues(alpha: 0.72), bg.withValues(alpha: 0.9), bg],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroHeader(BuildContext context, MediaItem metadata, Size size, double headerHeight) {
    // Hero flight from the tapped poster: the backdrop grows out of the poster
    // rect on push. Tag is set only on pointer platforms (see MediaCard).
    Widget wrapHero(Widget backdrop) {
      final tag = widget.heroTag;
      return tag == null ? backdrop : Hero(tag: tag, child: backdrop);
    }

    final bgColor = Theme.of(context).scaffoldBackgroundColor;
    final isLight = tokens(context).isLight;
    const contentBottom = 16.0;

    return Stack(
      children: [
        // Background Art (fixed height, no parallax)
        SizedBox(
          height: headerHeight,
          width: double.infinity,
          child: wrapHero(
            Builder(
              builder: (context) {
                final containerAspect = size.width / headerHeight;
                final heroArtPaths = metadata.heroArtCandidates(containerAspectRatio: containerAspect);
                if (heroArtPaths.isEmpty) return const PlaceholderContainer();

                final localArtwork = _buildOfflineArtworkIfAvailable(
                  context,
                  artworkPaths: heroArtPaths,
                  fit: BoxFit.cover,
                  imageType: ImageType.art,
                  errorWidget: (context, url, error) => const PlaceholderContainer(),
                );
                if (localArtwork != null) return localArtwork;

                final client = _getArtworkMediaClient(context);
                final mqSize = MediaQuery.sizeOf(context);
                final dpr = MediaImageHelper.effectiveDevicePixelRatio(context);
                final (_, memHeight) = MediaImageHelper.getMemCacheDimensions(
                  displayWidth: (mqSize.width * dpr).round(),
                  displayHeight: (headerHeight * dpr).round(),
                  imageType: ImageType.art,
                );

                return blurArtwork(
                  _buildHeroNetworkArtwork(
                    context,
                    client: client,
                    artworkPaths: heroArtPaths,
                    mediaSize: mqSize,
                    dpr: dpr,
                    memCacheHeight: memHeight,
                  ),
                );
              },
            ),
          ),
        ),

        // Gradient overlay. Light paints its own behind the text below.
        if (!isLight)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: -1, // Extend 1px past to prevent subpixel gap
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    bgColor.withValues(alpha: detailHeaderScrimAlphas[1]),
                    bgColor.withValues(alpha: detailHeaderScrimAlphas[2]),
                  ],
                  stops: detailHeaderScrimStops,
                ),
              ),
            ),
          ),

        // Content at bottom
        Positioned(
          top: 0,
          bottom: contentBottom,
          left: 0,
          right: 0,
          // bottom: false — the hero is the top sliver, so the bottom safe-area
          // inset would otherwise push the action row far up off the hero edge.
          // Left/right stay enabled for the landscape notch.
          child: Align(
            alignment: Alignment.bottomCenter,
            child: CustomPaint(
              painter: isLight
                  ? DetailHeaderLightScrimPainter(
                      color: tokens(context).artworkScrim,
                      headerHeight: headerHeight,
                      bottomInset: contentBottom,
                    )
                  : null,
              child: SizedBox(
                width: double.infinity,
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _buildHeroHeaderContent(context, metadata),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroHeaderContent(BuildContext context, MediaItem metadata) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight <= 0 || constraints.maxWidth <= 0) return const SizedBox.shrink();

        final availableHeight = constraints.maxHeight.isFinite ? constraints.maxHeight : 264.0;
        const desiredLogoHeight = 120.0;
        const desiredLogoWidth = 400.0;
        const actionHeight = 48.0;
        final facts = <String>[
          if (metadata.year != null) '${metadata.year}',
          if (metadata case PlexMediaItem(:final editionTitle?)) editionTitle,
          if (metadata.contentRating != null) formatContentRating(metadata.contentRating!),
          if (metadata.durationMs != null) formatDurationTextual(metadata.durationMs!),
          ...buildMediaQualityLabels(metadata),
        ];
        final chips = <Widget>[
          // Amber "XX% match" derived from the rating.
          if (metadata.rating != null)
            Text(
              '${(metadata.rating! * 10).round()}% match',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          for (final fact in facts) _buildMetadataChip(fact),
          ..._buildRatingChips(metadata),
        ];
        // Genres render on their own line below the metadata chips.
        final genres = metadata.genres ?? const <String>[];
        final genreChips = [for (final genre in genres) _buildMetadataChip(genre)];

        final showActions = availableHeight >= actionHeight;
        final sourceLineHeight = showActions ? _unifiedSourceLineHeight(context) : 0.0;
        final remainingAfterActions = availableHeight - (showActions ? actionHeight : 0) - sourceLineHeight;
        // One or two whole rows of labels, as tall as the user's text makes them.
        const chipRunGap = 8.0;
        // A digit stands in for the score and rate labels, which are always there.
        final chipRowHeight = _metadataChipRowHeight(context, ['0', ...facts]);
        final twoChipRowsHeight = 2 * chipRowHeight + chipRunGap;
        final showChips = chips.isNotEmpty && remainingAfterActions >= chipRowHeight + 55;
        final chipHeight = showChips
            ? (remainingAfterActions >= twoChipRowsHeight + 96 ? twoChipRowsHeight : chipRowHeight)
            : 0.0;
        final chipActionGap = showChips && showActions ? (availableHeight < 180 ? 8.0 : 16.0) : 0.0;
        // Reserve a dedicated genre row, but only when the logo still keeps room
        // afterwards so the title isn't crowded out on short heroes.
        final genreRowHeight = _metadataChipRowHeight(context, genres);
        const genreGap = 8.0;
        final showGenres =
            showChips &&
            genreChips.isNotEmpty &&
            remainingAfterActions - chipHeight - chipActionGap - (genreRowHeight + genreGap) >= 52;
        final genreBlockHeight = showGenres ? genreRowHeight + genreGap : 0.0;
        final remainingForLogo = remainingAfterActions - chipHeight - chipActionGap - genreBlockHeight;
        final logoGap = remainingForLogo >= 52 && (showChips || showActions)
            ? (availableHeight < 180 ? 8.0 : 12.0)
            : 0.0;
        final logoHeight = (remainingForLogo - logoGap).clamp(0.0, desiredLogoHeight).toDouble();
        final showLogo = logoHeight >= 24;
        final effectiveLogoGap = showLogo ? logoGap : 0.0;
        final logoWidth = desiredLogoWidth.clamp(0.0, constraints.maxWidth).toDouble();
        final titleFontSize = (logoHeight * 0.38).clamp(24.0, 40.0).toDouble();
        final contentHeight =
            (showLogo ? logoHeight + effectiveLogoGap : 0.0) +
            chipHeight +
            genreBlockHeight +
            chipActionGap +
            (showActions ? actionHeight : 0.0) +
            sourceLineHeight;

        // As tall as its text, not as the header: the Light scrim is painted
        // behind this box and starts at its top.
        return ClipRect(
          clipper: DetailHeaderContentClip(availableHeight),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: contentHeight.clamp(0.0, availableHeight).toDouble()),
            child: Align(
              alignment: .bottomLeft,
              heightFactor: 1,
              child: Column(
                crossAxisAlignment: .start,
                mainAxisSize: .min,
                children: [
                  if (showLogo) ...[
                    _buildDetailLogoOrTitle(
                      context,
                      metadata,
                      width: logoWidth,
                      height: logoHeight,
                      titleBuilder: (context, title) => _buildDetailTitle(
                        context,
                        title,
                        fontSize: titleFontSize,
                        fontWeight: .bold,
                        shadowBlur: 8,
                        color: tokens(context).onArtwork,
                        shadowColor: _tvDetailTitleShadowColor(context),
                      ),
                    ),
                    if (effectiveLogoGap > 0) SizedBox(height: effectiveLogoGap),
                  ],
                  if (showChips)
                    ClipRect(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: chipHeight),
                        child: Align(
                          alignment: .bottomLeft,
                          heightFactor: 1,
                          child: Wrap(spacing: 8, runSpacing: chipRunGap, children: chips),
                        ),
                      ),
                    ),
                  if (showGenres) ...[
                    const SizedBox(height: genreGap),
                    ClipRect(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: genreRowHeight),
                        child: Align(
                          alignment: .bottomLeft,
                          heightFactor: 1,
                          child: Wrap(spacing: 8, runSpacing: chipRunGap, children: genreChips),
                        ),
                      ),
                    ),
                  ],
                  if (chipActionGap > 0) SizedBox(height: chipActionGap),
                  if (showActions) SizedBox(height: actionHeight, child: _buildActionButtons(metadata)),
                  if (showActions) _buildUnifiedSourceLine(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Get the primary trailer from the extras list.
  MediaItem? _getPrimaryTrailer() {
    if (_extras == null || _extras!.isEmpty) return null;

    // If there's a trailerKey (Plex `primaryExtraKey`), try to find that specific trailer
    final metadata = _fullMetadata ?? _metadata;
    if (metadata case PlexMediaItem(:final trailerKey?)) {
      // Extract rating key from trailerKey (e.g., "/library/metadata/52601" -> "52601")
      final primaryKey = trailerKey.split('/').last;
      try {
        return _extras!.firstWhere((extra) => extra.id == primaryKey);
      } catch (_) {
        // Primary key not found, fall through to find any trailer
      }
    }

    try {
      return _extras!.firstWhere(_isTrailerExtra);
    } catch (_) {
      // No trailer found, return null (button won't appear)
      return null;
    }
  }

  bool _isTrailerExtra(MediaItem extra) {
    if (extra case PlexMediaItem(:final subtype?)) {
      return subtype.toLowerCase() == 'trailer';
    }
    final raw = extra.raw;
    final extraType = raw?['ExtraType'] as String?;
    final type = raw?['Type'] as String?;
    return extraType?.toLowerCase() == 'trailer' || type?.toLowerCase() == 'trailer';
  }

  /// Build the cast section with locked focus pattern for D-pad navigation
  /// Uses same layout pattern as seasons/extras (ListView.builder + Padding(horizontal: 2))
  Widget _buildCastSection(MediaItem metadata) {
    return SettingValueBuilder<int>(
      pref: SettingsService.libraryDensity,
      builder: (context, libraryDensity, child) => _buildCastSectionContent(metadata),
    );
  }

  Widget _buildCastSectionContent(MediaItem metadata) {
    return CastSection(
      metadata: metadata,
      cardWidth: _getResponsiveCardWidth(),
      client: getServerBoundMediaClient(context),
      borrowedCast: _borrowedCast,
      focusNode: _castFocusNode,
      onKeyEvent: _handleCastKeyEvent,
      scrollController: _castScrollController,
      focusedIndex: _focusedCastIndex,
      onActorTap: _navigateToActorMedia,
    );
  }

  Widget _buildExtrasSection() {
    return SettingValueBuilder<int>(
      pref: SettingsService.libraryDensity,
      builder: (context, libraryDensity, child) => _buildExtrasSectionContent(),
    );
  }

  Widget _buildExtrasSectionContent() {
    return ExtrasSection(
      extras: _extras!,
      cardWidth: _getResponsiveCardWidth(),
      focusNode: _extrasFocusNode,
      onKeyEvent: _handleExtrasKeyEvent,
      scrollController: _extrasScrollController,
      focusedIndex: _focusedExtraIndex,
      cardKeyFor: (index) => _extraCardKeys.putIfAbsent(index, () => GlobalKey<MediaCardState>()),
      onExtraTap: (extra) => navigateToVideoPlayer(context, metadata: extra),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: .start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: TextStyle(fontWeight: .w600, color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        Expanded(child: Text(value, style: theme.textTheme.bodyLarge)),
      ],
    );
  }

  String _getPlayButtonLabel(MediaItem metadata) {
    // For TV shows - use compact S1E1 format
    if (metadata.isShow) {
      if (_deferredResume != null || _deferredResumeFailed) return t.common.play;
      if (_onDeckEpisode != null) {
        final episode = _onDeckEpisode!;

        // Use the same format for both play and resume
        // (icon will indicate the difference). An episode without a number
        // gets a plain "Play" instead of a made-up S1E0.
        return playEpisodeLabel(season: episode.parentIndex, episode: episode.index);
      } else {
        final seasonNum = defaultPlaybackSeason(_seasons)?.index ?? 1;
        return t.discover.playEpisode(season: seasonNum.toString(), episode: '1');
      }
    }

    // For movies or episodes - NO TEXT, just icon
    return '';
  }

  IconData _getPlayButtonIcon(MediaItem metadata) {
    if (_playResumes(metadata)) return Symbols.resume_rounded;

    return Symbols.play_arrow_rounded; // Default play icon
  }
}
