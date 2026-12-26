/// The context menu of hoofdstuk 23 on a unified TV card: the actions and the
/// dispatch to the services that already implement each write.
///
/// This is the wiring, not the rules. What may be offered and where a write
/// lands is [resolveUnifiedActionTarget]; what a write *does* is
/// `WatchActions` / `WatchlistUiActions` / the rating sheet, unchanged. Keeping
/// those two apart is what stops the menu from acquiring a second, slightly
/// different copy of either.
///
/// **Why the menu never routes itself.** A write ends in a value and a
/// message: a user who marks something watched from a row expects to still be
/// on that row afterwards, so a [UnifiedGroupAction] never pushes, and the
/// overlay sheet's `restoreLauncherFocus` hands focus back to the tile that
/// opened it.
///
/// Hoofdstuk 23's four navigation actions ([UnifiedNavigationAction] —
/// Afspelen/Hervatten, Vanaf het begin, Meer info, Bron wijzigen) are the one
/// exception, and they still keep the rule in spirit: this file only asks for
/// one via the caller-supplied `onNavigate`, the same
/// `activateUnifiedMediaGroup`/`showUnifiedSourcePicker` call a card press or
/// the detail page's own "[ Wijzigen ]" already makes. The menu decides *that*
/// a route should open and *which* of the four; the surface that opened the
/// menu is the one that actually holds the environment a route needs.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../i18n/strings.g.dart';
import '../../media/ids.dart';
import '../../media/media_item.dart';
import '../../media/unified/source_availability.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_source.dart';
import 'package:provider/provider.dart';

import '../../providers/continue_watching_hidden_provider.dart';
import '../../providers/offline_watch_provider.dart';
import '../../providers/watchlist_provider.dart';
import '../../providers/watchlist_store.dart';
import '../../services/rating_actions.dart';
import '../../services/unified_action_outcome.dart';
import '../../services/watch_actions.dart';
import '../../services/watchlist_ui_actions.dart';
import '../../utils/app_logger.dart';
import '../../utils/continue_watching_removal.dart';
import '../../utils/formatters.dart';
import '../../utils/layout_constants.dart';
import '../../utils/provider_extensions.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/overlay_sheet_geometry.dart';
import '../../widgets/rating_bottom_sheet.dart';
import '../../widgets/tv/tv_catalog_sort_panel.dart';
import '../../widgets/tv/tv_panel_primitives.dart';
import '../../widgets/tv/tv_media_source_picker.dart';
import '../../widgets/tv/tv_unified_layout.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/snackbar_helper.dart';
import '../../utils/watch_state_notifier.dart';
import 'tv_unified_context_actions.dart';

/// Opens the context menu for [group].
///
/// [availabilityFor] is the same live reader the activation environment uses;
/// a menu can sit open across a server health change, so availability is never
/// read off the stamped [UnifiedMediaSource.availability].
///
/// [isInContinueWatching] gates the one action whose availability is about
/// *where the card is* rather than what the title is: hoofdstuk 13.4's remove
/// only means something on a Continue Watching row.
///
/// [onChanged] fires after a write that actually landed, so the surface can
/// refresh the group. It does not fire on cancel.
/// A screen-level entry the menu offers under a separator, below every action
/// that is about the card itself.
///
/// One caller has one: Home, whose menu carries "Home aanpassen" as ROW1's
/// short way in (DEC-100 (3), mockup 32 A1b). It is deliberately not a
/// [UnifiedGroupAction] — that enum is the set of things you can do *to a
/// title*, it is shared with the catalogue and the watchlist, and a Home-only
/// entry in it would have to be filtered out again at every other call site.
typedef TvContextMenuExtraAction = ({String label, VoidCallback onSelected});

/// PB-5's order, exactly as hoofdstuk 23 names it: Afspelen of Hervatten,
/// Afspelen vanaf het begin, Meer info, Bron wijzigen. "Bron wijzigen" only
/// earns its row with more than one membership to choose between — the same
/// gate [UnifiedMediaRouteContext.hasAlternativeSources] applies on the detail
/// page, read here at group level since there is no open route yet to ask.
List<UnifiedNavigationAction> _availableNavigationActions(UnifiedMediaGroup group) => [
  UnifiedNavigationAction.playOrResume,
  UnifiedNavigationAction.playFromBeginning,
  UnifiedNavigationAction.moreInfo,
  if (group.sources.length > 1) UnifiedNavigationAction.changeSource,
];

Future<void> showTvUnifiedContextMenu(
  BuildContext context, {
  required UnifiedMediaGroup group,
  required SourceAvailability Function(UnifiedMediaSource source) availabilityFor,
  required Future<void> Function(UnifiedNavigationAction action) onNavigate,
  bool isInContinueWatching = false,
  bool isOffline = false,
  VoidCallback? onChanged,
  TvContextMenuExtraAction? extraAction,
  Widget? artwork,
}) async {
  final representative = group.representativeSource.item;
  final actions = availableUnifiedGroupActions(
    group: group,
    isInContinueWatching: isInContinueWatching,
    isOffline: isOffline,
    watchlist: unifiedWatchlistState(
      store: context.read<WatchlistStore?>(),
      provider: context.read<WatchlistProvider?>(),
      item: representative,
    ),
  );
  final navigationActions = _availableNavigationActions(group);
  final hasResumeProgress = group.watchState.hasActiveProgress;
  final removal = actions.contains(UnifiedGroupAction.removeFromContinueWatching)
      ? continueWatchingRemovalPresentationFor(context, group, availabilityFor)
      : null;

  // CTX2. `hasActiveProgress` bepaalt het woord op de rij: hij komt uit
  // `group.watchState`, een selectie die onafhankelijk is van
  // `group.representativeSource` (`selectRepresentativeWatchState` tegenover
  // `selectRepresentativeSource`), dus de twee kunnen op een meerbronnengroep
  // naar een andere bron wijzen. `resumeRemaining` wordt daarom hier één keer
  // berekend en aan zowel de rij als de kop (metaLine, CTX1) doorgegeven, in
  // plaats van dat elk hem apart uit `group.representativeSource.item` leest:
  // dat zou tijd kunnen tonen op een rij die "Afspelen" zegt, of een getal dat
  // niet bij de bron hoort waarvan `hasActiveProgress` afkomt.
  final resumeItem = group.representativeSource.item;
  final resumeRemaining = hasResumeProgress
      ? formatRemainingTime(resumeItem.durationMs, resumeItem.viewOffsetMs)
      : null;

  // Run *after* the sheet is gone rather than from inside it: the extra entry
  // (and now a navigation action) opens another panel or pushes a route, and
  // doing that from the builder context of the sheet still closing puts two
  // panels on screen for a frame and leaves the focus restore pointing at a
  // dead node.
  var extraChosen = false;
  UnifiedNavigationAction? navigationChosen;
  final chosen = await OverlaySheetController.showAdaptive<UnifiedGroupAction>(
    context,
    presentation: OverlaySheetPresentation.panel,
    restoreLauncherFocus: true,
    builder: (sheetContext) => _ActionMenuPanel(
      title: representative.displayTitle,
      year: representative.year,
      artwork: artwork,
      metaLine: unifiedContextMenuMetaLine(group, resumeRemaining: resumeRemaining),
      resumeRemaining: resumeRemaining,
      navigationActions: navigationActions,
      navigationLabel: (action) => labelForUnifiedNavigationAction(action, hasResumeProgress: hasResumeProgress),
      actions: actions,
      removal: removal,
      extraActionLabel: extraAction?.label,
      onChooseExtra: () {
        extraChosen = true;
        OverlaySheetController.closeAdaptive(sheetContext, null);
      },
      onChooseNavigation: (action) {
        navigationChosen = action;
        OverlaySheetController.closeAdaptive(sheetContext, null);
      },
      onChoose: (action) => OverlaySheetController.closeAdaptive(sheetContext, action),
      onClose: () => OverlaySheetController.closeAdaptive(sheetContext, null),
    ),
  );

  if (navigationChosen != null) {
    if (context.mounted) await onNavigate(navigationChosen!);
    return;
  }
  if (extraChosen) {
    // Same guard as the line below, and for the same reason: this runs after an
    // await, and the extra entry opens another panel off this context. The
    // asymmetry was ROW1n.
    if (context.mounted) extraAction!.onSelected();
    return;
  }
  if (chosen == null || !context.mounted) return;
  await runUnifiedGroupAction(
    context,
    action: chosen,
    group: group,
    availabilityFor: availabilityFor,
    onChanged: onChanged,
  );
}

/// What the kijklijst can do with this title right now.
///
/// Three states rather than a bool, because "not on the list" and "cannot be
/// put on any list" lead to different menus: the first offers Toevoegen, the
/// second offers nothing at all. `WatchlistUiActions.canOffer` already draws
/// that line — a title needs a source that will take it, and a removal needs
/// the entry its memberships hang off.
enum UnifiedWatchlistState { unsupported, notOnList, onList }

/// Reads [UnifiedWatchlistState] off the two providers that own it, so
/// [availableUnifiedGroupActions] can stay a pure function of its inputs.
UnifiedWatchlistState unifiedWatchlistState({
  required WatchlistStore? store,
  required WatchlistProvider? provider,
  required MediaItem item,
}) {
  final onList = WatchlistUiActions.isOnList(store: store, provider: provider, item: item);
  if (!WatchlistUiActions.canOffer(provider: provider, item: item, onList: onList)) {
    return UnifiedWatchlistState.unsupported;
  }
  return onList ? UnifiedWatchlistState.onList : UnifiedWatchlistState.notOnList;
}

/// Which of [UnifiedGroupAction] this card may offer at all.
///
/// Availability *of a source* is not consulted here — that is
/// [resolveUnifiedActionTarget]'s job, and an action that is meaningful but
/// currently unreachable should say so when picked rather than vanish from the
/// menu, so a user is not left wondering where it went.
///
/// Watched and unwatched are mutually exclusive on the group's representative
/// watch state: offering both would make the menu a toggle the user has to read
/// twice.
List<UnifiedGroupAction> availableUnifiedGroupActions({
  required UnifiedMediaGroup group,
  required bool isInContinueWatching,
  required bool isOffline,
  UnifiedWatchlistState watchlist = UnifiedWatchlistState.unsupported,
}) {
  return [
    if (group.watchState.isWatched) UnifiedGroupAction.markUnwatched else UnifiedGroupAction.markWatched,
    // DEC-020: a watchlist mutation is refused offline rather than queued,
    // because a deferred write has no merge rule against what the same account
    // did on plex.tv-web in the meantime. So the action disappears offline
    // instead of failing on press.
    if (!isOffline)
      switch (watchlist) {
        UnifiedWatchlistState.onList => UnifiedGroupAction.removeFromWatchlist,
        UnifiedWatchlistState.notOnList => UnifiedGroupAction.addToWatchlist,
        UnifiedWatchlistState.unsupported => null,
      },
    // A rating is written to a server, so offline it has nowhere to go.
    if (!isOffline) UnifiedGroupAction.rate,
    if (isInContinueWatching) UnifiedGroupAction.removeFromContinueWatching,
  ].nonNulls.toList();
}

/// Carries out [action] on every membership the contract targets.
///
/// Split out from [showTvUnifiedContextMenu] so a test can drive an action
/// without opening the menu, and so the "which target" and "do it" halves stay
/// separately readable. Nothing here asks the user where a write should land:
/// since DEC-075 no action owes that question.
Future<void> runUnifiedGroupAction(
  BuildContext context, {
  required UnifiedGroupAction action,
  required UnifiedMediaGroup group,
  required SourceAvailability Function(UnifiedMediaSource source) availabilityFor,
  VoidCallback? onChanged,
}) async {
  final target = resolveUnifiedActionTarget(action: action, group: group, availabilityFor: availabilityFor);

  switch (target) {
    case ActionUnavailable(:final blocker):
      showAppSnackBar(context, switch (blocker) {
        UnifiedActionBlocker.noUsableSource => t.tvContextMenu.noUsableSource,
        // The same wording the source picker uses for the same condition,
        // rather than a second phrasing of it (hoofdstuk 14.7).
        UnifiedActionBlocker.signInRequired => t.sourcePicker.signInRequired,
      });

    case ApplyActionToAllSources(:final sources, :final deferredSources, :final unreachableSources):
      await _applyToSources(
        context,
        action: action,
        group: group,
        sources: sources,
        deferredSources: deferredSources,
        unreachableSources: unreachableSources,
        onChanged: onChanged,
      );
  }
}

/// The label and scope of the Verder kijken removal row for [group], from
/// what each of its sources can actually do (mockup 38 E, DEC-144 fase 3).
///
/// A source with no bound client is judged by its backend
/// ([backendRemovesFromContinueWatching]), so a cold start does not promise a
/// Jellyfin source a server-side removal it will never get.
ContinueWatchingRemovalPresentation continueWatchingRemovalPresentationFor(
  BuildContext context,
  UnifiedMediaGroup group,
  SourceAvailability Function(UnifiedMediaSource source) availabilityFor,
) => continueWatchingRemovalPresentation([
  for (final source in group.sources)
    (
      serverName: source.item.serverName,
      removesOnServer: _removesOnServer(context, source),
      reachable: availabilityFor(source) == SourceAvailability.online,
    ),
]);

bool _removesOnServer(BuildContext context, UnifiedMediaSource source) =>
    context.tryGetMediaClientForServer(source.serverId)?.capabilities.continueWatchingRemoval ??
    backendRemovesFromContinueWatching(source.item.backend);

String labelForUnifiedGroupAction(UnifiedGroupAction action) => switch (action) {
  UnifiedGroupAction.markWatched => t.mediaMenu.markAsWatched,
  UnifiedGroupAction.markUnwatched => t.mediaMenu.markAsUnwatched,
  UnifiedGroupAction.addToWatchlist => t.watchlist.add,
  UnifiedGroupAction.removeFromWatchlist => t.watchlist.remove,
  UnifiedGroupAction.rate => t.mediaMenu.rate,
  UnifiedGroupAction.removeFromContinueWatching => t.mediaMenu.removeFromContinueWatching,
};

/// Het icoon bij [labelForUnifiedGroupAction], gedeeld door de TV- en de
/// mobiele variant van hetzelfde menu.
///
/// Stond in `mobile_unified_context_menu.dart` en verhuisde hierheen toen de
/// TV-variant hem ook nodig had (CTX3). Naast het label, want een actie die
/// hier een regel krijgt en daar niet levert een menu op waarin één rij geen
/// icoon heeft.
IconData iconForUnifiedGroupAction(UnifiedGroupAction action) => switch (action) {
  UnifiedGroupAction.markWatched => Symbols.check_circle_outline_rounded,
  UnifiedGroupAction.markUnwatched => Symbols.remove_circle_outline_rounded,
  UnifiedGroupAction.addToWatchlist => Symbols.bookmark_add_rounded,
  UnifiedGroupAction.removeFromWatchlist => Symbols.bookmark_remove_rounded,
  UnifiedGroupAction.rate => Symbols.star_rounded,
  UnifiedGroupAction.removeFromContinueWatching => Symbols.close_rounded,
};

/// Het icoon bij [labelForUnifiedNavigationAction].
///
/// Hervatten en Afspelen delen er een: het is dezelfde actie met een ander
/// startpunt, en `replay` naast `play_arrow` zou suggereren dat Hervatten
/// opnieuw begint, wat juist is wat "Afspelen vanaf het begin" doet.
IconData iconForUnifiedNavigationAction(UnifiedNavigationAction action) => switch (action) {
  UnifiedNavigationAction.playOrResume => Symbols.play_arrow_rounded,
  UnifiedNavigationAction.playFromBeginning => Symbols.replay_rounded,
  UnifiedNavigationAction.moreInfo => Symbols.info_rounded,
  UnifiedNavigationAction.changeSource => Symbols.swap_horiz_rounded,
};

/// [hasResumeProgress] picks "Afspelen" or "Hervatten" for
/// [UnifiedNavigationAction.playOrResume] — the same rule the TV Home hero
/// pill uses (`resumeFractionFor`/`UnifiedWatchState.hasActiveProgress`), so
/// the word on the menu row never disagrees with the word on the pill for the
/// same title.
String labelForUnifiedNavigationAction(UnifiedNavigationAction action, {required bool hasResumeProgress}) =>
    switch (action) {
      UnifiedNavigationAction.playOrResume => hasResumeProgress ? t.common.resume : t.common.play,
      UnifiedNavigationAction.playFromBeginning => t.mediaMenu.playFromBeginning,
      UnifiedNavigationAction.moreInfo => t.tvContextMenu.moreInfo,
      UnifiedNavigationAction.changeSource => t.tvContextMenu.changeSource,
    };

/// Mockup 12's stille regel onder de titel: genre, duur, bronnen, kijktijd.
///
/// Elk deel komt uit de helper die de rest van de app er al voor gebruikt, en
/// een deel zonder waarde verdwijnt in plaats van leeg mee te doen. Eén genre,
/// niet de hele lijst: de kop is twee regels breed naast een poster van 74
/// logische pixels, en een film met zes genres zou de duur en het
/// bronnenaantal eruit duwen.
///
/// [resumeRemaining] is de al berekende waarde die de hervat-rij ook krijgt
/// (CTX2), niet een eigen herberekening: `group.watchState.hasActiveProgress`
/// en `group.representativeSource` zijn twee onafhankelijke selecties
/// (`selectRepresentativeWatchState` tegenover `selectRepresentativeSource`,
/// zie `grouping_service.dart`), dus een tweede berekening hier zou op een
/// meerbronnengroep een ander getal kunnen geven dan de rij toont, of tijd
/// tonen terwijl de rij nog "Afspelen" zegt. Dezelfde waarde doorgeven maakt
/// dat structureel onmogelijk in plaats van toevallig gelijk.
///
/// Geeft nooit null: een groep zonder bron bestaat niet, dus het
/// bronnenaantal is er altijd. Het retourtype is toch nullable zodat een
/// latere wijziging aan die aanname niet stilzwijgend een lege regel tekent.
String? unifiedContextMenuMetaLine(UnifiedMediaGroup group, {String? resumeRemaining}) {
  final item = group.representativeSource.item;
  final genres = item.genres;
  final parts = <String>[
    if (genres != null && genres.isNotEmpty) genres.first,
    if (item.durationMs != null && item.durationMs! > 0) formatDurationTextual(item.durationMs!),
    formatSourceCount(group.sources.length),
    ?resumeRemaining,
  ];
  return parts.isEmpty ? null : toBulletedString(parts);
}

/// Runs [action] against every source in [sources] and reports honestly.
///
/// Sequential rather than concurrent: these are writes to several servers, and
/// a partial result has to be able to say *which* ones landed. It also keeps
/// the tracker and watch-state events in a defined order rather than
/// interleaved.
///
/// A partial failure is reported, never swallowed and never rolled back —
/// hoofdstuk 13.4 point 5 and 13.5's "mislukte subset" both ask for one clear
/// message rather than a rollback that pretends nothing happened.
///
/// **The denominator is the intent, not the reachable subset.** [sources] is
/// what can be written to now; [deferredSources] is what the contract targets
/// and holds for a reconnect, and [unreachableSources] is what it targets and
/// cannot hold. Exactly one of the two latter lists is ever non-empty, and the
/// tally counts all three. Saying "klaar op alle 2" while a third membership
/// was never touched is the exact sentence hoofdstuk 13.4 point 5 exists to
/// forbid.
///
/// **The retry promise is only made when a retry exists.** For an action with
/// [UnifiedGroupAction.queuesUnreachableMemberships] every deferred membership
/// — and every write that failed for a retryable reason — is put on the offline
/// queue, so "de rest wordt opnieuw geprobeerd" names a row that really is
/// waiting. For every other action nothing is queued, and the message says so
/// by leaving that clause out rather than promising a retry nothing performs.
/// A failure a reconnect cannot fix (an auth rejection, a backend without the
/// endpoint at all) is never queued either way.
Future<void> _applyToSources(
  BuildContext context, {
  required UnifiedGroupAction action,
  required UnifiedMediaGroup group,
  required List<UnifiedMediaSource> sources,
  List<UnifiedMediaSource> deferredSources = const [],
  List<UnifiedMediaSource> unreachableSources = const [],
  VoidCallback? onChanged,
}) async {
  // Read before the first write. The queue is what makes the partial message
  // true, so it must survive the surface being torn down halfway through a
  // fan-out — holding the provider itself rather than reaching back through a
  // BuildContext after several awaits is what guarantees that.
  final offlineWatch = action.queuesUnreachableMemberships ? context.read<OfflineWatchProvider?>() : null;

  // The logical watchlist actions are not per-source at all: DEC-020 gives the
  // entry a list of memberships and `WatchlistUiActions` already writes to all
  // of them, so fanning out here would write the same list N times.
  if (action == UnifiedGroupAction.addToWatchlist || action == UnifiedGroupAction.removeFromWatchlist) {
    await WatchlistUiActions.toggle(context, group.representativeSource.item);
    onChanged?.call();
    return;
  }

  if (action == UnifiedGroupAction.rate) {
    await _rateEveryMembership(context, sources: sources, unreachableSources: unreachableSources, onChanged: onChanged);
    return;
  }

  final total = sources.length + deferredSources.length + unreachableSources.length;

  // DEC-144 fase 3. A membership that cannot remove server-side has nothing to
  // wait for: queueing it would only replay an unsupported call on reconnect.
  // It is hidden on this device instead, now, and counts as done. That holds
  // for one that is offline and for one whose server refused the sign-in
  // alike: the scope line promised "alleen hier" for both. Worked out before
  // the first await, like the queue provider above.
  final hidden = context.read<ContinueWatchingHiddenProvider?>();
  final isRemoval = action == UnifiedGroupAction.removeFromContinueWatching;
  final localOnlyKeys = isRemoval
      ? {
          for (final source in [...sources, ...deferredSources, ...unreachableSources])
            if (!_removesOnServer(context, source)) source.sourceKey,
        }
      : const <String>{};
  final hideOnDevice = hidden == null
      ? const <UnifiedMediaSource>[]
      : [
          for (final source in [...deferredSources, ...unreachableSources])
            if (localOnlyKeys.contains(source.sourceKey)) source,
        ];
  final toQueue = action.queuesUnreachableMemberships
      ? [
          for (final source in deferredSources)
            if (!localOnlyKeys.contains(source.sourceKey)) source,
        ]
      : <UnifiedMediaSource>[];

  final isMark = action == UnifiedGroupAction.markWatched || action == UnifiedGroupAction.markUnwatched;
  final watched = action == UnifiedGroupAction.markWatched;
  final copies = WatchCopyWriter.of(context);
  // The mark lands on a server of the viewer's own. Only a card that has nothing
  // else gets it on someone else's: there it is what the viewer chose.
  final anyOwn = isMark && [...sources, ...toQueue].any(copies.isOwn);
  final reachable = anyOwn ? sources.where(copies.isOwn).toList() : sources;
  // One mark is one viewing: the first membership it lands on reports it, the
  // others only get the server write (DEC-205 "Eén titel over servers heen").
  UnifiedMediaSource? reported;
  var done = 0;
  var queuedCopies = 0;
  var leftAlone = sources.length - reachable.length;
  for (final source in reachable) {
    if (!context.mounted) return;
    try {
      final origin = reported;
      if (isMark && origin != null) {
        switch (await copies.writeFor(origin, source, watched: watched)) {
          case WatchCopyOutcome.written:
            done++;
          case WatchCopyOutcome.held:
            queuedCopies++;
          case WatchCopyOutcome.leftAlone:
            leftAlone++;
          case WatchCopyOutcome.skipped:
            break;
        }
        continue;
      }
      await _applyToOneSource(
        context,
        action: action,
        item: source.item,
        memberships: {
          for (final member in [...sources, ...deferredSources, ...unreachableSources]) member.sourceKey,
        },
        copies: copies,
      );
      reported = source;
      done++;
    } catch (e, st) {
      appLogger.w('Unified context action ${action.name} failed on ${source.sourceKey}', error: e, stackTrace: st);
      // A write that failed on a server that *was* online is still a write
      // the contract wanted; if the reason is one a reconnect fixes, it joins
      // the queue instead of being reported and forgotten. A local hide that
      // failed is not such a write: there is no server to retry it against.
      if (action.queuesUnreachableMemberships &&
          copies.keepsFailedWrite(source, e) &&
          !localOnlyKeys.contains(source.sourceKey)) {
        toQueue.add(source);
      }
    }
  }

  for (final source in hideOnDevice) {
    try {
      await hidden!.hide(source.item);
      WatchStateNotifier().notifyRemovedFromContinueWatching(item: source.item);
      done++;
    } catch (e, st) {
      appLogger.w('Could not hide ${source.sourceKey} from Continue Watching', error: e, stackTrace: st);
    }
  }

  // After the fan-out: a write that failed above joined the list.
  final held = anyOwn ? toQueue.where(copies.isOwn).toList() : toQueue;
  final deferred = await _queueDeferred(offlineWatch, action, held, reported: reported, copies: copies);
  final queued = queuedCopies + deferred.queued;
  leftAlone += toQueue.length - held.length + deferred.leftAlone;

  if (!context.mounted) return;
  if (done > 0 || queued > 0) onChanged?.call();

  // A cut or a server the mark is not for is no failure to report.
  final message = unifiedActionOutcomeMessage(done: done, total: total - leftAlone, queued: queued);
  if (message != null) showAppSnackBar(context, message);
}

/// Opens the rating sheet bound to one membership, and writes whatever the
/// user settles on to all the others (hoofdstuk 13.8, DEC-075).
///
/// **Which membership the sheet binds to is not a write-scope choice.** The
/// write goes everywhere regardless; what the binding decides is which control
/// the sheet draws, stars or a like/dislike pair, and which server's name sits
/// under "Opgeslagen". So it prefers a source whose backend keeps a number:
/// binding to a Jellyfin membership when a Plex one exists would make the whole
/// title un-numerically-ratable, and worse, a like written back over a 7 lands
/// on Plex as a 10.
///
/// **The report comes once, after the sheet is closed, and only when something
/// missed.** Not per debounce tick, which would fire over a sheet the user is
/// still dragging, and not on success, because the sheet's own row already says
/// "Opgeslagen" and the point of the feature is not having to think about
/// servers at all.
Future<void> _rateEveryMembership(
  BuildContext context, {
  required List<UnifiedMediaSource> sources,
  required List<UnifiedMediaSource> unreachableSources,
  VoidCallback? onChanged,
}) async {
  if (sources.isEmpty) {
    showAppSnackBar(context, t.tvContextMenu.noUsableSource);
    return;
  }

  final origin = _ratingOrigin(context, sources);
  final client = context.tryGetMediaClientForServer(origin.serverId);
  if (client == null) {
    showAppSnackBar(context, t.tvContextMenu.noUsableSource);
    return;
  }

  // Built before the sheet opens, because it has to outlive it: the sheet
  // flushes a pending rating from `dispose()`, so the last write of an
  // interaction happens after this route is already popping.
  final mirror = RatingMirror.fromSources(
    context,
    sources: sources,
    originSourceKey: origin.sourceKey,
    additionalUnreachable: unreachableSources.length,
  );

  await OverlaySheetController.showAdaptive(
    context,
    showDragHandle: true,
    builder: (sheetContext) => RatingBottomSheet(
      item: origin.item,
      serverClient: client,
      onServerRatingChanged: (_) => onChanged?.call(),
      onServerRatingWritten: mirror.write,
    ),
  );

  await mirror.settled;
  if (!context.mounted) return;
  final message = unifiedActionOutcomeMessage(done: mirror.doneCount, total: mirror.intendedTargetCount, queued: 0);
  if (mirror.doneCount < mirror.intendedTargetCount && message != null) showAppSnackBar(context, message);
}

/// The membership the rating sheet binds to: the best-ranked one whose backend
/// stores a number, else simply the best-ranked one.
///
/// [sources] is already in hoofdstuk 4.7 order with no preferred-source tier,
/// so "first" here is completeness, never a remembered playback choice.
UnifiedMediaSource _ratingOrigin(BuildContext context, List<UnifiedMediaSource> sources) {
  for (final source in sources) {
    if (context.tryGetMediaClientForServer(source.serverId)?.capabilities.numericUserRating ?? false) return source;
  }
  return sources.first;
}

/// Puts every membership in [sources] on the offline queue, and returns how
/// many entries actually landed.
///
/// The count matters: it is what decides whether the user is told the rest
/// will be retried. A queue write that itself fails leaves nothing waiting,
/// and the message has to fall back to the plain tally rather than describe a
/// row that does not exist.
/// Holds the memberships this write could not reach, so the reconnect sync
/// performs them (hoofdstuk 13.4 point 4, and 13.5 since DEC-071).
///
/// Which queue row is written depends on the action, because the rows are not
/// interchangeable: a held Continue Watching removal is also the local
/// suppression that takes the card off the shelf now, while a held
/// watched/unwatched row is the watch state itself, which is why it goes
/// through the same [OfflineWatchProvider] entry points offline mode uses.
Future<({int queued, int leftAlone})> _queueDeferred(
  OfflineWatchProvider? offlineWatch,
  UnifiedGroupAction action,
  List<UnifiedMediaSource> sources, {
  required UnifiedMediaSource? reported,
  required WatchCopyWriter copies,
}) async {
  if (offlineWatch == null || sources.isEmpty) return (queued: 0, leftAlone: 0);

  // Nothing landed yet: the first held row carries the report, the rest are
  // copies of it.
  var origin = reported;
  var queued = 0;
  var leftAlone = 0;
  for (final source in sources) {
    final serverId = source.item.serverId;
    try {
      switch (action) {
        case UnifiedGroupAction.removeFromContinueWatching:
          await offlineWatch.queueRemoveFromContinueWatching(source.item);
        case UnifiedGroupAction.markWatched || UnifiedGroupAction.markUnwatched:
          if (serverId == null || serverId.isEmpty) continue;
          final watched = action == UnifiedGroupAction.markWatched;
          final from = origin;
          if (from != null) {
            final outcome = await copies.writeFor(from, source, watched: watched);
            if (outcome == WatchCopyOutcome.leftAlone) leftAlone++;
            if (outcome != WatchCopyOutcome.held && outcome != WatchCopyOutcome.written) continue;
          } else if (watched) {
            await offlineWatch.markAsWatched(serverId: ServerId(serverId), itemId: source.item.id);
          } else {
            await offlineWatch.markAsUnwatched(serverId: ServerId(serverId), itemId: source.item.id);
          }
          origin = source;
        case UnifiedGroupAction.addToWatchlist:
        case UnifiedGroupAction.removeFromWatchlist:
        case UnifiedGroupAction.rate:
          // Not deferrable: `queuesUnreachableMemberships` is false for these,
          // so they never reach this function.
          continue;
      }
      queued++;
    } catch (e, st) {
      appLogger.w('Could not queue ${action.name} for ${source.sourceKey}', error: e, stackTrace: st);
    }
  }
  return (queued: queued, leftAlone: leftAlone);
}

Future<void> _applyToOneSource(
  BuildContext context, {
  required UnifiedGroupAction action,
  required MediaItem item,
  required Set<String> memberships,
  required WatchCopyWriter copies,
}) async {
  switch (action) {
    // This fan-out reaches the memberships; a card can have more copies than
    // those, and the mark looks them up.
    case UnifiedGroupAction.markWatched:
      await WatchActions.setWatched(context, item, watched: true, reachedElsewhere: memberships, copies: copies);
    case UnifiedGroupAction.markUnwatched:
      await WatchActions.setWatched(context, item, watched: false, reachedElsewhere: memberships, copies: copies);
    case UnifiedGroupAction.removeFromContinueWatching:
      await WatchActions.removeFromContinueWatching(context, item);
    case UnifiedGroupAction.addToWatchlist || UnifiedGroupAction.removeFromWatchlist || UnifiedGroupAction.rate:
      // Handled wholesale in [_applyToSources]; unreachable.
      throw StateError('${action.name} is not a per-source write');
  }
}

/// The menu panel: one column of actions, nothing else.
///
/// No artwork and no metadata header beyond the title. The user is looking at
/// the card that opened this and does not need it described back to them; what
/// they need is the shortest path from "I pressed the menu button" to the verb
/// they wanted.
class _ActionMenuPanel extends StatelessWidget {
  const _ActionMenuPanel({
    required this.title,
    required this.year,
    required this.artwork,
    required this.metaLine,
    required this.resumeRemaining,
    required this.navigationActions,
    required this.navigationLabel,
    required this.actions,
    this.removal,
    required this.onChoose,
    required this.onChooseNavigation,
    required this.onClose,
    this.extraActionLabel,
    this.onChooseExtra,
  });

  final String title;
  final int? year;
  final Widget? artwork;

  /// CTX1. Door de aanroeper berekend en niet hier, om dezelfde reden als
  /// `navigationLabel`: dit paneel krijgt platte waarden en kent de
  /// [UnifiedMediaGroup] niet.
  final String? metaLine;

  /// CTX2. Alleen gevuld wanneer er werkelijk iets te hervatten valt, en dan
  /// alleen op de rij die "Hervatten" heet. Net als [metaLine] berekend door de
  /// aanroeper: dit paneel kent de groep niet.
  final String? resumeRemaining;
  final List<UnifiedNavigationAction> navigationActions;
  final String Function(UnifiedNavigationAction) navigationLabel;
  final List<UnifiedGroupAction> actions;

  /// What the Verder kijken removal row says and how far it reaches; null
  /// when the menu has no such row.
  final ContinueWatchingRemovalPresentation? removal;
  final ValueChanged<UnifiedGroupAction> onChoose;
  final ValueChanged<UnifiedNavigationAction> onChooseNavigation;
  final VoidCallback onClose;

  /// See [TvContextMenuExtraAction]. Drawn under a rule, so it reads as being
  /// about the screen rather than about the title in the heading.
  final String? extraActionLabel;
  final VoidCallback? onChooseExtra;

  /// The trailing row ("Beheren" in the catalogue, "Home aanpassen" on Home),
  /// numbered after the others so a scenario can walk the remote onto it.
  Widget _extraRow(int index, String label, Widget row) => Builder(
    builder: (rowContext) => AutomationNode(
      id: AutomationIds.sheetContextMenuItem,
      instance: '$index',
      role: 'list.item',
      state: () => {'label': label, 'focused': automationRowHasFocus(rowContext)},
      child: row,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scale = TvLayoutConstants.scaleOf(context);
    final mono = tokens(context);
    final radius = tvPanelBorderRadius(MediaQuery.sizeOf(context));

    // Mockup 12's three visual groups, in its order: the play-adjacent
    // navigation rows, the write actions this file already had, and — its own
    // section, under its own rule — "Bron wijzigen". `extraActionLabel`
    // (Home-only) stays a fourth, trailing section exactly as before.
    final leadingNav = navigationActions.where((a) => a != UnifiedNavigationAction.changeSource).toList();
    final hasChangeSource = navigationActions.contains(UnifiedNavigationAction.changeSource);

    // One flat sequence for `tvContextMenu.menuSemantics`'s "Action N of M":
    // every group above is a different kind of action to this file, but to a
    // listener they are just the rows of one menu, so the index/count pair
    // spans all of them rather than resetting at each divider.
    final totalRows =
        leadingNav.length + actions.length + (hasChangeSource ? 1 : 0) + (extraActionLabel != null ? 1 : 0);
    var rowIndex = 0;

    Widget divider() => Container(
      // Margin, not a Padding wrapper: a Container lays the margin outside its
      // own box, which is what the wrapper did.
      margin: EdgeInsets.symmetric(vertical: TvSourcePickerLayout.rowGap * scale),
      height: 1,
      color: mono.outline,
    );

    Widget navRow(UnifiedNavigationAction action) {
      final label = navigationLabel(action);
      // CTX2: alleen de hervat-rij. "Afspelen vanaf het begin" heeft per
      // definitie de hele film voor zich, en "Meer info" en "Bron wijzigen"
      // gaan helemaal niet over tijd.
      final secondary = action == UnifiedNavigationAction.playOrResume ? resumeRemaining : null;
      // `state` is een closure die pas bij het uitlezen draait, en `rowIndex`
      // is dan allang doorgeteld: het lokale `index` bevriest de waarde op
      // het moment dat deze rij zelf wordt opgebouwd.
      final index = rowIndex;
      final row = AutomationNode(
        id: AutomationIds.sheetContextMenuItem,
        instance: '$index',
        role: 'list.item',
        state: () => {'label': label, 'secondary': secondary},
        child: TvCatalogOptionRow(
          key: ValueKey(action),
          label: label,
          secondary: secondary,
          leadingIcon: iconForUnifiedNavigationAction(action),
          semanticLabel: t.tvContextMenu.menuSemantics(index: index + 1, count: totalRows, label: label),
          isSelected: false,
          scale: scale,
          onPressed: () => onChooseNavigation(action),
        ),
      );
      rowIndex++;
      return row;
    }

    Widget writeRow(UnifiedGroupAction action) {
      final isRemoval = action == UnifiedGroupAction.removeFromContinueWatching;
      final label = isRemoval
          ? (removal?.label ?? labelForUnifiedGroupAction(action))
          : labelForUnifiedGroupAction(action);
      final secondary = isRemoval ? removal?.scope : null;
      // `tvContextMenu.menuSemantics` — "Action 3 of 7: Mark as watched".
      // Translated into sixteen locales and, until now, called from nowhere:
      // this panel contained no `Semantics(` at all and the row's only
      // accessibility output was the bare action name.
      final index = rowIndex;
      final row = AutomationNode(
        id: AutomationIds.sheetContextMenuItem,
        instance: '$index',
        role: 'list.item',
        state: () => {'label': label, 'secondary': secondary},
        child: TvCatalogOptionRow(
          key: ValueKey(action),
          label: label,
          secondary: secondary,
          leadingIcon: isRemoval && (removal?.hidesOnly ?? false)
              ? Symbols.visibility_off_rounded
              : iconForUnifiedGroupAction(action),
          semanticLabel: t.tvContextMenu.menuSemantics(index: index + 1, count: totalRows, label: label),
          // Nothing here is a setting, so nothing is "the current answer". A
          // selected tint on an action row would read as "this one is already
          // on".
          isSelected: false,
          scale: scale,
          onPressed: () => onChoose(action),
        ),
      );
      rowIndex++;
      return row;
    }

    return AutomationNode(
      id: AutomationIds.sheetContextMenu,
      role: 'sheet',
      state: () => {'row_count': totalRows},
      child: DecoratedBox(
        decoration: tvPanelDecoration(mono, radius),
        child: Padding(
          padding: EdgeInsets.all(TvSourcePickerLayout.panelPadding * scale),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MenuHeader(scale: scale, title: title, year: year, artwork: artwork, metaLine: metaLine),
              SizedBox(height: TvSourcePickerLayout.sectionGap * scale),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, action) in leadingNav.indexed) ...[
                        if (i > 0) SizedBox(height: TvSourcePickerLayout.rowGap * scale),
                        navRow(action),
                      ],
                      if (leadingNav.isNotEmpty && actions.isNotEmpty) divider(),
                      for (final (i, action) in actions.indexed) ...[
                        if (i > 0) SizedBox(height: TvSourcePickerLayout.rowGap * scale),
                        writeRow(action),
                      ],
                      if (hasChangeSource) ...[
                        if (leadingNav.isNotEmpty || actions.isNotEmpty) divider(),
                        navRow(UnifiedNavigationAction.changeSource),
                      ],
                      if (extraActionLabel != null) ...[
                        divider(),
                        _extraRow(
                          rowIndex,
                          extraActionLabel!,
                          TvCatalogOptionRow(
                            key: const ValueKey('tvContextMenuExtraAction'),
                            label: extraActionLabel!,
                            // Vandaag is dit alleen "Home aanpassen" (ROW1).
                            // tune_rounded is de enige uit de gecheckte set die
                            // "stel dit scherm in" zegt zonder een tweede
                            // betekenis te dragen. Komt er een tweede extra-actie
                            // bij, dan hoort het icoon in TvContextMenuExtraAction
                            // te gaan, niet hier hardcoded.
                            leadingIcon: Symbols.tune_rounded,
                            isSelected: false,
                            scale: scale,
                            onPressed: onChooseExtra!,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(height: TvSourcePickerLayout.footerGap * scale),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [TvPanelButton(scale: scale, label: t.common.close, onPressed: onClose, primary: false)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The poster header of mockup 12/37: artwork (or [TvArtworkFallback]) beside
/// the title. No intent question and no coverage line — those belong to the
/// source picker's own header, and this menu is not asking "where", only
/// "what next".
class _MenuHeader extends StatelessWidget {
  const _MenuHeader({
    required this.scale,
    required this.title,
    required this.year,
    required this.artwork,
    required this.metaLine,
  });

  final double scale;
  final String title;
  final int? year;
  final Widget? artwork;

  /// CTX1: mockup 12's subregel. Null wanneer er niets over de titel te zeggen
  /// valt, en dan tekent de kop precies wat hij ervoor tekende.
  final String? metaLine;

  @override
  Widget build(BuildContext context) {
    final mono = tokens(context);
    final posterWidth = TvSourcePickerLayout.posterWidth * scale;
    final radius = BorderRadius.circular(TvSourcePickerLayout.artworkRadius * scale);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: mono.outline, width: 1),
            ),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: SizedBox(
              width: posterWidth,
              height: posterWidth / TvSourcePickerLayout.posterAspectRatio,
              child: artwork ?? TvArtworkFallback(scale: scale, width: posterWidth),
            ),
          ),
        ),
        SizedBox(width: TvSourcePickerLayout.headerGap * scale),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                year == null ? title : '$title ($year)',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: mono.text.withValues(alpha: TvSourcePickerLayout.inkPrimary),
                  fontSize: TvSourcePickerLayout.titleFontSize * scale,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.1,
                  height: 1.1,
                ),
              ),
              if (metaLine != null) ...[
                SizedBox(height: TvSourcePickerLayout.rowLineGap * scale),
                Text(
                  metaLine!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: mono.text.withValues(alpha: TvSourcePickerLayout.inkSecondary),
                    fontSize: TvSourcePickerLayout.subtitleFontSize * scale,
                    height: 1.2,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
