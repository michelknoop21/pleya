import '../navigation/navigation_tab_id.dart';

/// Stable, agent-addressable automation IDs on a closed set of domains:
/// `screen`, `auth`, `nav`, `sidebar`, `library`, `discover`, `detail`,
/// `player`, `search`, `settings`, `dialog`, `sheet`, `hub`, `profile`,
/// `overlay`.
///
/// Every automation ID in the app is either a literal here, or the output of
/// [navTab] — never a raw string literal at the call site. Enforced by
/// test/architecture/automation_ids_test.dart.
class AutomationIds {
  static const navigationBack = 'navigation.back';

  AutomationIds._();

  /// The first-start authentication composition. Ready as soon as the
  /// composition is mounted; backend service readiness lives on
  /// [authChoice]'s `enabled` state instead.
  static const String screenAuth = 'screen.auth';

  /// The visible first-start heading in the left column.
  static const String authHeading = 'auth.heading';

  /// One of the two first-start authentication choices, suffixed with the
  /// backend (`auth.choice[plex]` or `auth.choice[jellyfin]`). The id lives on
  /// the focusable row itself so automation observes the same bounds and
  /// enabled state as the viewer operating it.
  static const String authChoice = 'auth.choice';

  /// The right-hand first-start state panel. Its state is the exact
  /// `TvAuthPanelState.name` being rendered and never contains credentials.
  static const String authPanel = 'auth.panel';

  /// The visible retry control for a failed or timed-out auth attempt.
  static const String authRetry = 'auth.retry';

  /// The two answers to "Sign in as …?" on a television. Neither node says
  /// whose account it is.
  static const String authConfirm = 'auth.confirm';
  static const String authOtherAccount = 'auth.other_account';

  /// `nav.<NavigationTabId.name>` — derived from the enum itself, not a
  /// second hand-written list that could drift out of sync with it.
  static String navTab(NavigationTabId id) => 'nav.${id.name}';

  /// The TV shell's profile chip, at the far left of the top bar. Not a
  /// [NavigationTabId]: the chip opens the account menu ([accountMenu], A-24c)
  /// and never becomes an active destination. It carries a `nav` id
  /// anyway because it is a focus stop in the bar, and a walk over that bar
  /// has to be able to name where the leftmost hop lands.
  static const String navProfile = 'nav.profile';

  /// A-24c: the small account menu the TV profile chip opens, and its two
  /// actions (`account_menu.action[switch_profile]`,
  /// `account_menu.action[logout]`).
  static const String accountMenu = 'account_menu';
  static const String accountMenuAction = 'account_menu.action';

  /// OFF-1: the TV bar's reconnect item, shown only while offline. Not a
  /// [NavigationTabId] for the same reason [navProfile] isn't — it triggers
  /// an action instead of selecting a tab — but still a focus stop a walk
  /// over the bar has to be able to name.
  static const String navReconnect = 'nav.reconnect';

  static const String overlayScrollCrown = 'overlay.scroll_crown';

  static const String screenMain = 'screen.main';
  static const String screenDiscover = 'screen.discover';
  static const String screenLibraries = 'screen.libraries';
  static const String screenMediaDetail = 'screen.media_detail';

  /// Live TV as a screen. Its own id, for the same reason `screen.my_pleya`
  /// has one: `screen.main` stays mounted for the whole session and says
  /// nothing about which destination is on show.
  static const String screenLiveTv = 'screen.live_tv';

  /// Northstar 15's phone-only picker landing (`MobileLibrariesScreen`), the
  /// grid of library cards a real user reaches by tapping `my_pleya.tile
  /// [libraries]`. Distinct from [screenLibraries]: that id stays on the
  /// shared `LibrariesScreen` a card push into, never on this landing itself.
  static const String screenLibraryPicker = 'screen.library_picker';

  /// One card in [screenLibraryPicker]'s grid. Instanceable by index, the
  /// same convention [libraryGridItem] already uses for its own grid.
  static const String libraryPickerCard = 'library.picker.card';

  /// The quick picker for a library (`LibraryQuickPickerSheet`), opened by a
  /// long press on `my_pleya.tile[libraries]` on the phone or on the
  /// Bibliotheken button of the bottom bar. A scenario needs it to tell the sheet apart from the picker
  /// landing [screenLibraryPicker] underneath (issue #112).
  static const String sheetLibraryQuickPicker = 'sheet.library_quick_picker';

  /// One library row in [sheetLibraryQuickPicker]. Instanceable by index, in
  /// the order the sheet lists them. Its state carries `selected`, the same
  /// value the row draws its check mark from.
  static const String sheetLibraryQuickPickerRow = 'sheet.library_quick_picker.row';

  /// The non-TV `SettingsScreen` (northstar 14). Never mounted alongside the
  /// separate `_buildTvSettings()` branch the same class draws on Apple TV,
  /// so this id and the TV-only page never collide.
  static const String screenSettings = 'screen.settings';

  /// One top-level `SettingNavigationTile` row on [screenSettings].
  /// Instanceable, suffixed with a stable per-tile slug (`appearance`,
  /// `home_layout`, `playback`, `language`, `subtitle_styling`, `downloads`,
  /// `trackers`, `requests`, `profiles`, `servers`) rather than an index:
  /// several of these rows are conditionally shown (`if (!isAppleTV)`,
  /// tracker/requests gating), so a slot index would shift under those
  /// conditions in a way a real user's route never depends on.
  static const String settingsTile = 'settings.tile';

  /// The Studio header at the top of the settings pages off TV (A-24): the
  /// large title with its artwork panel. `state.artwork` says whether the
  /// panel shows a backdrop from the library (true) or the brand fallback.
  static const String settingsHeader = 'settings.header';

  /// The back chevron on the line of the Studio header's large title
  /// (A-24b). Present only while there is a route to go back to.
  static const String settingsBack = 'settings.back';

  /// One option of a settings picker (`showSelectionDialog`), instance = its
  /// place in the list from 0; `state.selected` is the current value.
  static const String settingsChoiceOption = 'settings.choice.option';
  static const String screenLocalLibrary = 'screen.local_library';
  static const String localLibraryEnable = 'local_library.enable';
  static const String localLibraryWifi = 'local_library.wifi';
  static const String localLibraryStatus = 'local_library.status';
  static const String localLibrarySync = 'local_library.sync';
  static const String localLibraryClear = 'local_library.clear';
  static const String localLibraryAction = 'local_library.action';

  /// One category on the TV settings page (A-24), in its visible order.
  static const String settingsCategory = 'settings.category';

  /// The nav rail as a whole — bounds for collapse/expand geometry checks.
  static const String sidebarRail = 'sidebar.rail';

  /// One pinned library row on the nav rail. Instanceable: one per visible
  /// library, suffixed `[<globalKey>]`.
  static const String sidebarLibraryRow = 'sidebar.library_row';

  /// The library grid/list scrollable itself (either view mode).
  static const String libraryGrid = 'library.grid';

  /// One card in [libraryGrid]. Instanceable: suffixed `[<index>]`.
  static const String libraryGridItem = 'library.grid.item';

  static const String libraryFilterGrouping = 'library.filter.grouping';
  static const String libraryFilterFilters = 'library.filter.filters';
  static const String libraryFilterSort = 'library.filter.sort';

  /// The tvOS Menu passthrough as `TvosSystemNavigationService` sees it: no
  /// widget, no bounds, only `state`. Published so a scenario can prove that
  /// no enable went to the engine while a remote key was down (NAV1, DEC-099);
  /// the engine's own half of that defect is out of the simulator's reach.
  static const String tvosMenuPassthrough = 'tvos.menu_passthrough';

  /// `AppleTvNativeTextEntry` as `TvosSystemNavigationService`'s sibling: no
  /// widget, no bounds, only `state`. Published so a scenario can prove that a
  /// native text-entry session did not open while a Siri Remote key was still
  /// held (SEL2, docs/tvos-fysieke-correctieronde.md): the Select key-up that
  /// opens the keyboard reaches UIKit through the session tab of
  /// `tvosHandlePress`, not the engine's synthesis path, so it never reaches
  /// Dart while the session is up.
  static const String tvosNativeTextEntry = 'tvos.native_text_entry';

  /// The Discover hero billboard as a whole.
  static const String homeCustomizeOpen = 'home.customize.open';
  static const String homeCustomizePanel = 'home.customize.panel';
  static const String homeCustomizeAction = 'home.customize.action';
  static const String homeRowWizard = 'home.row_wizard';
  static const String homeRowWizardAction = 'home.row_wizard.action';

  static const String discoverHero = 'discover.hero';

  /// The hero's smart-play button.
  static const String discoverHeroPlay = 'discover.hero.play';

  /// The Continue Watching section on the phone, tablet and desktop Home
  /// (`DiscoverScreen`, not the TV feed). Present whenever the row has items.
  ///
  /// Its `state` publishes `hero_visible`, mirroring the screen's own
  /// `_isHeroSectionVisible`: DEC-097 point 3 makes "no recently released
  /// film" mean "no hero, Continue Watching first", and a scenario that wants
  /// to prove that fallback needs a node that exists in the fallback state.
  /// The hero node cannot carry it, because in that state it is not built.
  static const String discoverContinueWatching = 'discover.continue_watching';

  /// One discovery rail's tile band, on a Films/Series landing or the TV Home
  /// feed. Instanceable: suffixed `[<railIndex>]`, top to bottom.
  ///
  /// The band alone, not the whole section: the heading above it and the
  /// metadata block below it are not what a tile is measured against.
  static const String discoverRail = 'discover.rail';

  /// One tile in [discoverRail]. Instanceable: suffixed
  /// `[<railIndex>.<tileIndex>]`, so a scenario can name a tile without the
  /// rails having to share a global counter.
  ///
  /// Its bounds are the tile's artwork *plus* its focus-ring gap on every side
  /// — see `TvExpandableMediaTile.automationId` for why that distinction is the
  /// whole point for an overscan assertion.
  static const String discoverRailItem = 'discover.rail.item';

  /// The inner title-safe rect of a discovery landing: the box that is left
  /// once the page has paid its own insets.
  ///
  /// Registered *inside* the padding, deliberately. Wrapping the page's outer
  /// `Padding` instead would give this node the whole viewport as its rect,
  /// which makes `notClipped` against it true for anything on screen and the
  /// overscan assertion worthless.
  static const String discoverSafeArea = 'discover.safe_area';

  /// The episode list on the media-detail screen (single-season-direct and
  /// per-season-pager paths both render through the same widget).
  static const String mediaDetailEpisodeList = 'media-detail.episode-list';

  /// One row in [mediaDetailEpisodeList]. Instanceable: suffixed `[<index>]`.
  static const String mediaDetailEpisodeListItem = 'media-detail.episode-list.item';

  /// The tabs above a series page on TV (Serie, Season 1, ...).
  static const String mediaDetailTabs = 'media-detail.tabs';

  /// One tab in [mediaDetailTabs]. Instanceable: suffixed `[series]`,
  /// `[episodes]` or `[<season index>]`.
  static const String mediaDetailTab = 'media-detail.tab';

  /// Who watched this, on TV. Its state carries `names`, how many people the
  /// sentence stands for, so a scenario can tell the line from an empty one.
  static const String mediaDetailActivity = 'media-detail.activity';

  /// The play button in the media-detail action row. On TV the page opens
  /// with the ring here, and Menu from the detail rail comes back to it.
  static const String mediaDetailPlay = 'media-detail.play';

  /// Where a title with more than one source changes it: the "Bron" row on the
  /// iPhone detail, "Wijzigen" on TV, iPad and desktop. Its state names the
  /// server the page is bound to, and a tap opens the source picker to switch
  /// (unified, DEC-192).
  static const String mediaDetailSource = 'media-detail.source';

  /// Picture, audio, subtitles and source on one line under the actions of the
  /// TV detail (T2). Its state carries `parts`, how many of those it names.
  static const String mediaDetailTracks = 'media-detail.tracks';

  /// Visible preparation feedback; each concurrent notice has its own instance.
  static const String noticeBusy = 'notice.busy';

  /// The question a start asks when its server stays silent (DEC-233).
  static const String playbackStartKeepWaiting = 'playback.start.keep_waiting';
  static const String playbackStartPlayNow = 'playback.start.play_now';

  static const String serverStatus = 'server.status';
  static const String serverStatusSignInAgain = 'server.status.sign-in-again';
  static const String serverReauthCredentials = 'server.reauth.credentials';

  /// The restart button beside [mediaDetailPlay] on the iPhone detail, only
  /// while the item has progress (DEC-140).
  static const String mediaDetailPlayFromStart = 'media-detail.play-from-start';

  /// One round action under the play button on the iPhone detail (DEC-140).
  /// Instanceable, suffixed with the action's name (`media-detail.action[watched]`),
  /// because which actions show depends on the item and its source.
  static const String mediaDetailAction = 'media-detail.action';

  /// One poster in the iPhone seasons rail (DEC-140). Instanceable: suffixed
  /// `[<index>]`.
  static const String mediaDetailSeasonPoster = 'media-detail.season-poster';

  /// One section under the TV detail hero. Instanceable: suffixed
  /// `[<section id>]`, e.g. `[cast]`, `[reviews]`, `[extras]`.
  static const String mediaDetailSection = 'media-detail.section';

  /// One card in a [mediaDetailSection]. Instanceable: suffixed
  /// `[<section id>.<index>]`.
  static const String mediaDetailSectionItem = 'media-detail.section.item';

  /// The "Meer lezen" action under a truncated TV synopsis.
  static const String mediaDetailReadMore = 'media-detail.read-more';

  /// The panel the TV detail page's ⋮ opens, and any page pushed inside it.
  static const String mediaDetailActionPanel = 'media-detail.action-panel';

  /// One row of [mediaDetailActionPanel]. Instanceable: suffixed `[<row id>]`,
  /// e.g. `[audio]`, `[watch]`, `[manage]`.
  static const String mediaDetailActionPanelRow = 'media-detail.action-panel.row';

  /// "Wijzigen" on the source line of a unified title.
  static const String mediaDetailSourceChange = 'media-detail.source-change';

  /// The Mijn Pleya hub as a screen. Its own `AutomationScreen`, because
  /// `screen.main` is mounted for the whole session and says nothing about
  /// which destination is on show.
  static const String screenMyPleya = 'screen.my_pleya';

  /// The Companion Remote on the device that controls: finding a receiver, or
  /// the buttons once connected.
  static const String screenCompanionRemote = 'screen.companion_remote';

  /// One tile on the Mijn Pleya hub. Instanceable, suffixed with the
  /// `TvMyPleyaSection.name` it opens (`my_pleya.tile[watchlist]`) — a name
  /// rather than an index, because the tile order changes with what the
  /// profile actually has (Requests only with a Seerr server, Live TV only
  /// with a tuner) and an index would silently address a different section
  /// on a different fixture.
  static const String myPleyaTile = 'my_pleya.tile';

  /// The root of the section a tile opened, suffixed the same way
  /// (`my_pleya.section[watchlist]`). Presence of this node is what makes
  /// "SELECT opened the right thing" assertable; its bounds are what make
  /// the page insets and the seam under the top bar measurable.
  static const String myPleyaSection = 'my_pleya.section';

  /// The content column inside a section, suffixed the same way
  /// (`my_pleya.section.content[settings]`).
  ///
  /// Distinct from [myPleyaSection], which is the whole route and therefore
  /// full-bleed. Alignment is a property of the *column*, not of the route, so
  /// without a node on the column a left-inset assertion would measure the
  /// page background and pass on every page including the misaligned ones.
  /// This is the node `TvPageSurface` puts around its own padded column, which
  /// is what makes the canonical edge a check instead of an opinion.
  static const String myPleyaSectionContent = 'my_pleya.section.content';

  /// One tile *inside* a section page, suffixed with the page and the tile
  /// (`my_pleya.section.tile[settings.about]`).
  ///
  /// Deliberately not [myPleyaTile]. The registry holds every mounted node,
  /// including the screens the shell keeps alive offstage, and `SettingsScreen`
  /// is one of those — it is a main destination as well as a Mijn Pleya
  /// section. Its tile keyed `about` therefore registered as
  /// `my_pleya.tile[about]` alongside the hub's own About tile, and the
  /// resolver handed a scenario the offstage one: `tvos.my-pleya.alignment`
  /// failed with "`my_pleya.tile[about]`.focused is false" while the hub tile
  /// it meant sat there focused as `my_pleya.tile[about]#2`. A hub tile opens
  /// a section and a menu tile lives inside one; they are different things and
  /// now say so.
  ///
  /// The page prefix does the same job one level down, so two sections cannot
  /// collide with each other either.
  static const String myPleyaSectionTile = 'my_pleya.section.tile';

  /// A capsule on a nested section page, suffixed with the page and the chip
  /// (`my_pleya.chip[logs.level_warning]`).
  ///
  /// A page action and a page's picker are the same control here, which is
  /// deliberate: a scenario asserting "the level filter is on warnings" and
  /// one asserting "Copy is disabled because the buffer is empty" both read
  /// `selected` and `enabled` off the same node rather than off two ids that
  /// happen to draw the same capsule.
  static const String myPleyaChip = 'my_pleya.chip';

  /// One row in the Logs reader (`my_pleya.log_row[3]`), indexed within the
  /// filtered list. Carries its level, so "the error filter shows only errors"
  /// is a state assertion instead of a screenshot.
  static const String myPleyaLogRow = 'my_pleya.log_row';

  /// One poster in Mijn Pleya's kijklijst rail on TV (`my_pleya.watchlist_item[0]`),
  /// indexed in the order the rail shows them, newest first. State carries the
  /// title and whether the poster opens a playable item.
  static const String myPleyaWatchlistItem = 'my_pleya.watchlist_item';

  /// Big P's surface (mockup 38, DEC-142), the Mijn Pleya section and the
  /// contextual route alike. Its state carries `availability`, `state`,
  /// `mood`, `error` and `pending`, so a scenario asserts what the controller
  /// says instead of reading the panel.
  static const String screenAssistant = 'screen.assistant';

  /// A button on the surface, suffixed by role: `assistant.button[ask]` (the
  /// primary "Vraag Big P"), `[done]`, `[cancel]`, `[setup]`, `[back]`.
  static const String assistantButton = 'assistant.button';

  /// One example question in rust (`assistant.example[0]`).
  static const String assistantExample = 'assistant.example';

  /// One follow-up question under a result (`assistant.followUp[0]`).
  static const String assistantFollowUp = 'assistant.followUp';

  /// The live step list while Big P works; state carries the step count.
  static const String assistantSteps = 'assistant.steps';

  /// The Pleya result card; state carries `error` and the action count.
  static const String assistantResult = 'assistant.result';

  /// One request option card (`assistant.option[0]`).
  static const String assistantOption = 'assistant.option';

  /// One title find_title found (`assistant.match[0]`); state carries the
  /// title, kind, confidence and whether it is in a library.
  static const String assistantMatch = 'assistant.match';

  /// One task card when a question holds several commands
  /// (`assistant.task[0]`, in the order asked). State carries the task's
  /// `id`, its `status` and whether it is still `cancellable`.
  static const String assistantTask = 'assistant.task';

  /// The Annuleren capsule on that card (`assistant.task.cancel[0]`); there
  /// only while the task can still be stopped.
  static const String assistantTaskCancel = 'assistant.task.cancel';

  /// The confirmation card Pleya builds from the pending action.
  static const String assistantConfirm = 'assistant.confirm';

  /// A control on that card: `[cancel]`, `[approve]`, `[password]`. The
  /// approve button reports `enabled`.
  static const String assistantConfirmButton = 'assistant.confirm.button';

  /// The card Pleya shows when a pick for children needs their ages; state
  /// carries the chosen `ages`.
  static const String assistantKidsAges = 'assistant.kidsAges';

  /// A control on that card: `[age3]` per age, `[save]` (reports `enabled`)
  /// and `[skip]`.
  static const String assistantKidsAgesButton = 'assistant.kidsAges.button';

  /// Kinderen in huis: `[row]` per child on the list, the add/edit sheet and
  /// its `[save]`, `[cancel]`, `[delete]`, `[month]`, `[year]` controls, and
  /// the card Pleya shows when a kids question comes with no children entered
  /// (state carries `kids`, the number saved so far plus the one being typed).
  static const String householdKidsRow = 'household.kids.row';
  static const String householdKidsButton = 'household.kids.button';
  static const String householdKidSheet = 'household.kids.sheet';
  static const String householdKidsField = 'household.kids.field';
  static const String assistantHouseholdKids = 'assistant.householdKids';

  /// The card under an answer that asks whether to remember, replace or
  /// forget a fact; state carries the `kind`.
  static const String assistantMemory = 'assistant.memory';

  /// A control on that card: `[accept]` and `[decline]`.
  static const String assistantMemoryButton = 'assistant.memory.button';

  /// A long lead above the cards, read as a scrolling box of its own: it is
  /// a focus stop (Up from the first card), Down returns to the cards.
  static const String assistantAnswer = 'assistant.answer';

  /// Big P's answer above the memory card on TV: the card stands under it.
  static const String assistantMemoryAnswer = 'assistant.memory.answer';

  /// "Bekijk geheugen" under an answer that stored something.
  static const String assistantMemoryLink = 'assistant.memory.link';

  /// Instellingen > Big P > Geheugen (mockup 43). State carries `view`
  /// (loading, error, kids, off, empty, writing, overview, list), `status`
  /// (the subtitle's code), `count` and `enabled`. Never a fact's text.
  static const String screenMemory = 'screen.memory';

  /// The list "Herinneringen" behind "Herinneringen beheren" (43 D). State
  /// carries `count` (shown) and `total`.
  static const String screenMemoryList = 'screen.memory_list';
  static const String screenMemorySync = 'screen.memory_sync';

  /// A control of the memory screens: `[menu]`, `[manage]`, `[use]` (reports
  /// `selected`), `[rewrite]`, `[clear]`, `[turnOn]`, `[retry]`, `[send]`,
  /// `[ask]` (the TV tile), `[add]`, `[search]`, `[kidsAges]`, `[dismiss]`,
  /// `[back]` and, on the list, `[listBack]`.
  static const String settingsMemoryAction = 'settings.memory.action';

  /// The field "Vraag of werk bij" under the overview.
  static const String settingsMemoryInput = 'settings.memory.input';

  /// The written overview, or the list of facts that stands in for it.
  static const String settingsMemoryOverview = 'settings.memory.overview';

  /// A follow-up question under "Duik dieper", by index.
  static const String settingsMemoryFollowUp = 'settings.memory.followUp';

  /// A row of the list "Herinneringen", by index. State carries `category`.
  static const String settingsMemoryFact = 'settings.memory.fact';

  /// A category chip of that list: `[all]` or the category id. Reports
  /// `selected`.
  static const String settingsMemoryChip = 'settings.memory.chip';

  /// A button of a confirmation of the memory screens: `[cancel]` (the safe
  /// one, focused on open) and `[confirm]`.
  static const String settingsMemoryDialogButton = 'settings.memory.dialog.button';

  /// The sheet of one memory (43 E, F); state carries `mode` (add, edit, view).
  static const String settingsMemorySheet = 'settings.memory.sheet';
  static const String settingsMemorySheetField = 'settings.memory.sheet.field';

  /// `[save]` (reports `enabled`), `[cancel]` and `[delete]`.
  static const String settingsMemorySheetButton = 'settings.memory.sheet.button';

  /// A category chip in that sheet, by category id. Reports `selected`.
  static const String settingsMemorySheetChip = 'settings.memory.sheet.chip';

  /// Big P summoned with a long Play/Pause press, over any TV screen. State
  /// carries `shown`, `state`, `error` and `pending`. A result stays until
  /// Menu or Klaar: it always offers follow-ups.
  static const String assistantSummon = 'assistant.summon';

  /// Big P's face button in the mobile page header; state carries `active` while he is out.
  static const String bigpFaceButton = 'bigp.faceButton';

  /// The speech balloon on iPhone and iPad; state carries `state`, `error` and `pending`.
  static const String bigpBalloon = 'bigp.balloon';

  /// The question field under the balloon.
  static const String bigpInput = 'bigp.input';

  /// The round send button at the end of the question field.
  static const String bigpSend = 'bigp.send';

  /// A button of the text input dialog (`showTextInputDialog`):
  /// `dialog.input.button[cancel]`, `[confirm]`.
  static const String dialogInputButton = 'dialog.input.button';

  /// "Nieuw gesprek" beside the question field; only once there is a conversation.
  static const String bigpNewConversation = 'bigp.newConversation';

  /// One follow-up question beside Big P (`bigp.followUp[0]`).
  static const String bigpFollowUp = 'bigp.followUp';

  /// Big P peeking over the edge of a detail screen after a title tap; state carries the remaining title count.
  static const String bigpPeek = 'bigp.peek';

  /// The "Vraag het Big P" entry on the search screen.
  static const String bigpSearchAsk = 'bigp.searchAsk';

  /// Ask Big P about one library (`bigp.libraryAsk[<serverId>:<libraryId>]`).
  static const String bigpLibraryAsk = 'bigp.libraryAsk';

  /// A text field on a connect-a-service settings screen, suffixed with the
  /// service and the field (`settings.form.field[seerr.url]`,
  /// `settings.form.field[tautulli.apiKey]`). One shared id rather than a
  /// Seerr-specific and a Tautulli-specific one: both screens are the same
  /// URL-plus-credential-plus-Test-then-Save form, and a scenario driving
  /// either types into the field it names, not into a service-specific
  /// widget it has to know the shape of.
  static const String settingsFormField = 'settings.form.field';

  /// A button on the same kind of connect-a-service form: the auth-mode
  /// selector, Test, or Save (`settings.form.button[seerr.mode.apiKey]`,
  /// `settings.form.button[tautulli.test]`, `settings.form.button[seerr.save]`).
  static const String settingsFormButton = 'settings.form.button';

  /// One active-stream row in `NowWatchingPanel` (ACT1), suffixed by
  /// `WatchSession.id` (`activity.row[<sessionId>]`). Shared by the desktop
  /// overlay, the mobile sheet and the TV Activiteit screen — the same panel
  /// mounts on all three, so one id family covers it everywhere.
  static const String activityRow = 'activity.row';

  /// The presence control in the mobile Home header that opens I7-21's
  /// approved Activiteit sheet.
  static const String activityButton = 'activity.button';

  /// I7-21's mobile Activiteit sheet. The stream rows inside it keep using
  /// [activityRow], shared with desktop and TV.
  static const String activitySheet = 'activity.sheet';

  /// The library page's heading, carrying which library is actually open.
  ///
  /// Hoofdstuk 16's contract is that concrete libraries are visible and
  /// choosable, and the way to prove it is `Movies → Shows → Movies` — which
  /// needs a node that answers "which one am I looking at". Before this the
  /// only thing a scenario could read was a chip's own `selected` flag, and a
  /// chip that marks itself is not evidence that the page behind it changed.
  static const String libraryHeader = 'library.header';
  static const String libraryHeaderSearch = 'library.header.search';
  static const String libraryHeaderWatchlist = 'library.header.watchlist';
  static const String libraryHeaderAvatar = 'library.header.avatar';

  /// The three dots of the iPhone library filter row: manage and refresh.
  static const String libraryFilterMore = 'library.filter.more';
  static const String libraryFilterCount = 'library.filter.count';

  /// Library maintenance on the iPhone: "Manage libraries" in the three-dot
  /// menu, the options of one library in that sheet (by row index), an entry
  /// of its maintenance menu (by action name) and the confirm button of the
  /// question that follows.
  static const String libraryMoreManage = 'library.more.manage';
  static const String libraryManageOptions = 'library.manage.options';
  static const String libraryMaintenanceAction = 'library.maintenance.action';
  static const String libraryMaintenanceConfirm = 'library.maintenance.confirm';
  static const String sheetLibrarySort = 'sheet.library_sort';
  static const String sheetLibraryFilter = 'sheet.library_filter';

  /// The video player's rendering surface (`lib/mpv/video.dart`).
  static const String playerSurface = 'player.surface';

  /// The player overlay's title block (title line plus the episode line) — the
  /// text a set that overscans cuts first, which is what PLR1 was.
  static const String playerTitle = 'player.title';

  /// The timeline row of the player overlay: elapsed, bar, remaining/ends-at.
  static const String playerTimeline = 'player.timeline';

  /// The inner title-safe rect of the player overlay, the same shape and the
  /// same reasoning as [discoverSafeArea]: registered *inside* the inset the
  /// overlay pays, so `notClipped` against it means something.
  static const String playerSafeArea = 'player.safe_area';

  /// The dialog that says a stream cannot be watched here now, because too many
  /// devices watch or because the server took it away.
  static const String playerRefused = 'player.refused';

  /// A button of it: `[close]`, and `[retry]` when it may be tried again.
  static const String playerRefusedButton = 'player.refused.button';

  /// The TV player panel (`TvInfoPanel`) as a whole; `state` carries the active
  /// tab and sub-view, so a scenario can prove which layer is open.
  static const String playerPanel = 'player.panel';

  /// Version/quality choices in the shared picker.
  static const String playerSourceChoice = 'player.source_choice';
  static const String playerSettingsQuality = 'player.settings.quality';
  static const String playerTracksButton = 'player.tracks_button';

  /// One pill of the panel. Instanceable: `[information|video|audio|subtitles]`;
  /// `state.active` says whether it is the open tab.
  static const String playerPanelTab = 'player.panel.tab';

  /// One row of the panel. Instanceable: suffixed with the row's key
  /// (`speed`, `volume_boost`, `audio.track.0`, …); `state` carries the row
  /// kind and its value, selection or on/off, whichever applies.
  static const String playerPanelRow = 'player.panel.row';

  /// The iPhone's delay bar; `state` says for which track and the stored offset.
  static const String playerSyncBar = 'player.sync_bar';
  static const String playerSyncBarIncrease = 'player.sync_bar.increase';

  /// The tune button in the player bar. On TV it opens [playerPanel] on the
  /// Video tab; RIGHT from play/pause lands on it, which is how a scenario
  /// reaches the panel on a simulator that cannot swipe.
  static const String playerSettingsButton = 'player.settings_button';

  /// The Apple TV handoff button in the iPhone/iPad player bar (A-23); opens
  /// the device picker sheet.
  static const String playerHandoffButton = 'player.handoff_button';

  /// Pleya Fly Meenemen (A-23e). The line "Synchroon met <tv>" under the title
  /// of a following phone (45-i); `state.host` names the Apple TV.
  static const String playerFlySyncedWith = 'player.fly_synced_with';

  /// The "Geluid aan" button of a following phone, shown while it is muted (45-i).
  static const String playerFlySoundOn = 'player.fly_sound_on';

  /// The label in the Apple TV's info line while a phone follows (45-t5);
  /// `state.followers` lists the phones.
  static const String playerFlyFollowers = 'player.fly_followers';

  /// The Home card "Speelt op <tv>" on the iPhone (45-h); `state` carries the
  /// Apple TV, the title and whether this phone can follow.
  static const String homeFlyFollowCard = 'home.fly_follow_card';

  /// The Meenemen button on that card.
  static const String homeFlyFollowTake = 'home.fly_follow_take';

  /// The play/pause button in the player bar; `state.playing` mirrors the
  /// icon it draws. On TV the player opens with this button focused.
  static const String playerPlayPause = 'player.play_pause';

  /// The next-item button in the player bar; `state.enabled` is whether the
  /// player has a next episode (or queue item) to go to.
  static const String playerNextItem = 'player.next_item';

  /// An action button on the TV offline Home (`TvOfflineHomeScreen`),
  /// suffixed `reconnect` or `manage_servers`.
  static const String offlineHomeAction = 'offline_home.action';

  /// One profile on the profile picker, suffixed by its position
  /// (`profile.tile[0]`); `state` carries the name and whether it is active.
  static const String profileTile = 'profile.tile';

  /// The phone's Mijn Pleya header, which opens the profile picker.
  static const String profileSwitch = 'profile.switch';

  /// The menu button of a profile in the management list, suffixed like
  /// [profileTile], and its entries: `manage`, `delete` and `sign_out`.
  static const String profileMenu = 'profile.menu';
  static const String profileMenuAction = 'profile.menu_action';

  /// The page that manages one profile; `state` carries its name.
  static const String profileDetail = 'profile.detail';

  /// The confirming button of the question before a profile is deleted.
  static const String profileDeleteConfirm = 'profile.delete_confirm';

  /// PIN entry progress and, on the keypad, its cursor. Never the digits.
  static const String profilePin = 'profile.pin';

  /// The mobile bottom navigation bar as a whole (bounds, not per-tab). The
  /// per-tab nodes are [navTab], mounted on both the side rail and this bar.
  /// On TV the top navigation, with `hidden`, `overlay` and `scrollAway` from
  /// the presentation of the route under it (DEC-115, A-24).
  static const String navBar = 'nav.bar';

  /// The mobile Home header (lockup, and on Home the conditional actions,
  /// search and avatar) — iOS Unified 2026 fase 1,
  /// `docs/ios-unified-2026-fase1-plan.md` stap 3.
  static const String homeHeader = 'home.header';

  /// The header's search action.
  static const String homeHeaderSearch = 'home.header.search';

  /// The header's profile avatar. Not tappable: profile switching's own
  /// entry point is elsewhere (fase 6, DEC-102), so this node exists for
  /// scenarios to find the avatar, not to activate it.
  static const String homeHeaderAvatar = 'home.header.avatar';

  /// The Series/Films chip bar under the header.
  static const String homeChips = 'home.chips';

  /// One mobile media rail. Instanceable: suffixed `[<railIndex>]`.
  static const String homeRail = 'home.rail';

  /// One card in [homeRail]. Instanceable: suffixed
  /// `[<railIndex>.<itemIndex>]`.
  static const String homeRailItem = 'home.rail.item';

  /// "Home aanpassen" on iPhone, iPad and Mac (HOME-R1, mockup 44): the line
  /// under the last row of Home, the screen itself, one of its rows
  /// (instanceable `[<index>]`), its "Nieuwe rij" tile, the row wizard and the
  /// quick menu of a row header.
  static const String homeCustomizeEntry = 'home.customize.entry';
  static const String homeCustomizeScreen = 'home.customize';
  static const String homeCustomizeRow = 'home.customize.row';
  static const String homeCustomizeNew = 'home.customize.new';
  static const String homeCustomizeWizard = 'home.customize.wizard';

  /// A control of the wizard, instanceable: `[next]`, `[back]`, `[close]` and
  /// `[filter.status]` to `[filter.sort]`.
  static const String homeCustomizeWizardAction = 'home.customize.wizard.action';
  static const String homeRowQuickMenu = 'sheet.home_row_menu';

  /// The Klaar button of the screen, and one action of [homeRowQuickMenu]
  /// (instanceable: `[up]`, `[down]`, `[hide]`, `[customize]`).
  static const String homeCustomizeDone = 'home.customize.done';
  static const String homeRowQuickMenuItem = 'sheet.home_row_menu.item';

  /// The title row of a Home rail, the thing a long press lands on.
  /// Instanceable: `[<railIndex>]`.
  static const String homeRailHeader = 'home.rail.header';

  /// The Series and Films landing screens (iOS Unified 2026 fase 2, DEC-104).
  static const String screenSeries = 'screen.series';
  static const String screenMovies = 'screen.movies';

  /// The iPhone Aanvragen page (northstar 19).
  static const String screenRequests = 'screen.requests';

  /// One row of "Mijn aanvragen" on that page, by position (`requests.mine.item[0]`).
  static const String requestsMineItem = 'requests.mine.item';

  /// The request form and the edit form (`requests.form[create]`,
  /// `requests.form[edit]`). Its state names the phase the form is in.
  static const String requestsForm = 'requests.form';

  /// One choice in a form: `requests.form.option[season.3]`, `[fourK]`,
  /// `[server.1]`, `[profile.4]`, `[folder.0]`, `[advanced]`.
  static const String requestsFormOption = 'requests.form.option';

  /// A form's buttons: `requests.form.button[submit]`, `[close]`, `[status]`,
  /// `[mine]`.
  static const String requestsFormButton = 'requests.form.button';

  /// A message inside a form, by what it says: `requests.form.notice[quota]`,
  /// `[uncertain]`, `[refused]`, `[forbidden]`, `[unsupported]`, `[target]`.
  static const String requestsFormNotice = 'requests.form.notice';

  /// The menu behind one request, and its rows (`requests.actions.item[approve]`).
  static const String requestsActions = 'requests.actions';
  static const String requestsActionsItem = 'requests.actions.item';

  /// One request row off TV, by position (`requests.list.item[0]`). Its state
  /// carries the request id, its status and whether an action is running.
  static const String requestsListItem = 'requests.list.item';

  /// The "more" button of one row, by the row's position
  /// (`requests.list.more[0]`). It opens [requestsActions].
  static const String requestsListMore = 'requests.list.more';

  /// A Regiekamer count tile above the requests list (`pending`, `approved`, `all`, `issues`).
  static const String requestsListTile = 'requests.list.tile';

  /// The Goedkeuren that approves every ticked request at once.
  static const String requestsListBulkApprove = 'requests.list.bulk_approve';

  /// What the list shows instead of rows: `requests.list.state[empty]`,
  /// `[filtered]`, `[error]`, `[unsupported]`.
  static const String requestsListState = 'requests.list.state';

  /// A manager's scope choices: `requests.list.scope[all]` and `[own]`.
  static const String requestsListScope = 'requests.list.scope';

  /// The primary and secondary action on a Seerr title page:
  /// `requests.detail.action[request]`, `[mine]`, `[refresh]`, `[library]`,
  /// `[search]`.
  static const String requestsDetailAction = 'requests.detail.action';
  static const String seerrIssueItem = 'seerr.issues.item';
  static const String seerrIssueStatusAction = 'seerr.issues.status_action';

  /// A landing's header, title line, "Alle series"/"Alle films" action and one
  /// of its rails. All four are instanceable and all four carry the landing's
  /// kind, because Home, Series and Films are children of the same
  /// `IndexedStack` and therefore all mounted at once: an id without the kind
  /// would name two rows at the same moment, which is the collision
  /// [myPleyaSectionTile] documents.
  ///
  /// `landing.header[series]`, `landing.title[movies]`,
  /// `landing.view_all[series]`, `landing.rail[series.0]`.
  static const String landingHeader = 'landing.header';
  static const String landingHeaderSearch = 'landing.header.search';
  static const String landingHeaderAvatar = 'landing.header.avatar';
  static const String landingTitle = 'landing.title';
  static const String landingViewAll = 'landing.view_all';
  static const String landingRail = 'landing.rail';
  static const String landingRailItem = 'landing.rail.item';

  /// One phone result-group section on Zoeken (I4, `05-zoeken.png`):
  /// movies/shows/episodes/collections/playlists/people/other. Instanceable
  /// by section id (`search.results.section[people]`) — hoofdstuk 16.1's
  /// section names, the same ids the TV rails already use in
  /// `SearchScreenState._tvSections`.
  static const String searchResultsSection = 'search.results.section';

  /// One row inside [searchResultsSection]. Instanceable
  /// `<sectionId>.<index>` (`search.results.item[people.0]`), the same
  /// `<family>.<index>` shape [landingRailItem]/[discoverRailItem] use.
  static const String searchResultsItem = 'search.results.item';

  /// One query chip under "Recent gezocht" on desktop and phone. Instanceable
  /// by position (`search.history.chip[0]` is the newest); its state carries
  /// the query, so a scenario can tell whose history it is looking at.
  static const String searchHistoryChip = 'search.history.chip';

  /// The clear button inside the search field, there while the field has text.
  static const String searchClear = 'search.clear';

  /// The TV search pill (36 B). Its state carries the result count the pill
  /// shows, or null while there is nothing to count.
  static const String tvSearchPill = 'tv.search.pill';

  /// The search field above Aanvragen on TV (REQ-SEARCH-ROUTE).
  static const String seerrSearchField = 'seerr.search.field';

  /// The inbox button beside that field, which opens Alle aanvragen.
  static const String seerrSearchInbox = 'seerr.search.inbox';

  /// A discovery source, date or sort choice in the Requests filter panel.
  static const String seerrDiscoverFilter = 'seerr.discover.filter';

  /// The mobile source-picker sheet as a whole.
  static const String sheetSourcePicker = 'sheet.source_picker';

  /// One row in [sheetSourcePicker]. Instanceable: suffixed `[<index>]`.
  static const String sheetSourcePickerRow = 'sheet.source_picker.row';

  /// The mobile unified context menu as a whole (`showMobileUnifiedContextMenu`,
  /// mockup 09) — its title is the tapped item's, so a scenario needs this
  /// id to confirm the *menu* opened rather than reading the title alone.
  static const String sheetContextMenu = 'sheet.context_menu';

  /// One action row in [sheetContextMenu] (markeer bekeken, aan kijklijst,
  /// …). Instanceable: suffixed `[<index>]`, same shape as
  /// [sheetSourcePickerRow] — the action itself, not a stable id per
  /// `UnifiedGroupAction`, because which actions are offered (and in which
  /// order) already varies with the group's own state.
  static const String sheetContextMenuItem = 'sheet.context_menu.item';

  /// The two buttons of the "Verwijderen van server" confirmation, suffixed
  /// `[confirm]` or `[cancel]`, so a scenario can prove that only the confirm
  /// reaches the server.
  static const String dialogDeleteMedia = 'dialog.delete_media';

  /// The TV library action sheet (LIB7, mockup 27 B). Its state lists the
  /// offered actions in order, so a scenario can prove that a non-owner gets
  /// only "Openen in catalogus" and "Verbergen" (the owner rule).
  static const String sheetLibraryActions = 'sheet.library_actions';

  /// The Alle films/Alle series catalogue screens and the matching Aanvragen
  /// and Kijklijst phone controls (iOS Unified 2026 fase 3,
  /// `docs/ios-unified-2026-fase3-plan.md`). Two separate consts rather than
  /// one instanceable id, the same choice [screenSeries]/[screenMovies] made:
  /// each screen is pushed on its own, kind is the whole identity. Aanvragen
  /// reuses the instanceable catalog controls with the `requests` instance.
  static const String screenCatalogMovies = 'screen.catalog_movies';
  static const String screenCatalogSeries = 'screen.catalog_series';

  /// A catalogue screen's header, its three chips, its count line, its grid
  /// and one grid cell. All instanceable and all carry the kind
  /// (`catalog.chip.filters[movies]`, `catalog.grid.item[series.4]`) for the
  /// same reason [landingHeader] does: a screen the viewer left on the
  /// Navigator stack can still be mounted underneath the one they are
  /// looking at.
  static const String catalogHeader = 'catalog.header';
  static const String catalogHeaderSearch = 'catalog.header.search';
  static const String catalogChipSources = 'catalog.chip.sources';
  static const String catalogChipFilters = 'catalog.chip.filters';
  static const String catalogChipSort = 'catalog.chip.sort';
  static const String catalogCount = 'catalog.count';
  static const String catalogGrid = 'catalog.grid';
  static const String catalogGridItem = 'catalog.grid.item';

  /// The catalogue filter sheet (fase 3) as a whole, one category row, one
  /// option row, and its two footer actions. Not suffixed with a kind: a
  /// modal sheet is exclusive, so only one of these is ever mounted at once.
  static const String sheetCatalogFilters = 'sheet.catalog_filters';
  static const String sheetCatalogFiltersCategory = 'sheet.catalog_filters.category';
  static const String sheetCatalogFiltersOption = 'sheet.catalog_filters.option';
  static const String sheetCatalogFiltersClear = 'sheet.catalog_filters.clear';
  static const String sheetCatalogFiltersApply = 'sheet.catalog_filters.apply';

  /// The catalogue sort sheet (fase 3) and one of its options. Same exclusive
  /// reasoning as [sheetCatalogFilters].
  static const String sheetCatalogSort = 'sheet.catalog_sort';
  static const String sheetCatalogSortOption = 'sheet.catalog_sort.option';

  /// The TV surfaces that share CAT5's rail and the catalog grid: Films,
  /// Series, Kijklijst, Alle aanvragen and Zoeken
  /// ([DEC-108](../../docs/DECISIONS.md#dec-108)).
  ///
  /// One instanceable family rather than one set per screen, because the widgets
  /// really are one: a scenario that walks the kijklijst's grid and one that
  /// walks Alle films are the same walk over `tv.catalog.grid[watchlist]` and
  /// `tv.catalog.grid[movies]`. The instance is the surface, and for an item or
  /// a rail row it is `<surface>.<index>` / `<surface>.<row>`, so the surfaces
  /// never have to share a counter.
  static const String tvCatalogGrid = 'tv.catalog.grid';
  static const String tvContinueWatchingAll = 'tv.continue_watching_all';

  static const String tvCatalogGridItem = 'tv.catalog.grid.item';
  static const String tvCatalogRail = 'tv.catalog.rail';
  static const String tvCatalogRailRow = 'tv.catalog.rail.row';

  /// The one non-content state a catalog-language page can be in: empty,
  /// filtered-empty or failed. Instanceable by surface, like the rest.
  static const String tvCatalogState = 'tv.catalog.state';

  /// The page heading of Films and Series. `state.collapsed` is true while it
  /// is folded away with the top navigation (A-06b).
  static const String tvCatalogHeader = 'tv.catalog.header';

  /// Base ids a scenario may address as `id[instance]` — see
  /// `pleya_verify/automation_ids.yaml`'s `instanceable` field and the Pleya
  /// Verify plan's instance-ID semantics (Fase 5).
  static const Set<String> instanceableIds = {
    settingsMemoryAction,
    settingsMemoryFollowUp,
    settingsMemoryFact,
    settingsMemoryChip,
    settingsMemoryDialogButton,
    settingsMemorySheetButton,
    settingsMemorySheetChip,
    authChoice,
    sidebarLibraryRow,
    libraryGridItem,
    libraryPickerCard,
    sheetLibraryQuickPickerRow,
    settingsTile,
    settingsCategory,
    mediaDetailEpisodeListItem,
    mediaDetailTab,
    mediaDetailAction,
    mediaDetailSeasonPoster,
    mediaDetailSection,
    mediaDetailSectionItem,
    mediaDetailActionPanelRow,
    discoverRail,
    discoverRailItem,
    accountMenuAction,
    homeCustomizeAction,
    homeRowWizardAction,
    myPleyaTile,
    myPleyaSection,
    myPleyaSectionContent,
    myPleyaSectionTile,
    myPleyaChip,
    myPleyaLogRow,
    myPleyaWatchlistItem,
    assistantButton,
    assistantExample,
    assistantFollowUp,
    assistantOption,
    assistantMatch,
    assistantTask,
    assistantTaskCancel,
    assistantConfirmButton,
    assistantKidsAgesButton,
    householdKidsRow,
    householdKidsButton,
    assistantMemoryButton,
    bigpFollowUp,
    bigpLibraryAsk,
    playerPanelTab,
    playerPanelRow,
    playerSourceChoice,
    requestsMineItem,
    requestsForm,
    requestsFormOption,
    requestsFormButton,
    requestsFormNotice,
    requestsActionsItem,
    requestsListItem,
    requestsListMore,
    requestsListTile,
    requestsListBulkApprove,
    requestsListState,
    requestsDetailAction,
    seerrIssueItem,
    homeRail,
    homeRailItem,
    homeRailHeader,
    homeCustomizeRow,
    homeCustomizeWizardAction,
    homeRowQuickMenuItem,
    landingHeader,
    landingHeaderSearch,
    landingHeaderAvatar,
    landingTitle,
    landingViewAll,
    landingRail,
    landingRailItem,
    searchResultsSection,
    searchResultsItem,
    searchHistoryChip,
    sheetSourcePickerRow,
    sheetContextMenuItem,
    dialogDeleteMedia,
    catalogHeader,
    catalogHeaderSearch,
    catalogChipSources,
    catalogChipFilters,
    seerrDiscoverFilter,
    catalogChipSort,
    catalogCount,
    catalogGrid,
    catalogGridItem,
    sheetCatalogFiltersCategory,
    sheetCatalogFiltersOption,
    sheetCatalogSortOption,
    tvCatalogGrid,
    tvCatalogGridItem,
    tvCatalogRail,
    tvCatalogRailRow,
    tvCatalogState,
    tvCatalogHeader,
    offlineHomeAction,
    profileTile,
    profileMenu,
    profileMenuAction,
    profilePin,
  };

  /// The static, autoritative id catalogue `GET /v1/automation_ids` serves,
  /// and the source `pleya_verify/automation_ids.yaml` is generated from
  /// (`tool/generate_automation_ids_yaml.dart`). Deliberately not a dump of
  /// [AutomationRegistry]'s live-mounted nodes — that registry only ever
  /// holds whatever screen happens to be on screen, while a scenario needs
  /// the full, screen-independent set.
  static List<Map<String, Object?>> catalog() => [
    {'id': overlayScrollCrown, 'role': 'slider', 'instanceable': false},
    {'id': screenAuth, 'role': 'screen', 'instanceable': false},
    {'id': authHeading, 'role': 'heading', 'instanceable': false},
    {'id': authChoice, 'role': 'button', 'instanceable': true},
    {'id': authPanel, 'role': 'region', 'instanceable': false},
    {'id': authRetry, 'role': 'button', 'instanceable': false},
    {'id': authConfirm, 'role': 'button', 'instanceable': false},
    {'id': authOtherAccount, 'role': 'button', 'instanceable': false},
    {'id': screenMain, 'role': 'screen', 'instanceable': false},
    {'id': screenDiscover, 'role': 'screen', 'instanceable': false},
    {'id': screenLibraries, 'role': 'screen', 'instanceable': false},
    {'id': screenMediaDetail, 'role': 'screen', 'instanceable': false},
    {'id': screenLiveTv, 'role': 'screen', 'instanceable': false},
    {'id': screenLibraryPicker, 'role': 'screen', 'instanceable': false},
    {'id': libraryPickerCard, 'role': 'grid.item', 'instanceable': true},
    {'id': sheetLibraryQuickPicker, 'role': 'sheet', 'instanceable': false},
    {'id': sheetLibraryQuickPickerRow, 'role': 'list.item', 'instanceable': true},
    {'id': screenSettings, 'role': 'screen', 'instanceable': false},
    {'id': settingsTile, 'role': 'list.item', 'instanceable': true},
    {'id': settingsHeader, 'role': 'region', 'instanceable': false},
    {'id': settingsBack, 'role': 'button', 'instanceable': false},
    {'id': settingsChoiceOption, 'role': 'list.item', 'instanceable': true},
    {'id': screenLocalLibrary, 'role': 'screen', 'instanceable': false},
    {'id': localLibraryEnable, 'role': 'switch', 'instanceable': false},
    {'id': localLibraryWifi, 'role': 'switch', 'instanceable': false},
    {'id': localLibraryStatus, 'role': 'status', 'instanceable': false},
    {'id': localLibrarySync, 'role': 'button', 'instanceable': false},
    {'id': localLibraryClear, 'role': 'button', 'instanceable': false},
    {'id': localLibraryAction, 'role': 'button', 'instanceable': true},
    {'id': navigationBack, 'role': 'button', 'instanceable': false},
    for (final tab in NavigationTabId.values) {'id': navTab(tab), 'role': 'nav', 'instanceable': false},
    {'id': navProfile, 'role': 'nav', 'instanceable': false},
    {'id': accountMenu, 'role': 'dialog', 'instanceable': false},
    {'id': accountMenuAction, 'role': 'button', 'instanceable': true},
    {'id': navReconnect, 'role': 'nav', 'instanceable': false},
    {'id': navBar, 'role': 'nav', 'instanceable': false},
    {'id': sidebarRail, 'role': 'sidebar', 'instanceable': false},
    {'id': sidebarLibraryRow, 'role': 'nav.item', 'instanceable': true},
    {'id': libraryGrid, 'role': 'grid', 'instanceable': false},
    {'id': libraryGridItem, 'role': 'grid.item', 'instanceable': true},
    {'id': libraryHeader, 'role': 'region', 'instanceable': false},
    {'id': libraryHeaderSearch, 'role': 'button', 'instanceable': false},
    {'id': libraryHeaderWatchlist, 'role': 'button', 'instanceable': false},
    {'id': libraryHeaderAvatar, 'role': 'button', 'instanceable': false},
    {'id': libraryFilterMore, 'role': 'button', 'instanceable': false},
    {'id': libraryFilterCount, 'role': 'region', 'instanceable': false},
    {'id': libraryMoreManage, 'role': 'button', 'instanceable': false},
    {'id': libraryManageOptions, 'role': 'button', 'instanceable': true},
    {'id': libraryMaintenanceAction, 'role': 'button', 'instanceable': true},
    {'id': libraryMaintenanceConfirm, 'role': 'button', 'instanceable': false},
    {'id': sheetLibrarySort, 'role': 'sheet', 'instanceable': false},
    {'id': sheetLibraryFilter, 'role': 'sheet', 'instanceable': false},
    {'id': libraryFilterGrouping, 'role': 'filter', 'instanceable': false},
    {'id': libraryFilterFilters, 'role': 'filter', 'instanceable': false},
    {'id': libraryFilterSort, 'role': 'filter', 'instanceable': false},
    {'id': homeCustomizeOpen, 'role': 'button', 'instanceable': false},
    {'id': homeCustomizePanel, 'role': 'region', 'instanceable': false},
    {'id': homeCustomizeAction, 'role': 'button', 'instanceable': true},
    {'id': homeRowWizard, 'role': 'region', 'instanceable': false},
    {'id': homeRowWizardAction, 'role': 'button', 'instanceable': true},
    {'id': discoverHero, 'role': 'hero', 'instanceable': false},
    {'id': discoverHeroPlay, 'role': 'button', 'instanceable': false},
    {'id': discoverContinueWatching, 'role': 'rail', 'instanceable': false},
    {'id': discoverRail, 'role': 'rail', 'instanceable': true},
    {'id': discoverRailItem, 'role': 'grid.item', 'instanceable': true},
    {'id': discoverSafeArea, 'role': 'region', 'instanceable': false},
    {'id': mediaDetailEpisodeList, 'role': 'list', 'instanceable': false},
    {'id': mediaDetailEpisodeListItem, 'role': 'list.item', 'instanceable': true},
    {'id': mediaDetailTabs, 'role': 'list', 'instanceable': false},
    {'id': mediaDetailTab, 'role': 'chip', 'instanceable': true},
    {'id': mediaDetailActivity, 'role': 'text', 'instanceable': false},
    {'id': mediaDetailPlay, 'role': 'button', 'instanceable': false},
    {'id': mediaDetailSource, 'role': 'button', 'instanceable': false},
    {'id': mediaDetailTracks, 'role': 'text', 'instanceable': false},
    {'id': noticeBusy, 'role': 'status', 'instanceable': true},
    {'id': playbackStartKeepWaiting, 'role': 'button', 'instanceable': false},
    {'id': playbackStartPlayNow, 'role': 'button', 'instanceable': false},
    {'id': serverStatus, 'role': 'dialog', 'instanceable': false},
    {'id': serverStatusSignInAgain, 'role': 'button', 'instanceable': false},
    {'id': serverReauthCredentials, 'role': 'form', 'instanceable': false},
    {'id': mediaDetailPlayFromStart, 'role': 'button', 'instanceable': false},
    {'id': mediaDetailAction, 'role': 'button', 'instanceable': true},
    {'id': mediaDetailSeasonPoster, 'role': 'grid.item', 'instanceable': true},
    {'id': mediaDetailSection, 'role': 'region', 'instanceable': true},
    {'id': mediaDetailSectionItem, 'role': 'list.item', 'instanceable': true},
    {'id': mediaDetailReadMore, 'role': 'button', 'instanceable': false},
    {'id': mediaDetailActionPanel, 'role': 'region', 'instanceable': false},
    {'id': mediaDetailActionPanelRow, 'role': 'list.item', 'instanceable': true},
    {'id': mediaDetailSourceChange, 'role': 'button', 'instanceable': false},
    {'id': tvSearchPill, 'role': 'field', 'instanceable': false},
    {'id': seerrSearchField, 'role': 'field', 'instanceable': false},
    {'id': seerrSearchInbox, 'role': 'button', 'instanceable': false},
    {'id': seerrDiscoverFilter, 'role': 'button', 'instanceable': true},
    {'id': screenMyPleya, 'role': 'screen', 'instanceable': false},
    {'id': screenCompanionRemote, 'role': 'screen', 'instanceable': false},
    {'id': myPleyaTile, 'role': 'grid.item', 'instanceable': true},
    {'id': myPleyaSection, 'role': 'region', 'instanceable': true},
    {'id': myPleyaSectionContent, 'role': 'region', 'instanceable': true},
    {'id': myPleyaSectionTile, 'role': 'grid.item', 'instanceable': true},
    {'id': settingsCategory, 'role': 'button', 'instanceable': true},
    {'id': myPleyaChip, 'role': 'button', 'instanceable': true},
    {'id': myPleyaLogRow, 'role': 'list.item', 'instanceable': true},
    {'id': myPleyaWatchlistItem, 'role': 'grid.item', 'instanceable': true},
    {'id': screenAssistant, 'role': 'screen', 'instanceable': false},
    {'id': assistantButton, 'role': 'button', 'instanceable': true},
    {'id': assistantExample, 'role': 'button', 'instanceable': true},
    {'id': assistantFollowUp, 'role': 'button', 'instanceable': true},
    {'id': assistantSteps, 'role': 'list', 'instanceable': false},
    {'id': assistantResult, 'role': 'region', 'instanceable': false},
    {'id': assistantOption, 'role': 'list.item', 'instanceable': true},
    {'id': assistantMatch, 'role': 'list.item', 'instanceable': true},
    {'id': assistantTask, 'role': 'list.item', 'instanceable': true},
    {'id': assistantTaskCancel, 'role': 'button', 'instanceable': true},
    {'id': assistantConfirm, 'role': 'sheet', 'instanceable': false},
    {'id': assistantConfirmButton, 'role': 'button', 'instanceable': true},
    {'id': assistantKidsAges, 'role': 'sheet', 'instanceable': false},
    {'id': assistantKidsAgesButton, 'role': 'button', 'instanceable': true},
    {'id': householdKidsRow, 'role': 'list.item', 'instanceable': true},
    {'id': householdKidsButton, 'role': 'button', 'instanceable': true},
    {'id': householdKidSheet, 'role': 'sheet', 'instanceable': false},
    {'id': householdKidsField, 'role': 'field', 'instanceable': false},
    {'id': assistantHouseholdKids, 'role': 'sheet', 'instanceable': false},
    {'id': assistantMemory, 'role': 'sheet', 'instanceable': false},
    {'id': assistantMemoryButton, 'role': 'button', 'instanceable': true},
    {'id': assistantAnswer, 'role': 'region', 'instanceable': false},
    {'id': assistantMemoryAnswer, 'role': 'region', 'instanceable': false},
    {'id': assistantMemoryLink, 'role': 'button', 'instanceable': false},
    {'id': screenMemory, 'role': 'screen', 'instanceable': false},
    {'id': screenMemoryList, 'role': 'screen', 'instanceable': false},
    {'id': screenMemorySync, 'role': 'screen', 'instanceable': false},
    {'id': settingsMemoryAction, 'role': 'button', 'instanceable': true},
    {'id': settingsMemoryInput, 'role': 'field', 'instanceable': false},
    {'id': settingsMemoryOverview, 'role': 'region', 'instanceable': false},
    {'id': settingsMemoryFollowUp, 'role': 'button', 'instanceable': true},
    {'id': settingsMemoryFact, 'role': 'list.item', 'instanceable': true},
    {'id': settingsMemoryChip, 'role': 'button', 'instanceable': true},
    {'id': settingsMemoryDialogButton, 'role': 'button', 'instanceable': true},
    {'id': settingsMemorySheet, 'role': 'sheet', 'instanceable': false},
    {'id': settingsMemorySheetField, 'role': 'field', 'instanceable': false},
    {'id': settingsMemorySheetButton, 'role': 'button', 'instanceable': true},
    {'id': settingsMemorySheetChip, 'role': 'button', 'instanceable': true},
    {'id': assistantSummon, 'role': 'region', 'instanceable': false},
    {'id': bigpFaceButton, 'role': 'button', 'instanceable': false},
    {'id': bigpBalloon, 'role': 'region', 'instanceable': false},
    {'id': bigpInput, 'role': 'field', 'instanceable': false},
    {'id': bigpSend, 'role': 'button', 'instanceable': false},
    {'id': dialogInputButton, 'role': 'button', 'instanceable': true},
    {'id': bigpNewConversation, 'role': 'button', 'instanceable': false},
    {'id': bigpFollowUp, 'role': 'button', 'instanceable': true},
    {'id': bigpPeek, 'role': 'button', 'instanceable': false},
    {'id': bigpSearchAsk, 'role': 'button', 'instanceable': false},
    {'id': bigpLibraryAsk, 'role': 'button', 'instanceable': true},
    {'id': settingsFormField, 'role': 'field', 'instanceable': true},
    {'id': settingsFormButton, 'role': 'button', 'instanceable': true},
    {'id': activityRow, 'role': 'list.item', 'instanceable': true},
    {'id': activityButton, 'role': 'button', 'instanceable': false},
    {'id': activitySheet, 'role': 'sheet', 'instanceable': false},
    {'id': playerSurface, 'role': 'surface', 'instanceable': false},
    {'id': playerTitle, 'role': 'region', 'instanceable': false},
    {'id': playerTimeline, 'role': 'region', 'instanceable': false},
    {'id': playerSafeArea, 'role': 'region', 'instanceable': false},
    {'id': playerRefused, 'role': 'dialog', 'instanceable': false},
    {'id': playerRefusedButton, 'role': 'button', 'instanceable': true},
    {'id': playerPanel, 'role': 'region', 'instanceable': false},
    {'id': playerPanelTab, 'role': 'tab', 'instanceable': true},
    {'id': playerPanelRow, 'role': 'list.item', 'instanceable': true},
    {'id': playerSourceChoice, 'role': 'button', 'instanceable': true},
    {'id': playerSyncBar, 'role': 'region', 'instanceable': false},
    {'id': playerSyncBarIncrease, 'role': 'button', 'instanceable': false},
    {'id': playerSettingsQuality, 'role': 'button', 'instanceable': false},
    {'id': playerTracksButton, 'role': 'button', 'instanceable': false},
    {'id': playerSettingsButton, 'role': 'button', 'instanceable': false},
    {'id': playerHandoffButton, 'role': 'button', 'instanceable': false},
    {'id': playerFlySyncedWith, 'role': 'status', 'instanceable': false},
    {'id': playerFlySoundOn, 'role': 'button', 'instanceable': false},
    {'id': playerFlyFollowers, 'role': 'status', 'instanceable': false},
    {'id': homeFlyFollowCard, 'role': 'region', 'instanceable': false},
    {'id': homeFlyFollowTake, 'role': 'button', 'instanceable': false},
    {'id': tvosMenuPassthrough, 'role': 'service', 'instanceable': false},
    {'id': tvosNativeTextEntry, 'role': 'service', 'instanceable': false},
    {'id': homeHeader, 'role': 'region', 'instanceable': false},
    {'id': homeHeaderSearch, 'role': 'button', 'instanceable': false},
    {'id': homeHeaderAvatar, 'role': 'button', 'instanceable': false},
    {'id': homeChips, 'role': 'filter', 'instanceable': false},
    {'id': homeRail, 'role': 'rail', 'instanceable': true},
    {'id': homeRailItem, 'role': 'grid.item', 'instanceable': true},
    {'id': homeRailHeader, 'role': 'region', 'instanceable': true},
    {'id': homeCustomizeEntry, 'role': 'button', 'instanceable': false},
    {'id': homeCustomizeScreen, 'role': 'screen', 'instanceable': false},
    {'id': homeCustomizeRow, 'role': 'list.item', 'instanceable': true},
    {'id': homeCustomizeNew, 'role': 'button', 'instanceable': false},
    {'id': homeCustomizeWizard, 'role': 'wizard', 'instanceable': false},
    {'id': homeCustomizeWizardAction, 'role': 'button', 'instanceable': true},
    {'id': homeRowQuickMenu, 'role': 'sheet', 'instanceable': false},
    {'id': homeRowQuickMenuItem, 'role': 'list.item', 'instanceable': true},
    {'id': homeCustomizeDone, 'role': 'button', 'instanceable': false},
    {'id': screenSeries, 'role': 'screen', 'instanceable': false},
    {'id': screenMovies, 'role': 'screen', 'instanceable': false},
    {'id': screenRequests, 'role': 'screen', 'instanceable': false},
    {'id': requestsMineItem, 'role': 'list.item', 'instanceable': true},
    {'id': requestsForm, 'role': 'dialog', 'instanceable': true},
    {'id': requestsFormOption, 'role': 'list.item', 'instanceable': true},
    {'id': requestsFormButton, 'role': 'button', 'instanceable': true},
    {'id': requestsFormNotice, 'role': 'status', 'instanceable': true},
    {'id': requestsActions, 'role': 'dialog', 'instanceable': false},
    {'id': requestsActionsItem, 'role': 'button', 'instanceable': true},
    {'id': requestsListItem, 'role': 'list.item', 'instanceable': true},
    {'id': requestsListMore, 'role': 'button', 'instanceable': true},
    {'id': requestsListTile, 'role': 'button', 'instanceable': true},
    {'id': requestsListBulkApprove, 'role': 'button', 'instanceable': false},
    {'id': requestsListState, 'role': 'region', 'instanceable': true},
    {'id': requestsListScope, 'role': 'button', 'instanceable': true},
    {'id': requestsDetailAction, 'role': 'button', 'instanceable': true},
    {'id': seerrIssueItem, 'role': 'list.item', 'instanceable': true},
    {'id': seerrIssueStatusAction, 'role': 'button', 'instanceable': false},
    {'id': landingHeader, 'role': 'region', 'instanceable': true},
    {'id': landingHeaderSearch, 'role': 'button', 'instanceable': true},
    {'id': landingHeaderAvatar, 'role': 'button', 'instanceable': true},
    {'id': landingTitle, 'role': 'region', 'instanceable': true},
    {'id': landingViewAll, 'role': 'button', 'instanceable': true},
    {'id': landingRail, 'role': 'rail', 'instanceable': true},
    {'id': landingRailItem, 'role': 'grid.item', 'instanceable': true},
    {'id': searchResultsSection, 'role': 'region', 'instanceable': true},
    {'id': searchResultsItem, 'role': 'list.item', 'instanceable': true},
    {'id': searchHistoryChip, 'role': 'chip', 'instanceable': true},
    {'id': searchClear, 'role': 'button', 'instanceable': false},
    {'id': sheetSourcePicker, 'role': 'sheet', 'instanceable': false},
    {'id': sheetSourcePickerRow, 'role': 'list.item', 'instanceable': true},
    {'id': sheetContextMenu, 'role': 'sheet', 'instanceable': false},
    {'id': sheetContextMenuItem, 'role': 'list.item', 'instanceable': true},
    {'id': dialogDeleteMedia, 'role': 'button', 'instanceable': true},
    {'id': sheetLibraryActions, 'role': 'sheet', 'instanceable': false},
    {'id': screenCatalogMovies, 'role': 'screen', 'instanceable': false},
    {'id': screenCatalogSeries, 'role': 'screen', 'instanceable': false},
    {'id': catalogHeader, 'role': 'region', 'instanceable': true},
    {'id': catalogHeaderSearch, 'role': 'button', 'instanceable': true},
    {'id': catalogChipSources, 'role': 'button', 'instanceable': true},
    {'id': catalogChipFilters, 'role': 'button', 'instanceable': true},
    {'id': catalogChipSort, 'role': 'button', 'instanceable': true},
    {'id': catalogCount, 'role': 'region', 'instanceable': true},
    {'id': catalogGrid, 'role': 'grid', 'instanceable': true},
    {'id': catalogGridItem, 'role': 'grid.item', 'instanceable': true},
    {'id': sheetCatalogFilters, 'role': 'sheet', 'instanceable': false},
    {'id': sheetCatalogFiltersCategory, 'role': 'list.item', 'instanceable': true},
    {'id': sheetCatalogFiltersOption, 'role': 'list.item', 'instanceable': true},
    {'id': sheetCatalogFiltersClear, 'role': 'button', 'instanceable': false},
    {'id': sheetCatalogFiltersApply, 'role': 'button', 'instanceable': false},
    {'id': sheetCatalogSort, 'role': 'sheet', 'instanceable': false},
    {'id': sheetCatalogSortOption, 'role': 'list.item', 'instanceable': true},
    {'id': tvCatalogGrid, 'role': 'grid', 'instanceable': true},
    {'id': tvCatalogGridItem, 'role': 'grid.item', 'instanceable': true},
    {'id': tvCatalogRail, 'role': 'region', 'instanceable': true},
    {'id': tvCatalogRailRow, 'role': 'list.item', 'instanceable': true},
    {'id': tvCatalogState, 'role': 'region', 'instanceable': true},
    {'id': tvCatalogHeader, 'role': 'region', 'instanceable': true},
    {'id': playerPlayPause, 'role': 'button', 'instanceable': false},
    {'id': playerNextItem, 'role': 'button', 'instanceable': false},
    {'id': offlineHomeAction, 'role': 'button', 'instanceable': true},
    {'id': profileTile, 'role': 'grid.item', 'instanceable': true},
    {'id': profileSwitch, 'role': 'button', 'instanceable': false},
    {'id': profileMenu, 'role': 'button', 'instanceable': true},
    {'id': profileMenuAction, 'role': 'button', 'instanceable': true},
    {'id': profileDetail, 'role': 'screen', 'instanceable': false},
    {'id': profileDeleteConfirm, 'role': 'button', 'instanceable': false},
    {'id': profilePin, 'role': 'dialog', 'instanceable': false},
  ];
}
